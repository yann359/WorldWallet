#if !WW_RESCUE
import SwiftUI
import UniformTypeIdentifiers

struct BackupHome: View {
    let model: LedgerViewModel?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @AppStorage(BackupCoordinator.enabledKey) private var automatic = true
    @AppStorage(BackupCoordinator.frequencyKey) private var frequency = 24
    @AppStorage(BackupCoordinator.keepKey) private var keep = 30
    @AppStorage(BackupCoordinator.externalKey) private var external = 0.0
    @AppStorage(BackupCoordinator.remindKey) private var remind = true
    @State private var items = [BackupFiles.Item]()
    @State private var latest: Date?
    @State private var ready = false
    @State private var damaged = false
    @State private var working = false
    @State private var deleting: BackupFiles.Item?
    @State private var picker = false
    @State private var phrase = ""
    @State private var repeated = ""
    @State private var encrypted: Data?
    @State private var exportURL: URL?
    @State private var savingFile = false
    @State private var preview: LedgerArchive?
    @State private var confirming = false
    @State private var route: Route?
    @State private var errorText: String?
    @State private var feedback = 0
    private let service = BackupCoordinator.shared

    private enum Route: Int, Identifiable {
        case history, password, preview
        var id: Int { rawValue }
    }

    var body: some View {
        Form {
            if model != nil {
                status
                automaticSettings
                Section("Manual backup") {
                    Button { run { try await service.backup(try current()) } } label: {
                        Label("Back up now", systemImage: "externaldrive.badge.plus")
                    }.accessibilityIdentifier("backup.now").disabled(service.saving)
                    Button { route = .password } label: {
                        Label("Export encrypted backup", systemImage: "lock.shield")
                    }
                }
            }
            Section {
                Button { route = .history } label: {
                    Label("Local backup history", systemImage: "clock.arrow.circlepath")
                }.accessibilityIdentifier("backup.history")
                Button { picker = true } label: {
                    Label("Restore from file", systemImage: "doc.badge.arrow.up")
                }.accessibilityIdentifier("backup.import")
            } header: { Text("Data recovery") }
              footer: { Text("Uninstalling the app can erase local copies. Save an encrypted file outside the app, for example in iCloud Drive if available.") }
            if route == nil { outcome }
        }
        .scrollContentBackground(.hidden).background(ColorTokens.paper)
        .navigationTitle(LocalizedStringKey(model == nil ? "Restore from backup" : "Backup & Restore"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { if model == nil { Button("Done") { dismiss() } } }
        .disabled(working || service.exclusive)
        .interactiveDismissDisabled(working)
        .sensoryFeedback(.success, trigger: feedback) { _, _ in model?.settings.haptics ?? true }
        .task(id: service.revision) { await refresh() }
        .onChange(of: automatic) { _, _ in reschedule() }
        .onChange(of: frequency) { _, _ in reschedule() }
        .fileImporter(isPresented: $picker, allowedContentTypes: [UTType(filenameExtension: "worldwallet") ?? .data]) { result in
            guard case let .success(url) = result else {
                if case let .failure(error) = result { report(error) }
                return
            }
            run {
                encrypted = try await Task.detached { try BackupCodec.imported(url) }.value
                route = .password
            }
        }
        .sheet(item: $route, onDismiss: reset) { page in
            NavigationStack {
                Form {
                    switch page {
                    case .history: history
                    case .password: password
                    case .preview: if let preview { details(preview) }
                    }
                    outcome
                }
                .scrollContentBackground(.hidden).background(ColorTokens.paper)
                .navigationTitle(title(page)).navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Cancel") { route = nil } }
                .disabled(working)
            }
            .tint(ColorTokens.jade).interactiveDismissDisabled(working)
        }
    }

    private func title(_ page: Route) -> LocalizedStringKey {
        switch page {
        case .history: return "Local backup history"
        case .password: return encrypted == nil ? "Export encrypted backup" : "Unlock backup"
        case .preview: return "Restore preview"
        }
    }

    @ViewBuilder private var outcome: some View {
        if working || service.saving { ProgressView("Checking ledger and files…") }
        if let errorText { Text(LocalizedStringKey(errorText)).foregroundStyle(.red).font(.footnote) }
    }

    private var status: some View {
        Section {
            if !ready { ProgressView() }
            else if let latest, let first = items.first {
                LabeledContent("Last local backup", value: latest.formatted())
                LabeledContent("Backup size", value: size(first.bytes))
            } else if !damaged {
                Text("No local backup yet. Add a wallet or check your backup settings.").foregroundStyle(.secondary)
            }
            if damaged { Text("Cannot verify the latest backup. Try an older copy.").foregroundStyle(.red) }
            if service.failed { Text("Last attempt failed. Check storage and try again.").foregroundStyle(.red) }
            else if latest != nil && !damaged {
                Label("Local copy verified", systemImage: "checkmark.shield").foregroundStyle(ColorTokens.jade)
                    .accessibilityIdentifier("backup.verified")
            }
            LabeledContent("Last external save") {
                if external > 0 { Text(verbatim: Date(timeIntervalSince1970: external).formatted()) }
                else { Text("No confirmed save") }
            }
        } header: { Text("Backup status") }
          footer: { Text("Only confirmed Files exports are dated. Sharing and cloud sync are not verified.") }
    }

    private var automaticSettings: some View {
        Section {
            Toggle("Automatic backup", isOn: $automatic)
            Picker("Frequency", selection: $frequency) {
                Text("Every 6 hours").tag(6)
                Text("Daily").tag(24)
                Text("Weekly").tag(168)
            }.disabled(!automatic)
            Picker("Copies to keep", selection: $keep) {
                ForEach([7, 14, 30, 60, 90], id: \.self) { Text(verbatim: String($0)).tag($0) }
            }
            if ready { LabeledContent("Local storage", value: size(items.reduce(0) { $0 + $1.bytes })) }
            Toggle("External backup reminders", isOn: $remind)
        } header: { Text("Automatic backup") }
          footer: { Text("Missed backups run when the app reopens. Safety copies are kept separately until you delete them.") }
    }

    @ViewBuilder private var history: some View {
        if ready && items.isEmpty { Text("No local backups found.") }
        ForEach(items) { item in
            HStack {
                Button {
                    run {
                        preview = try await Task.detached { try BackupCodec.decode(BackupCodec.read(item.id)) }.value
                        route = .preview
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: item.date.formatted())
                        HStack {
                            Text(LocalizedStringKey(item.protected ? "Safety copy" : "Local backup"))
                            Text(verbatim: size(item.bytes))
                        }.font(.caption).foregroundStyle(.secondary)
                    }
                }.accessibilityIdentifier("backup.open")
                Spacer()
                Button(role: .destructive) { deleting = item } label: { Image(systemName: "trash") }
                    .accessibilityLabel("Delete backup")
            }.buttonStyle(.borderless)
        }
        .alert("Delete this backup?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } })) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) {
                if let item = deleting {
                    do { try service.remove(item) } catch { report(error) }
                }
            }
        }
    }

