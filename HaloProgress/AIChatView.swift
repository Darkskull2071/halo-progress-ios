import SwiftUI
import Network

struct ChatMessage: Identifiable, Equatable, Codable {
    let id: UUID
    let role: String
    let text: String
    let date: Date

    init(role: String, text: String) {
        self.id = UUID()
        self.role = role
        self.text = text
        self.date = Date()
    }
}

struct AIChatView: View {
    @EnvironmentObject private var model: AppModel
    @State private var messages: [ChatMessage] = []
    @State private var input: String = ""
    @State private var isSending: Bool = false
    @State private var errorMessage: String?
    @State private var showConsent: Bool = false
    @State private var lastReply: String?
    @State private var monitor = NWPathMonitor()
    @State private var isOnline: Bool = true
    @State private var showVoiceCoach = false

    private let storageKey = "haloProgress.chatMessages.v1"
    private let lastReplyKey = "haloProgress.lastCoachReply.v1"

    private var backendURL: URL? {
        if let value = Bundle.main.object(forInfoDictionaryKey: "AIChatBackendURL") as? String,
           let url = URL(string: value), !value.isEmpty {
            return url
        }
        return nil
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if !model.settings.coachConsentGiven {
                    consentView
                } else {
                    chatContent
                }
            }
            .navigationTitle("Coach")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showVoiceCoach = true } label: {
                        Image(systemName: "waveform")
                    }
                }
            }
            .sheet(isPresented: $showVoiceCoach) {
                VoiceCoachView()
                    .environmentObject(model)
            }
        }
        .onAppear {
            loadMessages()
            startMonitor()
        }
        .onDisappear { monitor.cancel() }
    }

    private var consentView: some View {
        VStack(spacing: 16) {
            Image(systemName: "lock.shield")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text("Health data sharing")
                .font(.title2.bold())
            Text("To answer your questions, the Coach sends your recent ring data (sleep, steps, heart rate, HRV, and goals) to a secure AI service (Groq). Your data is not stored by the service beyond the request.")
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

    private var chatContent: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(messages) { message in
                            chatBubble(message)
                        }
                        if isSending {
                            ProgressView()
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal)
                        }
                        if let errorMessage {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(errorMessage)
                                    .font(.footnote)
                                    .foregroundStyle(.red)
                                Button("Retry") { retryLast() }
                                    .font(.footnote)
                            }
                            .padding(.horizontal)
                        }
                        if !isOnline, let lastReply {
                            Text("Offline. Last reply: \(lastReply)")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .padding(.horizontal)
                        }
                    }
                    .padding()
                }
                .onChange(of: messages.count) { _, _ in
                    if let last = messages.last {
                        withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                    }
                }
            }

            HStack(spacing: 8) {
                TextField("Ask about your data…", text: $input)
                    .textFieldStyle(.plain)
                    .submitLabel(.send)
                    .onSubmit { send() }
                Button { showVoiceCoach = true } label: {
                    Image(systemName: "mic.fill")
                }
                .disabled(isSending || !isOnline)
                Button { send() } label: {
                    Image(systemName: "paperplane.fill")
                }
                .disabled(input.trimmingCharacters(in: .whitespaces).isEmpty || isSending || !isOnline)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(.white.opacity(0.2), lineWidth: 0.5)
            )
            .padding()
        }
    }

    private func chatBubble(_ message: ChatMessage) -> some View {
        HStack {
            if message.role == "user" { Spacer() }
            Text(message.text)
                .padding(10)
                .background(message.role == "user" ? Color.accentColor : Color(.systemGray5))
                .foregroundStyle(message.role == "user" ? .white : .primary)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .frame(maxWidth: 280, alignment: message.role == "user" ? .trailing : .leading)
            if message.role == "assistant" { Spacer() }
        }
    }

    private func send() {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        input = ""
        messages.append(ChatMessage(role: "user", text: text))
        persistMessages()
        isSending = true
        errorMessage = nil
        Task { await fetchAndAppend() }
    }

    private func retryLast() {
        guard messages.contains(where: { $0.role == "user" }) else { return }
        errorMessage = nil
        isSending = true
        Task { await fetchAndAppend() }
    }

    private func fetchAndAppend() async {
        do {
            let reply = try await fetchReply()
            await MainActor.run {
                messages.append(ChatMessage(role: "assistant", text: reply))
                lastReply = reply
                UserDefaults.standard.set(reply, forKey: lastReplyKey)
                persistMessages()
                isSending = false
            }
        } catch {
            await MainActor.run {
                errorMessage = "Could not reach the coach. Check your connection."
                isSending = false
            }
        }
    }

    private func fetchReply() async throws -> String {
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
            "messages": messages.map { ["role": $0.role, "content": $0.text] },
            "context": context,
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, _) = try await URLSession.shared.data(for: request)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw URLError(.cannotParseResponse)
        }
        if let reply = json["reply"] as? String { return reply }
        if let error = json["error"] as? String {
            throw NSError(domain: "AIChat", code: 0, userInfo: [NSLocalizedDescriptionKey: error])
        }
        throw URLError(.cannotParseResponse)
    }

    private func loadMessages() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode([ChatMessage].self, from: data) {
            messages = decoded
        } else {
            messages = [ChatMessage(role: "assistant", text: "Hi! Ask me anything about your ring data or your day.")]
        }
        lastReply = UserDefaults.standard.string(forKey: lastReplyKey)
    }

    private func persistMessages() {
        if let data = try? JSONEncoder().encode(messages) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    private func startMonitor() {
        monitor.pathUpdateHandler = { path in
            DispatchQueue.main.async { isOnline = path.status == .satisfied }
        }
        monitor.start(queue: DispatchQueue(label: "netmonitor"))
    }
}
