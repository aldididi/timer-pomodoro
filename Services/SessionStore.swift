import Foundation

final class SessionStore {
    private let defaults: UserDefaults
    private let key = "pomodoro.sessions"
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func load() -> [PomodoroSession] {
        guard let data = defaults.data(forKey: key),
              let sessions = try? decoder.decode([PomodoroSession].self, from: data) else {
            return []
        }
        return sessions.sorted { $0.completedAt > $1.completedAt }
    }

    func save(_ sessions: [PomodoroSession]) {
        guard let data = try? encoder.encode(sessions) else { return }
        defaults.set(data, forKey: key)
    }

    func clear() {
        defaults.removeObject(forKey: key)
    }
}
