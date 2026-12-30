import SwiftUI
import UIKit

extension Color {
    init(hex: Int, opacity: Double = 1) {
        let red = Double((hex >> 16) & 0xFF) / 255.0
        let green = Double((hex >> 8) & 0xFF) / 255.0
        let blue = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: opacity)
    }

    static func adaptive(light: Int, dark: Int) -> Color {
        Color(UIColor { trait in
            let hex = trait.userInterfaceStyle == .dark ? dark : light
            let red = Double((hex >> 16) & 0xFF) / 255.0
            let green = Double((hex >> 8) & 0xFF) / 255.0
            let blue = Double(hex & 0xFF) / 255.0
            return UIColor(red: red, green: green, blue: blue, alpha: 1)
        })
    }
}

enum Palette {
    static let background = Color.adaptive(light: 0xF5EFE5, dark: 0x151A17)
    static let surface = Color.adaptive(light: 0xFCF9F4, dark: 0x202622)
    static let surface2 = Color.adaptive(light: 0xF5EFE6, dark: 0x2A312C)
    static let ink = Color.adaptive(light: 0x1D2B24, dark: 0xEAE4D8)
    static let ink2 = Color.adaptive(light: 0x3D4A42, dark: 0xC9C3B6)
    static let muted = Color.adaptive(light: 0x636A63, dark: 0x9AA096)
    static let line = Color.adaptive(light: 0xE5DCCF, dark: 0x343C36)
    static let lineStrong = Color.adaptive(light: 0xD7CCBC, dark: 0x464E48)
    static let forest = Color.adaptive(light: 0x1F3329, dark: 0x8FB89A)
    static let forest2 = Color.adaptive(light: 0x2B4739, dark: 0x6F9A7E)
    static let cream = Color(hex: 0xFBF6EC)
    static let gold = Color(hex: 0xDCB56C)
    static let goldStrong = Color(hex: 0xB07C2D)
    static let goldInk = Color(hex: 0x6B4D1D)
    static let goldSoft = Color.adaptive(light: 0xF4E5C8, dark: 0x3A3322)
    static let sleep = Color(hex: 0x6F93B7)
    static let steps = Color(hex: 0xD9815B)
    static let active = Color(hex: 0x76996D)
    static let rhr = Color(hex: 0xB65D70)
    static let hrv = Color(hex: 0xB18B43)
    static let ringSleep = Color(hex: 0x9DBBDA)
    static let ringSteps = Color(hex: 0xEE9D78)
    static let ringRecovery = Color(hex: 0xA6C79B)
    static let danger = Color(hex: 0xA93F37)
    static let dangerSoft = Color.adaptive(light: 0xF8E5E2, dark: 0x3A201E)
}

struct ScreenBackground: View {
    var body: some View {
        ZStack {
            Palette.background
            RadialGradient(
                colors: [Color(hex: 0xEBD5B5).opacity(0.62), .clear],
                center: .topLeading,
                startRadius: 10,
                endRadius: 460
            )
            RadialGradient(
                colors: [Color(hex: 0xD5E2CC).opacity(0.55), .clear],
                center: .topTrailing,
                startRadius: 10,
                endRadius: 460
            )
        }
        .ignoresSafeArea()
    }
}

extension View {
    func card(padding: CGFloat = 18, radius: CGFloat = 26) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(Palette.line.opacity(0.85), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.05), radius: 16, x: 0, y: 8)
    }

    func ringsCardBackground() -> some View {
        self
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RadialGradient(
                    colors: [Color(hex: 0x3C5C4B), Color(hex: 0x243B30), Color(hex: 0x192B22)],
                    center: .topTrailing,
                    startRadius: 10,
                    endRadius: 420
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
            .shadow(color: Color(hex: 0x17271F).opacity(0.35), radius: 24, x: 0, y: 16)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    var compact = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: compact ? 13 : 15, weight: .bold))
            .foregroundStyle(Color(hex: 0x1C2A22))
            .frame(maxWidth: .infinity)
            .padding(.vertical, compact ? 10 : 16)
            .padding(.horizontal, 14)
            .background(
                LinearGradient(
                    colors: [Color(hex: 0xECD18F), Color(hex: 0xD9B265)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: compact ? 13 : 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: compact ? 13 : 18, style: .continuous)
                    .stroke(Color(hex: 0xB07C2D).opacity(0.35), lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.86 : 1)
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    var compact = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: compact ? 13 : 15, weight: .semibold))
            .foregroundStyle(Palette.ink)
            .frame(maxWidth: .infinity)
            .padding(.vertical, compact ? 10 : 15)
            .padding(.horizontal, 14)
            .background(Palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: compact ? 13 : 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: compact ? 13 : 18, style: .continuous)
                    .stroke(Palette.lineStrong, lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.8 : 1)
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct DailyRingsView: View {
    let progress: RingProgress

    var body: some View {
        ZStack {
            ring(pct: progress.sleepPct, radius: 98, line: 23, color: Palette.ringSleep)
            ring(pct: progress.stepsPct, radius: 68, line: 20, color: Palette.ringSteps)
            ring(pct: progress.recoveryPct, radius: 40, line: 17, color: Palette.ringRecovery)
            VStack(spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text(String(progress.overall))
                        .font(.system(size: 46, weight: .regular, design: .serif))
                        .foregroundStyle(Palette.cream)
                    Text("%")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(Palette.cream.opacity(0.75))
                }
                Text("TODAY")
                    .font(.system(size: 9, weight: .bold))
                    .tracking(1.8)
                    .foregroundStyle(Palette.cream.opacity(0.72))
            }
        }
        .frame(width: 240, height: 240)
        .animation(.easeOut(duration: 0.8), value: progress.sleepPct)
        .animation(.easeOut(duration: 0.8), value: progress.stepsPct)
        .animation(.easeOut(duration: 0.8), value: progress.recoveryPct)
    }

    private func ring(pct: Double?, radius: CGFloat, line: CGFloat, color: Color) -> some View {
        ZStack {
            Circle()
                .stroke(Palette.cream.opacity(0.12), lineWidth: line)
                .frame(width: radius * 2, height: radius * 2)
            if let pct {
                Circle()
                    .trim(from: 0, to: max(0.001, min(1, pct)))
                    .stroke(color, style: StrokeStyle(lineWidth: line, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: radius * 2, height: radius * 2)
            }
        }
    }
}

struct SectionTitle: View {
    let eyebrow: String
    let title: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(eyebrow.uppercased())
                .font(.system(size: 10.5, weight: .bold))
                .tracking(1.4)
                .foregroundStyle(Palette.muted)
            Text(title)
                .font(.system(size: 22, weight: .regular, design: .serif))
                .foregroundStyle(Palette.ink)
        }
    }
}

struct RingDot: View {
    let color: Color

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 7, height: 7)
    }
}
