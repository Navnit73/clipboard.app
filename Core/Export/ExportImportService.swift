import Foundation
import SQLite3

public struct ClipDockExportEnvelope: Codable, Sendable {
    public let version: Int
    public let exportedAt: Date
    public let pinboards: [Pinboard]
    public let snippets: [Snippet]
    public let items: [ClipItem]

    public init(version: Int = 1, exportedAt: Date = Date(), pinboards: [Pinboard], snippets: [Snippet], items: [ClipItem]) {
        self.version = version
        self.exportedAt = exportedAt
        self.pinboards = pinboards
        self.snippets = snippets
        self.items = items
    }
}

public struct ImportReport: Equatable, Sendable {
    public let importedItems: Int
    public let importedPinboards: Int
    public let importedSnippets: Int

    public init(importedItems: Int, importedPinboards: Int = 0, importedSnippets: Int = 0) {
        self.importedItems = importedItems
        self.importedPinboards = importedPinboards
        self.importedSnippets = importedSnippets
    }
}

public enum ExportImportError: Error, LocalizedError, Sendable {
    case unreadableFile(String)
    case unsupportedFormat(String)

    public var errorDescription: String? {
        switch self {
        case .unreadableFile(let msg): "Could not read file: \(msg)"
        case .unsupportedFormat(let msg): "Unsupported import format: \(msg)"
        }
    }
}

