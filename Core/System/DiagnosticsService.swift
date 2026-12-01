import Carbon
import Foundation
import Security

public enum DiagnosticStatus: String, Equatable, Sendable {
    case ok
    case warning
    case error
}

public struct DiagnosticCheck: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let status: DiagnosticStatus
    public let detail: String
    public let fixTitle: String?

    public init(id: String, title: String, status: DiagnosticStatus, detail: String, fixTitle: String? = nil) {
        self.id = id
        self.title = title
        self.status = status
        self.detail = detail
        self.fixTitle = fixTitle
    }
}

public enum DiagnosticsService {
    private static let lastCDHashKey = "com.clipdock.diagnostics.lastCDHash"

    public static func currentCodeSignatureHash() -> String? {
        var code: SecCode?
        guard SecCodeCopySelf([], &code) == errSecSuccess, let code else { return nil }
        var staticCode: SecStaticCode?
        guard SecCodeCopyStaticCode(code, [], &staticCode) == errSecSuccess, let staticCode else { return nil }
        var infoCF: CFDictionary?
        guard SecCodeCopySigningInformation(staticCode, SecCSFlags(rawValue: kSecCSSigningInformation), &infoCF) == errSecSuccess,
              let info = infoCF as? [String: Any],
              let cdHash = info[kSecCodeInfoUnique as String] as? Data
        else {
            return nil
        }
        return cdHash.map { String(format: "%02x", $0) }.joined()
    }

    public static func detectSignatureChange(
        currentHash: String? = currentCodeSignatureHash(),
        defaults: UserDefaults = .standard
    ) -> Bool {
        guard let currentHash, !currentHash.isEmpty else { return false }
        let previous = defaults.string(forKey: lastCDHashKey)
        defaults.set(currentHash, forKey: lastCDHashKey)
        guard let previous else { return false }
        return previous != currentHash
    }

    public static func isSecureInputActive() -> Bool {
        IsSecureEventInputEnabled()
    }

    public static func evaluate(
        captureRunning: Bool,
        isPaused: Bool,
        accessibilityGranted: Bool,
        autoPasteEnabled: Bool,
        hotkeyCombo: HotkeyCombo,
        hotkeyRegistered: Bool,
        signatureChanged: Bool,
        secureInputActive: Bool,
        storageItemCount: Int
    ) -> [DiagnosticCheck] {
        var checks: [DiagnosticCheck] = []

        if !captureRunning {
            checks.append(DiagnosticCheck(
                id: "capture",
                title: "Clipboard capture",
                status: .error,
                detail: "ClipDock is not watching for new copies right now.",
                fixTitle: "Restart Capture"
            ))
        } else if isPaused {
            checks.append(DiagnosticCheck(
                id: "capture",
                title: "Clipboard capture",
                status: .warning,
                detail: "Capture is paused, so new copies are not saved.",
                fixTitle: "Resume Capture"
            ))
        } else {
            checks.append(DiagnosticCheck(
                id: "capture",
                title: "Clipboard capture",
                status: .ok,
                detail: "Running normally (\(storageItemCount) items stored locally)."
            ))
        }

        if autoPasteEnabled && !accessibilityGranted {
            checks.append(DiagnosticCheck(
                id: "accessibility",
                title: "Auto-paste permission",
                status: .warning,
                detail: "Auto-paste is turned on, but macOS Accessibility permission is not granted. ClipDock will copy items without auto-pasting until you allow it.",
                fixTitle: "Open Accessibility Settings"
            ))
        } else if accessibilityGranted {
            checks.append(DiagnosticCheck(
                id: "accessibility",
                title: "Auto-paste permission",
                status: .ok,
                detail: autoPasteEnabled
                    ? "Accessibility is granted and auto-paste is active."
                    : "Accessibility is granted (copy-only mode is currently selected)."
            ))
        } else {
            checks.append(DiagnosticCheck(
                id: "accessibility",
                title: "Auto-paste permission",
                status: .ok,
                detail: "Copy-only mode is active — no extra macOS permission needed."
            ))
        }

        if let conflict = HotkeyConflictChecker.conflictReason(for: hotkeyCombo) {
            checks.append(DiagnosticCheck(
                id: "hotkey",
                title: "Global shortcut (\(hotkeyCombo.displayString))",
                status: .warning,
                detail: conflict,
                fixTitle: "Use Suggested Shortcut"
            ))
        } else if !hotkeyRegistered {
            checks.append(DiagnosticCheck(
                id: "hotkey",
                title: "Global shortcut (\(hotkeyCombo.displayString))",
                status: .error,
                detail: "Another app is already using \(hotkeyCombo.displayString). Pick a different shortcut in Settings.",
                fixTitle: "Switch to ⌥⌘V"
            ))
        } else {
            checks.append(DiagnosticCheck(
                id: "hotkey",
                title: "Global shortcut (\(hotkeyCombo.displayString))",
                status: .ok,
                detail: "Active. Settings shortcut ⌥⌘, is always available."
            ))
        }

        if signatureChanged {
            checks.append(DiagnosticCheck(
                id: "signature",
                title: "App update / code signature",
                status: .warning,
                detail: "ClipDock's code signature changed since the last launch. If auto-paste stopped working, toggle ClipDock off and on in Accessibility Settings.",
                fixTitle: "Open Accessibility Settings"
            ))
        } else {
            checks.append(DiagnosticCheck(
                id: "signature",
                title: "App code signature",
                status: .ok,
                detail: "Unchanged since last launch."
            ))
        }

        checks.append(DiagnosticCheck(
            id: "secure_input",
            title: "Password fields (macOS Secure Input)",
            status: secureInputActive ? .warning : .ok,
            detail: secureInputActive
                ? "Another app currently holds macOS Secure Input (usually a password box). Global shortcuts pause until you click outside the password field."
                : "No password field is blocking global shortcuts right now. Note: macOS intentionally disables global hotkeys while your cursor is inside password fields."
        ))

        return checks
    }

    /// Generates a safe support summary containing zero clipboard content.
    public static func formatReport(checks: [DiagnosticCheck], mode: AppMode) -> String {
        let os = ProcessInfo.processInfo.operatingSystemVersionString
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0"
        let sigPrefix = currentCodeSignatureHash().map { String($0.prefix(12)) } ?? "unsigned"
        var lines = [
            "ClipDock Diagnostics (v\(version))",
            "No clipboard content is included in this report.",
            "macOS: \(os)",
            "Mode: \(mode.rawValue)",
            "Signature prefix: \(sigPrefix)",
            "",
        ]
        for check in checks {
            lines.append("[\(check.status.rawValue.uppercased())] \(check.title): \(check.detail)")
        }
        return lines.joined(separator: "\n")
    }
}
