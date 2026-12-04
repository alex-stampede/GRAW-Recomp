import CryptoKit
import Foundation

enum DiscMedia {
    static let hashes = [
        "default.xex": "295ac4ded72c95bb86e9d9441828bb5b193f863afb5a20a993275e01144cdb83",
        "Yeti_Final_Xenon.exe": "32735d0908bd45e965d427de6d1be2f995cb9ef44f6633b5ee7df5f34dbaadfb",
        "GR3Xenon_Release.exe": "4d8a0abb93f3867df53e229a54f55435a57b403f65781d5737237ff8c36c023a"
    ]
    static let support = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/GRAW Recomp/Metal RC1")

    struct Failure: LocalizedError {
        let errorDescription: String?
        init(_ detail: String) { errorDescription = detail }
    }

    static func verifyFolder(_ root: URL) throws {
        for (name, expected) in hashes {
            let data = try Data(contentsOf: root.appendingPathComponent(name), options: .mappedIfSafe)
            guard digest(data) == expected else { throw Failure("Edición incompatible: \(name).") }
        }
        for name in ["Yeti.big", "data", "video", "Language", "Sound_Bin"] {
            guard FileManager.default.fileExists(atPath: root.appendingPathComponent(name).path) else {
                throw Failure("La carpeta del disco está incompleta: falta \(name).")
            }
        }
    }

    private static func digest(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }

    struct Entry {
        let path: String
        let offset: UInt64
        let size: Int
    }

    final class ISO {
        private let file: FileHandle
        private let size: UInt64
        private var base: UInt64 = 0
        private var seenDirectories = Set<UInt64>()
        private var paths = Set<String>()
        private(set) var entries: [Entry] = []

        init(_ url: URL) throws {
            file = try FileHandle(forReadingFrom: url)
            size = try file.seekToEnd()
            let signature = Data("MICROSOFT*XBOX*MEDIA".utf8)
            var root: Data?
            for candidate: UInt64 in [0, 0xFD90000, 0x2080000, 0x18300000] {
                if let header = try? read(candidate + 65536, 28), header.prefix(20) == signature {
                    base = candidate
                    root = header
                    break
                }
            }
            guard let root else { throw Failure("La ISO no contiene una partición de Xbox 360 compatible.") }
            try walk(sector: int(root, 20, 4), length: int(root, 24, 4), components: [])
        }

        private func int(_ bytes: Data, _ offset: Int, _ count: Int) -> Int {
            (0..<count).reduce(0) { $0 | (Int(bytes[offset + $1]) << (8 * $1)) }
        }

        private func read(_ offset: UInt64, _ count: Int) throws -> Data {
            guard offset <= size, UInt64(count) <= size - offset else {
                throw Failure("La imagen está truncada.")
            }
            try file.seek(toOffset: offset)
            let bytes = try file.read(upToCount: count) ?? Data()
            guard bytes.count == count else { throw Failure("No se pudo leer la ISO completa.") }
            return bytes
        }

        private func walk(sector: Int, length: Int, components: [String]) throws {
            let offset = base + UInt64(sector) * 2048
            guard length > 0, length <= 16 * 1024 * 1024, components.count < 48,
                  seenDirectories.insert(offset).inserted else {
                throw Failure("La tabla de archivos de la ISO es inválida.")
            }
            let table = try read(offset, length)
            var pending = [0]
            var seen = Set<Int>()
            while let pos = pending.popLast() {
                guard pos >= 0, pos + 14 <= table.count, seen.insert(pos).inserted else {
                    throw Failure("La tabla de archivos de la ISO es inválida.")
                }
                let left = int(table, pos, 2), right = int(table, pos + 2, 2)
                if left == 0xFFFF { continue }
                let nameSize = Int(table[pos + 13])
                guard nameSize > 0, pos + 14 + nameSize <= table.count,
                      let name = String(data: table[(pos + 14)..<(pos + 14 + nameSize)], encoding: .isoLatin1),
                      !name.contains("/"), !name.contains("\\"), !name.contains(":"), !name.contains("\0"),
                      name != ".", name != ".." else { throw Failure("La ISO contiene una ruta inválida.") }
                let full = components + [name]
                let path = full.joined(separator: "/")
                guard paths.count < 100_000, paths.insert(path.lowercased()).inserted else {
                    throw Failure("La ISO contiene rutas duplicadas o demasiados archivos.")
                }
                let start = int(table, pos + 4, 4), count = int(table, pos + 8, 4)
                if table[pos + 12] & 0x10 != 0 {
                    if count > 0 { try walk(sector: start, length: count, components: full) }
                } else {
                    let startByte = base + UInt64(start) * 2048
                    guard startByte <= size, UInt64(count) <= size - startByte else {
                        throw Failure("La imagen está truncada.")
                    }
                    entries.append(Entry(path: path, offset: startByte, size: count))
                }
                if left != 0 { pending.append(left * 4) }
                if right != 0 { pending.append(right * 4) }
            }
        }

        func verify() throws {
            for (name, expected) in hashes {
                guard let entry = entries.first(where: { $0.path.caseInsensitiveCompare(name) == .orderedSame }),
                      entry.size <= 16 * 1024 * 1024,
                      digest(try read(entry.offset, entry.size)) == expected else {
                    throw Failure("Usa la edición USA/Europa compatible de GRAW (555307D5). No coincide \(name).")
                }
            }
        }

        func extract(to root: URL, progress: (Double) -> Void) throws {
            let fm = FileManager.default
            let files = entries.filter { !$0.path.hasPrefix("$SystemUpdate/") }
            let total = files.reduce(UInt64(0)) { $0 + UInt64($1.size) }
            var completed: UInt64 = 0
            for entry in files {
                let url = root.appendingPathComponent(entry.path)
                try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                guard fm.createFile(atPath: url.path, contents: nil) else {
                    throw Failure("No se pudo crear \(entry.path).")
                }
                let output = try FileHandle(forWritingTo: url)
                defer { try? output.close() }
                var written = 0
                while written < entry.size {
                    let count = min(4 * 1024 * 1024, entry.size - written)
                    let data = try read(entry.offset + UInt64(written), count)
                    try output.write(contentsOf: data)
                    written += count
                    completed += UInt64(count)
                    progress(Double(completed) / Double(max(1, total)))
                }
            }
        }
    }

    static func prepare(_ url: URL, progress: (Double) -> Void) throws -> URL {
        if try url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true {
            try verifyFolder(url)
            return url
        }
        let iso = try ISO(url)
        try iso.verify()
        let parent = url.deletingLastPathComponent()
        if (try? verifyFolder(parent)) != nil { return parent }
        let fm = FileManager.default
        let prepared = support.appendingPathComponent("Disc 555307D5")
        if (try? verifyFolder(prepared)) != nil { return prepared }
        if fm.fileExists(atPath: prepared.path) {
            throw Failure("Ya existe una carpeta incompleta en \(prepared.path). Elige otra carpeta extraída o aparta esa instalación.")
        }
        let stage = support.appendingPathComponent(".disc-\(UUID().uuidString)")
        try fm.createDirectory(at: stage, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: stage) }
        try iso.extract(to: stage, progress: progress)
        try verifyFolder(stage)
        try fm.moveItem(at: stage, to: prepared)
        return prepared
    }
}
