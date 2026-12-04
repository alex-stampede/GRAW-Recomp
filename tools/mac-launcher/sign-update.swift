import CryptoKit
import Foundation
import Darwin

@main struct SignUpdate {
    static func main() throws {
        let args = Array(CommandLine.arguments.dropFirst())
        if args.count == 3, args[0] == "init" {
            let key = Curve25519.Signing.PrivateKey()
            let fd = open(args[1], O_WRONLY | O_CREAT | O_EXCL, 0o600)
            guard fd >= 0 else { throw Updates.Failure("Could not create a new private key.") }
            let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
            try file.write(contentsOf: Data(key.rawRepresentation.base64EncodedString().utf8))
            try file.close()
            try Data((key.publicKey.rawRepresentation.base64EncodedString() + "\n").utf8)
                .write(to: URL(fileURLWithPath: args[2]), options: .atomic)
            return
        }
        guard args.count == 9, args[0] == "sign", let build = Int(args[3]), build > 0,
              let url = URL(string: args[5]), Updates.releaseAsset(url),
              let secret = Data(base64Encoded: try String(contentsOfFile: args[1], encoding: .utf8)
                .trimmingCharacters(in: .whitespacesAndNewlines)) else {
            throw Updates.Failure("Usage: sign-update sign KEY VERSION BUILD ZIP URL MIN_MACOS NOTES OUTPUT")
        }
        let key = try Curve25519.Signing.PrivateKey(rawRepresentation: secret)
        let zip = try Data(contentsOf: URL(fileURLWithPath: args[4]), options: .mappedIfSafe)
        let manifest = UpdateManifest(version: args[2], build: build, url: url,
                                      sha256: Updates.digest(zip), size: zip.count,
                                      minimumSystem: args[6], notes: args[7])
        let encoder = JSONEncoder()
        let payload = try encoder.encode(manifest)
        let data = try encoder.encode(SignedUpdate(payload: payload, signature: key.signature(for: payload)))
        _ = try Updates.verified(data, key: key.publicKey.rawRepresentation)
        try data.write(to: URL(fileURLWithPath: args[8]), options: .atomic)
    }
}
