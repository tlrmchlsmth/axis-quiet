import Foundation

guard CommandLine.arguments.count == 3 else {
    fputs("Usage: write-launchagent.swift INSTALL_DIRECTORY PLIST_PATH\n", stderr)
    exit(2)
}
let directory = CommandLine.arguments[1]
let path = CommandLine.arguments[2]
let agent: [String: Any] = [
    "Label": "local.axis-quiet",
    "ProgramArguments": [directory + "/axis-quietd"],
    "RunAtLoad": true,
    "KeepAlive": true,
    "ProcessType": "Interactive",
    "ThrottleInterval": 10,
    "StandardOutPath": directory + "/helper.log",
    "StandardErrorPath": directory + "/helper-error.log"
]
do {
    let data = try PropertyListSerialization.data(fromPropertyList: agent, format: .xml, options: 0)
    try data.write(to: URL(fileURLWithPath: path), options: .atomic)
    try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: path)
} catch {
    fputs("Could not write launch agent: \(error.localizedDescription)\n", stderr)
    exit(1)
}
