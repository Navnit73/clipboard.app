import Foundation
import ClipDockCore

enum SystemServicesTests: TestSuite {
    static let suiteName = "Hotkeys, URL Scheme & Diagnostics"

    static var tests: [TestCase] {
        [
            TestCase(name: "hotkey combo formats macOS symbols and detects system shortcut conflicts", body: hotkeyFormattingAndConflictDetection),
            TestCase(name: "URL scheme router parses clipdock:// actions and rejects unknown URLs", body: urlSchemeRouting),
            TestCase(name: "diagnostics detects signature change and excludes clipboard content from report", body: diagnosticsReportAndSignatureChange),
        ]
    }

    static func hotkeyFormattingAndConflictDetection() throws {
        let defaultCombo = HotkeyCombo.defaultOpenPanel
        try expectEqual(defaultCombo.displayString, "⇧⌘V")
        try expectEqual(HotkeyConflictChecker.conflictReason(for: defaultCombo), nil)
        try expect(HotkeyConflictChecker.conflictReason(for: .defaultQueueNext) != nil, "Queue-next hotkey must be reserved")
        try expectEqual(HotkeyCombo.lockedSettings.displayString, "⌥⌘,")

        // Reserved system shortcuts must be flagged
        let cmdSpace = HotkeyCombo(keyCode: 49, modifiers: [.command])
        try expect(HotkeyConflictChecker.conflictReason(for: cmdSpace) != nil, "Cmd+Space must flag Spotlight conflict")

        let cmdC = HotkeyCombo(keyCode: 8, modifiers: [.command])
        try expect(HotkeyConflictChecker.conflictReason(for: cmdC) != nil, "Cmd+C must flag Copy conflict")

        let screenshot = HotkeyCombo(keyCode: 21, modifiers: [.command, .shift]) // ⇧⌘4
        try expect(HotkeyConflictChecker.conflictReason(for: screenshot) != nil, "Shift+Cmd+4 must flag Screenshot conflict")

        let alternatives = HotkeyConflictChecker.suggestedAlternatives(excluding: defaultCombo)
        try expect(alternatives.count >= 2, "Should suggest safe alternative shortcuts")
        try expect(!alternatives.contains(defaultCombo))
    }

    static func urlSchemeRouting() throws {
        try expectEqual(URLSchemeRouter.parse(URL(string: "clipdock://open")!), .open)
        try expectEqual(URLSchemeRouter.parse(URL(string: "clipdock://TOGGLE")!), .toggle)
        try expectEqual(URLSchemeRouter.parse(URL(string: "clipdock://queue")!), .queue)
        try expectEqual(URLSchemeRouter.parse(URL(string: "clipdock://pause")!), .pause)
        try expectEqual(URLSchemeRouter.parse(URL(string: "clipdock://settings")!), .settings)
        try expectEqual(URLSchemeRouter.parse(URL(string: "https://open")!), nil)
        try expectEqual(URLSchemeRouter.parse(URL(string: "clipdock://unknown")!), nil)
    }

    static func diagnosticsReportAndSignatureChange() throws {
        let suiteName = "com.clipdock.diag.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        // First run stores baseline hash -> not changed
        let changedFirst = DiagnosticsService.detectSignatureChange(currentHash: "abc123", defaults: defaults)
        try expectEqual(changedFirst, false)

        // Same hash -> still not changed
        let changedSame = DiagnosticsService.detectSignatureChange(currentHash: "abc123", defaults: defaults)
        try expectEqual(changedSame, false)

        // Different hash after rebuild/update -> flagged!
        let changedSecond = DiagnosticsService.detectSignatureChange(currentHash: "def456", defaults: defaults)
        try expectEqual(changedSecond, true)

        let checks = DiagnosticsService.evaluate(
            captureRunning: true,
            isPaused: false,
            accessibilityGranted: false,
            autoPasteEnabled: true,
            hotkeyCombo: .defaultOpenPanel,
            hotkeyRegistered: true,
            signatureChanged: true,
            secureInputActive: false,
            storageItemCount: 12
        )
        try expect(checks.contains(where: { $0.id == "accessibility" && $0.status == .warning }))
        try expect(checks.contains(where: { $0.id == "signature" && $0.status == .warning }))

        let report = DiagnosticsService.formatReport(checks: checks, mode: .simple)
        try expect(report.contains("ClipDock Diagnostics"))
        try expect(report.contains("No clipboard content is included"))
    }
}
