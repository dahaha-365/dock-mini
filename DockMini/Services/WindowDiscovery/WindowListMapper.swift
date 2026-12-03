import AppKit
import CoreGraphics

/// Translates raw `CGWindowListCopyWindowInfo` rows into value-type window candidates.
///
/// This is the permission-free half of window discovery: every function is a pure mapping from
/// CoreGraphics dictionaries to `WindowCandidate` values, with no Accessibility call and no cached
/// state. Keeping it separate from the Accessibility resolver makes the row-parsing rules
/// (layer/alpha/bounds filtering and the one-launch-services lookup per process) unit-testable
/// without a real window list or any TCC grant.
enum WindowListMapper {
    static func candidates(from rows: [[String: Any]]) -> [WindowCandidate] {
        var bundleIdentifiers: [Int32: String] = [:]
        return rows.compactMap { candidate(from: $0, bundleIdentifiers: &bundleIdentifiers) }
    }

    static func candidate(
        from row: [String: Any],
        bundleIdentifiers: inout [Int32: String]
    ) -> WindowCandidate? {
        guard let candidate = hitTestCandidate(from: row, bundleIdentifiers: &bundleIdentifiers),
              candidate.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              !candidate.bundleIdentifier.isEmpty
        else { return nil }
        return candidate
    }

    static func hitTestCandidate(
        from row: [String: Any],
        bundleIdentifiers: inout [Int32: String]
    ) -> WindowCandidate? {
        guard
            let number = row[kCGWindowNumber as String] as? NSNumber,
            let pid = row[kCGWindowOwnerPID as String] as? NSNumber,
            let owner = row[kCGWindowOwnerName as String] as? String,
            let layer = row[kCGWindowLayer as String] as? NSNumber,
            layer.intValue == 0,
            let alpha = row[kCGWindowAlpha as String] as? NSNumber,
            alpha.doubleValue > 0,
            let boundsDictionary = row[kCGWindowBounds as String] as? NSDictionary
        else { return nil }
        let processID = pid.int32Value
        guard processID > 0 else { return nil }
        // One running-application lookup per process instead of one per window.
        let bundleID: String
        if let cached = bundleIdentifiers[processID] {
            bundleID = cached
        } else {
            bundleID = NSRunningApplication(processIdentifier: pid_t(processID))?.bundleIdentifier ?? ""
            bundleIdentifiers[processID] = bundleID
        }
        var bounds = CGRect.zero
        guard CGRectMakeWithDictionaryRepresentation(boundsDictionary as CFDictionary, &bounds),
              bounds.width > 1,
              bounds.height > 1
        else { return nil }
        return WindowCandidate(
            windowID: number.uint32Value,
            processIdentifier: processID,
            bundleIdentifier: bundleID,
            title: row[kCGWindowName as String] as? String,
            ownerName: owner,
            bounds: bounds,
            isOnScreen: (row[kCGWindowIsOnscreen as String] as? Bool) ?? false
        )
    }
}
