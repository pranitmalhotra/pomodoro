import AppKit
import Combine
import Foundation

struct PhoneNotifier {
    static let host = URL(string: "https://ntfy.sh")!
    let topic: String

    private struct RelayEvent: Decodable {
        let event: String
        let sequenceID: String?

        enum CodingKeys: String, CodingKey {
            case event
            case sequenceID = "sequence_id"
        }
    }

    func sendTest() async throws {
        try await publish(title: "Pomodoro test", message: "Your Mac can send alerts to this phone.")
    }

    func scheduleBreakEnd(at deadline: Date) async throws {
        let timestamp = Int64(ceil(deadline.timeIntervalSince1970))
        try await publish(
            title: "Break over",
            message: "Your 5-minute break is over.",
            schedule: (timestamp, Self.sequenceID(for: deadline))
        )
    }

    static func sequenceID(for deadline: Date) -> String {
        "break-\(Int64(ceil(deadline.timeIntervalSince1970)))"
    }

    func cancelBreakEnd(at deadline: Date) async throws {
        let sequenceID = Self.sequenceID(for: deadline)
        let topicURL = Self.host.appendingPathComponent(topic)
        var request = URLRequest(url: topicURL.appendingPathComponent(sequenceID), timeoutInterval: 8)
        request.httpMethod = "DELETE"
        _ = try await send(request)

        // Check the queue after the relay has had time to apply the deletion.
        try await Task.sleep(for: .seconds(1))
        var queue = URLComponents(url: topicURL.appendingPathComponent("json"), resolvingAgainstBaseURL: false)!
        queue.queryItems = [
            URLQueryItem(name: "poll", value: "1"),
            URLQueryItem(name: "scheduled", value: "1"),
            URLQueryItem(name: "since", value: "35m")
        ]
        let data = try await send(URLRequest(url: queue.url!, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8))
        let decoder = JSONDecoder()
        for line in data.split(separator: 0x0A) {
            let message = try decoder.decode(RelayEvent.self, from: Data(line))
            if message.event == "message" && message.sequenceID == sequenceID {
                throw URLError(.badServerResponse)
            }
        }
    }

