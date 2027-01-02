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

    @State private var audioPlayer: AVAudioPlayer?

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
                .navigationTitle("Friday Voice Coach")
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
            Text("Friday is your voice coach. She sends your recent ring data to your home server brain — same Friday memory/persona/voice as your other apps.")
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
            await MainActor.run { errorMessage = "Friday server brain unreachable, sir." }
        }
    }

    private func fetchReply(for text: String) async throws -> String {
        let log = model.todayLog
        var parts: [String] = []
        if let v = log?.sleepMinutes { parts.append("sleep \(v)m") }
        if let v = log?.steps { parts.append("steps \(v)/\(model.settings.stepGoal)") }
        if let v = log?.restingHeartRate { parts.append("resting HR \(v)") }
        if let v = log?.hrv { parts.append("HRV \(v)") }
        if let v = log?.stress { parts.append("stress \(v)") }
        return try await FridayCoach.chat(message: text, healthContext: parts.joined(separator: ", "))
    }

    private func speak(_ text: String) {
        guard !text.isEmpty else { return }
        Task {
            if let audio = await FridayCoach.speakData(text: text),
               let player = try? AVAudioPlayer(data: audio) {
                await MainActor.run { audioPlayer = player; player.play() }
                return
            }
            await MainActor.run {
                let utterance = AVSpeechUtterance(string: text)
                utterance.voice = AVSpeechSynthesisVoice(language: "en-IE") ?? AVSpeechSynthesisVoice(language: "en-US")
                synthesizer.speak(utterance)
            }
        }
    }
}
