import SwiftUI

private func fetchReply() async throws -> String {
    let url = URL(string: (Bundle.main.infoDictionary?["AIChatBackendURL"] as? String) ?? "https://halo-progress-ios-fs4w.vercel.app/api/chat")!
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    let messages = model.messages.map { ["role": $0.role, "content": $0.text] }
    let body: [String: Any] = [
        "messages": messages,
        "context": [
            "today": model.todayLog.map { log in
                [
                    "sleepMinutes": log.sleepMinutes ?? NSNull(),
                    "steps": log.steps ?? NSNull(),
                    "restingHeartRate": log.restingHeartRate ?? NSNull(),
                    "hrv": log.hrv ?? NSNull(),
                    "spo2": log.spo2 ?? NSNull(),
                    "waterGlasses": log.waterGlasses ?? NSNull(),
                    "weightKg": log.weightKg ?? NSNull()
                ] as [String: Any]
            } ?? NSNull(),
            "settings": [
                "sleepGoalHours": model.settings.sleepGoalHours,
                "stepGoal": model.settings.stepGoal,
                "waterGoalGlasses": model.settings.waterGoalGlasses,
                "temperatureUnit": model.settings.temperatureUnit
            ]
        ]
    ]
    request.httpBody = try JSONSerialization.data(withJSONObject: body)
    let (data, response) = try await URLSession.shared.data(for: request)
    guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
        throw URLError(.badServerResponse)
    }
    struct Reply: Decodable { let reply: String }
    return try JSONDecoder().decode(Reply.self, from: data).reply
}

struct AIChatView: View {
    @EnvironmentObject private var model: AppModel
    @State private var messages: [ChatMessage] = []
    @State private var draft = ""
    @State private var isSending = false
    @State private var errorMessage: String?
    @State private var lastReply: String?
    @State private var showPrivacy = false
    @State private var hasConsented = false

    private var messagesKey: String { "haloProgress.coach.messages.v1" }

    var body: some View {
        ScrollViewReader { proxy in
            VStack(spacing: 0) {
                header
                if !hasConsented {
                    privacyCard
                } else {
                    messagesList
                    inputBar
                }
            }
        }
        .onAppear {
            loadMessages()
            hasConsented = UserDefaults.standard.bool(forKey: "haloProgress.coach.consent")
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("AI COACH")
                .font(.system(size: 10.5, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(Palette.muted)
            Text("Coach")
                .font(.system(size: 38, weight: .regular, design: .serif))
                .foregroundStyle(Palette.ink)
            Text("Ask about your sleep, steps, recovery, or habits.")
                .font(.system(size: 14))
                .foregroundStyle(Palette.muted)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    private var privacyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Privacy")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Palette.ink)
            Text("Your messages and health context are sent to the AI service to generate a reply. They are not stored by Halo Progress.")
                .font(.system(size: 12.5))
                .foregroundStyle(Palette.muted)
                .lineSpacing(2.5)
            Button("I understand, continue") {
                hasConsented = true
                UserDefaults.standard.set(true, forKey: "haloProgress.coach.consent")
            }
            .buttonStyle(PrimaryButtonStyle(compact: true))
        }
        .card(padding: 18)
        .padding(.horizontal, 20)
        .padding(.top, 12)
    }

    private var messagesList: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                if messages.isEmpty {
                    emptyState
                }
                ForEach(messages) { message in
                    ChatBubble(message: message)
                }
                if isSending {
                    typingIndicator
                }
                if let errorMessage {
                    errorBanner
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 12)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(Palette.muted)
            Text("Start a conversation")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Palette.ink)
            Text("Try: \"How did I sleep last night?\"")
                .font(.system(size: 13))
                .foregroundStyle(Palette.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }

    private var inputBar: some View {
        HStack(spacing: 8) {
            TextField("Ask your coach…", text: $draft, axis: .vertical)
                .lineLimit(1...4)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Palette.surface2)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            Button {
                send()
            } label: {
                Image(systemName: "arrow.up.circle.fill")
                .font(.system(size: 26))
                .foregroundStyle(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Palette.muted : Palette.goldStrong)
            }
            .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSending)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(Palette.surface.opacity(0.96))
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        draft = ""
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
                persistMessages()
                isSending = false
            }
        } catch {
            await MainActor.run {
                errorMessage = "Could not reach the coach. Check your connection and try again."
                isSending = false
            }
        }
    }

    private func loadMessages() {
        guard let data = UserDefaults.standard.data(forKey: messagesKey),
              let decoded = try? JSONDecoder().decode([ChatMessage].self, from: data) else { return }
        messages = decoded
    }

    private func persistMessages() {
        if let data = try? JSONEncoder().encode(messages) {
            UserDefaults.standard.set(data, forKey: messagesKey)
        }
    }
}
