import CryptoKit
import Foundation

/// Offline license check. A key is `payload.signature`, both base64url, where the
/// payload is `email|issuedAt` signed with the seller's Ed25519 key
/// (see scripts/license-tool.swift). Nothing is sent anywhere to verify it.
public enum Licensing {
    private static let publicKey = "Shh+CvXfcmpbRymBCdIeA0t/eZ0aM6MbrvWgqIfHDr0="
    private static let storageKey = "license.key"

    public struct License: Equatable {
        public let email: String
        public let issued: Date
    }

    public static var current: License? {
        UserDefaults.standard.string(forKey: storageKey).flatMap(validate)
    }

    public private(set) static var isActive: Bool = current != nil

    /// Checks and stores a key. Accepts the bare key or the whole activation link.
    @discardableResult
    public static func activate(_ input: String) -> License? {
        var key = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if let components = URLComponents(string: key), let value = components.queryItems?.first(where: { $0.name == "key" })?.value {
            key = value
        }
        guard let license = validate(key) else { return nil }
        UserDefaults.standard.set(key, forKey: storageKey)
        isActive = true
        return license
    }

    public static func deactivate() {
        UserDefaults.standard.removeObject(forKey: storageKey)
        isActive = false
    }

    static func validate(_ key: String) -> License? {
        let parts = key.split(separator: ".")
        guard parts.count == 2,
              let payload = decode(String(parts[0])),
              let signature = decode(String(parts[1])),
              let raw = Data(base64Encoded: publicKey),
              let verifier = try? Curve25519.Signing.PublicKey(rawRepresentation: raw),
              verifier.isValidSignature(signature, for: payload),
              let text = String(data: payload, encoding: .utf8)
        else { return nil }
        let fields = text.split(separator: "|")
        guard fields.count == 2, let stamp = TimeInterval(fields[1]) else { return nil }
        return License(email: String(fields[0]), issued: Date(timeIntervalSince1970: stamp))
    }

    private static func decode(_ s: String) -> Data? {
        var b = s.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while b.count % 4 != 0 { b += "=" }
        return Data(base64Encoded: b)
    }
}
