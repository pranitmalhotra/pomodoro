import AppKit
import CoreImage.CIFilterBuiltins
import SwiftUI

struct PomodoroView: View {
    static let defaultSize = CGSize(width: 344, height: 260)
    static let minimumSize = CGSize(width: 280, height: 228)
    static let maximumSize = CGSize(width: 640, height: 440)

    @ObservedObject var model: PomodoroModel
    @State private var showHistory = false
    @State private var showPhone = false
    @FocusState private var projectFieldFocused: Bool

    private var phase: PomodoroState.Phase { model.state.phase }

    private var phaseLabel: (title: String, color: Color) {
        switch phase {
        case .ready: ("Ready", PomodoroTheme.line)
        case .focus: ("Focus", PomodoroTheme.green)
        case .resting: ("Break", PomodoroTheme.pink)
        }
    }

    private var recentProjects: [String] {
        var seen = Set<String>()
        var projects: [String] = []
        for session in model.state.sessions {
            if let tag = session.projectTag, seen.insert(tag).inserted {
                projects.append(tag)
                if projects.count == 8 { break }
            }
        }
        return projects
    }

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            countdown
            VStack(spacing: 8) {
                projectField
                controls
                alertStatus
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(PomodoroTheme.surface)
        }
        .font(PomodoroTheme.mono())
        .foregroundStyle(PomodoroTheme.slate)
        .background(PomodoroTheme.surface)
        .overlay { Rectangle().strokeBorder(PomodoroTheme.line, lineWidth: 1).allowsHitTesting(false) }
        .overlay(alignment: .bottomLeading) {
            Image(systemName: "arrow.down.left")
                .font(.system(size: 8, weight: .semibold))
                .foregroundStyle(PomodoroTheme.muted)
                .frame(width: 16, height: 16)
                .overlay { OverlayHandle(action: .resize) }
                .accessibilityHidden(true)
        }
        .environment(\.colorScheme, .light)
    }

    private var toolbar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                Rectangle()
                    .fill(phaseLabel.color)
                    .frame(width: 8, height: 8)
                    .accessibilityHidden(true)
                Text(phaseLabel.title.uppercased())
                    .tracking(0.6)
                Spacer()
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(PomodoroTheme.muted)
                    .accessibilityHidden(true)
                Spacer()
            }
            .frame(height: 36)
            .overlay { OverlayHandle(action: .move).accessibilityHidden(true) }

            iconButton("Session log", symbol: "list.bullet") { showHistory.toggle() }
                .popover(isPresented: $showHistory) {
                    SessionLogView(model: model)
                }
            iconButton("Android alerts", symbol: model.phoneAlertsEnabled ? "bell.badge" : "bell") {
                showPhone.toggle()
            }
            .popover(isPresented: $showPhone) {
                PhoneSetupView(model: model)
            }
        }
        .padding(.horizontal, 16)
    }

    private var countdown: some View {
        let seconds = model.remainingSeconds
        return VStack(spacing: 0) {
            GeometryReader { geometry in
                let size = min(116, geometry.size.width * 0.28, geometry.size.height * 0.78)
                Text(model.countdownText)
                    .font(PomodoroTheme.display(size, heavy: true).monospacedDigit())
                    .tracking(-size * 0.025)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(PomodoroTheme.ink)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .accessibilityLabel("\(seconds / 60) minutes, \(seconds % 60) seconds")
            }
            ProgressView(value: Double(phase.duration - seconds), total: Double(phase.duration))
                .progressViewStyle(CountdownProgressStyle())
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
                .accessibilityHidden(true)
        }
        .background { DottedCanvas() }
        .overlay(alignment: .top) { PomodoroTheme.line.frame(height: 1).allowsHitTesting(false) }
        .overlay(alignment: .bottom) { PomodoroTheme.line.frame(height: 1).allowsHitTesting(false) }
    }

    private var projectField: some View {
        let projects = recentProjects
        return HStack(spacing: 8) {
            Image(systemName: "tag")
                .font(.system(size: 11))
                .accessibilityHidden(true)
            Text("PROJECT")
                .font(PomodoroTheme.mono(11))
                .tracking(0.6)
                .accessibilityHidden(true)
            TextField(
                "Project tag",
                text: Binding(get: { model.state.projectTag ?? "" }, set: model.setProjectTag),
                prompt: Text("Untagged").foregroundStyle(PomodoroTheme.muted)
            )
            .textFieldStyle(.plain)
            .focused($projectFieldFocused)
            .onSubmit { projectFieldFocused = false }
            if !projects.isEmpty {
                Menu {
                    Button("Untagged") { model.setProjectTag("") }
                    Divider()
                    ForEach(projects, id: \.self) { project in
                        Button(project) { model.setProjectTag(project) }
                    }
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .semibold))
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .accessibilityLabel("Recent project tags")
                .help("Recent project tags")
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 30)
        .background(PomodoroTheme.cream)
        .overlay {
            Rectangle()
                .strokeBorder(projectFieldFocused ? PomodoroTheme.slate : PomodoroTheme.line, lineWidth: 1)
                .allowsHitTesting(false)
        }
    }

    private var controls: some View {
        let ready = phase.endsAt == nil
        return Button {
            if ready { model.startFocus() } else { model.stopTimer() }
        } label: {
            Label(ready ? "Start focus" : "Stop timer", systemImage: ready ? "play.fill" : "stop.fill")
                .tracking(0.6)
                .frame(maxWidth: .infinity, minHeight: 34)
        }
        .buttonStyle(FlatButtonStyle(
            fill: ready ? PomodoroTheme.green : PomodoroTheme.dark,
            ink: ready ? PomodoroTheme.ink : .white,
            border: ready ? PomodoroTheme.green : PomodoroTheme.dark
        ))
    }

    private var alertMessage: String? {
        if model.state.phoneCancellations?.isEmpty == false {
            return "Canceling Android alert…"
        }
        switch phase.phoneAlert {
        case .off: return nil
        case .pending:
            let seconds = phase.breakEnd?.timeIntervalSinceNow ?? 0
            return seconds > 12 ? "Scheduling Android alert…" : "Android alert unavailable"
        case .scheduled: return "Android alert scheduled"
        }
    }

    @ViewBuilder
    private var alertStatus: some View {
        if let alertMessage {
            Text(alertMessage)
                .font(PomodoroTheme.mono(10))
                .foregroundStyle(PomodoroTheme.muted)
                .lineLimit(1)
        }
    }

    private func iconButton(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .medium))
                .frame(width: 28, height: 24)
        }
        .buttonStyle(FlatButtonStyle())
        .accessibilityLabel(title)
        .help(title)
    }
}

