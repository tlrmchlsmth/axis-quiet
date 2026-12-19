import AppKit
import ApplicationServices
import Foundation
import SystemConfiguration

let axisID = AxisTrust.ui
let isTesting = CommandLine.arguments.contains("--test")
var mode = QuietMode()
let app = NSApplication.shared
app.setActivationPolicy(.accessory)

func axisVPNIsConnected() -> Bool {
    guard let preferences = SCPreferencesCreate(nil, "AxisQuiet" as CFString, nil),
          let networkSet = SCNetworkSetCopyCurrent(preferences),
          let services = SCNetworkSetCopyServices(networkSet) as? [SCNetworkService] else { return false }
    let matching = services.filter {
        SCNetworkServiceGetEnabled($0)
            && SCNetworkServiceGetName($0) as String? == "axis"
            && SCNetworkServiceGetInterface($0)
                .flatMap(SCNetworkInterfaceGetInterfaceType) as String? == "VPN"
    }
    let providers: [String?] = matching.map { service in
        guard let id = SCNetworkServiceGetServiceID(service) else { return nil }
        let path = "/NetworkServices/\(id)/Interface" as CFString
        let fields = SCPreferencesPathGetValue(preferences, path) as? [String: Any]
        return fields?["SubType"] as? String
    }
    guard ClosePolicy.acceptsVPN(providers: providers), let service = matching.first,
          let serviceID = SCNetworkServiceGetServiceID(service),
          let connection = SCNetworkConnectionCreateWithServiceID(nil, serviceID, nil, nil)
    else { return false }

    return SCNetworkConnectionGetStatus(connection) == .connected
}

func attribute(_ element: AXUIElement, _ key: String) -> CFTypeRef? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, key as CFString, &value) == .success
    else { return nil }
    return value
}

func element(_ parent: AXUIElement, _ key: String, pid: pid_t) -> AXUIElement? {
    guard let value = attribute(parent, key), CFGetTypeID(value) == AXUIElementGetTypeID()
    else { return nil }
    let result = value as! AXUIElement
    var owner: pid_t = 0
    guard AXUIElementGetPid(result, &owner) == .success, owner == pid else { return nil }
    return result
}

func axisWindows(_ candidate: NSRunningApplication) -> [AXUIElement]? {
    if candidate.isTerminated { return [] }
    guard AxisTrust.validUI(candidate) else { return nil }
    let app = AXUIElementCreateApplication(candidate.processIdentifier)
    AXUIElementSetMessagingTimeout(app, 0.3)
    return attribute(app, kAXWindowsAttribute) as? [AXUIElement]
}

@discardableResult
func closeAxisWindows(_ candidate: NSRunningApplication) -> Bool {
    guard mode.allowsClosing(at: Date(), trusted: AXIsProcessTrusted(), connected: axisVPNIsConnected()),
          let windows = axisWindows(candidate), windows.count == 1 else { return false }
    let pid = candidate.processIdentifier
    let app = AXUIElementCreateApplication(pid)
    guard let window = element(app, kAXMainWindowAttribute, pid: pid),
          ClosePolicy.acceptsWindow(
              count: windows.count, isMain: CFEqual(window, windows[0]),
              role: attribute(window, kAXRoleAttribute) as? String,
              subrole: attribute(window, kAXSubroleAttribute) as? String,
              modal: attribute(window, kAXModalAttribute) as? Bool,
              childRoles: (attribute(window, kAXChildrenAttribute) as? [AXUIElement])?.map {
                  attribute($0, kAXRoleAttribute) as? String
              }),
          let button = element(window, kAXCloseButtonAttribute, pid: pid),
          attribute(button, kAXRoleAttribute) as? String == kAXButtonRole,
          attribute(button, kAXSubroleAttribute) as? String == kAXCloseButtonSubrole,
          attribute(button, kAXEnabledAttribute) as? Bool == true,
          AxisTrust.validUI(candidate), axisVPNIsConnected() else { return false }
    return AXUIElementPerformAction(button, kAXPressAction as CFString) == .success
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
    guard windowObservers[pid] == nil, AXIsProcessTrusted(), AxisTrust.validUI(candidate) else { return }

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

var statusMenu: StatusMenu?
var wasReady = false
var wasTrusted = false

// Pick up permission grants and VPN transitions even if Axis stays open.
func refresh(force: Bool = false) {
    let now = Date()
    let expired = mode.resumeAt.map { now >= $0 } ?? false
    if expired { mode.resume() }
    let trusted = AXIsProcessTrusted()
    let connected = axisVPNIsConnected()
    let ready = mode.allowsClosing(at: now, trusted: trusted, connected: connected)
    defer {
        wasReady = ready
        wasTrusted = trusted
        statusMenu?.update(connected: connected)
    }
    guard trusted, force || expired || !wasTrusted || (ready && !wasReady) else { return }
    for candidate in NSRunningApplication.runningApplications(withBundleIdentifier: axisID) {
        watchForNewWindows(candidate)
        if ready { closeAxisWindowsWithRetries(candidate) }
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
        statusMenu = StatusMenu()
        refresh(force: true)
        let timer = Timer(timeInterval: 3, repeats: true) { _ in refresh() }
        timer.tolerance = 0.5
        RunLoop.main.add(timer, forMode: .common)
        print("AxisQuiet watching for windows while the Axis VPN is connected")
        fflush(stdout)
    }
}
app.run()
withExtendedLifetime(observers) {}
