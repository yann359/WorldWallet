import Foundation
import SwiftData
#if WW_RESCUE
import CryptoKit
import SQLite3
#endif

enum WalletSchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { .init(1, 0, 0) }
    static var models: [any PersistentModel.Type] {
        [Wallet.self, Transaction.self, TransactionCategory.self, AppSettings.self,
         ExchangeRate.self, ExchangeRateSnapshot.self]
    }
}

enum WalletSchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version { .init(2, 0, 0) }
    static var models: [any PersistentModel.Type] {
        WalletSchemaV1.models + [InvestmentPlan.self, InvestmentOccurrence.self, TransferReceipt.self,
                                 StoredFeeRule.self, CalculationRecord.self, WalletClassification.self]
    }
}

enum WalletSchemaV3: VersionedSchema {
    static var versionIdentifier: Schema.Version { .init(3, 0, 0) }
    static var models: [any PersistentModel.Type] { WalletSchemaV2.models + [EntryProvenance.self] }
}

enum WalletMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [WalletSchemaV1.self, WalletSchemaV2.self, WalletSchemaV3.self] }
    static var stages: [MigrationStage] { [.lightweight(fromVersion: WalletSchemaV1.self, toVersion: WalletSchemaV2.self),
        .lightweight(fromVersion: WalletSchemaV2.self, toVersion: WalletSchemaV3.self)] }
}

enum LocalStore {
    static func requireLocation(_ configured: URL, support: URL) throws {
        // Compare the configured path even when the other container has a store.
        guard configured.deletingLastPathComponent().resolvingSymlinksInPath().path ==
                support.resolvingSymlinksInPath().path, configured.lastPathComponent == "default.store" else {
            throw StartupIssue(.files, .access, codes: ["location"])
        }
    }

