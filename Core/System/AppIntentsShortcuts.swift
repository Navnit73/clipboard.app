import AppIntents
import Foundation

/// Apple Shortcuts integration (macOS 14+ AppIntents) — sensitive clips are always excluded.
public struct GetLatestClipIntent: AppIntent {
    public static let title: LocalizedStringResource = "Get Latest Clip"
    public static let description = IntentDescription("Returns the most recent non-sensitive text item saved in ClipDock.")

    public init() {}

    public func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let store = try ClipStore()
        let recent = try store.fetchItems(filter: ClipQuery(limit: 25))
        let safe = recent.first(where: { !$0.isSensitive && ($0.contentText?.isEmpty == false) })
        return .result(value: safe?.contentText ?? "")
    }
}

public struct SearchClipsIntent: AppIntent {
    public static let title: LocalizedStringResource = "Search ClipDock History"
    public static let description = IntentDescription("Searches your local ClipDock clipboard history (excluding sensitive items).")

    @Parameter(title: "Query")
    public var query: String

    @Parameter(title: "Maximum Results", default: 5)
    public var limit: Int

    public init() {}

    public func perform() async throws -> some IntentResult & ReturnsValue<[String]> {
        let store = try ClipStore()
        let matches = try store.fetchItems(filter: ClipQuery(searchText: query, limit: max(1, min(limit, 50))))
        let texts = matches.filter { !$0.isSensitive }.compactMap { $0.contentText ?? $0.ocrText }
        return .result(value: texts)
    }
}

public struct SaveTextToClipDockIntent: AppIntent {
    public static let title: LocalizedStringResource = "Save Text to ClipDock"
    public static let description = IntentDescription("Saves text directly into ClipDock clipboard history.")

    @Parameter(title: "Text")
    public var text: String

    public init() {}

    public func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let store = try ClipStore()
        let settings = SettingsStore().load()
        let processor = ClipboardCaptureProcessor(store: store)
        let snapshot = PasteboardSnapshot(
            text: text,
            types: ["public.utf8-plain-text"],
            sourceAppBundleID: "com.apple.shortcuts",
            sourceAppName: "Shortcuts"
        )
        let result = try processor.process(snapshot, settings: settings)
        switch result {
        case .captured(let item):
            return .result(value: item.preview)
        case .ignored:
            return .result(value: "Skipped")
        }
    }
}

public struct ClipDockAppShortcuts: AppShortcutsProvider {
    public static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: GetLatestClipIntent(),
            phrases: ["Get latest clip from \(.applicationName)"],
            shortTitle: "Get Latest Clip",
            systemImageName: "doc.on.clipboard"
        )
        AppShortcut(
            intent: SearchClipsIntent(),
            phrases: ["Search \(.applicationName) history"],
            shortTitle: "Search Clips",
            systemImageName: "magnifyingglass"
        )
        AppShortcut(
            intent: SaveTextToClipDockIntent(),
            phrases: ["Save text to \(.applicationName)"],
            shortTitle: "Save to ClipDock",
            systemImageName: "plus.square.on.square"
        )
    }
}
