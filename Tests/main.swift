import Foundation

var mode = QuietMode()
let start = Date(timeIntervalSinceReferenceDate: 100)
func canClose(_ seconds: Double, trusted: Bool = true, connected: Bool = true) -> Bool {
    mode.allowsClosing(at: start.addingTimeInterval(seconds), trusted: trusted, connected: connected)
}

precondition(canClose(0))
precondition(!canClose(0, trusted: false))
precondition(!canClose(0, connected: false))
mode.pause(at: start)
precondition(!canClose(0.12)) // A retry queued before the menu action.
precondition(!canClose(299.99))
precondition(canClose(300))
precondition(!canClose(300, connected: false))
precondition(!canClose(300, trusted: false))
mode.pause(at: start.addingTimeInterval(240))
precondition(!canClose(300))
mode.resume()
precondition(canClose(301))
precondition(mode.resumeAt == nil)
print("Quiet mode checks passed")

precondition(ClosePolicy.acceptsVPN(providers: [AxisTrust.launcher]))
precondition(!ClosePolicy.acceptsVPN(providers: []))
precondition(!ClosePolicy.acceptsVPN(providers: [nil]))
precondition(!ClosePolicy.acceptsVPN(providers: ["another.provider"]))
precondition(!ClosePolicy.acceptsVPN(providers: [AxisTrust.launcher, nil]))
func accepts(_ count: Int = 1, main: Bool = true, role: String? = "AXWindow",
             subrole: String? = "AXStandardWindow", modal: Bool? = false,
             children: [String?]? = ["AXGroup", "AXButton"]) -> Bool {
    ClosePolicy.acceptsWindow(count: count, isMain: main, role: role, subrole: subrole,
                              modal: modal, childRoles: children)
}
precondition(accepts())
precondition(!accepts(2))
precondition(!accepts(main: false))
precondition(!accepts(role: nil))
precondition(!accepts(subrole: "AXDialog"))
precondition(!accepts(subrole: nil))
precondition(!accepts(modal: nil))
precondition(!accepts(modal: true))
precondition(!accepts(children: nil))
precondition(!accepts(children: [nil]))
precondition(!accepts(children: ["AXSheet"]))
precondition(!AxisTrust.validBundle(URL(fileURLWithPath: "/System/Applications/Calculator.app"),
                                    identifier: AxisTrust.ui))
print("Axis safety checks passed")
