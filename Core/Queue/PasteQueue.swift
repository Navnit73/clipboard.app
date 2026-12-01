import Foundation

public struct QueueEntry: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let text: String
    public let preview: String
    public let sourceItem: ClipItem?

    public init(id: UUID = UUID(), text: String, sourceItem: ClipItem? = nil) {
        self.id = id
        self.text = text
        self.preview = ContentUtils.makePreview(from: text, maxLength: 80)
        self.sourceItem = sourceItem
    }
}

public enum QueueSplitDelimiter: String, CaseIterable, Sendable {
    case newline
    case comma

    public var label: String {
        switch self {
        case .newline: "Lines"
        case .comma: "Commas"
        }
    }
}

public final class PasteQueue: @unchecked Sendable {
    private let lock = NSLock()
    private var _isActive = false
    private var _entries: [QueueEntry] = []

    public init() {}

    public var isActive: Bool {
        get { lock.withLock { _isActive } }
        set { lock.withLock { _isActive = newValue } }
    }

    public var items: [QueueEntry] {
        lock.withLock { _entries }
    }

    public var remainingCount: Int {
        lock.withLock { _entries.count }
    }

    public func enqueue(text: String, sourceItem: ClipItem? = nil) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        lock.withLock {
            _entries.append(QueueEntry(text: text, sourceItem: sourceItem))
        }
    }

    public func enqueue(item: ClipItem) {
        if let text = item.contentText, !text.isEmpty {
            enqueue(text: text, sourceItem: item)
        } else {
            lock.withLock {
                _entries.append(QueueEntry(text: item.preview, sourceItem: item))
            }
        }
    }

    @discardableResult
    public func splitAndEnqueue(_ text: String, delimiter: QueueSplitDelimiter) -> Int {
        let rawParts: [String] = switch delimiter {
        case .newline: text.components(separatedBy: .newlines)
        case .comma: text.components(separatedBy: ",")
        }
        let cleaned = rawParts
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !cleaned.isEmpty else { return 0 }
        lock.withLock {
            for part in cleaned {
                _entries.append(QueueEntry(text: part))
            }
        }
        return cleaned.count
    }

    public func peekNext() -> QueueEntry? {
        lock.withLock { _entries.first }
    }

    @discardableResult
    public func dequeueNext() -> QueueEntry? {
        lock.withLock {
            guard !_entries.isEmpty else { return nil }
            return _entries.removeFirst()
        }
    }

    public func remove(id: UUID) {
        lock.withLock {
            _entries.removeAll { $0.id == id }
        }
    }

    public func clear() {
        lock.withLock {
            _entries.removeAll()
        }
    }
}
