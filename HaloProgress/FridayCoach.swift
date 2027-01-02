import Foundation
import Security

// Friday coach in Halo — same home-server brain/memory/persona as
// Friday iOS + Jarvis Mac (like Meta/ChatGPT app+desktop sync).
// Brain/memory/history/voice live on the server; no local/Groq fallback.
// Pairing token + session in Keychain only. Persona per-request.
enum FridayCoach {
    static let defaultURL = "https://desktop-21pro3r.tailc5194f.ts.net"
    static var serverURL: String {
        UserDefaults.standard.string(forKey: "fridayCoach.serverURL") ?? defaultURL
    }
    private static let service = "com.darkskull2071.haloprogress.friday"

    static func keychainSet(_ value: String?, account: String) {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                kSecAttrService as String: service,
                                kSecAttrAccount as String: account]
        SecItemDelete(q as CFDictionary)
        guard let value, !value.isEmpty else { return }
        var add = q
        add[kSecValueData as String] = Data(value.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(add as CFDictionary, nil)
    }
    static func keychainGet(_ account: String) -> String? {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                kSecAttrService as String: service,
                                kSecAttrAccount as String: account,
                                kSecReturnData as String: true,
                                kSecMatchLimit as String: kSecMatchLimitOne]
        var item: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &item) == errSecSuccess,
              let d = item as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }
    static var hasToken: Bool { !(keychainGet("pairingToken") ?? "").isEmpty }
    static var hasSession: Bool { !(keychainGet("session") ?? "").isEmpty }

    private static func request(_ path: String, body: [String: Any]? = nil, auth: Bool = true) throws -> URLRequest {
        let base = serverURL.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: base + path) else { throw URLError(.badURL) }
        var r = URLRequest(url: url)
        r.timeoutInterval = 60
        if let body {
            r.httpMethod = "POST"
            r.setValue("application/json", forHTTPHeaderField: "Content-Type")
            r.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        if auth, let s = keychainGet("session"), !s.isEmpty {
            r.setValue("Bearer \(s)", forHTTPHeaderField: "Authorization")
        }
        return r
    }

    static func autoConnect() async -> String {
        do {
            let (d, resp) = try await URLSession.shared.data(for: try request("/health", auth: false))
            guard (resp as? HTTPURLResponse)?.statusCode == 200,
                  let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
                  (j["ok"] as? Bool) == true else { return "Friday server brain: offline" }
            if hasSession, await statusOK() { return "Friday • server brain online (auto-connected)" }
            if hasToken {
                try await pair(token: keychainGet("pairingToken") ?? "")
                return "Friday • server brain online (auto-connected)"
            }
            return "Friday server reachable — pairing token needed"
        } catch { return "Friday server brain: offline" }
    }
    private static func statusOK() async -> Bool {
        guard let r = try? request("/api/status"),
              let (_, resp) = try? await URLSession.shared.data(for: r) else { return false }
        return (resp as? HTTPURLResponse)?.statusCode == 200
    }
    static func pair(token: String) async throws {
        let t = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw URLError(.userAuthenticationRequired) }
        let r = try request("/api/pair", body: ["token": t, "device": "halo-ios"], auth: false)
        let (d, resp) = try await URLSession.shared.data(for: r)
        guard (resp as? HTTPURLResponse)?.statusCode == 200,
              let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
              let s = j["session"] as? String, !s.isEmpty else { throw URLError(.userAuthenticationRequired) }
        keychainSet(t, account: "pairingToken")
        keychainSet(s, account: "session")
    }
    private static func ensureSession() async throws {
        if hasSession { return }
        guard hasToken else { throw URLError(.userAuthenticationRequired) }
        try await pair(token: keychainGet("pairingToken") ?? "")
    }

    /// Coach turn: health context rides along, memory/persona on server.
    static func chat(message: String, healthContext: String) async throws -> String {
        do { return try await chatOnce(message: message, healthContext: healthContext) }
        catch let e as URLError where e.code == .userAuthenticationRequired && hasToken {
            try await pair(token: keychainGet("pairingToken") ?? "")
            return try await chatOnce(message: message, healthContext: healthContext)
        }
    }
    private static func chatOnce(message: String, healthContext: String) async throws -> String {
        try await ensureSession()
        let prompt = healthContext.isEmpty ? message
            : "[Halo ring today: \(healthContext)]\n\(message)"
        let r = try request("/api/chat", body: ["message": prompt, "persona": "friday"])
        let (d, resp) = try await URLSession.shared.data(for: r)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        if code == 401 { throw URLError(.userAuthenticationRequired) }
        guard code == 200, let raw = String(data: d, encoding: .utf8) else { throw URLError(.badServerResponse) }
        var reply = ""
        for line in raw.split(separator: "\n") where line.hasPrefix("data: ") && !line.contains("[DONE]") {
            if let j = try? JSONSerialization.jsonObject(with: Data(line.dropFirst(6).utf8)) as? [String: Any],
               let delta = j["delta"] as? String { reply += delta }
        }
        reply = reply.trimmingCharacters(in: .whitespacesAndNewlines)
        if reply.isEmpty { throw URLError(.cannotParseResponse) }
        return reply
    }

    /// Shared server history (app + desktop sync). Last 40 turns.
    static func history() async -> [(role: String, text: String)] {
        guard (try? await ensureSession()) != nil,
              let r = try? request("/api/history"),
              let (d, resp) = try? await URLSession.shared.data(for: r),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
              let items = j["history"] as? [[String: Any]] else { return [] }
        return items.suffix(40).compactMap {
            guard let role = $0["role"] as? String, let text = $0["content"] as? String else { return nil }
            return (role, text)
        }
    }

    /// Friday voice audio from server; nil -> local fallback.
    static func speakData(text: String) async -> Data? {
        guard (try? await ensureSession()) != nil,
              let r = try? request("/api/voice/speak", body: ["text": text, "persona": "friday"]),
              let (d, resp) = try? await URLSession.shared.data(for: r),
              (resp as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        let type = (resp as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Type") ?? ""
        guard type.contains("audio") || d.count > 1000 else { return nil }
        return d
    }
}
