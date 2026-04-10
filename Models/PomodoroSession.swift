import Foundation

struct PomodoroSession: Identifiable, Codable {
    let id: UUID
    let completedAt: Date
    let phaseRaw: String
    let taskName: String
    let wasSkipped: Bool
    let elapsedSeconds: Int?

    init(
        id: UUID = UUID(),
        completedAt: Date = Date(),
        phaseRaw: String,
        taskName: String,
        wasSkipped: Bool,
        elapsedSeconds: Int? = nil
    ) {
        self.id = id
        self.completedAt = completedAt
        self.phaseRaw = phaseRaw
        self.taskName = taskName
        self.wasSkipped = wasSkipped
        self.elapsedSeconds = elapsedSeconds
    }

    var phase: TimerMode? {
        TimerMode(rawValue: phaseRaw)
    }
}
