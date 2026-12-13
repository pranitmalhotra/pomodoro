import AppKit
import CoreImage.CIFilterBuiltins
import SwiftUI

struct PomodoroView: View {
    static let defaultSize = CGSize(width: 292, height: 202)
    static let minimumSize = CGSize(width: 224, height: 168)
    static let maximumSize = CGSize(width: 640, height: 440)

    @ObservedObject var model: PomodoroModel
    @State private var showHistory = false
    @State private var showPhone = false

    private var phase: PomodoroState.Phase { model.state.phase }
    private let pearl = Color(red: 0.98, green: 0.96, blue: 0.93)
    private let muted = Color(red: 0.77, green: 0.74, blue: 0.70)

    private var accent: Color {
        if case .resting = phase {
            return Color(red: 0.68, green: 0.86, blue: 0.75)
        }
        return Color(red: 1, green: 0.74, blue: 0.60)
    }

    private var phaseTitle: String {
        switch phase {
        case .ready: "Ready"
        case .focus: "Focus"
        case .resting: "Break"
        }
    }

    var body: some View {
        GeometryReader { geometry in
            let scale = min(geometry.size.width / Self.defaultSize.width, geometry.size.height / Self.defaultSize.height)
            timerContent(digitScale: scale)
        }
        .foregroundStyle(pearl)
        .background {
            RoundedRectangle(cornerRadius: 19)
                .fill(Color(red: 0.15, green: 0.13, blue: 0.14))
                .strokeBorder(.white.opacity(0.13), lineWidth: 1)
        }
        .overlay(alignment: .bottomLeading) {
            Image(systemName: "arrow.down.left")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(muted)
                .offset(x: 2, y: -2)
                .frame(width: 20, height: 20)
                .overlay { OverlayHandle(action: .resize) }
                .accessibilityHidden(true)
        }
    }

    private func timerContent(digitScale: CGFloat) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 7) {
                HStack(spacing: 7) {
                    Circle().fill(accent).frame(width: 7, height: 7)
                        .accessibilityHidden(true)
                    Text(phaseTitle)
                        .font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Image(systemName: "line.3.horizontal")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(muted)
                        .accessibilityHidden(true)
                    Spacer()
                }
                .frame(height: 28)
                .overlay { OverlayHandle(action: .move).accessibilityHidden(true) }

                iconButton("Session log", symbol: "list.bullet") {
                    showHistory.toggle()
                }
                .popover(isPresented: $showHistory) {
                    SessionLogView(sessions: model.state.sessions)
                }
                iconButton("Android alerts", symbol: model.phoneAlertsEnabled ? "bell.badge" : "bell") {
                    showPhone.toggle()
                }
                .popover(isPresented: $showPhone) {
                    PhoneSetupView(model: model)
                }
            }

            let seconds = model.remainingSeconds
            Text(String(format: "%02d:%02d", seconds / 60, seconds % 60))
                .font(.system(size: 63 * digitScale, weight: .medium, design: .rounded).monospacedDigit())
                .tracking(-2)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityLabel("\(seconds / 60) minutes, \(seconds % 60) seconds")

            ProgressView(value: Double(phase.duration - seconds), total: Double(phase.duration))
                .progressViewStyle(CountdownProgressStyle(accent: accent))
                .accessibilityHidden(true)

            alertStatus.frame(height: 16)
            controls.frame(height: 34)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 13)
    }

    @ViewBuilder
    private var controls: some View {
        switch phase {
        case .ready:
            Button(action: model.startFocus) {
                Label("Start focus", systemImage: "play.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 34)
                    .foregroundStyle(Color(red: 0.20, green: 0.12, blue: 0.09))
                    .background(accent, in: RoundedRectangle(cornerRadius: 9))
            }
            .buttonStyle(.plain)
        case .focus, .resting:
            Button(action: model.stopTimer) {
                Label("Stop timer", systemImage: "stop.fill")
                    .font(.system(size: 12, weight: .medium))
                    .frame(maxWidth: .infinity, minHeight: 34)
                    .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))
            }
            .buttonStyle(.plain)
        }
    }

    private var alertStatus: some View {
        ZStack {
            Color.clear
            if model.state.phoneCancellations?.isEmpty == false {
                Text("Canceling Android alert…")
            } else {
                switch phase.phoneAlert {
                case .off:
                    EmptyView()
                case .pending:
                    let seconds = phase.breakEnd?.timeIntervalSinceNow ?? 0
                    Text(seconds > 12 ? "Scheduling Android alert…" : "Android alert unavailable")
                case .scheduled:
                    Label("Android alert scheduled", systemImage: "checkmark.circle")
                }
            }
        }
        .font(.system(size: 11))
        .foregroundStyle(muted)
    }

    private func iconButton(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .medium))
                .frame(width: 30, height: 28)
                .foregroundStyle(muted)
                .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 7))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .help(title)
    }
}