    static func checkLocation(_ url: URL) throws {
        let support = try StartupIssue.checking(.directory) {
            try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                        appropriateFor: nil, create: false)
        }
        try requireLocation(url, support: support)
    }

    #if !WW_RESCUE
    // A selection is published only after an explicit foreground confirmation
    // and a successful first save. Never use the automatic group URL here.
    struct PrivateLedger {
        let support: URL
        let defaults: UserDefaults
        private let key = "WorldWallet.privateLedgerSelected"
        init(support: URL, defaults: UserDefaults) {
            self.support = support
            self.defaults = defaults
        }

        private var marker: URL { support.appendingPathComponent("WorldWallet.active") }
        func store(_ id: UUID) -> URL {
            support.appendingPathComponent("WorldWallet-" + id.uuidString, isDirectory: true)
                .appendingPathComponent("ledger.store")
        }

        // Restores have a separate selector. Even a broken v0.6.2 marker is preserved.
        struct Selection: Codable {
            let id: UUID
            let preferred: UUID?
        }
        var restoredMarker: URL { support.appendingPathComponent("WorldWallet.restored") }
        func restored() throws -> Selection? {
            do {
                let a = try FileManager.default.attributesOfItem(atPath: restoredMarker.path)
                guard a[.type] as? FileAttributeType == .typeRegular,
                      let bytes = a[.size] as? NSNumber, bytes.intValue < 512 else { throw BackupError.invalid }
                return try JSONDecoder().decode(Selection.self, from: Data(contentsOf: restoredMarker))
            } catch let error as CocoaError where error.code == .fileNoSuchFile || error.code == .fileReadNoSuchFile {
                guard !defaults.bool(forKey: "WorldWallet.hasRestore") else { throw StartupIssue(.files, .incomplete) }
                return nil
            }
        }

        @MainActor func applyPreference(_ selection: Selection) {
            let applied = "WorldWallet.appliedRestore"
            if defaults.string(forKey: applied) != selection.id.uuidString {
                defaults.set(selection.preferred?.uuidString, forKey: QuickLedger.preferenceKey)
                defaults.set(selection.id.uuidString, forKey: applied)
            }
            defaults.set(true, forKey: "WorldWallet.hasRestore")
        }

        func selected() throws -> URL? {
            if let selection = try restored() {
                let url = store(selection.id)
                guard try FileManager.default.attributesOfItem(atPath: url.deletingLastPathComponent().path)[.type]
                    as? FileAttributeType == .typeDirectory else { throw StartupIssue(.files, .incomplete) }
                try LocalStore.checkFiles(at: url, expected: true)
                return url
            }
            let missing = StartupIssue(.files, .incomplete, codes: ["selection"])
            let fm = FileManager.default
            let attributes: [FileAttributeKey: Any]
            do { attributes = try fm.attributesOfItem(atPath: marker.path) }
            catch let error as CocoaError where error.code == .fileNoSuchFile || error.code == .fileReadNoSuchFile {
                guard !defaults.bool(forKey: key) else { throw missing }
                return nil
            }
            guard attributes[.type] as? FileAttributeType == .typeRegular,
                  (attributes[.size] as? NSNumber)?.intValue == 36,
                  let id = UUID(uuidString: try String(contentsOf: marker, encoding: .utf8)) else { throw missing }
            let url = store(id)
            let directory = try fm.attributesOfItem(atPath: url.deletingLastPathComponent().path)
            guard directory[.type] as? FileAttributeType == .typeDirectory else { throw missing }
            try LocalStore.checkFiles(at: url, expected: true)
            return url
        }

        @MainActor func create() throws -> LedgerViewModel {
            guard try selected() == nil else { throw StartupIssue(.files, .incomplete, codes: ["selected"]) }
            let id = UUID()
            let url = store(id)
            let fm = FileManager.default
            try fm.createDirectory(at: support, withIntermediateDirectories: true)
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: false)
            let container = try LocalStore.open(at: url)
            let model = try LedgerViewModel(context: container.mainContext)
            try LocalStore.checkFiles(at: url, expected: true)
            // A competing process cannot replace an existing selection.
            try Data(id.uuidString.utf8).write(to: marker, options: .withoutOverwriting)
            defaults.set(true, forKey: key)
            return model
        }
    }

    #if DEBUG && targetEnvironment(simulator)
    static var testPrivateID: UUID? {
        ProcessInfo.processInfo.environment["WW_TEST_PRIVATE_LEDGER"].flatMap(UUID.init(uuidString:))
    }
    #endif

    @MainActor static func privateLedger() throws -> PrivateLedger {
        let support = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                  appropriateFor: nil, create: false)
        #if DEBUG && targetEnvironment(simulator)
        if let id = testPrivateID, let defaults = UserDefaults(suiteName: id.uuidString) {
            return PrivateLedger(support: support.appendingPathComponent(id.uuidString), defaults: defaults)
        }
        #endif
        return PrivateLedger(support: support, defaults: .standard)
    }
    #endif

    @MainActor static func open(inMemory: Bool = false, at url: URL? = nil) throws -> ModelContainer {
        let production = !inMemory && url == nil
        #if WW_RESCUE
        guard !production else { throw StartupIssue(.protection, .reviewOnly) }
        #else
        if production {
            #if DEBUG && targetEnvironment(simulator)
            if testPrivateID != nil, ProcessInfo.processInfo.arguments.contains("-WWUnavailableFixture"),
               try privateLedger().restored() == nil { throw StartupIssue(.files, .incomplete) }
            #endif
            if let chosen = try StartupIssue.checking(.files, { try privateLedger().selected() }) {
                let store = try open(at: chosen)
                let choice = try privateLedger()
                if let selected = try choice.restored() { choice.applyPreference(selected) }
                return store
            }
            #if DEBUG && targetEnvironment(simulator)
            if testPrivateID != nil { throw StartupIssue(.files, .access, codes: ["location"]) }
            #endif
        }
        #endif
        let schema = Schema(versionedSchema: WalletSchemaV3.self)
        let config = url.map { ModelConfiguration(schema: schema, url: $0, cloudKitDatabase: .none) } ?? ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory, cloudKitDatabase: .none)
        let marker = "WorldWallet.hasLocalStore"
        if !config.isStoredInMemoryOnly {
            if production { try checkLocation(config.url) }
            let expected = production && (UserDefaults.standard.bool(forKey: marker) || QuickLedger.preferredWallet != nil)
            let exists = try StartupIssue.checking(.files) { try checkFiles(at: config.url, expected: expected) }
            if production && exists {
                UserDefaults.standard.set(true, forKey: marker)
                #if !WW_RESCUE
                try StartupIssue.checking(.container) {
                    try BackupMigration.protect(config.url, files: BackupFiles(support: config.url.deletingLastPathComponent()))
                }
                #endif
            }
            try StartupIssue.checking(.directory) {
                try FileManager.default.createDirectory(at: config.url.deletingLastPathComponent(),
                                                        withIntermediateDirectories: true)
            }
        }
        let container = try StartupIssue.checking(.container) {
            try ModelContainer(for: schema, migrationPlan: WalletMigrationPlan.self, configurations: [config])
        }
        if production { UserDefaults.standard.set(true, forKey: marker) }
        return container
    }

    // Metadata only. A permission error must never be interpreted as a first install.
    @discardableResult static func checkFiles(at url: URL, expected: Bool) throws -> Bool {
        func attributes(_ path: String) throws -> [FileAttributeKey: Any]? {
            do { return try FileManager.default.attributesOfItem(atPath: path) }
            catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
                return nil
            }
        }
        let main = try attributes(url.path)
        for suffix in ["-wal", "-shm", "-journal"] {
            if let companion = try attributes(url.path + suffix) {
                guard main != nil, companion[.type] as? FileAttributeType == .typeRegular else {
                    throw StartupIssue(.files, .incomplete, codes: ["sidecar"])
                }
            }
        }
        guard let main else {
            guard !expected else { throw StartupIssue(.files, .incomplete, codes: ["missing"]) }
            return false
        }
        guard main[.type] as? FileAttributeType == .typeRegular,
              let size = main[.size] as? NSNumber, size.int64Value > 0 else {
            throw StartupIssue(.files, .incomplete, codes: ["main"])
        }
        return true
    }
}

