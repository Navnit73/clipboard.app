import Foundation
import SQLite3

public enum ClipStoreError: Error, LocalizedError, Sendable {
    case openFailed(String)
    case sqlFailed(String)
    case ioFailed(String)

    public var errorDescription: String? {
        switch self {
        case .openFailed(let msg): "Could not open ClipDock storage: \(msg)"
        case .sqlFailed(let msg): "ClipDock database error: \(msg)"
        case .ioFailed(let msg): "ClipDock file error: \(msg)"
        }
    }
}

public final class ClipStore: @unchecked Sendable {
    public let baseDirectory: URL
    public let databaseURL: URL
    public let attachmentsDirectory: URL

    var db: OpaquePointer?
    let lock = NSLock()

    public static func defaultBaseDirectory() -> URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
        return appSupport.appendingPathComponent("ClipDock", isDirectory: true)
    }

    public init(directory: URL? = nil) throws {
        let dir = directory ?? Self.defaultBaseDirectory()
        self.baseDirectory = dir
        self.databaseURL = dir.appendingPathComponent("clipdock.sqlite")
        self.attachmentsDirectory = dir.appendingPathComponent("Attachments", isDirectory: true)

        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: attachmentsDirectory, withIntermediateDirectories: true)

        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_CREATE | SQLITE_OPEN_READWRITE | SQLITE_OPEN_FULLMUTEX
        if sqlite3_open_v2(databaseURL.path, &handle, flags, nil) != SQLITE_OK {
            let msg = handle.map { String(cString: sqlite3_errmsg($0)) } ?? "unknown error"
            sqlite3_close(handle)
            throw ClipStoreError.openFailed(msg)
        }
        self.db = handle
        sqlite3_busy_timeout(handle, 5_000)

        try exec("PRAGMA journal_mode = WAL;")
        try exec("PRAGMA synchronous = NORMAL;")
        try exec("PRAGMA foreign_keys = ON;")
        try createSchema()
    }

    deinit {
        if let db {
            sqlite3_close(db)
        }
    }

    // MARK: - Attachments

    public func saveAttachment(_ data: Data, fileExtension: String) throws -> String {
        let cleanExt = String(fileExtension.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) })
        let ext = cleanExt.isEmpty ? "bin" : String(cleanExt.prefix(12)).lowercased()
        let filename = "\(UUID().uuidString).\(ext)"
        let url = attachmentsDirectory.appendingPathComponent(filename)
        do {
            try data.write(to: url, options: .atomic)
            return filename
        } catch {
            throw ClipStoreError.ioFailed(error.localizedDescription)
        }
    }

    /// Resolves a stored attachment filename strictly inside `attachmentsDirectory`, rejecting traversal or absolute paths.
    public func attachmentURL(for relativePath: String) -> URL? {
        guard !relativePath.isEmpty,
              !relativePath.hasPrefix("/"),
              !relativePath.contains("/"),
              !relativePath.contains("\\"),
              relativePath != ".",
              relativePath != ".."
        else {
            return nil
        }
        let candidate = attachmentsDirectory.appendingPathComponent(relativePath).standardizedFileURL
        let rootPath = attachmentsDirectory.standardizedFileURL.path
        let prefix = rootPath.hasSuffix("/") ? rootPath : rootPath + "/"
        guard candidate.path.hasPrefix(prefix) else { return nil }
        return candidate
    }

    public func storageUsageBytes() throws -> Int64 {
        lock.lock()
        defer { lock.unlock() }

        let fm = FileManager.default
        var total: Int64 = 0
        for url in [
            databaseURL,
            URL(fileURLWithPath: databaseURL.path + "-wal"),
            URL(fileURLWithPath: databaseURL.path + "-shm"),
        ] {
            if let size = (try? fm.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.int64Value {
                total += size
            }
        }
        if let enumerator = fm.enumerator(at: attachmentsDirectory, includingPropertiesForKeys: [.fileSizeKey]) {
            for case let fileURL as URL in enumerator {
                if let size = try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                    total += Int64(size)
                }
            }
        }
        return total
    }

    // MARK: - ClipItem CRUD & Deduplication

    @discardableResult
    public func saveItem(_ item: ClipItem) throws -> ClipItem {
        lock.lock()
        defer { lock.unlock() }

        let (result, orphanPath) = try upsertItemLocked(item)
        if let orphanPath {
            removeAttachmentFile(orphanPath)
        }
        return result
    }

    public func insertBatch(_ items: [ClipItem]) throws {
        lock.lock()
        defer { lock.unlock() }

        var orphanPaths: [String] = []
        try inTransactionLocked {
            for item in items {
                let (_, orphan) = try upsertItemLocked(item)
                if let orphan { orphanPaths.append(orphan) }
            }
        }
        orphanPaths.forEach(removeAttachmentFile)
    }

    public func itemCount() throws -> Int {
        lock.lock()
        defer { lock.unlock() }

        let stmt = try prepare("SELECT COUNT(*) FROM clip_items;")
        defer { sqlite3_finalize(stmt) }
        return sqlite3_step(stmt) == SQLITE_ROW ? Int(sqlite3_column_int64(stmt, 0)) : 0
    }

    public func updateItem(_ item: ClipItem) throws {
        lock.lock()
        defer { lock.unlock() }
        try updateItemLocked(sanitizedItem(item))
    }

    public func fetchItem(id: UUID) throws -> ClipItem? {
        lock.lock()
        defer { lock.unlock() }

        let stmt = try prepare("SELECT \(Self.itemColumns) FROM clip_items WHERE id = ? LIMIT 1;")
        defer { sqlite3_finalize(stmt) }
        bindText(stmt, 1, id.uuidString)
        return sqlite3_step(stmt) == SQLITE_ROW ? readClipItem(stmt) : nil
    }

    public func fetchItems(filter: ClipQuery = ClipQuery()) throws -> [ClipItem] {
        lock.lock()
        defer { lock.unlock() }

        let trimmed = filter.searchText?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if trimmed.isEmpty {
            return try runQueryLocked(filter: filter, useFTS: false, searchText: "")
        }

        if Self.buildFTSQuery(trimmed) != nil {
            let ftsMatches = try runQueryLocked(filter: filter, useFTS: true, searchText: trimmed)
            if !ftsMatches.isEmpty {
                return ftsMatches
            }
        }
        // Fallback for mid-word substrings (e.g. "Dock" in "renderClipDock") or pure punctuation queries.
        return try runQueryLocked(filter: filter, useFTS: false, searchText: trimmed)
    }

    public func deleteItem(id: UUID) throws {
        lock.lock()
        defer { lock.unlock() }

        var removedPath: String?
        try inTransactionLocked {
            removedPath = try fetchAttachmentPathLocked(id: id)
            let stmt = try prepare("DELETE FROM clip_items WHERE id = ?;")
            defer { sqlite3_finalize(stmt) }
            bindText(stmt, 1, id.uuidString)
            guard sqlite3_step(stmt) == SQLITE_DONE else {
                throw ClipStoreError.sqlFailed(lastErrorMessage())
            }
        }
        if let removedPath {
            removeAttachmentFile(removedPath)
        }
    }

    public func clearUnpinned() throws {
        lock.lock()
        defer { lock.unlock() }

        var paths: [String] = []
        try inTransactionLocked {
            paths = try fetchAttachmentPathsLocked(whereClause: "is_pinned = 0", bindings: [])
            try exec("DELETE FROM clip_items WHERE is_pinned = 0;")
        }
        paths.forEach(removeAttachmentFile)
    }

    public func clearAll() throws {
        lock.lock()
        defer { lock.unlock() }

        var paths: [String] = []
        try inTransactionLocked {
            paths = try fetchAttachmentPathsLocked(whereClause: "1 = 1", bindings: [])
            try exec("DELETE FROM clip_items;")
        }
        paths.forEach(removeAttachmentFile)
    }

    @discardableResult
    public func enforceRetention(maxItems: Int, retentionDays: Int, now: Date = Date()) throws -> Int {
        lock.lock()
        defer { lock.unlock() }

        let nowTs = now.timeIntervalSince1970
        let cutoffTs = now.addingTimeInterval(-Double(max(1, retentionDays)) * 86_400).timeIntervalSince1970
        let safeMax = max(1, maxItems)

        var deletedTotal = 0
        var removedPaths: [String] = []

        try inTransactionLocked {
            // 1. Expired items (sensitive or timed expiry) are always removed, even if pinned.
            let expiredWhere = "expires_at IS NOT NULL AND expires_at <= ?"
            removedPaths.append(contentsOf: try fetchAttachmentPathsLocked(whereClause: expiredWhere, bindings: [.double(nowTs)]))
            deletedTotal += try deleteWhereLocked(whereClause: expiredWhere, bindings: [.double(nowTs)])

            // 2. Unpinned items older than retentionDays (pinned items are exempt).
            let oldWhere = "is_pinned = 0 AND last_used_at < ?"
            removedPaths.append(contentsOf: try fetchAttachmentPathsLocked(whereClause: oldWhere, bindings: [.double(cutoffTs)]))
            deletedTotal += try deleteWhereLocked(whereClause: oldWhere, bindings: [.double(cutoffTs)])

            // 3. Unpinned items exceeding maxItems (keep newest `safeMax`; pinned items are exempt).
            let overflowWhere = """
            is_pinned = 0 AND id NOT IN (
                SELECT id FROM clip_items WHERE is_pinned = 0 ORDER BY last_used_at DESC LIMIT ?
            )
            """
            removedPaths.append(contentsOf: try fetchAttachmentPathsLocked(whereClause: overflowWhere, bindings: [.int(safeMax)]))
            deletedTotal += try deleteWhereLocked(whereClause: overflowWhere, bindings: [.int(safeMax)])
        }

        removedPaths.forEach(removeAttachmentFile)
        return deletedTotal
    }

    // MARK: - Pinboards

    public func savePinboard(_ pinboard: Pinboard) throws {
        lock.lock()
        defer { lock.unlock() }

        let sql = """
        INSERT INTO pinboards (id, name, color_hex, sort_order)
        VALUES (?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
            name = excluded.name,
            color_hex = excluded.color_hex,
            sort_order = excluded.sort_order;
        """
        let stmt = try prepare(sql)
        defer { sqlite3_finalize(stmt) }
        bindText(stmt, 1, pinboard.id.uuidString)
        bindText(stmt, 2, pinboard.name)
        bindText(stmt, 3, pinboard.colorHex)
        sqlite3_bind_int64(stmt, 4, Int64(pinboard.sortOrder))
        guard sqlite3_step(stmt) == SQLITE_DONE else {
            throw ClipStoreError.sqlFailed(lastErrorMessage())
        }
    }

    public func fetchPinboards() throws -> [Pinboard] {
        lock.lock()
        defer { lock.unlock() }

        let stmt = try prepare("SELECT id, name, color_hex, sort_order FROM pinboards ORDER BY sort_order ASC, name ASC;")
        defer { sqlite3_finalize(stmt) }

        var boards: [Pinboard] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            guard let idStr = readText(stmt, 0), let id = UUID(uuidString: idStr) else { continue }
            boards.append(Pinboard(
                id: id,
                name: readText(stmt, 1) ?? "",
                colorHex: readText(stmt, 2) ?? "#3B6CF6",
                sortOrder: Int(sqlite3_column_int64(stmt, 3))
            ))
        }
        return boards
    }

    public func deletePinboard(id: UUID) throws {
        lock.lock()
        defer { lock.unlock() }

        let stmt = try prepare("DELETE FROM pinboards WHERE id = ?;")
        defer { sqlite3_finalize(stmt) }
        bindText(stmt, 1, id.uuidString)
        guard sqlite3_step(stmt) == SQLITE_DONE else {
            throw ClipStoreError.sqlFailed(lastErrorMessage())
        }
    }

    // MARK: - Snippets

    public func saveSnippet(_ snippet: Snippet) throws {
        lock.lock()
        defer { lock.unlock() }

        let sql = """
        INSERT INTO snippets (id, title, body, abbreviation, pinboard_id)
        VALUES (?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
            title = excluded.title,
            body = excluded.body,
            abbreviation = excluded.abbreviation,
            pinboard_id = excluded.pinboard_id;
        """
        let stmt = try prepare(sql)
        defer { sqlite3_finalize(stmt) }
        bindText(stmt, 1, snippet.id.uuidString)
        bindText(stmt, 2, snippet.title)
        bindText(stmt, 3, snippet.body)
        bindOptionalText(stmt, 4, snippet.abbreviation)
        bindOptionalText(stmt, 5, snippet.pinboardID?.uuidString)
        guard sqlite3_step(stmt) == SQLITE_DONE else {
            throw ClipStoreError.sqlFailed(lastErrorMessage())
        }
    }

    public func fetchSnippets() throws -> [Snippet] {
        lock.lock()
        defer { lock.unlock() }

        let stmt = try prepare("SELECT id, title, body, abbreviation, pinboard_id FROM snippets ORDER BY title ASC;")
        defer { sqlite3_finalize(stmt) }

        var snippets: [Snippet] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            guard let idStr = readText(stmt, 0), let id = UUID(uuidString: idStr) else { continue }
            let pinboardID = readText(stmt, 4).flatMap(UUID.init(uuidString:))
            snippets.append(Snippet(
                id: id,
                title: readText(stmt, 1) ?? "",
                body: readText(stmt, 2) ?? "",
                abbreviation: readText(stmt, 3),
                pinboardID: pinboardID
            ))
        }
        return snippets
    }

    public func deleteSnippet(id: UUID) throws {
        lock.lock()
        defer { lock.unlock() }

        let stmt = try prepare("DELETE FROM snippets WHERE id = ?;")
        defer { sqlite3_finalize(stmt) }
        bindText(stmt, 1, id.uuidString)
        guard sqlite3_step(stmt) == SQLITE_DONE else {
            throw ClipStoreError.sqlFailed(lastErrorMessage())
        }
    }
}
