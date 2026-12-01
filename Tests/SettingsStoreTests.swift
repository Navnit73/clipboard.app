import Foundation
import ClipDockCore

enum SettingsStoreTests: TestSuite {
    static let suiteName = "SettingsStore"

    static var tests: [TestCase] {
        [
            TestCase(name: "defaults enforce Simple Mode, copy-only, 200 items, 7 days, and password manager exclusions", body: defaultsFollowSafeByDefaultProductRules),
            TestCase(name: "save and reload persists settings and clamps sensitive expiry to 10m..7d", body: saveAndReloadPersistsAndClampsSensitiveExpiry),
            TestCase(name: "decoding partial legacy JSON keeps saved fields and fills new defaults", body: loadingPartialLegacyJSONPreservesExistingFields),
            TestCase(name: "polling interval clamps to safe 100..2000 ms range", body: pollingIntervalClampsToSafeRange),
        ]
    }

    private static func makeSuite() -> (UserDefaults, String) {
        let suiteName = "com.clipdock.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        return (defaults, suiteName)
    }

    static func defaultsFollowSafeByDefaultProductRules() throws {
        let (defaults, suiteName) = makeSuite()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = SettingsStore(defaults: defaults)
        let settings = store.load()

        try expectEqual(settings.mode, .simple)
        try expectEqual(settings.autoPaste, false)
        try expectEqual(settings.maxItems, 200)
        try expectEqual(settings.retentionDays, 7)
        try expectEqual(settings.touchIDLock, false)
        try expectEqual(settings.hideOnScreenShare, false)
        try expectEqual(settings.panelLayout, .centeredList)
        try expect(settings.ignoredApps.contains("com.1password.1password"))
        try expect(settings.ignoredApps.contains("com.bitwarden.desktop"))
        try expect(settings.ignoredApps.contains("com.apple.keychainaccess"))
        try expect(settings.ignoredApps.contains("org.keepassxc.keepassxc"))
    }

    static func saveAndReloadPersistsAndClampsSensitiveExpiry() throws {
        let (defaults, suiteName) = makeSuite()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = SettingsStore(defaults: defaults)
        var settings = store.load()
        settings.mode = .power
        settings.autoPaste = true
        settings.maxItems = 500
        settings.sensitiveExpiryMinutes = 2
        settings.panelLayout = .bottomCards
        store.save(settings)

        let reloaded = SettingsStore(defaults: defaults).load()
        try expectEqual(reloaded.mode, .power)
        try expectEqual(reloaded.autoPaste, true)
        try expectEqual(reloaded.maxItems, 500)
        try expectEqual(reloaded.sensitiveExpiryMinutes, 10)
        try expectEqual(reloaded.panelLayout, .bottomCards)

        var overMax = reloaded
        overMax.sensitiveExpiryMinutes = 99_999
        store.save(overMax)
        try expectEqual(SettingsStore(defaults: defaults).load().sensitiveExpiryMinutes, 10_080)
    }

    static func loadingPartialLegacyJSONPreservesExistingFields() throws {
        let (defaults, suiteName) = makeSuite()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        // Simulate older stored JSON missing newly added keys (pollingIntervalMs, hideMenuBarIcon, etc.)
        let legacyJSON = #"{"mode":"power","autoPaste":true,"maxItems":450}"#
        defaults.set(Data(legacyJSON.utf8), forKey: "com.clipdock.settings.v1")

        let loaded = SettingsStore(defaults: defaults).load()
        try expectEqual(loaded.mode, .power)
        try expectEqual(loaded.autoPaste, true)
        try expectEqual(loaded.maxItems, 450)
        try expectEqual(loaded.pollingIntervalMs, 400)
        try expectEqual(loaded.hideMenuBarIcon, false)
        try expectEqual(loaded.openWithoutAnimation, false)
        try expectEqual(loaded.compactRows, false)
    }

    static func pollingIntervalClampsToSafeRange() throws {
        let (defaults, suiteName) = makeSuite()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = SettingsStore(defaults: defaults)
        var settings = store.load()
        settings.pollingIntervalMs = 10
        store.save(settings)
        try expectEqual(store.load().pollingIntervalMs, 100)

        settings.pollingIntervalMs = 9999
        store.save(settings)
        try expectEqual(store.load().pollingIntervalMs, 2000)
    }
}
