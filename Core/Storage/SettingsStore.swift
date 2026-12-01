import Foundation

public final class SettingsStore: @unchecked Sendable {
    private static let settingsKey = "com.clipdock.settings.v1"

    private let defaults: UserDefaults
    private let lock = NSLock()

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func load() -> AppSettings {
        lock.lock()
        defer { lock.unlock() }

        guard let data = defaults.data(forKey: Self.settingsKey),
              let decoded = try? JSONDecoder().decode(AppSettings.self, from: data)
        else {
            return AppSettings()
        }
        return decoded.normalized()
    }

    public func save(_ settings: AppSettings) {
        lock.lock()
        defer { lock.unlock() }

        let normalized = settings.normalized()
        if let data = try? JSONEncoder().encode(normalized) {
            defaults.set(data, forKey: Self.settingsKey)
        }
    }
}
