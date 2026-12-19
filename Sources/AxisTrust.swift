import AppKit
import Security

enum AxisTrust {
    static let ui = "com.axissecurity.client.ui"
    static let launcher = "com.axissecurity.client"
    static let launcherURL = URL(fileURLWithPath: "/Applications/Axis Security/Axis Security Client.app")

    private static func requirement(_ identifier: String) -> SecRequirement? {
        let rule = """
        anchor apple generic and identifier "\(identifier)" and
        certificate leaf[subject.OU] = "H8P3P53Q9W" and
        certificate leaf[field.1.2.840.113635.100.6.1.13] exists
        """
        var result: SecRequirement?
        guard SecRequirementCreateWithString(rule as CFString, [], &result) == errSecSuccess
        else { return nil }
        return result
    }

    static func validUI(_ app: NSRunningApplication) -> Bool {
        guard app.bundleIdentifier == ui, !app.isTerminated, app.processIdentifier > 0,
              let rule = requirement(ui) else { return false }
        let attributes = [kSecGuestAttributePid as String: app.processIdentifier] as CFDictionary
        var code: SecCode?
        return SecCodeCopyGuestWithAttributes(nil, attributes, [], &code) == errSecSuccess
            && code.map { SecCodeCheckValidity($0, [], rule) == errSecSuccess } == true
            && !app.isTerminated
    }

    static func validBundle(_ url: URL, identifier: String) -> Bool {
        var code: SecStaticCode?
        guard let rule = requirement(identifier),
              SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess,
              let code else { return false }
        return SecStaticCodeCheckValidity(code, [], rule) == errSecSuccess
    }
}