    private func publish(title: String, message: String, schedule: (timestamp: Int64, id: String)? = nil) async throws {
        var request = URLRequest(url: Self.host.appendingPathComponent(topic), timeoutInterval: 8)
        request.httpMethod = "POST"
        request.httpBody = Data(message.utf8)
        request.setValue("text/plain; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.setValue(title, forHTTPHeaderField: "Title")
        if let schedule {
            request.setValue(String(schedule.timestamp), forHTTPHeaderField: "At")
            request.setValue(schedule.id, forHTTPHeaderField: "Sequence-ID")
        }
        _ = try await send(request)
    }

    private func send(_ request: URLRequest) async throws -> Data {
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let response = response as? HTTPURLResponse, (200..<300).contains(response.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return data
    }
}

@MainActor
final class PomodoroModel: ObservableObject {
    @Published private(set) var state: PomodoroState
    @Published private(set) var remainingSeconds: Int
    @Published var phoneAlertsEnabled: Bool {
        didSet {
            defaults.set(phoneAlertsEnabled, forKey: "phoneAlertsEnabled")
            if oldValue != phoneAlertsEnabled { applyPhonePreference() }
        }
    }

    let notifier: PhoneNotifier
    private let defaults: UserDefaults
    private var nextScheduleAttempt = Date.distantPast
    private var nextCancellationAttempt = Date.distantPast
    private var syncingPhoneAlert = false

    var countdownText: String {
        String(format: "%02d:%02d", remainingSeconds / 60, remainingSeconds % 60)
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.data(forKey: "pomodoroState")
            .flatMap { try? JSONDecoder().decode(PomodoroState.self, from: $0) }
        state = saved ?? PomodoroState()
        remainingSeconds = (saved ?? PomodoroState()).secondsRemaining(at: Date())
        phoneAlertsEnabled = defaults.bool(forKey: "phoneAlertsEnabled")

        let topic = defaults.string(forKey: "phoneTopic") ?? "pomodoro-\(UUID().uuidString.lowercased())"
        defaults.set(topic, forKey: "phoneTopic")
        notifier = PhoneNotifier(topic: topic)
    }

    func startFocus() {
        tick()
        guard case .ready = state.phase else { return }
        let now = Date()
        var updated = state
        updated.phase = .focus(startingAt: now, phoneAlertsEnabled: phoneAlertsEnabled)
        save(updated)
        updateCountdown(at: now)
        nextScheduleAttempt = .distantPast
        syncPhoneAlerts(at: now)
    }

    func stopTimer() {
        tick()
        guard state.phase.endsAt != nil else { return }
        var updated = state
        updated.cancelPhoneAlert()
        updated.phase = .ready
        save(updated)
        let now = Date()
        updateCountdown(at: now)
        nextCancellationAttempt = .distantPast
        syncPhoneAlerts(at: now)
    }

    func setProjectTag(_ tag: String) {
        let selection = tag.isEmpty ? nil : tag
        guard selection != state.projectTag else { return }
        tick()
        var updated = state
        updated.projectTag = selection
        save(updated)
    }

    func deleteSession(id: UUID) {
        var updated = state
        guard let index = updated.sessions.firstIndex(where: { $0.id == id }) else { return }
        updated.sessions.remove(at: index)
        save(updated)
    }

    func tick(at now: Date = Date(), playSound: Bool = true) {
        var updated = state
        let needsRepeatMigration = updated.usesRepeatingTimer == nil
        // A focus session saved by an older version has no alert state yet.
        let needsAlertMigration: Bool
        if case .focus(_, nil) = updated.phase {
            needsAlertMigration = true
            updated.phase.phoneAlert = phoneAlertsEnabled ? .pending : .off
        } else {
            needsAlertMigration = false
        }
        let phaseChanged = updated.advance(at: now, phoneAlertsEnabled: phoneAlertsEnabled)
        if updated.phase.breakEnd != state.phase.breakEnd {
            nextScheduleAttempt = .distantPast
        }
        let pendingCancellations = updated.phoneCancellations ?? []
        let cancellations = pendingCancellations.filter { $0 > now }
        if cancellations.count != pendingCancellations.count {
            updated.phoneCancellations = cancellations
        }
        if needsRepeatMigration || needsAlertMigration || phaseChanged || cancellations.count != pendingCancellations.count {
            save(updated)
        }
        if phaseChanged && playSound {
            if let sound = NSSound(named: "Glass") {
                sound.play()
            } else {
                NSSound.beep()
            }
        }
        updateCountdown(at: now)
        syncPhoneAlerts(at: now)
    }

    private func updateCountdown(at now: Date) {
        let seconds = state.secondsRemaining(at: now)
        if seconds != remainingSeconds { remainingSeconds = seconds }
    }

    private func save(_ updated: PomodoroState) {
        // Store the phase and its log entry together so reopening cannot log the same session twice.
        defaults.set(try? JSONEncoder().encode(updated), forKey: "pomodoroState")
        state = updated
    }

    private func applyPhonePreference() {
        guard state.phase.breakEnd != nil else { return }
        var updated = state
        if phoneAlertsEnabled {
            updated.phase.phoneAlert = .pending
            nextScheduleAttempt = .distantPast
        } else {
            updated.cancelPhoneAlert()
            nextCancellationAttempt = .distantPast
        }
        save(updated)
        syncPhoneAlerts(at: Date())
    }

    private func syncPhoneAlerts(at now: Date) {
        guard !syncingPhoneAlert else { return }
        let cancellations = state.phoneCancellations ?? []
        if let deadline = cancellations.first, now >= nextCancellationAttempt {
            cancelPhoneAlert(at: deadline, now: now)
            return
        }
        guard state.phase.phoneAlert == .pending, let deadline = state.phase.breakEnd,
              now >= nextScheduleAttempt, deadline.timeIntervalSince(now) > 12,
              !cancellations.contains(where: { PhoneNotifier.sequenceID(for: $0) == PhoneNotifier.sequenceID(for: deadline) })
        else { return }

        syncingPhoneAlert = true
        nextScheduleAttempt = now.addingTimeInterval(20)
        Task {
            defer { syncingPhoneAlert = false }
            do {
                try await notifier.scheduleBreakEnd(at: deadline)
            } catch {
                return
            }
            guard state.phase.breakEnd == deadline, state.phase.phoneAlert == .pending,
                  state.phoneCancellations?.contains(deadline) != true else { return }
            var updated = state
            updated.phase.phoneAlert = .scheduled
            save(updated)
        }
    }

    private func cancelPhoneAlert(at deadline: Date, now: Date) {
        syncingPhoneAlert = true
        nextCancellationAttempt = now.addingTimeInterval(5)
        Task {
            defer { syncingPhoneAlert = false }
            do {
                try await notifier.cancelBreakEnd(at: deadline)
            } catch {
                return
            }
            var updated = state
            updated.phoneCancellations?.removeAll { $0 == deadline }
            nextCancellationAttempt = .distantPast
            save(updated)
        }
    }
}
