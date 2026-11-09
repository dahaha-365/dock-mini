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
