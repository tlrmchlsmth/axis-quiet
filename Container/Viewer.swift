import AppKit
import WebKit

private let testing = CommandLine.arguments.contains("--check-viewer")

@MainActor
final class AxisApplication: NSApplication {
    // Handle the shortcut before WKWebView or the remote desktop sees it.
    // This receives only events dispatched to the viewer itself.
    override func sendEvent(_ event: NSEvent) {
        // Accessory apps have no application menu to dispatch these shortcuts.
        if event.type == .keyDown, event.modifierFlags.intersection([.command, .control, .option, .shift]) == .command {
            switch event.charactersIgnoringModifiers?.lowercased() {
            case "w": keyWindow?.performClose(nil); return
            case "q": terminate(nil); return
            default: break
            }
        }
        if let viewer = delegate as? Viewer, viewer.acceptsShortcut(event) {
            if event.type == .flagsChanged && [54, 55].contains(event.keyCode) { return }
            if (event.type == .keyDown || event.type == .keyUp),
               event.modifierFlags.intersection([.command, .control, .option]) == .command,
               event.charactersIgnoringModifiers?.lowercased() == "v" {
                if event.type == .keyDown && !event.isARepeat { viewer.pasteFromMac() }
                return
            }
        }
        super.sendEvent(event)
    }
}