private struct CountdownProgressStyle: ProgressViewStyle {
    let accent: Color

    func makeBody(configuration: Configuration) -> some View {
        GeometryReader { geometry in
            Capsule().fill(.white.opacity(0.12))
                .overlay(alignment: .leading) {
                    Capsule().fill(accent)
                        .frame(width: geometry.size.width * (configuration.fractionCompleted ?? 0))
                }
        }
        .frame(height: 4)
    }
}

private struct SessionLogView: View {
    let sessions: [PomodoroState.Session]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Session log").font(.headline)
            if sessions.isEmpty {
                Text("Completed focus sessions appear here.")
                    .foregroundStyle(.secondary)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(sessions) { session in
                            HStack {
                                Text(session.completedAt, format: .dateTime.day().month().year().hour().minute())
                                Spacer()
                                Text("25 min").foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 8)
                            Divider()
                        }
                    }
                }
                .frame(height: min(CGFloat(sessions.count) * 36, 228))
            }
        }
        .padding(16)
        .frame(width: 290, alignment: .leading)
    }
}

private struct PhoneSetupView: View {
    @ObservedObject var model: PomodoroModel
    @State private var sending = false
    @State private var testStatus = ""
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Android alerts").font(.headline)
            Text("Install ntfy on Android and scan to subscribe. You can also add the topic below in ntfy.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if let qr = qrCode(for: "ntfy://ntfy.sh/\(model.notifier.topic)?display=Pomodoro") {
                Image(decorative: qr, scale: 1)
                    .interpolation(.none)
                    .resizable()
                    .frame(width: 144, height: 144)
                    .padding(10)
                    .background(.white, in: RoundedRectangle(cornerRadius: 8))
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel("Scan to subscribe in ntfy")
            }

            Text(model.notifier.topic)
                .font(.system(.caption, design: .monospaced))
                .textSelection(.enabled)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Button(copied ? "Copied" : "Copy topic") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(model.notifier.topic, forType: .string)
                    copied = true
                }
                Button(sending ? "Sending…" : "Send test", action: sendTest)
                    .disabled(sending)
            }
            if !testStatus.isEmpty {
                Text(testStatus).font(.caption).foregroundStyle(.secondary)
            }

            Divider()
            Toggle("Alert me at the end of breaks", isOn: $model.phoneAlertsEnabled)
            Text("Wait for the timer to say Android alert scheduled before putting your Mac to sleep. Enable Instant delivery in ntfy on Android for timely alerts.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(width: 310)
    }

    private func sendTest() {
        sending = true
        testStatus = ""
        Task {
            defer { sending = false }
            do {
                try await model.notifier.sendTest()
                testStatus = "Test sent. Check your phone."
            } catch {
                testStatus = "Couldn’t send. Check your connection and try again."
            }
        }
    }

    private func qrCode(for link: String) -> CGImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(link.utf8)
        guard let output = filter.outputImage else { return nil }
        return CIContext().createCGImage(output, from: output.extent)
    }
}
