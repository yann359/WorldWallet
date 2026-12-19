#if !WW_RESCUE
import Foundation
import SwiftData
import UIKit
import Observation

extension LedgerViewModel {
    var hasBackupContent: Bool {
        !wallets.isEmpty || !entries.isEmpty || !categories.isEmpty || !calculations.isEmpty || !feeRules.isEmpty
    }
    func snapshot() async throws -> LedgerArchive {
        guard hasBackupContent else { throw BackupError.empty }
        guard !context.hasChanges else { throw BackupError.changed }
        let epoch = saveEpoch
        let source = context.container
        let preferred = QuickLedger.preferredWallet
        // All app writers commit synchronously on MainActor and increment saveEpoch.
        // Discard the entire read if even one save interleaved with any fetch.
        let archive = try await Task.detached(priority: .utility) {
            let reader = ModelContext(source)
            reader.autosaveEnabled = false
            return try LedgerArchive(reader, preferred: preferred)
        }.value
        guard epoch == saveEpoch, preferred == QuickLedger.preferredWallet, !context.hasChanges,
              archive.entries.count == entries.count, archive.balances == balances.byAccount,
              archive.categories.count == categories.count, archive.plans.count == plans.count,
              archive.events.count == occurrences.count, archive.receipts.count == receipts.count,
              archive.rules.count == feeRules.count, archive.calculations.count == calculations.count,
              archive.origins.count == provenance.count, archive.classes.count == classifications.count
        else { throw BackupError.changed }
        return archive
    }
}

@MainActor @Observable final class BackupCoordinator {
    static let shared = BackupCoordinator()
    static let switched = Notification.Name("WorldWallet.didRestore")
    static let enabledKey = "backup.enabled"
    static let frequencyKey = "backup.hours"
    static let keepKey = "backup.keep"
    static let externalKey = "backup.export"
    static let remindKey = "backup.remind"
    private(set) var exclusive = false
    private(set) var saving = false
    private(set) var revision = 0
    private(set) var failed = false
    @ObservationIgnored private var pending: Task<Void, Never>?
    private var defaults: UserDefaults { .standard }
    private var enabled: Bool { defaults.object(forKey: Self.enabledKey) as? Bool ?? true }
    private var keep: Int { [7, 14, 30, 60, 90].contains(defaults.integer(forKey: Self.keepKey)) ?
        defaults.integer(forKey: Self.keepKey) : 30 }
    var files: BackupFiles {
        get throws { BackupFiles(support: try LocalStore.privateLedger().support) }
    }
    private var lastKey: String {
        #if DEBUG && targetEnvironment(simulator)
        if let id = LocalStore.testPrivateID { return "backup.last." + id.uuidString }
        #endif
        return "backup.last"
    }
    var next: Date? {
        guard enabled else { return nil }
        let hours = defaults.integer(forKey: Self.frequencyKey)
        let interval = [6, 24, 168].contains(hours) ? hours : 24
        return Date(timeIntervalSince1970: defaults.double(forKey: lastKey)).addingTimeInterval(Double(interval * 3600))
    }

    func schedule(_ model: LedgerViewModel, immediate: Bool = false) {
        guard model === PlanRefresh.shared, !exclusive else { return }
        pending?.cancel()
        guard let due = next else { return }
        if defaults.double(forKey: "backup.reminderStart") == 0 {
            defaults.set(Date.now.timeIntervalSince1970, forKey: "backup.reminderStart")
        }
        let delay = max(due.timeIntervalSinceNow, immediate ? 0 : 3)
        pending = Task { [weak model] in
            do {
                try await Task.sleep(for: .seconds(min(delay, 604800)))
                guard let model, model === PlanRefresh.shared else { return }
                await check(model)
            } catch {}
        }
    }

    func check(_ model: LedgerViewModel) async {
        guard enabled, model === PlanRefresh.shared, model.hasBackupContent, !exclusive, !saving,
              UIApplication.shared.isProtectedDataAvailable else { return }
        if let next, next <= .now {
            do { try await backup(model) }
            catch {
                failed = true
                revision += 1
                if model === PlanRefresh.shared && enabled && !exclusive {
                    pending = Task { [weak model] in
                        try? await Task.sleep(for: .seconds(60))
                        guard !Task.isCancelled, let model else { return }
                        await check(model)
                    }
                }
                return
            }
        }
        schedule(model)
    }

    func backup(_ model: LedgerViewModel) async throws {
        guard !saving, !exclusive, model === PlanRefresh.shared else { throw BackupError.busy }
        saving = true
        defer { saving = false; revision += 1 }
        do {
            let snapshot = try await model.snapshot()
            let storage = try files
            let count = keep
            _ = try await Task.detached(priority: .utility) {
                try storage.save(snapshot, safety: false, keep: count)
            }.value
            defaults.set(snapshot.created.timeIntervalSince1970, forKey: lastKey)
            failed = false
            PlanRefresh.schedule(model)
            schedule(model)
        } catch {
            failed = true
            throw error
        }
    }

    func remove(_ item: BackupFiles.Item) throws {
        guard !saving, !exclusive else { throw BackupError.busy }
        let storage = try files
        try storage.delete(item)
        let date = try storage.list().first(where: { !$0.protected })?.date
        defaults.set(date?.timeIntervalSince1970 ?? 0, forKey: lastKey)
        revision += 1
        if let model = PlanRefresh.shared { schedule(model) }
    }

    private func protect(_ model: LedgerViewModel) async throws {
        guard !model.context.hasChanges else { throw BackupError.changed }
        if !model.hasBackupContent { return }
        let archive = try await model.snapshot()
        let storage = try files
        _ = try await Task.detached(priority: .userInitiated) {
            try storage.save(archive, safety: true)
        }.value
        revision += 1
    }

    private func begin(_ model: LedgerViewModel?) throws {
        guard !exclusive, !saving, model === PlanRefresh.shared, UIApplication.shared.isProtectedDataAvailable,
              UIApplication.shared.applicationState == .active else { throw BackupError.busy }
        exclusive = true
        pending?.cancel()
        model?.writesPaused = true
    }

    private func finish() {
        exclusive = false
        if let current = PlanRefresh.shared {
            current.writesPaused = false
            schedule(current)
            PlanRefresh.schedule(current)
        }
    }

    func clear(_ model: LedgerViewModel) async throws {
        try begin(model)
        defer { finish() }
        try await protect(model)
        guard UIApplication.shared.isProtectedDataAvailable, UIApplication.shared.applicationState == .active
        else { throw BackupError.busy }
        model.writesPaused = false
        try model.clear()
        defaults.removeObject(forKey: lastKey)
    }

    func restore(_ archive: LedgerArchive, current: LedgerViewModel?) async throws {
        try begin(current)
        defer { finish() }
        if let current { try await protect(current) }
        let choice = try LocalStore.privateLedger()
        let selection = try await choice.stage(archive)
        try Task.checkCancellation()
        guard UIApplication.shared.applicationState == .active, UIApplication.shared.isProtectedDataAvailable,
              current === PlanRefresh.shared else { throw BackupError.busy }
        let model = try choice.activate(selection, expected: archive)
        // Old async operations retain a permanently paused model.
        PlanRefresh.replace(with: model)
        defaults.removeObject(forKey: lastKey)
        defaults.removeObject(forKey: Self.externalKey)
        model.notice = "Ledger restored and verified"
        NotificationCenter.default.post(name: Self.switched, object: nil)
    }
}
#endif
