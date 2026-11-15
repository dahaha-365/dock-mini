struct CostBoundedCache<Key: Hashable, Value> {
    private let maximumCost: Int
    private let costOfValue: (Value) -> Int
    private var values: [Key: Value] = [:]
    private var leastToMostRecentlyUsed: [Key] = []
    private(set) var totalCost = 0

    var count: Int { values.count }

    init(maximumCost: Int, costOfValue: @escaping (Value) -> Int) {
        self.maximumCost = max(0, maximumCost)
        self.costOfValue = costOfValue
    }

    mutating func value(for key: Key) -> Value? {
        guard let value = values[key] else { return nil }
        markRecentlyUsed(key)
        return value
    }

    mutating func insert(_ value: Value, for key: Key) {
        removeValue(for: key)
        let valueCost = max(1, costOfValue(value))
        guard valueCost <= maximumCost else { return }

        values[key] = value
        leastToMostRecentlyUsed.append(key)
        totalCost += valueCost

        while totalCost > maximumCost, let leastRecentlyUsed = leastToMostRecentlyUsed.first {
            removeValue(for: leastRecentlyUsed)
        }
    }

    mutating func removeValue(for key: Key) {
        guard let value = values.removeValue(forKey: key) else {
            leastToMostRecentlyUsed.removeAll { $0 == key }
            return
        }
        totalCost -= max(1, costOfValue(value))
        leastToMostRecentlyUsed.removeAll { $0 == key }
    }

    mutating func retainAll(keys: Set<Key>) {
        for key in Array(values.keys) where !keys.contains(key) {
            removeValue(for: key)
        }
    }

    mutating func removeAll() {
        values.removeAll(keepingCapacity: false)
        leastToMostRecentlyUsed.removeAll(keepingCapacity: false)
        totalCost = 0
    }

    private mutating func markRecentlyUsed(_ key: Key) {
        leastToMostRecentlyUsed.removeAll { $0 == key }
        leastToMostRecentlyUsed.append(key)
    }
}
