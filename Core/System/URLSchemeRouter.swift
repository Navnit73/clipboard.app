import Foundation

public enum ClipDockURLCommand: String, Equatable, Sendable {
    case open
    case toggle
    case queue
    case pause
    case settings
}

public enum URLSchemeRouter {
    public static func parse(_ url: URL) -> ClipDockURLCommand? {
        guard url.scheme?.lowercased() == "clipdock" else { return nil }
        let action = (url.host ?? url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))).lowercased()
        return ClipDockURLCommand(rawValue: action)
    }
}
