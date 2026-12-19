import AppKit

final class StatusMenu: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private var lastSymbol = ""
    private var errorMessage: String?

    override init() {
        super.init()
        menu.delegate = self
        item.menu = menu
        update()
    }

    func update(connected: Bool = axisVPNIsConnected()) {
        let symbol: String
        let status: String
        if let deadline = mode.resumeAt {
            symbol = "pause.circle"
            status = "Paused until " + DateFormatter.localizedString(from: deadline,
                dateStyle: .none, timeStyle: .short)
        } else if !AXIsProcessTrusted() {
            symbol = "exclamationmark.circle"
            status = "Accessibility access needed"
        } else if connected {
            symbol = "quiet"
            status = "VPN connected · Auto-close on"
        } else {
            symbol = "macwindow"
            status = "Waiting for Axis VPN"
        }
        let label = "Axis Quiet — " + status
        if symbol != lastSymbol {
            let icon = symbol == "quiet" ? NSImage.quietIcon()
                : NSImage(systemSymbolName: symbol, accessibilityDescription: "Axis Quiet")
            icon?.isTemplate = true
            item.button?.image = icon
            item.button?.title = icon == nil ? "AQ" : ""
            lastSymbol = symbol
        }
        item.button?.toolTip = label
        item.button?.setAccessibilityLabel(label)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        update()
        menu.removeAllItems()
        func row(_ text: String, _ action: Selector? = nil) {
            let entry = menu.addItem(withTitle: text, action: action, keyEquivalent: "")
            entry.target = self
        }
        row(item.button?.toolTip ?? "Axis Quiet")
        if let errorMessage { row(errorMessage) }
        if !AXIsProcessTrusted() {
            row("Open Accessibility Settings…", #selector(settings))
            row("Show Helper in Finder", #selector(reveal))
        }
        menu.addItem(.separator())
        row("Open Axis for 5 Minutes", #selector(openAxis))
        if mode.resumeAt != nil {
            row("Resume Auto-Close", #selector(resume))
        } else {
            row("Pause for 5 Minutes", #selector(pause))
        }
    }

    @objc private func settings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func reveal() {
        NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.executableURL].compactMap { $0 })
    }

    @objc private func pause() {
        errorMessage = nil
        mode.pause(at: Date())
        update()
    }

    @objc private func resume() {
        errorMessage = nil
        mode.resume()
        refresh(force: true)
    }

    @objc private func openAxis() {
        let workspace = NSWorkspace.shared
        let launcherID = "com.axissecurity.client"
        let installed = Bundle(path: "/Applications/Axis Security/Axis Security Client.app")
        let fallback = installed?.bundleIdentifier == launcherID ? installed?.bundleURL : nil
        guard let url = workspace.urlForApplication(withBundleIdentifier: launcherID)
            ?? fallback
            ?? NSRunningApplication.runningApplications(withBundleIdentifier: axisID).first?.bundleURL
            ?? workspace.urlForApplication(withBundleIdentifier: axisID) else {
            failedToOpen()
            return
        }
        let previous = mode
        pause()
        let deadline = mode.resumeAt
        workspace.openApplication(at: url, configuration: .init()) { _, error in
            guard error != nil else { return }
            DispatchQueue.main.async {
                guard mode.resumeAt == deadline else { return }
                mode = previous
                self.failedToOpen()
                refresh(force: true)
            }
        }
    }

    private func failedToOpen() {
        errorMessage = "Couldn’t open Axis. Try pausing and opening it manually."
        NSSound.beep()
    }
}
