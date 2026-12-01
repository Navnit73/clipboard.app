import Foundation
import SQLite3

public struct AppUsageStat: Identifiable, Equatable, Sendable {
    public var id: String { bundleID }
    public let bundleID: String
    public let appName: String
    public let itemCount: Int

    public init(bundleID: String, appName: String, itemCount: Int) {
        self.bundleID = bundleID
        self.appName = appName
        self.itemCount = itemCount
    }
}

public struct TypeUsageStat: Identifiable, Equatable, Sendable {
    public var id: String { type.rawValue }
    public let type: ClipItemType
    public let itemCount: Int

    public init(type: ClipItemType, itemCount: Int) {
        self.type = type
        self.itemCount = itemCount
    }
}

public struct StorageStats: Equatable, Sendable {
    public let totalBytes: Int64
    public let totalItems: Int
    public let pinnedItems: Int
    public let byType: [TypeUsageStat]
    public let byApp: [AppUsageStat]

    public init(
        totalBytes: Int64,
        totalItems: Int,
        pinnedItems: Int,
        byType: [TypeUsageStat],
        byApp: [AppUsageStat]
    ) {
        self.totalBytes = totalBytes
        self.totalItems = totalItems
        self.pinnedItems = pinnedItems
        self.byType = byType
        self.byApp = byApp
    }
}

extension ClipStore {
    public func storageStats() throws -> StorageStats {
        let bytes = try storageUsageBytes()
        lock.lock()
        defer { lock.unlock() }

        let totalStmt = try prepare("SELECT COUNT(*), SUM(CASE WHEN is_pinned = 1 THEN 1 ELSE 0 END) FROM clip_items;")
        defer { sqlite3_finalize(totalStmt) }
        var total = 0
        var pinned = 0
        if sqlite3_step(totalStmt) == SQLITE_ROW {
            total = Int(sqlite3_column_int64(totalStmt, 0))
            pinned = Int(sqlite3_column_int64(totalStmt, 1))
        }

        let typeStmt = try prepare("SELECT type, COUNT(*) FROM clip_items GROUP BY type ORDER BY COUNT(*) DESC;")
        defer { sqlite3_finalize(typeStmt) }
        var byType: [TypeUsageStat] = []
        while sqlite3_step(typeStmt) == SQLITE_ROW {
            if let raw = readText(typeStmt, 0), let type = ClipItemType(rawValue: raw) {
                byType.append(TypeUsageStat(type: type, itemCount: Int(sqlite3_column_int64(typeStmt, 1))))
            }
        }

        let appStmt = try prepare("""
            SELECT source_app_bundle_id, COALESCE(MAX(source_app_name), source_app_bundle_id), COUNT(*)
            FROM clip_items
            WHERE source_app_bundle_id IS NOT NULL AND source_app_bundle_id != ''
            GROUP BY source_app_bundle_id
            ORDER BY COUNT(*) DESC;
            """)
        defer { sqlite3_finalize(appStmt) }
        var byApp: [AppUsageStat] = []
        while sqlite3_step(appStmt) == SQLITE_ROW {
            if let bundleID = readText(appStmt, 0) {
                let name = readText(appStmt, 1) ?? bundleID
                byApp.append(AppUsageStat(bundleID: bundleID, appName: name, itemCount: Int(sqlite3_column_int64(appStmt, 2))))
            }
        }

        return StorageStats(
            totalBytes: bytes,
            totalItems: total,
            pinnedItems: pinned,
            byType: byType,
            byApp: byApp
        )
    }

    public func distinctSourceApps() throws -> [AppUsageStat] {
        try storageStats().byApp
    }

    @discardableResult
    public func deleteItems(sourceAppBundleID: String) throws -> Int {
        try deleteUnpinnedMatching(whereClause: "source_app_bundle_id = ?", bindings: [.text(sourceAppBundleID)])
    }

    @discardableResult
    public func deleteItems(type: ClipItemType) throws -> Int {
        try deleteUnpinnedMatching(whereClause: "type = ?", bindings: [.text(type.rawValue)])
    }

    @discardableResult
    public func deleteItems(olderThanDays days: Int, now: Date = Date()) throws -> Int {
        let cutoff = now.addingTimeInterval(-Double(max(1, days)) * 86_400).timeIntervalSince1970
        return try deleteUnpinnedMatching(whereClause: "last_used_at < ?", bindings: [.double(cutoff)])
    }

    private func deleteUnpinnedMatching(whereClause: String, bindings: [SQLBinding]) throws -> Int {
        lock.lock()
        defer { lock.unlock() }

        let fullWhere = "is_pinned = 0 AND (\(whereClause))"
        var paths: [String] = []
        var deleted = 0
        try inTransactionLocked {
            paths = try fetchAttachmentPathsLocked(whereClause: fullWhere, bindings: bindings)
            deleted = try deleteWhereLocked(whereClause: fullWhere, bindings: bindings)
        }
        paths.forEach(removeAttachmentFile)
        return deleted
    }
}
