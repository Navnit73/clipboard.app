import Foundation
import SQLite3

public struct LocalUsageStats: Equatable, Sendable {
    public let totalItems: Int
    public let totalReuses: Int
    public let estimatedSecondsSaved: Int
    public let topApps: [AppUsageStat]

    public var formattedTimeSaved: String {
        if estimatedSecondsSaved < 60 {
            return "\(estimatedSecondsSaved) sec saved"
        }
        let mins = estimatedSecondsSaved / 60
        if mins < 60 {
            return "\(mins) min saved"
        }
        let hrs = mins / 60
        let remMins = mins % 60
        return remMins == 0 ? "\(hrs) hr saved" : "\(hrs) hr \(remMins) min saved"
    }
}

public enum UsageStatsService {
    /// Conservative local estimate: each clipboard reuse saves ~4 seconds of re-finding or re-typing.
    private static let secondsPerReuse = 4

    public static func compute(from store: ClipStore) throws -> LocalUsageStats {
        let storage = try store.storageStats()
        let totalReuses = try store.totalReuseCount()
        return LocalUsageStats(
            totalItems: storage.totalItems,
            totalReuses: totalReuses,
            estimatedSecondsSaved: totalReuses * secondsPerReuse,
            topApps: Array(storage.byApp.prefix(5))
        )
    }
}

extension ClipStore {
    public func totalReuseCount() throws -> Int {
        lock.lock()
        defer { lock.unlock() }

        let stmt = try prepare("SELECT COALESCE(SUM(MAX(use_count - 1, 0)), 0) FROM clip_items;")
        defer { sqlite3_finalize(stmt) }
        return sqlite3_step(stmt) == SQLITE_ROW ? Int(sqlite3_column_int64(stmt, 0)) : 0
    }
}
