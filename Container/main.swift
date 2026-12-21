import AppKit

let directory = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/AxisVM")

@MainActor
final class Menu: NSObject, NSApplicationDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    var busy = false
    let badge = StatusBadge()
    var checking = false
    var generation = 0
    var nextMonitor = Date.distantPast
    var timer: Timer?
    var state = "Checking…"
    var message: String?
    var viewer: Process?
    var socks: Process?
    var requests: DispatchSourceFileSystemObject?

    func checkForStart() {
        let requested = directory.appendingPathComponent("StartContainerOnce")
        guard !busy, FileManager.default.fileExists(atPath: requested.path) else { return }
        do { try FileManager.default.removeItem(at: requested) }
        catch { return }
        change("start")
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let icon = NSImage.quietIcon()
        icon.isTemplate = true
        if let button = item.button {
            button.image = icon
            badge.translatesAutoresizingMaskIntoConstraints = false
            button.addSubview(badge)
            NSLayoutConstraint.activate([
                badge.widthAnchor.constraint(equalToConstant: 10),
                badge.heightAnchor.constraint(equalToConstant: 10),
                badge.trailingAnchor.constraint(equalTo: button.trailingAnchor, constant: -1),
                badge.bottomAnchor.constraint(equalTo: button.bottomAnchor, constant: -1)
            ])
        }
        render()
        let reopen = directory.appendingPathComponent("ReopenViewerOnce")
        if FileManager.default.fileExists(atPath: reopen.path) {
            try? FileManager.default.removeItem(at: reopen)
            openAxis()
        }
        // Let the login agent own the VM so closing the initiating terminal
        // cannot kill its background processes. Watch before checking the file.
        let fd = open(directory.path, O_EVTONLY)
        if fd >= 0 {
            let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd,
                eventMask: .write, queue: .main)
            source.setEventHandler { [weak self] in self?.checkForStart() }
            source.setCancelHandler { close(fd) }
            requests = source
            source.resume()
        }
        checkForStart()
        refresh()
    }

    func render() {
        let menu = NSMenu()
        func row(_ title: String, _ action: Selector? = nil) {
            let entry = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            entry.target = self
        }
        badge.indicator = AxisIndicator(state)
        item.button?.toolTip = "Axis • " + state
        item.button?.setAccessibilityLabel("Axis, " + state)
        row("Axis • " + state)
        if let message { row(message) }
        menu.addItem(.separator())
        if !busy {
            if state == "Agent running" || state == "Tunnel present" {
                row("Open Axis", #selector(openAxis))
                if viewer != nil { row("Close Window", #selector(closeViewer)) }
                if socks == nil { row("Start SOCKS on 127.0.0.1:1080", #selector(proxy)) }
                else { row("Stop SOCKS", #selector(stopProxy)) }
            } else { row("Start and Open Axis", #selector(openAxis)) }
            row("Refresh Status", #selector(refresh))
            if state != "Stopped" { row("Shut Down Axis", #selector(stop)) }
            else { row("Quit Menu", #selector(quit)) }
        }
        item.menu = menu
    }

    func control(_ command: String, completion: @escaping @MainActor (Bool, String) -> Void) {
        let p = Process()
        let pipe = Pipe()
        p.executableURL = directory.appendingPathComponent("control")
        p.arguments = [command]
        p.standardOutput = pipe
        p.terminationHandler = { proc in
            let text = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            Task { @MainActor in completion(proc.terminationStatus == 0, text.trimmingCharacters(in: .newlines)) }
        }
        do { try p.run() } catch { completion(false, "") }
    }

    @objc func refresh() {
        guard !busy, !checking else { return }
        timer?.invalidate()
        checking = true
        let request = generation
        // Only monitor can shut down the VM. Keep that on its minute cadence.
        let monitor = viewer == nil && socks == nil && Date() >= nextMonitor
        if monitor { nextMonitor = Date().addingTimeInterval(60) }
        control(monitor ? "monitor" : "status") { ok, result in
            self.checking = false
            guard !self.busy else { return }
            guard self.generation == request else { self.refresh(); return }
            let updated = ok && !result.isEmpty ? result : "Status unavailable"
            if self.state != updated {
                self.state = updated
                self.render()
            }
            let interval: TimeInterval
            switch self.badge.indicator {
            case .stopped: interval = 60
            case .tunnel: interval = 15
            default: interval = 5
            }
            self.timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: false) { _ in
                Task { @MainActor in self.refresh() }
            }
        }
    }

    func change(_ command: String) {
        generation += 1
        busy = true
        message = nil
        state = command == "start" ? "Starting…" : "Stopping…"
        render()
        control(command) { ok, _ in
            self.busy = false
            self.checkForStart()
            guard !self.busy else { return }
            self.state = ok ? "Checking…" : "Operation failed"
            if !ok { self.message = "See AxisVM/menu-error.log" }
            self.render()
            self.refresh()
        }
    }

    @objc func stop() { closeViewer(); stopProxy(); change("stop") }
    @objc func quit() { NSApp.terminate(nil) }

    func forward() -> Process? {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/ssh")
        p.arguments = ["-NT", "-o", "ExitOnForwardFailure=yes", "-D", "127.0.0.1:1080", "axis-pod"]
        p.terminationHandler = { proc in
            Task { @MainActor in
                guard self.socks === proc else { return }
                self.socks = nil
                self.message = "SOCKS disconnected"
                self.render()
            }
        }
        do {
            try p.run()
            message = nil
            return p
        } catch { message = error.localizedDescription; return nil }
    }

    @objc func proxy() { socks = forward(); render() }
    @objc func stopProxy() { socks?.terminate(); socks = nil; render() }
    @objc func closeViewer() { viewer?.terminate(); viewer = nil; render() }

    @objc func openAxis() {
        if let viewer, viewer.isRunning,
           let app = NSRunningApplication(processIdentifier: viewer.processIdentifier) {
            app.activate(options: [.activateAllWindows])
            return
        }
        let p = Process()
        p.executableURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/bin/axis")
        p.arguments = ["login"]
        p.terminationHandler = { proc in
            Task { @MainActor in
                guard self.viewer === proc else { return }
                self.viewer = nil
                if proc.terminationStatus != 0 { self.message = "Couldn’t open Axis" }
                self.render()
                self.refresh()
            }
        }
        do {
            try p.run()
            viewer = p
            message = nil
        } catch { message = error.localizedDescription }
        render()
    }

    func applicationWillTerminate(_ notification: Notification) { closeViewer(); stopProxy() }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let controller = MainActor.assumeIsolated { Menu() }
app.delegate = controller
app.run()
