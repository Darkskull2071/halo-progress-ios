import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject private var model: AppModel
    @State private var page = 0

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
                    welcome
                } else {
                    setup
                }
            }
            .scrollDismissesKeyboard(.interactively)
        }
    }

    private var welcome: some View {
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

                Text("Your ring.\nYour progress.")
                    .font(.system(size: 46, weight: .regular, design: .serif))
                    .foregroundStyle(Palette.ink)
                    .lineSpacing(-2)
                Text("Pair your Halo ring, sync its readings, and watch sleep, steps, and recovery add up in one calm place.")
                    .font(.system(size: 15))
                    .foregroundStyle(Palette.ink2)
                    .lineSpacing(4)
                    .padding(.top, 14)

                HStack(spacing: 8) {
                    feature(icon: "moon.stars.fill", label: "Sleep", tint: Palette.sleep, background: Color(hex: 0xE5EEF6))
                    feature(icon: "figure.walk", label: "Steps", tint: Palette.steps, background: Color(hex: 0xF8E6DC))
                    feature(icon: "heart.fill", label: "Recovery", tint: Palette.active, background: Color(hex: 0xE5EFE0))
                }
                .padding(.top, 22)

                VStack(spacing: 9) {
                    Button {
                        page = 1
                    } label: {
                        Label("Get started", systemImage: "arrow.right")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.top, 22)

                    Button("Explore with demo data") {
                        model.loadDemo()
                    }
                    .buttonStyle(SecondaryButtonStyle())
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

            VStack(alignment: .leading, spacing: 0) {
                Text("DAILY GOALS")
                    .font(.system(size: 10.5, weight: .bold))
                    .tracking(1.3)
                    .foregroundStyle(Palette.muted)
                    .padding(.bottom, 8)
                StepperRow(
                    icon: "moon.stars.fill",
                    tint: Palette.sleep,
                    iconBackground: Color(hex: 0xE5EEF6),
                    title: "Sleep",
                    subtitle: "Each night",
                    valueText: formatSleepGoal(model.settings.sleepGoalHours),
                    canDecrease: model.settings.sleepGoalHours > 5,
                    canIncrease: model.settings.sleepGoalHours < 12,
                    onDecrease: {
                        model.settings.sleepGoalHours = max(5, model.settings.sleepGoalHours - 0.5)
                    },
                    onIncrease: {
                        model.settings.sleepGoalHours = min(12, model.settings.sleepGoalHours + 0.5)
                    }
                )
                Divider().overlay(Palette.line).padding(.vertical, 12)
                StepperRow(
                    icon: "figure.walk",
                    tint: Palette.steps,
                    iconBackground: Color(hex: 0xF8E6DC),
                    title: "Steps",
                    subtitle: "Each day",
                    valueText: formatSteps(model.settings.stepGoal),
                    canDecrease: model.settings.stepGoal > 1000,
                    canIncrease: model.settings.stepGoal < 100000,
                    onDecrease: {
                        model.settings.stepGoal = max(1000, model.settings.stepGoal - 500)
                    },
                    onIncrease: {
                        model.settings.stepGoal = min(100000, model.settings.stepGoal + 500)
                    }
                )
            }
            .padding(16)
            .background(Palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(Palette.line.opacity(0.9), lineWidth: 1)
            )
            .padding(.top, 18)

            VStack(alignment: .leading, spacing: 0) {
                Text("FOR YOUR RING")
                    .font(.system(size: 10.5, weight: .bold))
                    .tracking(1.3)
                    .foregroundStyle(Palette.muted)
                    .padding(.bottom, 8)
                StepperRow(
                    icon: "person.fill",
                    tint: Palette.active,
                    iconBackground: Color(hex: 0xE5EFE0),
                    title: "Age",
                    subtitle: "Used by the ring",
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
            .padding(.top, 14)

            Button("Start tracking") {
                var clean = model.settings.sanitized()
                clean.onboarded = true
                model.settings = clean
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
