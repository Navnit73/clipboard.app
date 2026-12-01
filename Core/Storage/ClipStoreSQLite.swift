import Foundation
import SQLite3

let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

enum SQLBinding {
    case text(String)
    case double(Double)
    case int(Int)
}

extension ClipStore {
    static let itemColumns = """
        clip_items.id, clip_items.type, clip_items.content_text, clip_items.content_data,
        clip_items.file_path, clip_items.ocr_text, clip_items.custom_title, clip_items.preview,
        clip_items.source_app_bundle_id, clip_items.source_app_name, clip_items.source_context,
        clip_items.created_at, clip_items.last_used_at, clip_items.use_count,
        clip_items.is_pinned, clip_items.pinboard_id, clip_items.is_sensitive,
        clip_items.expires_at, clip_items.hash
        """

    static let likeClause = """
        (
            COALESCE(clip_items.content_text, '') LIKE ? ESCAPE '\\' OR
            COALESCE(clip_items.custom_title, '') LIKE ? ESCAPE '\\' OR
            COALESCE(clip_items.ocr_text, '') LIKE ? ESCAPE '\\' OR
            clip_items.preview LIKE ? ESCAPE '\\' OR
            COALESCE(clip_items.source_app_name, '') LIKE ? ESCAPE '\\'
        )
        """

    func createSchema() throws {
        let sql = """
        CREATE TABLE IF NOT EXISTS pinboards (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            color_hex TEXT NOT NULL,
            sort_order INTEGER NOT NULL DEFAULT 0
        );

        CREATE TABLE IF NOT EXISTS clip_items (
            id TEXT PRIMARY KEY,
            type TEXT NOT NULL,
            content_text TEXT,
            content_data BLOB,
            file_path TEXT,
            ocr_text TEXT,
            custom_title TEXT,
            preview TEXT NOT NULL,
            source_app_bundle_id TEXT,
            source_app_name TEXT,
            source_context TEXT,
            created_at REAL NOT NULL,
            last_used_at REAL NOT NULL,
            use_count INTEGER NOT NULL DEFAULT 1,
            is_pinned INTEGER NOT NULL DEFAULT 0,
            pinboard_id TEXT REFERENCES pinboards(id) ON DELETE SET NULL,
            is_sensitive INTEGER NOT NULL DEFAULT 0,
            expires_at REAL,
            hash TEXT NOT NULL
        );

        CREATE INDEX IF NOT EXISTS idx_clip_items_hash ON clip_items(hash);
        CREATE INDEX IF NOT EXISTS idx_clip_items_last_used ON clip_items(last_used_at DESC);
        CREATE INDEX IF NOT EXISTS idx_clip_items_type ON clip_items(type);
        CREATE INDEX IF NOT EXISTS idx_clip_items_pinboard ON clip_items(pinboard_id);
        CREATE INDEX IF NOT EXISTS idx_clip_items_expires ON clip_items(expires_at);

        CREATE TABLE IF NOT EXISTS snippets (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            body TEXT NOT NULL,
            abbreviation TEXT,
            pinboard_id TEXT REFERENCES pinboards(id) ON DELETE SET NULL
        );

        CREATE VIRTUAL TABLE IF NOT EXISTS clip_items_fts USING fts5(
            content_text,
            custom_title,
            ocr_text,
            preview,
            source_app_name,
            content='clip_items',
            content_rowid='rowid'
        );

        CREATE TRIGGER IF NOT EXISTS clip_items_ai AFTER INSERT ON clip_items BEGIN
            INSERT INTO clip_items_fts(rowid, content_text, custom_title, ocr_text, preview, source_app_name)
            VALUES (new.rowid, new.content_text, new.custom_title, new.ocr_text, new.preview, new.source_app_name);
        END;

        CREATE TRIGGER IF NOT EXISTS clip_items_ad AFTER DELETE ON clip_items BEGIN
            INSERT INTO clip_items_fts(clip_items_fts, rowid, content_text, custom_title, ocr_text, preview, source_app_name)
            VALUES ('delete', old.rowid, old.content_text, old.custom_title, old.ocr_text, old.preview, old.source_app_name);
        END;

        CREATE TRIGGER IF NOT EXISTS clip_items_au AFTER UPDATE ON clip_items BEGIN
            INSERT INTO clip_items_fts(clip_items_fts, rowid, content_text, custom_title, ocr_text, preview, source_app_name)
            VALUES ('delete', old.rowid, old.content_text, old.custom_title, old.ocr_text, old.preview, old.source_app_name);
            INSERT INTO clip_items_fts(rowid, content_text, custom_title, ocr_text, preview, source_app_name)
            VALUES (new.rowid, new.content_text, new.custom_title, new.ocr_text, new.preview, new.source_app_name);
        END;
        """
        try exec(sql)
    }