    @ViewBuilder private var password: some View {
        if let exportURL {
            Section {
                Button("Save to Files") { savingFile = true }
                    .sheet(isPresented: $savingFile) {
                        BackupExporter(url: exportURL) { saved in
                            savingFile = false
                            if saved {
                                external = Date.now.timeIntervalSince1970
                                route = nil
                            }
                        }
                    }
                ShareLink(item: exportURL) { Label("Share encrypted file", systemImage: "square.and.arrow.up") }
            } footer: { Text("Keep the file and password separately. A lost password cannot be recovered.") }
        } else {
            Section {
                SecureField("Backup password", text: $phrase)
                if encrypted == nil { SecureField("Confirm password", text: $repeated) }
            } footer: { Text("Use at least 12 characters. Save your password separately. It cannot be reset.") }
            if let encrypted {
                Button("Unlock backup") {
                    let secret = phrase
                    phrase = ""
                    run {
                        preview = try await Task.detached { try BackupCodec.open(encrypted, phrase: secret) }.value
                        route = .preview
                    }
                }.disabled(phrase.isEmpty)
            } else {
                Button("Create encrypted file") {
                    let secret = phrase
                    phrase = ""
                    repeated = ""
                    run {
                        let archive = try await current().snapshot()
                        exportURL = try await Task.detached { try BackupCodec.export(archive, phrase: secret) }.value
                    }
                }.disabled(phrase.count < 12 || phrase != repeated || phrase.utf8.count > 1024)
            }
        }
    }

