// Usage:
//   swift scripts/license-tool.swift keygen            -> writes keys/license-private.key, prints the public key
//   swift scripts/license-tool.swift sign <email>      -> prints a license key for that buyer
//   swift scripts/license-tool.swift link <email>      -> prints the activation link for the welcome email
import CryptoKit
import Foundation

let keyPath = "keys/license-private.key"
func b64url(_ d: Data) -> String {
    d.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
        .replacingOccurrences(of: "=", with: "")
}
let args = CommandLine.arguments
guard args.count >= 2 else { print("keygen | sign <email> | link <email>"); exit(64) }
switch args[1] {
case "keygen":
    if FileManager.default.fileExists(atPath: keyPath) { print("exists: \(keyPath)"); exit(1) }
    let key = Curve25519.Signing.PrivateKey()
    try! key.rawRepresentation.base64EncodedString().write(toFile: keyPath, atomically: true, encoding: .utf8)
    print(key.publicKey.rawRepresentation.base64EncodedString())
case "sign", "link":
    guard args.count >= 3 else { exit(64) }
    let raw = Data(base64Encoded: try! String(contentsOfFile: keyPath, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines))!
    let key = try! Curve25519.Signing.PrivateKey(rawRepresentation: raw)
    let payload = "\(args[2].lowercased())|\(Int(Date().timeIntervalSince1970))".data(using: .utf8)!
    let signature = try! key.signature(for: payload)
    let license = "\(b64url(payload)).\(b64url(signature))"
    print(args[1] == "link" ? "snowglade://activate?key=\(license)" : license)
default:
    exit(64)
}
