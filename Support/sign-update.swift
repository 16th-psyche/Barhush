// Signs updates: swift Support/sign-update.swift <create | public | sign FILE>
// The private key lives only in the login Keychain. This never prints it.
import CryptoKit
import Foundation

let service = "Barhush update signing key"

func security(_ arguments: [String], input: String? = nil) -> (status: Int32, output: String) {
    let process = Process(), out = Pipe(), into = Pipe()
    process.executableURL = URL(filePath: "/usr/bin/security")
    process.arguments = arguments
    process.standardOutput = out
    process.standardError = FileHandle.nullDevice
    process.standardInput = into
    try! process.run()
    if let input { into.fileHandleForWriting.write(Data(input.utf8)) }
    try! into.fileHandleForWriting.close()
    let data = out.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    return (process.terminationStatus, String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines))
}

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

func savedKey() -> Curve25519.Signing.PrivateKey? {
    let found = security(["find-generic-password", "-s", service, "-a", "barhush", "-w"])
    guard found.status == 0, let raw = Data(base64Encoded: found.output) else { return nil }
    return try? Curve25519.Signing.PrivateKey(rawRepresentation: raw)
}

let arguments = CommandLine.arguments.dropFirst()
switch arguments.first {
case "create":
    if savedKey() != nil { fail("There is already a key. Replacing it would cut off every installed copy.") }
    let key = Curve25519.Signing.PrivateKey().rawRepresentation.base64EncodedString()
    // Through standard input, so the key never shows up in the list of running processes.
    _ = security(["-i"], input: "add-generic-password -s \"\(service)\" -a barhush -w \(key)\n")
    guard let saved = savedKey() else { fail("The Keychain didn't save the key.") }
    print(saved.publicKey.rawRepresentation.base64EncodedString())
case "public":
    guard let key = savedKey() else { fail("No key in the Keychain. Run: swift Support/sign-update.swift create") }
    print(key.publicKey.rawRepresentation.base64EncodedString())
case "sign":
    guard arguments.count == 2, let key = savedKey() else { fail("Nothing to sign, or no key in the Keychain.") }
    let file = URL(filePath: arguments.last!)
    let info = NSDictionary(contentsOf: URL(filePath: "Support/Info.plist"))
    guard info?["BHUpdateKey"] as? String == key.publicKey.rawRepresentation.base64EncodedString() else {
        fail("The key in the Keychain doesn't match BHUpdateKey in Support/Info.plist.")
    }
    let signature = try! key.signature(for: try! Data(contentsOf: file)).base64EncodedString()
    try! Data((signature + "\n").utf8).write(to: file.appendingPathExtension("sig"))
default:
    fail("Usage: swift Support/sign-update.swift <create | public | sign FILE>")
}