    @State private var reveal = false
    @ViewBuilder private func details(_ archive: LedgerArchive) -> some View {
        if phase == .active {
            Section {
                LabeledContent("Created", value: archive.created.formatted())
                LabeledContent("Source version", value: archive.version)
                LabeledContent("Wallets", value: String(archive.wallets.count))
                LabeledContent("Entries", value: String(archive.entries.count))
                LabeledContent("Latest entry") {
                    if let date = archive.entries.map(\.date).max() { Text(verbatim: date.formatted()) }
                    else { Text("None") }
                }
            }
            let hide = (model?.settings.hidden ?? true) || archive.settings.first?.hidden == true
            Section("Wallet balances") {
                if hide { Toggle("Show amounts", isOn: $reveal) }
                ForEach(archive.wallets, id: \.id) { wallet in
                    LabeledContent {
                        if let raw = archive.balances[wallet.id.uuidString], let amount = Decimal(string: raw, locale: AmountFormatter.posix) {
                            MoneyText(amount: amount, code: wallet.code, hidden: hide && !reveal)
                        }
                    } label: { Text(verbatim: "\(wallet.name) · \(wallet.code)") }
                }
            }.privacySensitive()
            Section {
                Text("Restoring switches the entire ledger, including settings and scheduled investments. Later entries will not be merged. Due investments may resume. Existing database files are preserved.")
                    .font(.footnote).foregroundStyle(.secondary)
                Button("Restore this ledger", role: .destructive) { confirming = true }
                    .accessibilityIdentifier("backup.restore")
            }.alert("Switch to this ledger?", isPresented: $confirming) {
                Button("Cancel", role: .cancel) {}
                Button("Confirm restore", role: .destructive) {
                    run {
                        try await service.restore(archive, current: model)
                        route = nil
                    }
                }
            }
        }
    }

    private func reset() {
        guard route == nil else { return }
        phrase = ""; repeated = ""; encrypted = nil; preview = nil; reveal = false
        if let exportURL { try? FileManager.default.removeItem(at: exportURL) }
        exportURL = nil
    }

    private func current() throws -> LedgerViewModel {
        guard let model, model === PlanRefresh.shared else { throw BackupError.busy }
        return model
    }

    private func reschedule() {
        if let model { service.schedule(model); PlanRefresh.schedule(model) }
    }
    private func size(_ value: Int) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(value), countStyle: .file)
    }

    private func refresh() async {
        do {
            let files = try service.files
            let (list, date) = try await Task.detached(priority: .utility) {
                let list = try files.list()
                let date = list.first.flatMap { try? BackupCodec.decode(BackupCodec.read($0.id)).created }
                return (list, date)
            }.value
            guard !Task.isCancelled else { return }
            items = list
            latest = date
            damaged = !list.isEmpty && date == nil
            ready = true
        } catch { damaged = true; report(error) }
    }

    private func run(_ operation: @escaping @MainActor () async throws -> Void) {
        guard !working else { return }
        working = true
        errorText = nil
        Task { @MainActor in
            defer { working = false }
            do { try await operation(); feedback += 1 }
            catch { report(error) }
        }
    }

    private func report(_ error: Error) {
        switch error {
        case BackupError.password: errorText = "Incorrect password or damaged file."
        case BackupError.empty: errorText = "An empty ledger cannot replace an existing backup."
        case BackupError.version: errorText = "Unsupported backup format or version."
        case BackupError.size: errorText = "Choose a nonempty backup file up to 64 MB."
        case BackupError.busy, BackupError.changed: errorText = "Ledger busy or changed. Wait and try again."
        case BackupError.space: errorText = "Free up storage and try again."
        default:
            errorText = StartupIssue.classify(error, at: .files).cause == .space ?
                "Free up storage and try again." : "Could not verify or save the ledger. Keep your original files."
        }
    }
}

private struct BackupExporter: UIViewControllerRepresentable {
    let url: URL
    let done: (Bool) -> Void
    func makeCoordinator() -> Delegate { Delegate(done: done) }
    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forExporting: [url], asCopy: true)
        picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_ controller: UIDocumentPickerViewController, context: Context) {}
    final class Delegate: NSObject, UIDocumentPickerDelegate {
        let done: (Bool) -> Void
        init(done: @escaping (Bool) -> Void) { self.done = done }
        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { done(false) }
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            done(!urls.isEmpty)
        }
    }
}
#endif