private struct CountdownProgressStyle: ProgressViewStyle {
    func makeBody(configuration: Configuration) -> some View {
        GeometryReader { geometry in
            Rectangle().fill(PomodoroTheme.line)
                .overlay(alignment: .leading) {
                    Rectangle().fill(PomodoroTheme.slate)
                        .frame(width: geometry.size.width * (configuration.fractionCompleted ?? 0))
                }
        }
        .frame(height: 3)
    }
}

private struct SessionLogView: View {
    @ObservedObject var model: PomodoroModel
    @State private var pendingDeletion: PomodoroState.Session?

    var body: some View {
        let sessions = model.state.sessions
        VStack(alignment: .leading, spacing: 12) {
            Text("Session log")
                .font(PomodoroTheme.display(24))
                .tracking(-0.9)
            if sessions.isEmpty {
                Text("Logged focus sessions appear here.")
                    .foregroundStyle(PomodoroTheme.muted)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(sessions) { session in
                            sessionRow(session)
                            Rectangle().fill(PomodoroTheme.line).frame(height: 1)
                        }
                    }
                }
                .frame(height: min(CGFloat(sessions.count) * 59, 236))
            }
            if let session = pendingDeletion {
                deleteConfirmation(session)
            }
        }
        .font(PomodoroTheme.mono())
        .foregroundStyle(PomodoroTheme.slate)
        .padding(16)
        .frame(width: 320, alignment: .leading)
        .background(PomodoroTheme.surface)
    }

    private func sessionRow(_ session: PomodoroState.Session) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                Text(session.completedAt, format: .dateTime.day().month().year().hour().minute())
                    .lineLimit(1)
                HStack(spacing: 8) {
                    if let project = session.projectTag {
                        Label(project, systemImage: "tag")
                            .lineLimit(1)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(PomodoroTheme.mint)
                            .help(project)
                    } else {
                        Text("Untagged").foregroundStyle(PomodoroTheme.muted)
                    }
                    Spacer(minLength: 0)
                    Text(Duration.seconds(session.elapsedSeconds).formatted(
                        .units(allowed: [.minutes, .seconds], width: .abbreviated)
                    ))
                    .foregroundStyle(PomodoroTheme.muted)
                    .fixedSize(horizontal: true, vertical: false)
                }
            }
            Button {
                pendingDeletion = session
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 12))
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(FlatButtonStyle())
            .accessibilityLabel("Delete session")
            .help("Delete session")
        }
        .frame(height: 58)
    }

    private func deleteConfirmation(_ session: PomodoroState.Session) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Delete this session?")
            Text(session.completedAt, format: .dateTime.day().month().year().hour().minute())
                .foregroundStyle(PomodoroTheme.muted)
            HStack(spacing: 8) {
                Spacer()
                Button {
                    pendingDeletion = nil
                } label: {
                    Text("Cancel").padding(8)
                }
                .buttonStyle(FlatButtonStyle())
                Button(role: .destructive) {
                    model.deleteSession(id: session.id)
                    pendingDeletion = nil
                } label: {
                    Text("Delete").padding(8)
                }
                .buttonStyle(FlatButtonStyle(fill: PomodoroTheme.dark, ink: .white, border: PomodoroTheme.dark))
            }
        }
        .padding(8)
        .background(PomodoroTheme.cream)
    }
}

