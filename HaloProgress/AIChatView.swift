import SwiftUI

struct ChatMessage: Identifiable, Equatable {
    let id = UUID()
    let role: String // "user" or "assistant"
    let text: String
}

struct AIChatView: View {
    @EnvironmentObject private var model: AppModel
    @State private var messages: [ChatMessage] = [
        ChatMessage(role: "assistant", text: "Hi! Ask me anything about your ring data or your day.")
    ]
    @State private var input: String = ""
    @State private var isSending: Bool = false
    @State private var errorMessage: String?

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
                        }
                        .padding()
                    }
                    .onChange(of: messages.count) { _, _ in
                        if let last = messages.last {
                            withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                        }
                    }
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .padding(.horizontal)
                }

                HStack(spacing: 8) {
                    TextField("Ask about your data…", text: $input)
                        .textFieldStyle(.roundedBorder)
                        .submitLabel(.send)
                        .onSubmit { send() }
                    Button {
                        send()
                    } label: {
                        Image(systemName: "paperplane.fill")
                    }
                    .disabled(input.trimmingCharacters(in: .whitespaces).isEmpty || isSending)
                }
                .padding()
            }
            .navigationTitle("Coach")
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
        isSending = true
        errorMessage = nil

        Task {
            do {
                let reply = try await fetchReply()
                await MainActor.run {
                    messages.append(ChatMessage(role: "assistant", text: reply))
                    isSending = false
                }
            } catch {
                await MainActor.run {
                    errorMessage = "Could not reach the coach. Check your connection."
                    isSending = false
                }
            }
        }
    }

    private func fetchReply() async throws -> String {
        guard let url = backendURL else {
            throw URLError(.badURL)
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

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
        if let reply = json["reply"] as? String {
            return reply
        }
        if let error = json["error"] as? String {
            throw NSError(domain: "AIChat", code: 0, userInfo: [NSLocalizedDescriptionKey: error])
        }
        throw URLError(.cannotParseResponse)
    }
}