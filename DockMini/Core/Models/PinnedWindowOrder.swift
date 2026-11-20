import Foundation

enum PinnedWindowOrder {
    static func insertionIndex(centers: [CGFloat], coordinate: CGFloat) -> Int {
        centers.firstIndex(where: { coordinate < $0 }) ?? centers.count
    }

    static func inserting<Value>(_ item: Value, into items: [Value], at index: Int) -> [Value] {
        var updated = items
        updated.insert(item, at: min(max(index, 0), items.count))
        return updated
    }

    /// Restores the saved entries.
    ///
    /// An entry that carries an identity another entry already uses is dropped: two items with the
    /// same identity would share their hover state and their title, and the panel would show the
    /// action of one on both.
    static func restored(_ items: [PersistedPinnedWindow]) -> [PinnedWindow] {
        var seen = Set<UUID>()
        return items.compactMap { item in
            guard seen.insert(item.id).inserted else { return nil }
            return PinnedWindow(restored: item)
        }
    }

    static func movingItem<Value: Equatable>(in items: [Value], from source: Int, to destination: Int) -> [Value] {
        guard items.indices.contains(source), items.indices.contains(destination), source != destination else {
            return items
        }
        var reordered = items
        let item = reordered.remove(at: source)
        reordered.insert(item, at: destination)
        return reordered
    }
}
