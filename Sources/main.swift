import AppKit
import Foundation

let axisID = "com.axissecurity.client.ui"
let app = NSApplication.shared
app.setActivationPolicy(.accessory)

func hideAxis(_ candidate: NSRunningApplication) {
    guard candidate.bundleIdentifier == axisID, !candidate.isTerminated else { return }
    // isHidden can still reflect the previous state during a visibility notification.
    _ = candidate.hide()
}

let notifications: [Notification.Name] = [
    NSWorkspace.didActivateApplicationNotification,
    NSWorkspace.didUnhideApplicationNotification
]
let observers = notifications.map { name in
    NSWorkspace.shared.notificationCenter.addObserver(
        forName: name, object: nil, queue: nil
    ) { notification in
        guard let candidate = notification.userInfo?[NSWorkspace.applicationUserInfoKey]
            as? NSRunningApplication, candidate.bundleIdentifier == axisID else { return }
        hideAxis(candidate)
        for delay in [0.01, 0.04, 0.12] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { hideAxis(candidate) }
        }
    }
}

DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
    let candidates = NSRunningApplication.runningApplications(withBundleIdentifier: axisID)
    if CommandLine.arguments.contains("--test") {
        guard let candidate = candidates.first else { exit(2) }
        candidate.unhide()
        candidate.activate(options: [])
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            print("50ms check: hidden=\(candidate.isHidden), active=\(candidate.isActive)")
            fflush(stdout)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            print("500ms check: hidden=\(candidate.isHidden), active=\(candidate.isActive)")
            fflush(stdout)
            exit(candidate.isHidden && !candidate.isActive ? 0 : 1)
        }
    } else {
        candidates.forEach(hideAxis)
        print("AxisQuiet watching visibility and activation")
        fflush(stdout)
    }
}
app.run()
withExtendedLifetime(observers) {}
