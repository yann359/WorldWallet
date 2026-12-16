import Foundation
import SwiftData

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
    @MainActor static func open(inMemory: Bool = false, at url: URL? = nil) throws -> ModelContainer {
        let schema = Schema(versionedSchema: WalletSchemaV3.self)
        let config = url.map { ModelConfiguration(schema: schema, url: $0, cloudKitDatabase: .none) } ?? ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory, cloudKitDatabase: .none)
        let production = !inMemory && url == nil
        let marker = "WorldWallet.hasLocalStore"
        if !config.isStoredInMemoryOnly {
            let expected = production && (UserDefaults.standard.bool(forKey: marker) || QuickLedger.preferredWallet != nil)
            let exists = try StartupIssue.checking(.files) { try checkFiles(at: config.url, expected: expected) }
            if production && exists { UserDefaults.standard.set(true, forKey: marker) }
            if production && !exists {
                // Automatic group resolution may change after third-party signing.
                // Do not create a new store in a different container.
                let support = try StartupIssue.checking(.directory) {
                    try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                appropriateFor: nil, create: false)
                }
                guard config.url.resolvingSymlinksInPath().path ==
                        support.appendingPathComponent("default.store").resolvingSymlinksInPath().path else {
                    throw StartupIssue(.files, .access, codes: ["location"])
                }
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
