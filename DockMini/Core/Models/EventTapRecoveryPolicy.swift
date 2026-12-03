import Foundation

/// Decides how Dock Mini reacts when macOS disables its session event tap.
///
/// A head-insert event tap is disabled by the system when its callback does not service events
/// quickly enough (`tapDisabledByTimeout`) or when user input forces it off
/// (`tapDisabledByUserInput`). The `CFMachPort` stays allocated but stops delivering events, so the
/// drag-to-pin monitor would otherwise stay silent for the rest of the session. Re-enabling the
/// existing tap is the deterministic recovery path; only a tap whose permission has been revoked
/// has to stay disabled and surface the permission state instead.
enum EventTapRecoveryPolicy {
    enum Decision: Equatable {
        /// Re-enable the existing event tap and report that monitoring is listening again.
        case reenable
        /// Input Monitoring has been revoked, so re-enabling cannot work; prompt for permission.
        case permissionRevoked
    }

    static func decision(inputMonitoringAuthorized: Bool) -> Decision {
        inputMonitoringAuthorized ? .reenable : .permissionRevoked
    }
}
