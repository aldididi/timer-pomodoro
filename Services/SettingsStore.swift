import Foundation

final class SettingsStore {
    private let defaults: UserDefaults
    private let key = "pomodoro.settings"
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func load() -> TimerSettings {
        guard let data = defaults.data(forKey: key),
              let settings = try? decoder.decode(TimerSettings.self, from: data) else {
            return .default
        }
        return settings
    }

    func save(_ settings: TimerSettings) {
        guard let data = try? encoder.encode(settings) else { return }
        defaults.set(data, forKey: key)
    }
}
