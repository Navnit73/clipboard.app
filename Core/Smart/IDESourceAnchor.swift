import Foundation

/// Extracts file path (and optional :line) from IDE window titles when copying code.
public enum IDESourceAnchor {
    private static let ideBundlePrefixes: [String] = [
        "com.apple.dt.Xcode",
        "com.microsoft.VSCode",
        "com.todesktop.230313mzl4w4u92", // Cursor
        "com.exafunction.windsurf",
        "com.jetbrains.",
        "dev.zed.Zed",
        "com.sublimetext.",
        "com.panic.Nova",
    ]

    private static let fileTokenRegex = try! NSRegularExpression(
        pattern: #"([A-Za-z0-9_\-./]+\.[A-Za-z0-9]{1,8}(?::\d+)?)"#
    )

    public static func isIDE(bundleID: String?) -> Bool {
        guard let bundleID else { return false }
        return ideBundlePrefixes.contains { bundleID.hasPrefix($0) }
    }

    public static func extract(bundleID: String?, windowTitle: String?) -> String? {
        guard isIDE(bundleID: bundleID),
              let title = windowTitle?.trimmingCharacters(in: .whitespacesAndNewlines),
              !title.isEmpty
        else { return nil }

        let range = NSRange(title.startIndex..<title.endIndex, in: title)
        guard let match = fileTokenRegex.firstMatch(in: title, range: range),
              let swiftRange = Range(match.range(at: 1), in: title)
        else { return nil }

        return String(title[swiftRange])
    }
}
