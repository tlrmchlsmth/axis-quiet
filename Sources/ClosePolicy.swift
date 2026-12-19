import Foundation

enum ClosePolicy {
    // Count ambiguous names even when just one of the services is connected.
    static func acceptsVPN(providers: [String?]) -> Bool {
        providers.count == 1 && providers[0] == AxisTrust.launcher
    }

    static func acceptsWindow(count: Int, isMain: Bool, role: String?, subrole: String?,
                              modal: Bool?, childRoles: [String?]?) -> Bool {
        guard count == 1, isMain, role == "AXWindow", subrole == "AXStandardWindow",
              modal == false, let childRoles else { return false }
        return childRoles.allSatisfy { role in
            guard let role else { return false }
            return !["AXSheet", "AXDialog", "AXSystemDialog", "AXAlert", "AXWindow"].contains(role)
        }
    }
}
