import Foundation
import OSLog
import SwiftData

/// Only allow-listed codes may leave the failing operation. Error descriptions,
/// userInfo, SQL, URLs and persistent identifiers can all contain private data.
struct StartupIssue: Error {
    enum Stage: String {
        case protection, files, directory, container, settings, ledger, opening, posting, rules, rates, saveSettings
    }
    enum Cause: String {
        case reviewOnly, locked, busy, space, access, migration, incomplete, integrity, unknown

        var message: String {
            switch self {
            case .reviewOnly: return "This build can only display saved entries. Recording and scheduled investments are disabled."
            case .locked: return "Unlock this iPhone to load your ledger."
            case .busy: return "The ledger is busy. Wait a moment and try again."
            case .space: return "Storage is full. Free up space outside World Wallet, then try again."
            case .access: return "Cannot access the ledger files. Keep this installation and check file access."
            case .migration: return "The ledger version could not be loaded. Keep this installation and contact support."
            case .incomplete, .integrity: return "Ledger verification failed. Keep this installation and contact support."
            case .unknown: return "Keep this installation. If the problem persists, share only the diagnostic code."
            }
        }
    }

    let stage: Stage
    let cause: Cause
    private let codes: [String]
    var diagnostic: String { (["WW", stage.rawValue, cause.rawValue] + codes).joined(separator: "-") }
    var locationConflict: Bool { stage == .files && cause == .access && codes == ["location"] }

    // Repeated background intents must not reopen an unverified store.
    var needsExplicitRetry: Bool { cause != .locked && cause != .busy }

    // A background task may reach the protected store before the first unlock.
    // Only the foreground may recheck a transient access failure, never a save.
    var canRecheckOnActivation: Bool {
        cause == .access && [.directory, .files, .container].contains(stage) && !codes.contains("location")
    }

    init(_ stage: Stage, _ cause: Cause, codes: [String] = []) {
        self.stage = stage
        self.cause = cause
        self.codes = codes
    }

    static func checking<T>(_ stage: Stage, _ operation: () throws -> T) throws -> T {
        do { return try operation() }
        catch { throw classify(error, at: stage) }
    }

    static func classify(_ error: Error, at stage: Stage) -> Self {
        if let issue = error as? Self { return issue }
        if error is DecodingError { return Self(stage, .integrity, codes: ["decode"]) }
        if error is LedgerError { return Self(stage, .integrity, codes: ["posting"]) }

        var codes = [String]()
        var causes = Set<Cause>()
        var visited = Set<ObjectIdentifier>()
        func sqlite(_ code: Int) {
            codes.append("S\(code)")
            switch code & 0xff {
            case 5, 6: causes.insert(.busy)
            case 13: causes.insert(.space)
            case 3, 8, 23: causes.insert(.access)
            case 11, 26: causes.insert(.integrity)
            default: break
            }
        }

        // SwiftData can expose just a wrapper. Never infer disk pressure from that alone.
        func visit(_ item: NSError) {
            guard visited.count < 32, visited.insert(ObjectIdentifier(item)).inserted else { return }
            let code = item.code
            switch item.domain {
            case NSCocoaErrorDomain:
                codes.append("C\(code)")
                switch code {
                case NSFileWriteOutOfSpaceError: causes.insert(.space)
                case NSFileReadNoPermissionError, NSFileWriteNoPermissionError, NSFileWriteVolumeReadOnlyError:
                    causes.insert(.access)
                case 134100, 134110...134190: causes.insert(.migration)
                default: break
                }
            case NSPOSIXErrorDomain:
                codes.append("P\(code)")
                switch Int32(exactly: code) ?? -1 {
                case ENOSPC, EDQUOT: causes.insert(.space)
                case EACCES, EPERM, EROFS: causes.insert(.access)
                case EBUSY: causes.insert(.busy)
                default: break
                }
            case "NSSQLiteErrorDomain": sqlite(code)
            default: codes.append("other")
            }
            if let number = item.userInfo["NSSQLiteErrorDomain"] as? NSNumber { sqlite(number.intValue) }
            for child in item.underlyingErrors { visit(child as NSError) }
            for detail in item.userInfo["NSDetailedErrors"] as? [NSError] ?? [] { visit(detail) }
        }
        visit(error as NSError)
        if let swift = error as? SwiftDataError {
            codes[0] = swift == .loadIssueModelContainer ? "load" : "swiftData"
            if swift == .backwardMigration || swift == .unknownSchema {
                causes.insert(.migration)
            }
            #if compiler(>=6.4)
            if #available(iOS 27, *), swift == .unknownDataStoreSchema { causes.insert(.migration) }
            #endif
        }
        let cause = [Cause.integrity, .space, .access, .migration, .busy].first(where: causes.contains) ?? .unknown
        return Self(stage, cause, codes: codes)
    }

    // Foreground startup only. Never replay a save, intent, migration error or unknown failure.
    @MainActor static func openWithRetry<T>(_ open: () throws -> T) async throws -> T {
        for delay in [200, 600] {
            try Task.checkCancellation()
            do { return try open() }
            catch let issue as StartupIssue where issue.cause == .busy && issue.stage != .saveSettings {
                try await Task.sleep(for: .milliseconds(delay))
            }
        }
        try Task.checkCancellation()
        return try open()
    }

    func log() {
        Logger(subsystem: "app.worldwallet.personal", category: "startup")
            .error("Ledger startup failed \(diagnostic, privacy: .public)")
    }
}