#if WW_RESCUE
// This target never opens the live store with SQLite or SwiftData. No app,
// intent or background writer is enabled. The working directory is disposable.
extension LocalStore {
    @MainActor static func reviewSource() throws -> URL {
        let schema = Schema(versionedSchema: WalletSchemaV3.self)
        let url = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false, cloudKitDatabase: .none).url
        // Use exactly the automatic URL resolved by the installed v0.6.1
        // configuration. No hard-coded group ID, directory search or fallback.
        let support = try StartupIssue.checking(.directory) {
            try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                        appropriateFor: nil, create: false)
        }
        return try StartupIssue.checking(.files) {
            try validateReviewSource(url, support: support)
        }
    }

    static func validateReviewSource(_ resolved: URL, support: URL) throws -> URL {
        guard resolved.isFileURL, resolved.lastPathComponent == "default.store" else {
            throw StartupIssue(.files, .access, codes: ["location"])
        }
        let local = support.appendingPathComponent("default.store")
        if resolved.resolvingSymlinksInPath() != local.resolvingSymlinksInPath() {
            // Only the isolated reader can inspect an existing automatic group
            // store. Stop if a competing private store or any of its logs exist.
            guard try !checkFiles(at: local, expected: false) else {
                throw StartupIssue(.files, .incomplete, codes: ["ambiguous"])
            }
        }
        try checkFiles(at: resolved, expected: true)
        return resolved
    }

    static func checkedCopy(of source: URL) throws -> URL {
        try StartupIssue.checking(.files) {
            let fm = FileManager.default
            let names = ["", "-wal", "-shm", "-journal"]
            func members() throws -> [String] {
                try checkFiles(at: source, expected: true)
                let files = try fm.contentsOfDirectory(atPath: source.deletingLastPathComponent().path)
                return names.filter { files.contains(source.lastPathComponent + $0) }
            }
            let group = try members()
            guard group.contains(""), !group.contains("-journal") else {
                throw StartupIssue(.files, .incomplete, codes: ["group"])
            }
            let directory = fm.temporaryDirectory.appendingPathComponent("WW-Review-" + UUID().uuidString)
            try fm.createDirectory(at: directory, withIntermediateDirectories: false,
                                   attributes: [.protectionKey: FileProtectionType.complete])
            let target = directory.appendingPathComponent(source.lastPathComponent)
            func fingerprint(_ url: URL, copyingTo copy: URL? = nil) throws -> SHA256.Digest {
                let input = try FileHandle(forReadingFrom: url)
                defer { try? input.close() }
                var output: FileHandle?
                if let copy {
                    try Data().write(to: copy, options: [.withoutOverwriting, .completeFileProtection])
                    output = try FileHandle(forWritingTo: copy)
                }
                defer { try? output?.close() }
                var hash = SHA256()
                while let chunk = try input.read(upToCount: 256 * 1024), !chunk.isEmpty {
                    try Task.checkCancellation()
                    hash.update(data: chunk)
                    try output?.write(contentsOf: chunk)
                }
                try output?.synchronize()
                return hash.finalize()
            }
            var hashes: [String: SHA256.Digest] = [:]
            for suffix in group {
                hashes[suffix] = try fingerprint(URL(fileURLWithPath: source.path + suffix),
                                                 copyingTo: URL(fileURLWithPath: target.path + suffix))
            }
            for suffix in group {
                guard try fingerprint(URL(fileURLWithPath: source.path + suffix)) == hashes[suffix],
                      try fingerprint(URL(fileURLWithPath: target.path + suffix)) == hashes[suffix] else {
                    throw StartupIssue(.files, .busy, codes: ["changed"])
                }
            }
            guard try members() == group else { throw StartupIssue(.files, .busy, codes: ["group"]) }
            if group.contains("-wal") { try checkWAL(URL(fileURLWithPath: target.path + "-wal")) }
            try verifySQLite(target)
            return target
        }
    }

    // SQLite can silently ignore a partial or invalid WAL tail. Fail closed,
    // including recycled tails, rather than present a possibly stale balance.
    private static func checkWAL(_ url: URL) throws {
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        let failure = StartupIssue(.files, .incomplete, codes: ["wal"])
        guard let header = try file.read(upToCount: 32), !header.isEmpty else { return }
        guard header.count == 32 else { throw failure }
        func word(_ bytes: Data, _ offset: Int) -> UInt32 {
            bytes.withUnsafeBytes { UInt32(bigEndian: $0.loadUnaligned(fromByteOffset: offset, as: UInt32.self)) }
        }
        let magic = word(header, 0), page = Int(word(header, 8))
        guard [0x377f0682, 0x377f0683].contains(magic), word(header, 4) == 3007000,
              (512...65536).contains(page), page.nonzeroBitCount == 1 else { throw failure }
        var a: UInt32 = 0, b: UInt32 = 0
        func sum(_ bytes: Data, _ range: Range<Int>) {
            bytes.withUnsafeBytes { raw in
                for i in stride(from: range.lowerBound, to: range.upperBound, by: 8) {
                    let x = raw.loadUnaligned(fromByteOffset: i, as: UInt32.self)
                    let y = raw.loadUnaligned(fromByteOffset: i+4, as: UInt32.self)
                    a = a &+ (magic == 0x377f0682 ? x.littleEndian : x.bigEndian) &+ b
                    b = b &+ (magic == 0x377f0682 ? y.littleEndian : y.bigEndian) &+ a
                }
            }
        }
        sum(header, 0..<24)
        guard a == word(header, 24), b == word(header, 28) else { throw failure }
        var committed = false
        while let frame = try file.read(upToCount: page + 24), !frame.isEmpty {
            try Task.checkCancellation()
            guard frame.count == page + 24, frame[8..<16] == header[16..<24],
                  word(frame, 0) != 0 else { throw failure }
            sum(frame, 0..<8)
            sum(frame, 24..<frame.count)
            guard a == word(frame, 16), b == word(frame, 20) else { throw failure }
            committed = word(frame, 4) != 0
        }
        guard committed else { throw failure }
    }

    private static func verifySQLite(_ copy: URL) throws {
        var db: OpaquePointer?
        let code = sqlite3_open_v2(copy.path, &db, SQLITE_OPEN_READONLY, nil)
        defer { sqlite3_close(db) }
        func failure() -> StartupIssue {
            StartupIssue.classify(NSError(domain: "NSSQLiteErrorDomain", code: Int(sqlite3_errcode(db))), at: .container)
        }
        guard code == SQLITE_OK else { throw failure() }
        // An unrelated SwiftData app can have the same default filename in
        // a shared container. Check schema names before opening managed rows.
        let tables = """
            SELECT count(*) FROM sqlite_master WHERE type='table' AND upper(name) IN (
            'Z_METADATA','Z_PRIMARYKEY','ZWALLET','ZTRANSACTION','ZTRANSACTIONCATEGORY',
            'ZAPPSETTINGS','ZEXCHANGERATE','ZEXCHANGERATESNAPSHOT','ZINVESTMENTPLAN',
            'ZINVESTMENTOCCURRENCE','ZTRANSFERRECEIPT','ZSTOREDFEERULE','ZCALCULATIONRECORD',
            'ZWALLETCLASSIFICATION','ZENTRYPROVENANCE')
            """
        var schema: OpaquePointer?
        defer { sqlite3_finalize(schema) }
        guard sqlite3_prepare_v2(db, tables, -1, &schema, nil) == SQLITE_OK,
              sqlite3_step(schema) == SQLITE_ROW else { throw failure() }
        guard sqlite3_column_int(schema, 0) == 15 else {
            throw StartupIssue(.container, .migration, codes: ["schema"])
        }
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(db, "PRAGMA integrity_check(1)", -1, &statement, nil) == SQLITE_OK,
              sqlite3_step(statement) == SQLITE_ROW else { throw failure() }
        guard let result = sqlite3_column_text(statement, 0), String(cString: result) == "ok" else {
            throw StartupIssue(.container, .integrity, codes: ["check"])
        }
    }

    @MainActor static func reviewCopy(_ copy: URL) throws -> LedgerReview {
        let schema = Schema(versionedSchema: WalletSchemaV3.self)
        let config = ModelConfiguration(schema: schema, url: copy, allowsSave: false, cloudKitDatabase: .none)
        let store = try StartupIssue.checking(.container) {
            try ModelContainer(for: schema, configurations: [config])
        }
        let context = store.mainContext
        context.autosaveEnabled = false
        guard try StartupIssue.checking(.settings, { try context.fetchCount(FetchDescriptor<AppSettings>()) }) == 1 else {
            throw StartupIssue(.settings, .incomplete)
        }
        var preview: LedgerReview?
        do {
            let model = try LedgerViewModel(context: context, onReview: { preview = $0 })
            preview = LedgerReview(model)
        } catch let issue as StartupIssue {
            guard preview != nil else { throw issue }
            issue.log()
        }
        guard !context.hasChanges, let preview else { throw StartupIssue(.ledger, .incomplete) }
        return preview
    }
}
#endif