@MainActor
final class Viewer: NSObject, NSApplicationDelegate, WKScriptMessageHandler, NSWindowDelegate {
    let process = Process()
    let input = Pipe()
    let output = Pipe()
    let writes = DispatchQueue(label: "axis.viewer.writes")
    var web: WKWebView!
    var window: NSWindow!
    let board = testing ? NSPasteboard.withUniqueName() : NSPasteboard.general
    var connected = false
    var closing = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.userContentController.add(self, name: "axis")
        web = WKWebView(frame: .zero, configuration: config)
        window = NSWindow(contentRect: NSRect(x: 0,y: 0,width: 1088,height: 680),
                            styleMask: [.titled, .closable, .resizable],
                            backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.title = "Connecting to Axis…"
        window.contentView = web
        window.center()
        let menu = NSMenu()
        let appItem = menu.addItem(withTitle: "Axis", action: nil, keyEquivalent: "")
        let actions = NSMenu(title: "Axis")
        appItem.submenu = actions
        actions.addItem(withTitle: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        actions.addItem(withTitle: "Quit Axis Viewer", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let edit = menu.addItem(withTitle: "Edit", action: nil, keyEquivalent: "")
        let commands = NSMenu(title: "Edit")
        edit.submenu = commands
        let paste = commands.addItem(withTitle: "Paste", action: #selector(pasteFromMac), keyEquivalent: "v")
        paste.target = self
        NSApp.mainMenu = menu
        if !testing {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            window.makeFirstResponder(web)
        }
        let js = Bundle.main.executableURL!.deletingLastPathComponent().appendingPathComponent("viewer.js")
        guard let script = try? String(contentsOf: js, encoding: .utf8) else { fail(); return }
        web.loadHTMLString("""
        <!doctype html><meta charset="utf-8">
        <meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; img-src data: blob:">
        <style>html,body,#desktop{margin:0;width:100%;height:100%;overflow:hidden;background:#202124}</style>
        <div id="desktop"></div><script type="module">\(script)</script>
        """, baseURL: nil)
        DispatchQueue.main.asyncAfter(deadline: .now()+20) {
            if !self.connected { self.fail() }
        }
    }

    func acceptsShortcut(_ event: NSEvent) -> Bool {
        guard let window, connected, !closing else { return false }
        return (testing || window.isKeyWindow) && (event.window == nil || event.window === window)
    }

    @objc func pasteFromMac() {
        guard connected, !closing, let text = board.string(forType: .string), !text.isEmpty else {
            NSSound.beep()
            return
        }
        paste(text)
    }

    func paste(_ text: String) {
        guard let source = try? String(contentsOf: Bundle.main.executableURL!
            .deletingLastPathComponent().appendingPathComponent("paste.py"), encoding: .utf8)
        else { NSSound.beep(); return }
        let display = testing ? "DISPLAY=:91" : "DISPLAY=:1"
        DispatchQueue.global(qos: .userInitiated).async {
            let p = Process()
            let pipe = Pipe()
            p.executableURL = URL(fileURLWithPath: "/opt/homebrew/bin/podman")
            p.arguments = ["--connection","axis-pod-root","exec","-i","--user","axis",
                           "-e",display,"axis-tunnel","python3","-c",source]
            p.standardInput = pipe
            p.standardError = FileHandle.nullDevice
            do {
                try p.run()
                try pipe.fileHandleForWriting.write(contentsOf: Data(text.utf8))
                try pipe.fileHandleForWriting.close()
                p.waitUntilExit()
                if p.terminationStatus != 0 { DispatchQueue.main.async { NSSound.beep() } }
            } catch { DispatchQueue.main.async { NSSound.beep() } }
        }
    }

    func begin() {
        // Podman authenticates the exec stream. socat supplies an anonymous socket pair
        // for x11vnc's inetd mode. No listening TCP socket exists on either machine.
        let session = Bundle.main.executableURL!.deletingLastPathComponent().appendingPathComponent("display-session")
        guard let source = try? String(contentsOf: session, encoding: .utf8) else { fail(); return }
        process.executableURL = URL(fileURLWithPath: "/opt/homebrew/bin/podman")
        process.arguments = ["--connection","axis-pod-root","exec","-i","--user","axis",
                             "-e",testing ? "DISPLAY=:91" : "DISPLAY=:1","axis-tunnel",
                             "bash","-c",source]
        process.standardInput = input
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        process.terminationHandler = { _ in Task { @MainActor in self.fail() } }
        do { try process.run() } catch { fail(); return }
        readChunk()
    }

    func readChunk() {
        let reader = output.fileHandleForReading
        DispatchQueue.global(qos: .userInitiated).async {
            let data = reader.availableData
            DispatchQueue.main.async {
                guard !self.closing, !data.isEmpty else { return }
                self.web.callAsyncJavaScript("window.receive(chunk)",
                    arguments: ["chunk":data.base64EncodedString()], in: nil, in: .page) { result in
                    if case .failure = result { self.fail() } else { self.readChunk() }
                }
            }
        }
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, let string = message.body as? String, !closing else { return }
        switch string {
        case ":ready": begin()
        case ":connected":
            connected = true
            window.title = "Axis"
            if testing {
                DispatchQueue.main.asyncAfter(deadline: .now()+1) {
                    self.board.setString("AxisPasteCheck42", forType: .string)
                    let modifiers: NSEvent.ModifierFlags = .command
                    for type in [NSEvent.EventType.keyDown, .keyUp] {
                        let event = NSEvent.keyEvent(with: type, location: .zero, modifierFlags: modifiers,
                            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: self.window.windowNumber,
                            context: nil, characters: "v", charactersIgnoringModifiers: "v",
                            isARepeat: false, keyCode: 9)!
                        NSApp.sendEvent(event)
                    }
                }
                DispatchQueue.main.asyncAfter(deadline: .now()+3) { self.disconnect(); exit(0) }
            }
        case ":closed": fail()
        default:
            guard let data = Data(base64Encoded: string) else { return }
            let writer = input.fileHandleForWriting
            writes.async { try? writer.write(contentsOf: data) }
        }
    }

    func fail() {
        if closing { return }
        disconnect()
        if testing { fputs("Viewer handshake failed\n", stderr); exit(1) }
        window.title = "Axis disconnected — reopen from the menu"
        web.loadHTMLString("<p>Cannot reach the Axis desktop. Check axis status and reopen this window.</p>", baseURL:nil)
    }

    func disconnect() {
        closing = true
        try? input.fileHandleForWriting.close()
        if process.isRunning { process.terminate() }
    }
    func windowWillClose(_ notification: Notification) { NSApp.terminate(nil) }
    func applicationWillTerminate(_ notification: Notification) { disconnect() }
}

@main
struct ViewerApp {
    @MainActor static func main() {
        signal(SIGPIPE, SIG_IGN)
        let app = AxisApplication.shared
        app.setActivationPolicy(.accessory)
        let delegate = Viewer()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
