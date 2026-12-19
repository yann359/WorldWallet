#if !WW_RESCUE
import Foundation
import CryptoKit
import CommonCrypto
import Security

enum BackupCodec {
    // WWEX v1: header, salt(16), AES.GCM combined(nonce, ciphertext, tag).
    // The authenticated header fixes the KDF and its cost. No file-controlled iteration count.
    static let header = Data("WWEX0001".utf8)
    static let local = Data("WWLC0001".utf8)
    static let limit = 64 * 1024 * 1024

    static func encode(_ archive: LedgerArchive) throws -> Data {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        let body = try encoder.encode(archive)
        guard body.count < limit - 128 else { throw BackupError.size }
        return local + Data(SHA256.hash(data: body)) + body
    }

    static func decode(_ data: Data) throws -> LedgerArchive {
        guard data.count <= limit, data.count > 40, data.starts(with: local) else { throw BackupError.version }
        let body = data.dropFirst(40)
        guard data.dropFirst(8).prefix(32).elementsEqual(SHA256.hash(data: body)) else { throw BackupError.invalid }
        let value = try PropertyListDecoder().decode(LedgerArchive.self, from: Data(body))
        try value.validate()
        return value
    }

    private static func key(_ phrase: String, salt: Data) throws -> SymmetricKey {
        guard !phrase.isEmpty, phrase.utf8.count <= 1024, salt.count == 16 else { throw BackupError.password }
        var bytes = [UInt8](repeating: 0, count: 32)
        defer { _ = bytes.withUnsafeMutableBytes { $0.initializeMemory(as: UInt8.self, repeating: 0) } }
        let status = phrase.withCString { pointer in
            salt.withUnsafeBytes { raw in
                CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), pointer, phrase.utf8.count,
                                     raw.bindMemory(to: UInt8.self).baseAddress!, 16,
                                     CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), 600_000, &bytes, 32)
            }
        }
        guard status == kCCSuccess else { throw BackupError.password }
        return SymmetricKey(data: bytes)
    }

    static func seal(_ archive: LedgerArchive, phrase: String) throws -> Data {
        var salt = [UInt8](repeating: 0, count: 16)
        guard phrase.count >= 12, SecRandomCopyBytes(kSecRandomDefault, 16, &salt) == errSecSuccess
        else { throw BackupError.password }
        let prefix = header + Data(salt)
        let secret = try key(phrase, salt: Data(salt))
        guard let box = try AES.GCM.seal(encode(archive), using: secret, authenticating: prefix).combined
        else { throw BackupError.invalid }
        return prefix + box
    }

    static func open(_ data: Data, phrase: String) throws -> LedgerArchive {
        guard data.count <= limit, data.count > 52, data.starts(with: header) else { throw BackupError.version }
        let secret = try key(phrase, salt: Data(data.dropFirst(8).prefix(16)))
        let plain: Data
        do {
            plain = try AES.GCM.open(AES.GCM.SealedBox(combined: data.dropFirst(24)),
                                     using: secret, authenticating: data.prefix(24))
        } catch { throw BackupError.password }
        return try decode(plain)
    }

    static func read(_ url: URL) throws -> Data {
        let values = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey, .isSymbolicLinkKey])
        guard values.isRegularFile == true, values.isSymbolicLink != true,
              let count = values.fileSize, count > 0, count <= limit else { throw BackupError.size }
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        guard let data = try file.read(upToCount: count + 1), data.count == count else { throw BackupError.invalid }
        return data
    }

    static func imported(_ url: URL) throws -> Data {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        var result: Result<Data, Error>?
        var error: NSError?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &error) { file in
            result = Result { try read(file) }
        }
        if let error { throw error }
        guard let data = try result?.get(), data.starts(with: header), data.count > 52 else { throw BackupError.version }
        return data
    }

    static func export(_ archive: LedgerArchive, phrase: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("WorldWallet-\(UUID().uuidString).worldwallet")
        let data = try seal(archive, phrase: phrase)
        try data.write(to: url, options: [.withoutOverwriting, .completeFileProtection])
        guard try open(read(url), phrase: phrase) == archive else { throw BackupError.invalid }
        return url
    }
}

struct BackupFiles: Sendable {
    struct Item: Identifiable, Sendable {
        let id: URL
        let date: Date
        let bytes: Int
        var protected: Bool { id.lastPathComponent.hasPrefix("safe-") }
    }
    let directory: URL
    init(support: URL) { directory = support.appendingPathComponent("WorldWallet-Backups", isDirectory: true) }

    func prepare() throws {
        let fm = FileManager.default
        try fm.createDirectory(at: directory, withIntermediateDirectories: true,
                               attributes: [.protectionKey: FileProtectionType.complete])
        guard try fm.attributesOfItem(atPath: directory.path)[.type] as? FileAttributeType == .typeDirectory
        else { throw BackupError.invalid }
        var folder = directory
        var attributes = URLResourceValues()
        attributes.isExcludedFromBackup = true
        try folder.setResourceValues(attributes)
    }

    func list() throws -> [Item] {
        try prepare()
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey, .contentModificationDateKey]
        return try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: Array(keys))
            .filter { $0.pathExtension == "wwlocal" }
            .map { file in
                let values = try file.resourceValues(forKeys: keys)
                guard values.isRegularFile == true, values.isSymbolicLink != true,
                      let bytes = values.fileSize, let date = values.contentModificationDate else { throw BackupError.invalid }
                return Item(id: file, date: date, bytes: bytes)
            }.sorted { $0.date > $1.date }
    }

    func delete(_ item: Item) throws {
        guard try list().contains(where: { $0.id == item.id }) else { throw BackupError.invalid }
        try FileManager.default.removeItem(at: item.id)
    }

    static func checkSpace(_ bytes: Int, available: Int64?) throws {
        if let available, available < Int64(bytes) + 2_097_152 { throw BackupError.space }
    }

    @discardableResult
    func save(_ value: LedgerArchive, safety: Bool, keep: Int = 30) throws -> URL {
        try prepare()
        let data = try BackupCodec.encode(value)
        try Self.checkSpace(data.count, available: directory.resourceValues(forKeys: [.volumeAvailableCapacityKey])
            .volumeAvailableCapacity.map(Int64.init))
        let id = UUID().uuidString
        let file = directory.appendingPathComponent((safety ? "safe-" : "copy-") + id + ".wwlocal")
        let staged = directory.appendingPathComponent(id + ".partial")
        defer { try? FileManager.default.removeItem(at: staged) }
        try data.write(to: staged, options: [.withoutOverwriting, .completeFileProtection])
        let handle = try FileHandle(forWritingTo: staged)
        try handle.synchronize()
        try handle.close()
        guard try BackupCodec.decode(BackupCodec.read(staged)) == value else { throw BackupError.invalid }
        try Task.checkCancellation()
        try FileManager.default.moveItem(at: staged, to: file)
        // Never rotate on a safety copy, an empty history, a clock reversal or a failed read.
        if !safety, let copies = try? list().filter({ !$0.protected }),
           copies.first?.id == file {
            // A wallet-only ledger must never displace the last transaction history.
            var preserve: URL?
            if value.entries.isEmpty {
                for old in copies.dropFirst() {
                    guard let prior = try? BackupCodec.decode(BackupCodec.read(old.id)) else { return file }
                    if !prior.entries.isEmpty { preserve = old.id; break }
                }
            }
            for old in copies.dropFirst(max(1, keep)) where old.id != preserve {
                try? FileManager.default.removeItem(at: old.id)
            }
        }
        return file
    }
}
#endif
