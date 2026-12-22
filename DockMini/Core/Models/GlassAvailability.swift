import Foundation

/// Whether the running system offers Liquid Glass.
enum GlassAvailability {
    /// Liquid Glass replaced the visual effect materials in macOS 26. Every surface that can use it
    /// asks here, so the answer stays the same across the app.
    static var isAvailable: Bool {
        ProcessInfo.processInfo.isOperatingSystemAtLeast(
            OperatingSystemVersion(majorVersion: 26, minorVersion: 0, patchVersion: 0)
        )
    }
}
