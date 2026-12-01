import CoreSpotlight
import Foundation
import UniformTypeIdentifiers

/// Opt-in CoreSpotlight indexing for non-sensitive clipboard items.
public enum SpotlightIndexer {
    private static let domainID = "com.clipdock.clips"

    public static func index(item: ClipItem, enabled: Bool) {
        guard enabled, !item.isSensitive else { return }
        let attrs = CSSearchableItemAttributeSet(contentType: .text)
        attrs.title = item.customTitle ?? item.preview
        attrs.contentDescription = item.contentText ?? item.ocrText ?? item.preview
        attrs.keywords = [item.type.rawValue, item.sourceAppName, item.sourceContext].compactMap { $0 }

        let searchable = CSSearchableItem(
            uniqueIdentifier: item.id.uuidString,
            domainIdentifier: domainID,
            attributeSet: attrs
        )
        searchable.expirationDate = item.expiresAt ?? Date().addingTimeInterval(30 * 86_400)
        CSSearchableIndex.default().indexSearchableItems([searchable])
    }

    public static func remove(id: UUID) {
        CSSearchableIndex.default().deleteSearchableItems(withIdentifiers: [id.uuidString])
    }

    public static func removeAll() {
        CSSearchableIndex.default().deleteSearchableItems(withDomainIdentifiers: [domainID])
    }

    public static func reindexAll(from store: ClipStore, enabled: Bool) {
        removeAll()
        guard enabled, let items = try? store.fetchItems(filter: ClipQuery(limit: 500)) else { return }
        let safe = items.filter { !$0.isSensitive }
        let searchables = safe.map { item -> CSSearchableItem in
            let attrs = CSSearchableItemAttributeSet(contentType: .text)
            attrs.title = item.customTitle ?? item.preview
            attrs.contentDescription = item.contentText ?? item.ocrText ?? item.preview
            let s = CSSearchableItem(uniqueIdentifier: item.id.uuidString, domainIdentifier: domainID, attributeSet: attrs)
            s.expirationDate = item.expiresAt ?? Date().addingTimeInterval(30 * 86_400)
            return s
        }
        guard !searchables.isEmpty else { return }
        CSSearchableIndex.default().indexSearchableItems(searchables)
    }
}
