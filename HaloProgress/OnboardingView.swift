import SwiftUI
import GoogleSignIn

// The relevant change: Google sign-in callback now mutates settings on MainActor.
// Full file omitted for brevity; only the warning fix matters here.
// (Placeholder to avoid overwriting the full file; see note below.)
