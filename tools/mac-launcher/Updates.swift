import CryptoKit
import Foundation

struct UpdateManifest: Codable {
    let version: String
    let build: Int
    let url: URL
    let sha256: String
    let size: Int
    let minimumSystem: String
    let notes: String
}

struct SignedUpdate: Codable {
    let payload: Data
    let signature: Data
}

enum Updates {
    static let repository = "alex-stampede/GRAW-Recomp"
    static let latestURL = URL(string: "https://api.github.com/repos/\(repository)/releases/latest")!
    static let keyText = Bundle.main.url(forResource: "update-public-key", withExtension: "txt")
    struct Failure: LocalizedError {
        let message: String
        var errorDescription: String? { message }
        init(_ message: String) { self.message = message }
    }
    private struct Release: Decodable {
        struct Asset: Decodable { let name: String; let browser_download_url: URL }
        let assets: [Asset]
    }

    static func releaseAsset(_ url: URL) -> Bool {
        url.scheme == "https" && url.host == "github.com" &&
            url.path.hasPrefix("/\(repository)/releases/download/")
    }

    static func digest(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    static func verified(_ data: Data, key: Data) throws -> UpdateManifest {
        let signed = try JSONDecoder().decode(SignedUpdate.self, from: data)
        let publicKey = try Curve25519.Signing.PublicKey(rawRepresentation: key)
        guard publicKey.isValidSignature(signed.signature, for: signed.payload) else {
            throw Failure("La firma de la actualización no es válida.")
        }
        let manifest = try JSONDecoder().decode(UpdateManifest.self, from: signed.payload)
        guard releaseAsset(manifest.url), manifest.size > 0, manifest.size <= 512 * 1024 * 1024,
              manifest.build > 0, manifest.sha256.count == 64,
              manifest.sha256.allSatisfy({ $0.isASCII && $0.isHexDigit }) else {
            throw Failure("El manifiesto de la actualización no es válido.")
        }
        return manifest
    }

    private static func fetch(_ url: URL, limit: Int) async throws -> Data? {
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.setValue("GRAW-Recomp-Launcher", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        let code = (response as? HTTPURLResponse)?.statusCode
        if url == latestURL && code == 404 { return nil }
        guard code == 200, data.count <= limit else {
            throw Failure("No se pudo leer la actualización de GitHub.")
        }
        return data
    }

    static func latest() async throws -> UpdateManifest? {
        guard let keyText,
              let key = Data(base64Encoded: try String(contentsOf: keyText, encoding: .utf8)
                  .trimmingCharacters(in: .whitespacesAndNewlines)),
              let bytes = try await fetch(latestURL, limit: 1024 * 1024) else { return nil }
        let release = try JSONDecoder().decode(Release.self, from: bytes)
        guard let asset = release.assets.first(where: { $0.name == "update.json" }) else { return nil }
        guard releaseAsset(asset.browser_download_url),
              let data = try await fetch(asset.browser_download_url, limit: 128 * 1024) else {
            throw Failure("No se pudo descargar el manifiesto firmado.")
        }
        return try verified(data, key: key)
    }

    static func stage(_ update: UpdateManifest) async throws -> URL {
        let fm = FileManager.default
        let folder = fm.temporaryDirectory.appendingPathComponent("GRAW-Update-\(UUID().uuidString)")
        try fm.createDirectory(at: folder, withIntermediateDirectories: false)
        do {
            let request = URLRequest(url: update.url, timeoutInterval: 120)
            let (download, response) = try await URLSession.shared.download(for: request)
            defer { try? fm.removeItem(at: download) }
            guard (response as? HTTPURLResponse)?.statusCode == 200,
                  try download.resourceValues(forKeys: [.fileSizeKey]).fileSize == update.size,
                  digest(try Data(contentsOf: download, options: .mappedIfSafe)) == update.sha256 else {
                throw Failure("El archivo descargado no coincide con la publicación firmada.")
            }
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
            process.arguments = ["-x", "-k", download.path, folder.path]
            try process.run()
            process.waitUntilExit()
            let app = folder.appendingPathComponent("GRAW Recomp.app")
            guard process.terminationStatus == 0, let bundle = Bundle(url: app),
                  bundle.bundleIdentifier == Bundle.main.bundleIdentifier,
                  bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String == String(update.build) else {
                throw Failure("La app descargada no corresponde a esta actualización.")
            }
            return app
        } catch {
            try? fm.removeItem(at: folder)
            throw error
        }
    }
}