private struct PhoneSetupView: View {
    @ObservedObject var model: PomodoroModel
    @State private var sending = false
    @State private var testStatus = ""
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Android alerts")
                .font(PomodoroTheme.display(24))
                .tracking(-0.9)
            Text("Install ntfy on Android and scan to subscribe. You can also add the topic below in ntfy.")
                .foregroundStyle(PomodoroTheme.muted)
                .fixedSize(horizontal: false, vertical: true)

            if let qr = qrCode(for: "ntfy://ntfy.sh/\(model.notifier.topic)?display=Pomodoro") {
                Image(decorative: qr, scale: 1)
                    .interpolation(.none)
                    .resizable()
                    .frame(width: 144, height: 144)
                    .padding(10)
                    .background(.white)
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel("Scan to subscribe in ntfy")
            }

            Text(model.notifier.topic)
                .font(PomodoroTheme.mono(11))
                .textSelection(.enabled)
                .foregroundStyle(PomodoroTheme.muted)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(model.notifier.topic, forType: .string)
                    copied = true
                } label: {
                    Text(copied ? "Copied" : "Copy topic")
                        .padding(8)
                }
                .buttonStyle(FlatButtonStyle())
                Button(action: sendTest) {
                    Text(sending ? "Sending…" : "Send test")
                        .padding(8)
                }
                .buttonStyle(FlatButtonStyle(fill: PomodoroTheme.green, ink: PomodoroTheme.ink, border: PomodoroTheme.green))
                .disabled(sending)
                .opacity(sending ? 0.6 : 1)
            }
            if !testStatus.isEmpty {
                Text(testStatus).font(PomodoroTheme.mono(11)).foregroundStyle(PomodoroTheme.muted)
            }

            Divider()
            Toggle("Alert me at the end of breaks", isOn: $model.phoneAlertsEnabled)
                .toggleStyle(.checkbox)
            Text("Wait for the timer to say Android alert scheduled before putting your Mac to sleep. Enable Instant delivery in ntfy on Android for timely alerts.")
                .font(PomodoroTheme.mono(11))
                .foregroundStyle(PomodoroTheme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(PomodoroTheme.mono())
        .foregroundStyle(PomodoroTheme.slate)
        .padding(16)
        .frame(width: 340)
        .background(PomodoroTheme.surface)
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
