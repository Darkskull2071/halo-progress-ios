import SwiftUI
import AuthenticationServices
import GoogleSignIn

struct OnboardingView: View {
    @EnvironmentObject private var model: AppModel
    @State private var page = 0
    @State private var signedInName: String = ""
    @State private var healthSyncEnabled: Bool = true
    @State private var signInError: String?
    @State private var showTerms: Bool = false
    @State private var termsAccepted: Bool = false

    private let sampleProgress = RingProgress(
        sleepPct: 0.92,
        stepsPct: 0.86,
        recoveryPct: 0.78,
        overall: 85
    )

    var body: some View {
        ZStack {
            ScreenBackground()
            ScrollView {
                if page == 0 {
                    signIn
                } else {
                    setup
                }
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .alert("Terms and Conditions", isPresented: $showTerms) {
            Button("Accept") {
                termsAccepted = true
                handleGoogleSignIn()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("By signing in with Google, you agree to the Halo Progress Terms and Conditions. Your data stays on this iPhone.")
        }
    }

    // MARK: - Sign in

    private var signIn: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("FOR HALO RING 4")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(1.7)
                    .foregroundStyle(Palette.goldInk)
                Spacer()
                Text("VERSION 0.1")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(1.1)
                    .foregroundStyle(Palette.muted)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Palette.surface.opacity(0.65))
                    .clipShape(Capsule())
            }
            .padding(.top, 10)

            VStack(alignment: .leading, spacing: 0) {
                ZStack {
                    RoundedRectangle(cornerRadius: 44, style: .continuous)
                        .fill(
                            RadialGradient(
                                colors: [Color(hex: 0x3C5C4B), Color(hex: 0x243B30), Color(hex: 0x192B22)],
                                center: .topTrailing,
                                startRadius: 10,
                                endRadius: 320
                            )
                        )
                    DailyRingsView(progress: sampleProgress)
                        .scaleEffect(0.82)
                }
                .frame(width: 230, height: 230)
                .shadow(color: Color(hex: 0x17271F).opacity(0.35), radius: 28, x: 0, y: 18)
                .frame(maxWidth: .infinity)
                .padding(.top, 26)
                .padding(.bottom, 26)

                Text("Your ring.\\nYour progress.")
                    .font(.system(size: 46, weight: .regular, design: .serif))
                    .foregroundStyle(Palette.ink)
                    .lineSpacing(-2)
                Text("Pair your Halo ring, sync its readings, and watch sleep, steps, and recovery add up in one calm place.")
                    .font(.system(size: 15))
                    .foregroundStyle(Palette.ink2)
                    .lineSpacing(4)
                    .padding(.top, 14)

                VStack(spacing: 10) {
                    SignInWithAppleButton(.signIn) { request in
                        request.requestedScopes = [.fullName, .email]
                    } onCompletion: { result in
                        handleAppleSignIn(result)
                    }
                    .signInWithAppleButtonStyle(.black)
                    .frame(height: 50)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                    Button {
                        if termsAccepted {
                            handleGoogleSignIn()
                        } else {
                            showTerms = true
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "g.circle.fill")
                            Text("Continue with Google")
                        }
                    }
                    .buttonStyle(SecondaryButtonStyle())

                    Button("Continue without an account") {
                        model.settings.hasSignedIn = true
                        page = 1
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Palette.muted)
                }
                .padding(.top, 22)

                if let signInError {
                    Text(signInError)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .padding(.top, 8)
                }

                Text("No account needed. Your readings stay on this iPhone.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Palette.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 12)
            }
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 24)
    }

    // MARK: - Setup

    private var setup: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                page = 0
            } label: {
                Label("Back", systemImage: "chevron.left")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(Palette.ink2)
            }
            .buttonStyle(.plain)
            .padding(.top, 12)

            Text("SET UP")
                .font(.system(size: 10.5, weight: .bold))
                .tracking(1.6)
                .foregroundStyle(Palette.goldInk)
                .padding(.top, 22)
            Text("Make it yours.")
                .font(.system(size: 40, weight: .regular, design: .serif))
                .foregroundStyle(Palette.ink)
                .padding(.top, 7)
            Text("These goals shape your daily rings. Your profile helps your ring calibrate its readings.")
                .font(.system(size: 14))
                .foregroundStyle(Palette.ink2)
                .lineSpacing(3)
                .padding(.top, 9)

            VStack(alignment: .leading, spacing: 8) {
                Text("YOUR NAME")
                    .font(.system(size: 10.5, weight: .bold))
                    .tracking(1.3)
                    .foregroundStyle(Palette.muted)
                TextField("What should we call you?", text: $model.settings.name)
                    .font(.system(size: 16))
                    .foregroundStyle(Palette.ink)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 13)
                    .background(Color(hex: 0xFFFDF9))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Palette.lineStrong, lineWidth: 1)
                    )
            }
            .padding(.top, 22)
            .onAppear {
                if !signedInName.isEmpty && model.settings.name.isEmpty {
                    model.settings.name = signedInName
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("APPLE HEALTH")
                    .font(.system(size: 10.5, weight: .bold))
                    .tracking(1.3)
                    .foregroundStyle(Palette.muted)
                Toggle(isOn: $healthSyncEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Sync to Apple Health")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Palette.ink)
                        Text("Import steps, sleep, and heart rate from Apple Health.")
                            .font(.system(size: 12))
                            .foregroundStyle(Palette.muted)
                    }
                }
                .tint(Palette.goldStrong)
            }
            .padding(.top, 14)

            VStack(alignment: .leading, spacing: 0) {
                Text("DAILY GOALS")
                    .font(.system(size: 10.5, weight: .bold))
                    .tracking(1.3)
                    .foregroundStyle(Palette.muted)
                    .padding(.top, 14)

                StepperRow(
                    icon: "moon.fill",
                    tint: Palette.sleep,
                    iconBackground: Color(hex: 0xEAF0FA),
                    title: "Sleep goal",
                    subtitle: "Hours",
                    valueText: "\(formatDecimal(model.settings.sleepGoalHours)) h",
                    canDecrease: model.settings.sleepGoalHours > 5,
                    canIncrease: model.settings.sleepGoalHours < 12,
                    onDecrease: { model.settings.sleepGoalHours = max(5, model.settings.sleepGoalHours - 0.5) },
                    onIncrease: { model.settings.sleepGoalHours = min(12, model.settings.sleepGoalHours + 0.5) }
                )
                Divider().overlay(Palette.line).padding(.vertical, 12)
                StepperRow(
                    icon: "figure.walk",
                    tint: Palette.steps,
                    iconBackground: Color(hex: 0xFDF3DD),
                    title: "Step goal",
                    subtitle: "Steps",
                    valueText: "\(model.settings.stepGoal)",
                    canDecrease: model.settings.stepGoal > 1000,
                    canIncrease: model.settings.stepGoal < 100000,
                    onDecrease: { model.settings.stepGoal = max(1000, model.settings.stepGoal - 100) },
                    onIncrease: { model.settings.stepGoal = min(100000, model.settings.stepGoal + 100) }
                )
            }
            .padding(16)
            .background(Palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(Palette.line.opacity(0.9), lineWidth: 1)
            )
            .padding(.top, 14)

            Text("YOUR PROFILE")
                .font(.system(size: 10.5, weight: .bold))
                .tracking(1.3)
                .foregroundStyle(Palette.muted)
                .padding(.top, 18)

            VStack(alignment: .leading, spacing: 0) {
                StepperRow(
                    icon: "person.fill",
                    tint: Palette.active,
                    iconBackground: Color(hex: 0xE5EFE0),
                    title: "Age",
                    subtitle: "Years",
                    valueText: "\(model.settings.age)",
                    canDecrease: model.settings.age > 13,
                    canIncrease: model.settings.age < 100,
                    onDecrease: { model.settings.age = max(13, model.settings.age - 1) },
                    onIncrease: { model.settings.age = min(100, model.settings.age + 1) }
                )
                Divider().overlay(Palette.line).padding(.vertical, 12)
                StepperRow(
                    icon: "ruler.fill",
                    tint: Palette.hrv,
                    iconBackground: Color(hex: 0xF5EAD3),
                    title: "Height",
                    subtitle: "Centimetres",
                    valueText: "\(model.settings.heightCm) cm",
                    canDecrease: model.settings.heightCm > 120,
                    canIncrease: model.settings.heightCm < 230,
                    onDecrease: { model.settings.heightCm = max(120, model.settings.heightCm - 1) },
                    onIncrease: { model.settings.heightCm = min(230, model.settings.heightCm + 1) }
                )
                Divider().overlay(Palette.line).padding(.vertical, 12)
                StepperRow(
                    icon: "scalemass.fill",
                    tint: Palette.rhr,
                    iconBackground: Color(hex: 0xF6E3E7),
                    title: "Weight",
                    subtitle: "Kilograms",
                    valueText: "\(model.settings.weightKg) kg",
                    canDecrease: model.settings.weightKg > 35,
                    canIncrease: model.settings.weightKg < 250,
                    onDecrease: { model.settings.weightKg = max(35, model.settings.weightKg - 1) },
                    onIncrease: { model.settings.weightKg = min(250, model.settings.weightKg + 1) }
                )
            }
            .padding(16)
            .background(Palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(Palette.line.opacity(0.9), lineWidth: 1)
            )
            .padding(.top, 8)

            Button("Start tracking") {
                var clean = model.settings.sanitized()
                clean.onboarded = true
                clean.hasSignedIn = true
                model.settings = clean
                if healthSyncEnabled {
                    Task { await model.syncHealthKit() }
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.top, 20)

            Text("You can change these later in Settings. This app gives wellness estimates, not medical advice.")
                .font(.system(size: 11.5))
                .foregroundStyle(Palette.muted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.top, 12)
                .padding(.bottom, 24)
        }
        .padding(.horizontal, 22)
    }

    // MARK: - Sign-in handlers

    private func handleAppleSignIn(_ result: Result<ASAuthorization, Error>) {
        switch result {
        case .success(let auth):
            if let credential = auth.credential as? ASAuthorizationAppleIDCredential {
                let first = credential.fullName?.givenName ?? ""
                let last = credential.fullName?.familyName ?? ""
                let name = [first, last].filter { !$0.isEmpty }.joined(separator: " ")
                if !name.isEmpty { signedInName = name }
                model.settings.name = signedInName.isEmpty ? model.settings.name : signedInName
                model.settings.hasSignedIn = true
            }
            page = 1
        case .failure(let error):
            signInError = error.localizedDescription
        }
    }

    private func handleGoogleSignIn() {
        guard let clientID = Bundle.main.object(forInfoDictionaryKey: "GIDClientID") as? String,
              !clientID.isEmpty else {
            signInError = "Google sign-in needs a client ID. Add GIDClientID to Info.plist."
            page = 1
            return
        }
        let config = GIDConfiguration(clientID: clientID)
        GIDSignIn.sharedInstance.configuration = config
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root = windowScene.windows.first?.rootViewController else {
            signInError = "Unable to start Google sign-in."
            return
        }
        GIDSignIn.sharedInstance.signIn(withPresenting: root) { result, error in
            if let error {
                signInError = error.localizedDescription
                return
            }
            if let name = result?.user.profile?.name, !name.isEmpty {
                signedInName = name
                Task { @MainActor in model.settings.name = name }
            }
            Task { @MainActor in
                model.settings.hasSignedIn = true
                page = 1
            }
        }
    }

    private func feature(icon: String, label: String, tint: Color, background: Color) -> some View {
        VStack(spacing: 7) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(background)
                    .frame(width: 38, height: 38)
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(tint)
            }
            Text(label)
                .font(.system(size: 11.5, weight: .bold))
                .foregroundStyle(Palette.ink2)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Palette.surface.opacity(0.75))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Palette.line, lineWidth: 1)
        )
    }
}