public enum ExportImportService {
    public static func exportJSON(from store: ClipStore, includeSensitive: Bool = false) throws -> Data {
        let items = try filteredItems(from: store, includeSensitive: includeSensitive)
        let pinboards = try store.fetchPinboards()
        let snippets = try store.fetchSnippets()

        let envelope = ClipDockExportEnvelope(
            pinboards: pinboards,
            snippets: snippets,
            items: items
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(envelope)
    }

    public static func exportCSV(from store: ClipStore, includeSensitive: Bool = false) throws -> String {
        let items = try filteredItems(from: store, includeSensitive: includeSensitive)
        let iso = ISO8601DateFormatter()
        var lines = ["id,type,preview,contentText,sourceApp,createdAt,isPinned,isSensitive"]
        lines.reserveCapacity(items.count + 1)

        for item in items {
            let fields = [
                item.id.uuidString,
                item.type.rawValue,
                item.preview,
                item.contentText ?? "",
                item.sourceAppName ?? "",
                iso.string(from: item.createdAt),
                item.isPinned ? "true" : "false",
                item.isSensitive ? "true" : "false",
            ]
            lines.append(fields.map(escapeCSV).joined(separator: ","))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    public static func exportPlainText(from store: ClipStore, includeSensitive: Bool = false) throws -> String {
        let items = try filteredItems(from: store, includeSensitive: includeSensitive)
        let blocks = items.compactMap { item -> String? in
            let text = item.contentText ?? item.preview
            guard !text.isEmpty else { return nil }
            let header = item.sourceAppName.map { "[\(item.type.rawValue) • \($0)]" } ?? "[\(item.type.rawValue)]"
            return "\(header)\n\(text)"
        }
        return blocks.joined(separator: "\n\n---\n\n") + (blocks.isEmpty ? "" : "\n")
    }

    public static func importClipDockJSON(_ data: Data, into store: ClipStore) throws -> ImportReport {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let envelope: ClipDockExportEnvelope
        do {
            envelope = try decoder.decode(ClipDockExportEnvelope.self, from: data)
        } catch {
            throw ExportImportError.unsupportedFormat("Invalid ClipDock JSON backup.")
        }

        for board in envelope.pinboards {
            try store.savePinboard(board)
        }
        for snippet in envelope.snippets {
            try store.saveSnippet(snippet)
        }
        // Strip filePath from imported JSON so untrusted backups cannot reference arbitrary paths.
        let safeItems = envelope.items.map { item -> ClipItem in
            var copy = item
            copy.filePath = nil
            return copy
        }
        try store.insertBatch(safeItems)

        return ImportReport(
            importedItems: safeItems.count,
            importedPinboards: envelope.pinboards.count,
            importedSnippets: envelope.snippets.count
        )
    }

    /// Reads Maccy SQLite (read-only) or JSON export without modifying the source file.
    public static func importMaccy(from url: URL, into store: ClipStore) throws -> Int {
        if url.pathExtension.lowercased() == "json" {
            return try importMaccyJSON(from: url, into: store)
        }

        var db: OpaquePointer?
        let flags = SQLITE_OPEN_READONLY | SQLITE_OPEN_NOMUTEX
        guard sqlite3_open_v2(url.path, &db, flags, nil) == SQLITE_OK, let db else {
            if let db { sqlite3_close(db) }
            throw ExportImportError.unreadableFile("Could not open Maccy database read-only.")
        }
        defer { sqlite3_close(db) }

        var stmt: OpaquePointer?
        let sql = "SELECT ZTITLE, ZAPPLICATION, ZPIN FROM ZHISTORYITEM WHERE ZTITLE IS NOT NULL;"
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else {
            throw ExportImportError.unsupportedFormat("Maccy ZHISTORYITEM table not found.")
        }
        defer { sqlite3_finalize(stmt) }

        var items: [ClipItem] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            guard let ptr = sqlite3_column_text(stmt, 0) else { continue }
            let text = String(cString: ptr)
            guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { continue }
            let app = sqlite3_column_text(stmt, 1).map { String(cString: $0) }
            let pin = sqlite3_column_text(stmt, 2).map { !String(cString: $0).isEmpty } ?? false
            items.append(makeImportedTextItem(text: text, sourceAppBundleID: app, isPinned: pin))
        }
        try store.insertBatch(items)
        return items.count
    }

    /// Reads Flycut plist (`.plist` / `.flycut`) read-only without modifying the source file.
    public static func importFlycut(from url: URL, into store: ClipStore) throws -> Int {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw ExportImportError.unreadableFile(error.localizedDescription)
        }

        guard let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
              let storeDict = plist["store"] as? [String: Any],
              let jcList = storeDict["jcList"] as? [[String: Any]]
        else {
            throw ExportImportError.unsupportedFormat("Flycut store.jcList entries not found.")
        }

        var items: [ClipItem] = []
        for entry in jcList {
            guard let text = entry["Contents"] as? String,
                  !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            else { continue }
            items.append(makeImportedTextItem(text: text, sourceAppBundleID: nil, isPinned: false))
        }
        try store.insertBatch(items)
        return items.count
    }

    private static func importMaccyJSON(from url: URL, into store: ClipStore) throws -> Int {
        let data = try Data(contentsOf: url)
        guard let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            throw ExportImportError.unsupportedFormat("Invalid Maccy JSON format.")
        }
        var items: [ClipItem] = []
        for obj in arr {
            let text = (obj["value"] as? String) ?? (obj["title"] as? String) ?? ""
            guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { continue }
            let app = obj["application"] as? String
            let pinned = (obj["pin"] as? String).map { !$0.isEmpty } ?? false
            items.append(makeImportedTextItem(text: text, sourceAppBundleID: app, isPinned: pinned))
        }
        try store.insertBatch(items)
        return items.count
    }

    private static func makeImportedTextItem(text: String, sourceAppBundleID: String?, isPinned: Bool) -> ClipItem {
        let capped = ContentUtils.truncateUTF8(text)
        let type = ContentTypeDetector.detect(text: capped, hasRichData: false, hasImage: false, hasFiles: false)
        let sensitive = SensitiveDetector.detect(capped)
        return ClipItem(
            type: type,
            contentText: capped,
            preview: sensitive.map { SensitiveDetector.mask(capped, kind: $0) } ?? ContentUtils.makePreview(from: capped),
            sourceAppBundleID: sourceAppBundleID,
            isPinned: isPinned,
            isSensitive: sensitive != nil,
            contentHash: ContentUtils.sha256(capped)
        )
    }

    private static func filteredItems(from store: ClipStore, includeSensitive: Bool) throws -> [ClipItem] {
        let all = try store.fetchItems()
        return includeSensitive ? all : all.filter { !$0.isSensitive }
    }

    private static func escapeCSV(_ value: String) -> String {
        let needsQuotes = value.contains(",") || value.contains("\"") || value.contains("\n") || value.contains("\r")
        guard needsQuotes else { return value }
        return "\"\(value.replacingOccurrences(of: "\"", with: "\"\""))\""
    }
}
