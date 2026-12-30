import SwiftUI
import Speech
import AVFoundation

struct VoiceCoachView: View {
    @EnvironmentObject private var model: AppModel
    @State private var isListening = false
    @State private var transcript = ""
    @State private var reply = ""
    @State private var isSending = false
    @State private var errorMessage: String?
    @State private var recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    @State private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    @State private var recognitionTask: SFSpeechRecognitionTask?
    @State private var audioEngine = AVAudioEngine()
    @State private var synthesizer = AVSpeechSynthesizer()
    @State private var audioRouteName = ""
    @State private var routeObserver: NSObjectProtocol?

    private var backendURL: URL? {
        if let value = Bundle.main.object(forInfoDictionaryKey: "AIChatBackendURL") as? String,
           let url = URL(string: value), !value.isEmpty { return url }
        return nil
    }

    var body: some View {
        NavigationStack {
            if !model.settings.coachConsentGiven {
                consentView
            } else {
                VStack(spacing: 24) {
                    Text("Audio route: \(audioRouteName.isEmpty ? "Unknown" : audioRouteName)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    Text(transcript.isEmpty ? "Tap the mic and speak." : transcript)
                        .font(.title3)
                        .multilineTextAlignment(.center)
                        .padding()
                        .frame(maxWidth: .infinity, minHeight: 80)

                    if isSending {
                        ProgressView("Thinking…")
                    }

                    if !reply.isEmpty {
                        Text(reply)
                            .font(.body)
                            .padding()
                            .background(Color(.systemGray5))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }

                    if let errorMessage {
                        Text(errorMessage).foregroundStyle(.red).font(.footnote)
                    }

                    Button {
                        isListening ? stopListening() : startListening()
                    } label: {
                        Image(systemName: isListening ? "stop.circle.fill" : "mic.circle.fill")
                            .font(.system(size: 72))
                            .foregroundStyle(isListening ? .red : .accentColor)
                    }
                    .padding(.top, 16)

                    Text(isListening ? "Listening…" : "Tap to speak")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding()
                .navigationTitle("Voice Coach")
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Speak reply") { speak(reply) }
                            .disabled(reply.isEmpty)
                    }
                }
            }
        }
        .onAppear {
            requestPermissions()
            updateAudioRoute()
            routeObserver = NotificationCenter.default.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { _ in
                updateAudioRoute()
            }
        }
        .onDisappear {
            if let routeObserver {
                NotificationCenter.default.removeObserver(routeObserver)
            }
            routeObserver = nil
        }
    }

    private var consentView: some View {
        VStack(spacing: 16) {
            Image(systemName: "lock.shield")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text("Health data sharing")
                .font(.title2.bold())
            Text("To answer your questions, the Voice Coach sends your recent ring data (sleep, steps, heart rate, HRV, and goals) to a secure AI service (Groq). Your data is not stored by the service beyond the request.")
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal)
            Button("I understand and agree") {
                model.settings.coachConsentGiven = true
            }
            .buttonStyle(.borderedProminent)
            .padding(.top, 8)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func updateAudioRoute() {
        let session = AVAudioSession.sharedInstance()
        let outputs = session.currentRoute.outputs
        let inputs = session.currentRoute.inputs
        let outputName = outputs.first?.portName ?? "Speaker"
        let inputName = inputs.first?.portName ?? "Mic"
        audioRouteName = "\(inputName) → \(outputName)"
    }

    private func requestPermissions() {
        SFSpeechRecognizer.requestAuthorization { _ in }
        AVAudioApplication.requestRecordPermission { _ in }
    }

    private func startListening() {
        guard let recognizer, recognizer.isAvailable else {
            errorMessage = "Speech recognition not available."
            return
        }
        transcript = ""
        reply = ""
        errorMessage = nil

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .voiceChat, options: [.allowBluetoothHFP, .defaultToSpeaker])
            try session.setActive(true)
        } catch {
            errorMessage = "Audio session error."
            return
        }

        recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
        guard let recognitionRequest else { return }
        recognitionRequest.shouldReportPartialResults = true

        let inputNode = audioEngine.inputNode
        recognitionTask = recognizer.recognitionTask(with: recognitionRequest) { result, error in
            if let result {
                transcript = result.bestTranscription.formattedString
                if result.isFinal {
                    stopListening()
                    Task { await send(transcript) }
                }
            }
            if error != nil {
                stopListening()
            }
        }

        let format = inputNode.outputFormat(forBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            recognitionRequest.append(buffer)
        }
        audioEngine.prepare()
        do { try audioEngine.start() } catch {
            errorMessage = "Could not start audio."
            return
        }
        isListening = true
        updateAudioRoute()
    }

    private func stopListening() {
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil
        isListening = false
    }

    private func send(_ text: String) async {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        isSending = true
        defer { isSending = false }
        do {
            let r = try await fetchReply(for: trimmed)
            await MainActor.run {
                reply = r
                speak(r)
            }
        } catch {
            await MainActor.run { errorMessage = "Could not reach the coach." }
        }
    }

    private func fetchReply(for text: String) async throws -> String {
        guard let url = backendURL else { throw URLError(.badURL) }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 30

        let log = model.todayLog
        let context: [String: Any] = [
            "sleepMinutes": log?.sleepMinutes ?? NSNull(),
            "deepSleepMinutes": log?.deepSleepMinutes ?? NSNull(),
            "steps": log?.steps ?? NSNull(),
            "restingHeartRate": log?.restingHeartRate ?? NSNull(),
            "hrv": log?.hrv ?? NSNull(),
            "spo2": log?.spo2 ?? NSNull(),
            "skinTempC": log?.skinTempC ?? NSNull(),
            "stress": log?.stress ?? NSNull(),
            "stepGoal": model.settings.stepGoal,
            "sleepGoalHours": model.settings.sleepGoalHours,
        ]
        let body: [String: Any] = [
            "messages": [["role": "user", "content": text]],
            "context": context,
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, _) = try await URLSession.shared.data(for: request)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw URLError(.cannotParseResponse)
        }
        if let r = json["reply"] as? String { return r }
        if let e = json["error"] as? String {
            throw NSError(domain: "VoiceCoach", code: 0, userInfo: [NSLocalizedDescriptionKey: e])
        }
        throw URLError(.cannotParseResponse)
    }

    private func speak(_ text: String) {
        guard !text.isEmpty else { return }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        synthesizer.speak(utterance)
    }
}
