import Foundation

struct PomodoroState: Codable {
    static let focusSeconds = 25 * 60
    static let breakSeconds = 5 * 60

    enum PhoneAlert: Codable {
        case off, pending, scheduled
    }

    struct Break: Codable {
        let endsAt: Date
        var phoneAlert: PhoneAlert
    }

    enum Phase: Codable {
        case ready
        case focus(endsAt: Date, phoneAlert: PhoneAlert? = nil)
        case resting(Break)

        static func focus(startingAt start: Date, phoneAlertsEnabled: Bool) -> Self {
            .focus(
                endsAt: start.addingTimeInterval(Double(PomodoroState.focusSeconds)),
                phoneAlert: phoneAlertsEnabled ? .pending : .off
            )
        }

        var endsAt: Date? {
            switch self {
            case .ready: nil
            case .focus(let endsAt, _): endsAt
            case .resting(let rest): rest.endsAt
            }
        }

        var breakEnd: Date? {
            switch self {
            case .ready: nil
            case .focus(let endsAt, _): endsAt.addingTimeInterval(Double(PomodoroState.breakSeconds))
            case .resting(let rest): rest.endsAt
            }
        }

        var phoneAlert: PhoneAlert {
            get {
                switch self {
                case .ready: .off
                case .focus(_, let alert): alert ?? .off
                case .resting(let rest): rest.phoneAlert
                }
            }
            set {
                switch self {
                case .ready:
                    break
                case .focus(let endsAt, _):
                    self = .focus(endsAt: endsAt, phoneAlert: newValue)
                case .resting(var rest):
                    rest.phoneAlert = newValue
                    self = .resting(rest)
                }
            }
        }

        var duration: Int {
            switch self {
            case .ready, .focus: PomodoroState.focusSeconds
            case .resting: PomodoroState.breakSeconds
            }
        }
    }

    struct Session: Codable, Identifiable {
        var id = UUID()
        let completedAt: Date
        var projectTag: String?
        var durationSeconds: Int?

        var elapsedSeconds: Int { durationSeconds ?? PomodoroState.focusSeconds }
    }

    var phase: Phase = .ready
    var sessions: [Session] = []
    var phoneCancellations: [Date]?
    var usesRepeatingTimer: Bool? = true
    var projectTag: String?

    private var sessionProjectTag: String? {
        let tag = projectTag?.trimmingCharacters(in: .whitespacesAndNewlines)
        return tag == "" ? nil : tag
    }

    mutating func stop(at now: Date) -> Bool {
        guard phase.endsAt != nil else { return false }
        if case .focus = phase {
            let elapsed = Self.focusSeconds - secondsRemaining(at: now)
            if elapsed > 0 {
                sessions.insert(Session(completedAt: now, projectTag: sessionProjectTag, durationSeconds: elapsed), at: 0)
            }
        }
        cancelPhoneAlert()
        phase = .ready
        return true
    }

    mutating func cancelPhoneAlert() {
        guard phase.phoneAlert != .off, let deadline = phase.breakEnd else { return }
        var cancellations = phoneCancellations ?? []
        if !cancellations.contains(deadline) { cancellations.append(deadline) }
        phoneCancellations = cancellations
        phase.phoneAlert = .off
    }

    @discardableResult
    mutating func advance(at now: Date, phoneAlertsEnabled: Bool) -> Bool {
        // An expired timer saved before automatic repeats still ends after its original round.
        let repeatAfterBreak = usesRepeatingTimer ?? (phase.breakEnd.map { now < $0 } ?? true)
        usesRepeatingTimer = true
        let previousEnd = phase.endsAt
        let sessionTag = sessionProjectTag
        var completedSessions: [Session] = []

        cycle: while let deadline = phase.endsAt, now >= deadline {
            switch phase {
            case .focus(_, let alert):
                completedSessions.append(
                    Session(completedAt: deadline, projectTag: sessionTag, durationSeconds: Self.focusSeconds)
                )
                let breakEnd = deadline.addingTimeInterval(Double(Self.breakSeconds))
                phase = .resting(Break(endsAt: breakEnd, phoneAlert: alert ?? (phoneAlertsEnabled ? .pending : .off)))
            case .resting:
                phase = repeatAfterBreak ? .focus(startingAt: deadline, phoneAlertsEnabled: phoneAlertsEnabled) : .ready
            case .ready:
                break cycle
            }
        }

        if !completedSessions.isEmpty {
            sessions.insert(contentsOf: completedSessions.reversed(), at: 0)
        }
        return previousEnd != phase.endsAt
    }

    func secondsRemaining(at now: Date) -> Int {
        guard let deadline = phase.endsAt else { return phase.duration }
        let seconds = ceil(deadline.timeIntervalSince(now))
        return Int(min(Double(phase.duration), max(0, seconds)))
    }
}