    func exec(_ sql: String) throws {
        var errMsg: UnsafeMutablePointer<CChar>?
        if sqlite3_exec(db, sql, nil, nil, &errMsg) != SQLITE_OK {
            let message = errMsg.map { String(cString: $0) } ?? lastErrorMessage()
            sqlite3_free(errMsg)
            throw ClipStoreError.sqlFailed(message)
        }
    }

    func prepare(_ sql: String) throws -> OpaquePointer {
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) != SQLITE_OK {
            throw ClipStoreError.sqlFailed(lastErrorMessage())
        }
        guard let stmt else {
            throw ClipStoreError.sqlFailed("Failed to prepare SQL statement")
        }
        return stmt
    }

    func lastErrorMessage() -> String {
        db.map { String(cString: sqlite3_errmsg($0)) } ?? "unknown sqlite error"
    }

    func bindAll(_ stmt: OpaquePointer, _ bindings: [SQLBinding]) {
        for (idx, binding) in bindings.enumerated() {
            let pos = Int32(idx + 1)
            switch binding {
            case .text(let s): bindText(stmt, pos, s)
            case .double(let d): sqlite3_bind_double(stmt, pos, d)
            case .int(let i): sqlite3_bind_int64(stmt, pos, Int64(i))
            }
        }
    }

    func bindClipItem(_ stmt: OpaquePointer, _ item: ClipItem) {
        bindText(stmt, 1, item.id.uuidString)
        bindText(stmt, 2, item.type.rawValue)
        bindOptionalText(stmt, 3, item.contentText)
        bindOptionalBlob(stmt, 4, item.contentData)
        bindOptionalText(stmt, 5, item.filePath)
        bindOptionalText(stmt, 6, item.ocrText)
        bindOptionalText(stmt, 7, item.customTitle)
        bindText(stmt, 8, item.preview)
        bindOptionalText(stmt, 9, item.sourceAppBundleID)
        bindOptionalText(stmt, 10, item.sourceAppName)
        bindOptionalText(stmt, 11, item.sourceContext)
        sqlite3_bind_double(stmt, 12, item.createdAt.timeIntervalSince1970)
        sqlite3_bind_double(stmt, 13, item.lastUsedAt.timeIntervalSince1970)
        sqlite3_bind_int64(stmt, 14, Int64(item.useCount))
        sqlite3_bind_int(stmt, 15, item.isPinned ? 1 : 0)
        bindOptionalText(stmt, 16, item.pinboardID?.uuidString)
        sqlite3_bind_int(stmt, 17, item.isSensitive ? 1 : 0)
        if let expiresAt = item.expiresAt {
            sqlite3_bind_double(stmt, 18, expiresAt.timeIntervalSince1970)
        } else {
            sqlite3_bind_null(stmt, 18)
        }
        bindText(stmt, 19, item.contentHash)
    }

    func readClipItem(_ stmt: OpaquePointer) -> ClipItem {
        let id = readText(stmt, 0).flatMap(UUID.init(uuidString:)) ?? UUID()
        let type = readText(stmt, 1).flatMap(ClipItemType.init(rawValue:)) ?? .text
        let expiresAt: Date? = sqlite3_column_type(stmt, 17) == SQLITE_NULL
            ? nil
            : Date(timeIntervalSince1970: sqlite3_column_double(stmt, 17))

        return ClipItem(
            id: id,
            type: type,
            contentText: readText(stmt, 2),
            contentData: readBlob(stmt, 3),
            filePath: readText(stmt, 4),
            ocrText: readText(stmt, 5),
            customTitle: readText(stmt, 6),
            preview: readText(stmt, 7) ?? "",
            sourceAppBundleID: readText(stmt, 8),
            sourceAppName: readText(stmt, 9),
            sourceContext: readText(stmt, 10),
            createdAt: Date(timeIntervalSince1970: sqlite3_column_double(stmt, 11)),
            lastUsedAt: Date(timeIntervalSince1970: sqlite3_column_double(stmt, 12)),
            useCount: Int(sqlite3_column_int64(stmt, 13)),
            isPinned: sqlite3_column_int(stmt, 14) != 0,
            pinboardID: readText(stmt, 15).flatMap(UUID.init(uuidString:)),
            isSensitive: sqlite3_column_int(stmt, 16) != 0,
            expiresAt: expiresAt,
            contentHash: readText(stmt, 18) ?? ""
        )
    }

    func bindText(_ stmt: OpaquePointer, _ index: Int32, _ value: String) {
        sqlite3_bind_text(stmt, index, value, -1, sqliteTransient)
    }

    func bindOptionalText(_ stmt: OpaquePointer, _ index: Int32, _ value: String?) {
        if let value {
            bindText(stmt, index, value)
        } else {
            sqlite3_bind_null(stmt, index)
        }
    }

    func bindOptionalBlob(_ stmt: OpaquePointer, _ index: Int32, _ data: Data?) {
        guard let data else {
            sqlite3_bind_null(stmt, index)
            return
        }
        data.withUnsafeBytes { rawBuffer in
            _ = sqlite3_bind_blob(stmt, index, rawBuffer.baseAddress, Int32(data.count), sqliteTransient)
        }
    }

    func readText(_ stmt: OpaquePointer, _ index: Int32) -> String? {
        guard let ptr = sqlite3_column_text(stmt, index) else { return nil }
        return String(cString: ptr)
    }

    func readBlob(_ stmt: OpaquePointer, _ index: Int32) -> Data? {
        guard sqlite3_column_type(stmt, index) != SQLITE_NULL else { return nil }
        let count = Int(sqlite3_column_bytes(stmt, index))
        guard count > 0, let ptr = sqlite3_column_blob(stmt, index) else { return Data() }
        return Data(bytes: ptr, count: count)
    }

    static func buildFTSQuery(_ raw: String) -> String? {
        let tokens = raw
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
        guard !tokens.isEmpty else { return nil }
        return tokens
            .map { "\"\($0.replacingOccurrences(of: "\"", with: "\"\""))\"*" }
            .joined(separator: " ")
    }

    static func containsNonWordPunctuation(_ text: String) -> Bool {
        let allowed = CharacterSet.alphanumerics.union(.whitespaces)
        return text.unicodeScalars.contains { !allowed.contains($0) }
    }

    static func escapeLike(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "%", with: "\\%")
            .replacingOccurrences(of: "_", with: "\\_")
    }

    func runQueryLocked(filter: ClipQuery, useFTS: Bool, searchText: String) throws -> [ClipItem] {
        var clauses: [String] = []
        var bindings: [SQLBinding] = []

        if !searchText.isEmpty {
            if useFTS, let ftsQuery = Self.buildFTSQuery(searchText) {
                clauses.append("clip_items.rowid IN (SELECT rowid FROM clip_items_fts WHERE clip_items_fts MATCH ?)")
                bindings.append(.text(ftsQuery))
                if Self.containsNonWordPunctuation(searchText) {
                    clauses.append(Self.likeClause)
                    let pattern = "%\(Self.escapeLike(searchText))%"
                    for _ in 0..<5 { bindings.append(.text(pattern)) }
                }
            } else {
                let terms = searchText
                    .components(separatedBy: .whitespacesAndNewlines)
                    .filter { !$0.isEmpty }
                for term in terms {
                    clauses.append(Self.likeClause)
                    let pattern = "%\(Self.escapeLike(term))%"
                    for _ in 0..<5 { bindings.append(.text(pattern)) }
                }
            }
        }

        if let type = filter.type {
            clauses.append("clip_items.type = ?")
            bindings.append(.text(type.rawValue))
        }
        if let bundleID = filter.sourceAppBundleID {
            clauses.append("clip_items.source_app_bundle_id = ?")
            bindings.append(.text(bundleID))
        }
        if let pinboardID = filter.pinboardID {
            clauses.append("clip_items.pinboard_id = ?")
            bindings.append(.text(pinboardID.uuidString))
        }
        if filter.pinnedOnly {
            clauses.append("clip_items.is_pinned = 1")
        }
        if let since = filter.since {
            clauses.append("clip_items.last_used_at >= ?")
            bindings.append(.double(since.timeIntervalSince1970))
        }

        var sql = "SELECT \(Self.itemColumns) FROM clip_items"
        if !clauses.isEmpty {
            sql += " WHERE " + clauses.joined(separator: " AND ")
        }
        sql += " ORDER BY clip_items.last_used_at DESC"
        if let limit = filter.limit {
            sql += " LIMIT ?"
            bindings.append(.int(limit))
        }
        sql += ";"

        let stmt = try prepare(sql)
        defer { sqlite3_finalize(stmt) }
        bindAll(stmt, bindings)

        var results: [ClipItem] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            results.append(readClipItem(stmt))
        }
        return results
    }

    func insertItemLocked(_ item: ClipItem) throws {
        let sql = """
        INSERT INTO clip_items (
            id, type, content_text, content_data, file_path, ocr_text, custom_title, preview,
            source_app_bundle_id, source_app_name, source_context, created_at, last_used_at,
            use_count, is_pinned, pinboard_id, is_sensitive, expires_at, hash
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
        """
        let stmt = try prepare(sql)
        defer { sqlite3_finalize(stmt) }
        bindClipItem(stmt, item)
        guard sqlite3_step(stmt) == SQLITE_DONE else {
            throw ClipStoreError.sqlFailed(lastErrorMessage())
        }
    }

    func updateItemLocked(_ item: ClipItem) throws {
        let sql = """
        UPDATE clip_items SET
            type = ?, content_text = ?, content_data = ?, file_path = ?, ocr_text = ?,
            custom_title = ?, preview = ?, source_app_bundle_id = ?, source_app_name = ?,
            source_context = ?, created_at = ?, last_used_at = ?, use_count = ?,
            is_pinned = ?, pinboard_id = ?, is_sensitive = ?, expires_at = ?, hash = ?
        WHERE id = ?;
        """
        let stmt = try prepare(sql)
        defer { sqlite3_finalize(stmt) }

        bindText(stmt, 1, item.type.rawValue)
        bindOptionalText(stmt, 2, item.contentText)
        bindOptionalBlob(stmt, 3, item.contentData)
        bindOptionalText(stmt, 4, item.filePath)
        bindOptionalText(stmt, 5, item.ocrText)
        bindOptionalText(stmt, 6, item.customTitle)
        bindText(stmt, 7, item.preview)
        bindOptionalText(stmt, 8, item.sourceAppBundleID)
        bindOptionalText(stmt, 9, item.sourceAppName)
        bindOptionalText(stmt, 10, item.sourceContext)
        sqlite3_bind_double(stmt, 11, item.createdAt.timeIntervalSince1970)
        sqlite3_bind_double(stmt, 12, item.lastUsedAt.timeIntervalSince1970)
        sqlite3_bind_int64(stmt, 13, Int64(item.useCount))
        sqlite3_bind_int(stmt, 14, item.isPinned ? 1 : 0)
        bindOptionalText(stmt, 15, item.pinboardID?.uuidString)
        sqlite3_bind_int(stmt, 16, item.isSensitive ? 1 : 0)
        if let expiresAt = item.expiresAt {
            sqlite3_bind_double(stmt, 17, expiresAt.timeIntervalSince1970)
        } else {
            sqlite3_bind_null(stmt, 17)
        }
        bindText(stmt, 18, item.contentHash)
        bindText(stmt, 19, item.id.uuidString)

        guard sqlite3_step(stmt) == SQLITE_DONE else {
            throw ClipStoreError.sqlFailed(lastErrorMessage())
        }
    }

    func fetchItemByHashLocked(_ hash: String) throws -> ClipItem? {
        let sql = "SELECT \(Self.itemColumns) FROM clip_items WHERE hash = ? LIMIT 1;"
        let stmt = try prepare(sql)
        defer { sqlite3_finalize(stmt) }
        bindText(stmt, 1, hash)
        return sqlite3_step(stmt) == SQLITE_ROW ? readClipItem(stmt) : nil
    }

    func fetchAttachmentPathLocked(id: UUID) throws -> String? {
        let stmt = try prepare("SELECT file_path FROM clip_items WHERE id = ? LIMIT 1;")
        defer { sqlite3_finalize(stmt) }
        bindText(stmt, 1, id.uuidString)
        return sqlite3_step(stmt) == SQLITE_ROW ? readText(stmt, 0) : nil
    }

    func fetchAttachmentPathsLocked(whereClause: String, bindings: [SQLBinding]) throws -> [String] {
        let stmt = try prepare("SELECT file_path FROM clip_items WHERE file_path IS NOT NULL AND (\(whereClause));")
        defer { sqlite3_finalize(stmt) }
        bindAll(stmt, bindings)
        var paths: [String] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            if let path = readText(stmt, 0) { paths.append(path) }
        }
        return paths
    }

    func deleteWhereLocked(whereClause: String, bindings: [SQLBinding]) throws -> Int {
        let stmt = try prepare("DELETE FROM clip_items WHERE \(whereClause);")
        defer { sqlite3_finalize(stmt) }
        bindAll(stmt, bindings)
        guard sqlite3_step(stmt) == SQLITE_DONE else {
            throw ClipStoreError.sqlFailed(lastErrorMessage())
        }
        return Int(sqlite3_changes(db))
    }

    func inTransactionLocked(_ body: () throws -> Void) throws {
        try exec("BEGIN IMMEDIATE TRANSACTION;")
        do {
            try body()
            try exec("COMMIT;")
        } catch {
            try? exec("ROLLBACK;")
            throw error
        }
    }

    func sanitizedItem(_ item: ClipItem) -> ClipItem {
        var copy = item
        if let text = copy.contentText, text.utf8.count > ContentUtils.maxTextBytes {
            copy.contentText = ContentUtils.truncateUTF8(text)
        }
        return copy
    }

    func upsertItemLocked(_ rawItem: ClipItem) throws -> (ClipItem, orphanAttachment: String?) {
        let item = sanitizedItem(rawItem)
        if var existing = try fetchItemByHashLocked(item.contentHash) {
            existing.lastUsedAt = max(existing.lastUsedAt, item.lastUsedAt)
            existing.useCount += 1
            if let bundleID = item.sourceAppBundleID { existing.sourceAppBundleID = bundleID }
            if let appName = item.sourceAppName { existing.sourceAppName = appName }
            if let expiresAt = item.expiresAt { existing.expiresAt = expiresAt }
            try updateItemLocked(existing)
            let orphan = (item.filePath != nil && item.filePath != existing.filePath) ? item.filePath : nil
            return (existing, orphan)
        }
        try insertItemLocked(item)
        return (item, nil)
    }

    func removeAttachmentFile(_ relativePath: String) {
        guard let url = attachmentURL(for: relativePath) else { return }
        try? FileManager.default.removeItem(at: url)
    }
}
