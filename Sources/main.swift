import AppKit
import ApplicationServices
import Foundation
import SystemConfiguration

let axisID = "com.axissecurity.client.ui"
let isTesting = CommandLine.arguments.contains("--test")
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

func axisWindows(_ candidate: NSRunningApplication) -> [AXUIElement]? {
    if candidate.isTerminated { return [] }

    let application = AXUIElementCreateApplication(candidate.processIdentifier)
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(application, kAXWindowsAttribute as CFString, &value)
        == .success else { return nil }
    return value as? [AXUIElement]
}

@discardableResult
func closeAxisWindows(_ candidate: NSRunningApplication) -> Bool {
    guard candidate.bundleIdentifier == axisID, !candidate.isTerminated,
          AXIsProcessTrusted(), axisVPNIsConnected(),
          let windows = axisWindows(candidate) else { return false }

    var didPressClose = false
    for window in windows {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window, kAXCloseButtonAttribute as CFString, &value)
            == .success, let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { continue }
        let button = value as! AXUIElement
        if AXUIElementPerformAction(button, kAXPressAction as CFString) == .success {
            didPressClose = true
        }
    }
    return didPressClose
}

func closeAxisWindowsWithRetries(_ candidate: NSRunningApplication) {
    closeAxisWindows(candidate)
    for delay in [0.01, 0.04, 0.12] {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { closeAxisWindows(candidate) }
    }
}

var windowObservers: [pid_t: AXObserver] = [:]

func watchForNewWindows(_ candidate: NSRunningApplication) {
    let pid = candidate.processIdentifier
    guard windowObservers[pid] == nil, !candidate.isTerminated, AXIsProcessTrusted() else { return }

    var observer: AXObserver?
    guard AXObserverCreate(pid, { _, window, _, _ in
        var pid: pid_t = 0
        guard AXUIElementGetPid(window, &pid) == .success,
              let candidate = NSRunningApplication(processIdentifier: pid) else { return }
        closeAxisWindowsWithRetries(candidate)
    }, &observer) == .success, let observer,
          AXObserverAddNotification(observer, AXUIElementCreateApplication(pid),
                                    kAXWindowCreatedNotification as CFString, nil) == .success
    else { return }

    windowObservers[pid] = observer
    CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
}

let notifications: [Notification.Name] = [
    NSWorkspace.didLaunchApplicationNotification,
    NSWorkspace.didActivateApplicationNotification,
    NSWorkspace.didUnhideApplicationNotification,
    NSWorkspace.didTerminateApplicationNotification
]
let observers = (isTesting ? [] : notifications).map { name in
    NSWorkspace.shared.notificationCenter.addObserver(
        forName: name, object: nil, queue: .main
    ) { notification in
        guard let candidate = notification.userInfo?[NSWorkspace.applicationUserInfoKey]
            as? NSRunningApplication, candidate.bundleIdentifier == axisID else { return }
        if name == NSWorkspace.didTerminateApplicationNotification {
            if let observer = windowObservers.removeValue(forKey: candidate.processIdentifier) {
                CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
            }
            return
        }
        watchForNewWindows(candidate)
        closeAxisWindowsWithRetries(candidate)
    }
}

DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
    let candidates = NSRunningApplication.runningApplications(withBundleIdentifier: axisID)
    if isTesting {
        guard AXIsProcessTrusted(), let candidate = candidates.first,
              let windows = axisWindows(candidate), !windows.isEmpty else {
            fputs("The test requires Accessibility access and an open Axis window.\n", stderr)
            exit(2)
        }
        let shouldClose = axisVPNIsConnected()
        let didPressClose = closeAxisWindows(candidate)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            guard let remaining = axisWindows(candidate) else { exit(2) }
            let openWindows = windows.filter { window in remaining.contains { CFEqual($0, window) } }
            print("Open Axis windows from test start: \(openWindows.count) of \(windows.count)")
            let passed = shouldClose ? didPressClose && openWindows.isEmpty
                                     : !didPressClose && openWindows.count == windows.count
            exit(passed ? 0 : 1)
        }
    } else {
        let promptKey = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        if !AXIsProcessTrustedWithOptions([promptKey: true] as CFDictionary) {
            fputs("AxisQuiet needs Accessibility access to press the Axis close button.\n", stderr)
        }
        for candidate in candidates {
            watchForNewWindows(candidate)
            closeAxisWindowsWithRetries(candidate)
        }
        print("AxisQuiet watching for windows while the Axis VPN is connected")
        fflush(stdout)
    }
}
app.run()
withExtendedLifetime(observers) {}
