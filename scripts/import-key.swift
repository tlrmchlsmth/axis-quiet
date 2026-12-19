// Receive a newly generated private key directly from OpenSSL via a pipe.
// Match security import -x -T "" without writing private key files.
import Foundation
import Security

func check(_ status: OSStatus) {
    guard status == errSecSuccess else {
        fputs("Signing key import failed (OSStatus \(status)).\n", stderr)
        exit(1)
    }
}

guard CommandLine.arguments.count == 2 else { exit(2) }
let data = FileHandle.standardInput.readDataToEndOfFile()
guard !data.isEmpty else { exit(1) }
var keychain: SecKeychain?
check(SecKeychainOpen(CommandLine.arguments[1], &keychain))
var access: SecAccess?
check(SecAccessCreate("Axis Quiet Local Signing" as CFString, [] as CFArray, &access))
guard let access, let keychain else { exit(1) }
var format = SecExternalFormat.formatOpenSSL
var type = SecExternalItemType.itemTypePrivateKey
var parameters = SecItemImportExportKeyParameters()
let attributes = [kSecAttrIsPermanent, kSecAttrIsSensitive] as CFArray
let usage = [kSecAttrCanSign] as CFArray
withExtendedLifetime((access, attributes, usage)) {
    parameters.accessRef = Unmanaged.passUnretained(access)
    parameters.keyAttributes = Unmanaged.passUnretained(attributes)
    parameters.keyUsage = Unmanaged.passUnretained(usage)
    check(SecItemImport(data as CFData, nil, &format, &type, [], &parameters, keychain, nil))
}
