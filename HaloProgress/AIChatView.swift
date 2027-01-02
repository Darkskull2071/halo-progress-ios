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

    @State private var serverStatus = "Friday • connecting…"
    @State private var pairingToken = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if !model.settings.coachConsentGiven {
                    consentView
                } else {
                    chatContent
                }
            }
            .navigationTitle("Friday Coach")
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
            Task {
                serverStatus = await FridayCoach.autoConnect()
                let shared = await FridayCoach.history()
                if !shared.isEmpty {
                    messages = shared.map { ChatMessage(role: $0.role, text: $0.text) }
                    persistMessages()
                }
            }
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
            Text("Friday is your coach. To answer, she sends your recent ring data (sleep, steps, heart rate, HRV, and goals) to your home server brain — same Friday memory/persona as your other apps.")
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
            VStack(spacing: 6) {
                Text(serverStatus).font(.caption).foregroundStyle(.secondary)
                if !FridayCoach.hasToken {
                    HStack {
                        SecureField("Server pairing token", text: $pairingToken)
                            .textFieldStyle(.roundedBorder)
                            .autocorrectionDisabled()
                        Button("Pair") {
                            let t = pairingToken; pairingToken = ""
                            Task {
                                do { try await FridayCoach.pair(token: t); serverStatus = await FridayCoach.autoConnect() }
                                catch { serverStatus = "Friday pairing failed — check token" }
                            }
                        }
                    }
                }
            }.padding(.horizontal).padding(.top, 8)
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
                errorMessage = "Friday server brain unreachable, sir. Pair in Coach if needed — no local fallback."
                isSending = false
            }
        }
    }

    private func fetchReply() async throws -> String {
        let log = model.todayLog
        var parts: [String] = []
        if let v = log?.sleepMinutes { parts.append("sleep \(v)m") }
        if let v = log?.deepSleepMinutes { parts.append("deep \(v)m") }
        if let v = log?.steps { parts.append("steps \(v)/\(model.settings.stepGoal)") }
        if let v = log?.restingHeartRate { parts.append("resting HR \(v)") }
        if let v = log?.hrv { parts.append("HRV \(v)") }
        if let v = log?.spo2 { parts.append("SpO2 \(v)") }
        if let v = log?.stress { parts.append("stress \(v)") }
        parts.append("sleep goal \(model.settings.sleepGoalHours)h")
        let lastUser = messages.last(where: { $0.role == "user" })?.text ?? ""
        return try await FridayCoach.chat(message: lastUser, healthContext: parts.joined(separator: ", "))
    }

    private func loadMessages() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode([ChatMessage].self, from: data) {
            messages = decoded
        } else {
            messages = [ChatMessage(role: "assistant", text: "Right away, sir. Ask me about your ring data or your day.")]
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
