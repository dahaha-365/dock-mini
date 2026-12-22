import Foundation

struct PinnedWindow: Identifiable, Equatable, Sendable {
    let id: UUID
    var runtimeWindowID: UInt32?
    var processIdentifier: Int32?
    let bundleIdentifier: String
    var title: String?
    var bounds: CGRect?
    let addedAt: Date
    let displayLabel: String
    var availability: PinnedWindowAvailability

    init(candidate: WindowCandidate) {
        id = UUID()
        runtimeWindowID = candidate.windowID
        processIdentifier = candidate.processIdentifier
        bundleIdentifier = candidate.bundleIdentifier
        title = candidate.title
        bounds = candidate.bounds
        addedAt = .now
        displayLabel = candidate.ownerName ?? Self.defaultLabel(for: candidate.bundleIdentifier)
        availability = .available
    }

    init(restored item: PersistedPinnedWindow) {
        id = item.id
        runtimeWindowID = nil
        processIdentifier = nil
        bundleIdentifier = item.bundleIdentifier
        title = nil
        bounds = nil
        addedAt = item.createdAt
        displayLabel = item.displayLabel
        availability = .needsReattachment
    }

    mutating func reattach(to candidate: WindowCandidate) {
        guard candidate.bundleIdentifier == bundleIdentifier else { return }
        runtimeWindowID = candidate.windowID
        processIdentifier = candidate.processIdentifier
        // CoreGraphics hides the title of a window without screen recording permission, so the last
        // known title is kept instead of dropping it.
        if let title = candidate.title, !title.isEmpty {
            self.title = title
        }
        bounds = candidate.bounds
        availability = .available
    }

    private static func defaultLabel(for bundleIdentifier: String) -> String {
        bundleIdentifier.split(separator: ".").last.map(String.init) ?? bundleIdentifier
    }
}

extension PinnedWindow: Codable {
    private enum CodingKeys: String, CodingKey {
        case id, bundleIdentifier, title, addedAt
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        runtimeWindowID = nil
        processIdentifier = nil
        bundleIdentifier = try values.decode(String.self, forKey: .bundleIdentifier)
        title = try values.decodeIfPresent(String.self, forKey: .title)
        bounds = nil
        addedAt = try values.decode(Date.self, forKey: .addedAt)
        availability = .available
        displayLabel = Self.defaultLabel(for: bundleIdentifier)
    }

    /// Encodes only the safe fields. A title is never written: it is window content, and state
    /// written by an earlier version that carried one still decodes.
    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(id, forKey: .id)
        try values.encode(bundleIdentifier, forKey: .bundleIdentifier)
        try values.encode(addedAt, forKey: .addedAt)
    }
}
