import AppKit
import Foundation
import SystemConfiguration

let axisID = "com.axissecurity.client.ui"
let app = NSApplication.shared
app.setActivationPolicy(.accessory)

func axisVPNIsConnected() -> Bool {
    guard let preferences = SCPreferencesCreate(nil, "AxisQuiet" as CFString, nil),
          let networkSet = SCNetworkSetCopyCurrent(preferences),
          let services = SCNetworkSetCopyServices(networkSet) as? [SCNetworkService],
          let service = services.first(where: {
              SCNetworkServiceGetEnabled($0)
                  && SCNetworkServiceGetName($0) as String? == "axis"
                  && SCNetworkServiceGetInterface($0)
                      .flatMap(SCNetworkInterfaceGetInterfaceType) as String? == "VPN"
          }),
          let serviceID = SCNetworkServiceGetServiceID(service),
          let connection = SCNetworkConnectionCreateWithServiceID(nil, serviceID, nil, nil)
    else { return false }

    return SCNetworkConnectionGetStatus(connection) == .connected
}

func hideAxis(_ candidate: NSRunningApplication) {
    guard candidate.bundleIdentifier == axisID, !candidate.isTerminated,
          axisVPNIsConnected() else { return }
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
        let shouldHide = axisVPNIsConnected()
        candidate.unhide()
        candidate.activate(options: [])
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            print("50ms check: hidden=\(candidate.isHidden), active=\(candidate.isActive)")
            fflush(stdout)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            print("500ms check: hidden=\(candidate.isHidden), active=\(candidate.isActive)")
            fflush(stdout)
            let passed = candidate.isHidden == shouldHide && (!shouldHide || !candidate.isActive)
            exit(passed ? 0 : 1)
        }
    } else {
        candidates.forEach(hideAxis)
        print("AxisQuiet watching visibility and activation while the Axis VPN is connected")
        fflush(stdout)
    }
}
app.run()
withExtendedLifetime(observers) {}
