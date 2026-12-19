#if !WW_RESCUE
import Foundation
import SQLite3
import SwiftData
import UIKit

// The only stores that can predate V3 are at the verified legacy location.
// Work on a transactionally consistent SQLite online backup before allowing
// the normal migration plan to touch the original. Never copy a live main file.
enum BackupMigration {
    @MainActor static func protect(_ source: URL, files: BackupFiles) throws {
        var db: OpaquePointer?
        defer { sqlite3_close(db) }
        let failure = StartupIssue(.container, .migration)
        guard sqlite3_open_v2(source.path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else { throw failure }
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        let sql = "SELECT upper(name) FROM sqlite_master WHERE type='table'"
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else { throw failure }
        var tables = Set<String>()
        while true {
            let code = sqlite3_step(statement)
            if code == SQLITE_DONE { break }
            guard code == SQLITE_ROW, let name = sqlite3_column_text(statement, 0) else { throw failure }
            tables.insert(String(cString: name))
        }
        if tables.contains("ZENTRYPROVENANCE") { return }
        guard tables.isSuperset(of: ["ZWALLET", "ZTRANSACTION", "ZAPPSETTINGS", "Z_METADATA"]) else { throw failure }
        let version = tables.contains("ZINVESTMENTPLAN") ? 2 : 1
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false,
                                                attributes: [.protectionKey: FileProtectionType.complete])
        let copy = folder.appendingPathComponent("migration.store")
        var output: OpaquePointer?
        do {
            defer { sqlite3_close(output) }
            guard sqlite3_open_v2(copy.path, &output, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, nil) == SQLITE_OK,
                  let job = sqlite3_backup_init(output, "main", db, "main") else { throw failure }
            let result = sqlite3_backup_step(job, -1)
            guard sqlite3_backup_finish(job) == SQLITE_OK, result == SQLITE_DONE else { throw failure }
        }
        let container = try LocalStore.open(at: copy)
        let model = try LedgerViewModel(context: container.mainContext)
        guard model.hasBackupContent else { return }
        let archive = try LedgerArchive(model.context, preferred: QuickLedger.preferredWallet, model: version)
        guard model.balances.byAccount == archive.balances else { throw BackupError.invalid }
        try files.save(archive, safety: true)
    }
}

extension LocalStore.PrivateLedger {
    // No production path is accepted from the file. A failed attempt leaves
    // at most an unselected UUID directory, never a partially restored ledger.
    @MainActor func stage(_ archive: LedgerArchive) async throws -> Selection {
        let id = UUID()
        let url = store(id)
        let fm = FileManager.default
        try fm.createDirectory(at: support, withIntermediateDirectories: true)
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: false,
                               attributes: [.protectionKey: FileProtectionType.complete])
        let container = try LocalStore.open(at: url)
        try await Task.detached(priority: .userInitiated) {
            let context = ModelContext(container)
            try archive.install(into: context)
            let read = try LedgerArchive(ModelContext(container), preferred: archive.preferred, created: archive.created,
                                         version: archive.version, model: archive.model)
            guard read == archive else { throw BackupError.invalid }
        }.value
        try LocalStore.checkFiles(at: url, expected: true)
        return Selection(id: id, preferred: archive.preferred)
    }

    @MainActor func activate(_ selection: Selection, expected archive: LedgerArchive,
                             verify: () throws -> Void = {}) throws -> LedgerViewModel {
        let url = store(selection.id)
        try LocalStore.checkFiles(at: url, expected: true)
        let reopened = try LocalStore.open(at: url)
        let model = try LedgerViewModel(context: reopened.mainContext)
        guard model.balances.byAccount == archive.balances, model.entries.count == archive.entries.count,
              selection.preferred == archive.preferred else { throw BackupError.invalid }
        let bytes = try JSONEncoder().encode(selection)
        var prior: Data?
        do {
            let attrs = try FileManager.default.attributesOfItem(atPath: restoredMarker.path)
            guard attrs[.type] as? FileAttributeType == .typeRegular else { throw BackupError.invalid }
            prior = try Data(contentsOf: restoredMarker)
        } catch let error as CocoaError where error.code == .fileNoSuchFile || error.code == .fileReadNoSuchFile {
            prior = nil
        }
        try prior?.write(to: url.deletingLastPathComponent().appendingPathComponent("previous-" + UUID().uuidString + ".selection"),
                         options: [.withoutOverwriting, .completeFileProtection])
        try bytes.write(to: restoredMarker, options: [.atomic, .completeFileProtection])
        do {
            guard try selected() == url else { throw BackupError.invalid }
            try verify()
        } catch {
            if let prior { try prior.write(to: restoredMarker, options: [.atomic, .completeFileProtection]) }
            else { try FileManager.default.removeItem(at: restoredMarker) }
            throw error
        }
        applyPreference(selection)
        return model
    }
}
#endif
