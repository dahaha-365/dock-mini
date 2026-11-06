import Foundation

enum PinnedWindowOrder {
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
