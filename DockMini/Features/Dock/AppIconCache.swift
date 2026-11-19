import AppKit

/// Caches app icons by bundle identifier with a bounded cost.
///
/// The dock panel renders its items on every content change, and reading an icon from disk
/// re-decodes the image each time. Keeping one image instance per app lets SwiftUI reuse the
/// decoded bitmap instead of producing a new one per render. The cache is bounded so that a long
/// session with many apps cannot keep their decoded icons forever: the least recently used icon is
/// dropped first.
@MainActor
enum AppIconCache {
    /// Decoded icon budget. A 64x64 icon costs 16 KB, so this holds a few dozen apps.
    private static let costLimit = 2 * 1024 * 1024
    private static var cache = CostBoundedCache<String, NSImage>(
        maximumCost: costLimit,
        costOfValue: { image in
            guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
                return 0
            }
            return cgImage.bytesPerRow * cgImage.height
        }
    )

    static func icon(forBundleIdentifier bundleIdentifier: String) -> NSImage? {
        if let cached = cache.value(for: bundleIdentifier) { return cached }
        guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) else {
            return nil
        }
        let icon = NSWorkspace.shared.icon(forFile: appURL.path)
        cache.insert(icon, for: bundleIdentifier)
        return icon
    }
}

/// Caches system symbol images by name with a bounded cost.
///
/// Rendering a system symbol draws its vector artwork, and the drawn result is retained by the
/// view and layer caches. The dock panel shows symbol buttons on every hover, so drawing them
/// again each time slowly fills those caches. Reusing one image instance per symbol keeps the
/// rendered artwork shared, and the cache evicts the least recently used symbol when it is full.
@MainActor
enum SymbolImageCache {
    private static let costLimit = 512 * 1024
    private static var cache = CostBoundedCache<String, NSImage>(
        maximumCost: costLimit,
        costOfValue: { image in
            guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
                return 0
            }
            return cgImage.bytesPerRow * cgImage.height
        }
    )

    static func image(named name: String) -> NSImage? {
        if let cached = cache.value(for: name) { return cached }
        guard let image = NSImage(systemSymbolName: name, accessibilityDescription: nil) else {
            return nil
        }
        cache.insert(image, for: name)
        return image
    }

    /// A symbol drawn at a fixed size and weight, matching how `Image(systemName:)` renders it
    /// with a matching font.
    static func image(named name: String, pointSize: CGFloat, weight: NSFont.Weight) -> NSImage? {
        let key = "\(name)|\(pointSize)|\(weight.rawValue)"
        if let cached = cache.value(for: key) { return cached }
        guard let base = NSImage(systemSymbolName: name, accessibilityDescription: nil) else {
            return nil
        }
        let configured = base.withSymbolConfiguration(
            NSImage.SymbolConfiguration(pointSize: pointSize, weight: weight)
        ) ?? base
        cache.insert(configured, for: key)
        return configured
    }
}
