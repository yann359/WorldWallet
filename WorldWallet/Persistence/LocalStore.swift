import Foundation
import SwiftData

enum WalletSchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { .init(1, 0, 0) }
    static var models: [any PersistentModel.Type] {
        [Wallet.self, Transaction.self, TransactionCategory.self, AppSettings.self,
         ExchangeRate.self, ExchangeRateSnapshot.self]
    }
}

enum WalletMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [WalletSchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}

enum LocalStore {
    @MainActor static func open(inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema(versionedSchema: WalletSchemaV1.self)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory, cloudKitDatabase: .none)
        if !inMemory {
            try FileManager.default.createDirectory(at: config.url.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
        }
        return try ModelContainer(for: schema, migrationPlan: WalletMigrationPlan.self, configurations: [config])
    }
}
