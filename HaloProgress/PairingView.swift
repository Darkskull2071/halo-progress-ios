import SwiftUI

struct PairingView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var autoDismiss = true

    var body: some View {
        ZStack {
            ScreenBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    Text("Keep your ring near your iPhone and awake. Tap your ring in the list. Halo Progress uses the same Bluetooth service as the LuckRing app.")
                        .font(.system(size: 13.5))
                        .foregroundStyle(Palette.ink2)
                        .lineSpacing(3)
                    statusArea
                    if let error = model.ring.lastError, model.ring.state != .failed(error) {
                        ErrorBanner(text: error)
                    }
                    controls
                    deviceList
                    noteCard
                }
                .padding(20)
                .padding(.bottom, 16)
            }
        }
        .onAppear {
            if model.ring.state != .connected {
                model.ring.startScanning()
            }
        }
        .onDisappear {
            if model.ring.state == .scanning {
                model.ring.stopScanning()
            }
        }
        .onChange(of: model.ring.state) { _, newValue in
            guard autoDismiss, newValue == .connected else { return }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 500_000_000)
                if model.ring.state == .connected {
                    dismiss()
                }
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("CONNECT RING")
                    .font(.system(size: 10.5, weight: .bold))
                    .tracking(1.5)
                    .foregroundStyle(Palette.muted)
                Text("Pair your ring")
                    .font(.system(size: 32, weight: .regular, design: .serif))
                    .foregroundStyle(Palette.ink)
            }
            Spacer()
            Button("Close") {
                autoDismiss = false
                dismiss()
            }
            .font(.system(size: 12.5, weight: .bold))
            .foregroundStyle(Palette.ink2)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Palette.surface)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Palette.line, lineWidth: 1))
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
    }

    @ViewBuilder
    private var statusArea: some View {
        switch model.ring.state {
        case .connecting, .reconnecting:
            HStack(spacing: 10) {
                ProgressView().tint(Palette.forest)
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.ring.state == .reconnecting ? "Reconnecting to your ring…" : "Connecting to your ring…")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundStyle(Palette.ink)
                    Text("Keep the ring close to your iPhone.")
                        .font(.system(size: 12))
                        .foregroundStyle(Palette.muted)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(Palette.line, lineWidth: 1))
        case .connected:
            HStack(spacing: 10) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(Palette.active)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Connected to \(model.ring.connectedName ?? "your ring")")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundStyle(Palette.ink)
                    Text("Syncing your readings now.")
                        .font(.system(size: 12))
                        .foregroundStyle(Palette.muted)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(Palette.line, lineWidth: 1))
        case .failed(let message):
            ErrorBanner(text: message)
        default:
            EmptyView()
        }
    }

    private var controls: some View {
        HStack(spacing: 10) {
            if model.ring.state == .scanning {
                Button("Stop scanning") {
                    model.ring.stopScanning()
                }
                .buttonStyle(SecondaryButtonStyle(compact: true))
            } else {
                Button {
                    model.ring.startScanning()
                } label: {
                    Label("Scan for rings", systemImage: "dot.radiowaves.left.and.right")
                }
                .buttonStyle(PrimaryButtonStyle(compact: true))
                .disabled(model.ring.state == .connecting || model.ring.state == .reconnecting)
            }
            if model.ring.hasSavedRing && model.ring.state != .connected {
                Button("Reconnect saved ring") {
                    model.ring.reconnect()
                }
                .buttonStyle(SecondaryButtonStyle(compact: true))
                .disabled(model.ring.state == .connecting || model.ring.state == .reconnecting)
            }
        }
    }

    @ViewBuilder
    private var deviceList: some View {
        if model.ring.state == .scanning {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small).tint(Palette.muted)
                Text("Looking for nearby rings…")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(Palette.muted)
            }
            .padding(.top, 2)
        }

        if model.ring.discovered.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(model.ring.state == .scanning ? "No rings found yet" : "No nearby rings in the list")
                    .font(.system(size: 15, weight: .semibold, design: .serif))
                    .foregroundStyle(Palette.ink)
                Text("Make sure your ring is charged, awake, and close to your iPhone. If it still does not appear, open the LuckRing app, connect the ring there once, then scan again.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Palette.muted)
                    .lineSpacing(3)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22).stroke(Palette.line, lineWidth: 1))
        } else {
            VStack(spacing: 9) {
                ForEach(model.ring.discovered) { ring in
                    Button {
                        model.ring.connect(to: ring)
                    } label: {
                        HStack(spacing: 12) {
                            ZStack {
                                Circle().fill(Palette.forest).frame(width: 38, height: 38)
                                Image(systemName: "circle.circle.fill")
                                    .font(.system(size: 17))
                                    .foregroundStyle(Palette.gold)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(ring.name)
                                    .font(.system(size: 14.5, weight: .bold))
                                    .foregroundStyle(Palette.ink)
                                    .lineLimit(1)
                                Text("Signal \(signalText(ring.rssi))")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(Palette.muted)
                            }
                            Spacer(minLength: 6)
                            if ring.isLikelyRing {
                                Text("Likely ring")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(Palette.goldInk)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 5)
                                    .background(Palette.goldSoft)
                                    .clipShape(Capsule())
                            }
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Palette.muted.opacity(0.6))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 11)
                        .background(Palette.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 22).stroke(Palette.line, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .disabled(model.ring.state == .connecting || model.ring.state == .reconnecting)
                }
            }
        }
    }

    private var noteCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("ABOUT THIS CONNECTION")
                .font(.system(size: 10, weight: .bold))
                .tracking(1.3)
                .foregroundStyle(Palette.muted)
            Text("Halo Progress uses an unofficial Bluetooth connection that rings using the LuckRing app share. It may not work with every Halo Ring 4 unit or firmware. It is not made by or connected to Halo or Coolwear, and it does not give medical advice.")
                .font(.system(size: 11.5))
                .foregroundStyle(Palette.muted)
                .lineSpacing(3)
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.surface2.opacity(0.7))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .padding(.top, 4)
    }

    private func signalText(_ rssi: Int) -> String {
        if rssi >= -55 { return "strong" }
        if rssi >= -75 { return "good" }
        return "weak"
    }
}
