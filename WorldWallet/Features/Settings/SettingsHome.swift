import SwiftUI
import AppIntents

struct SettingsHome: View {
    @Environment(LedgerViewModel.self) private var model
    @State private var picking = false
    @State private var confirm = false
    #if !WW_RESCUE
    @AppStorage(BackupCoordinator.remindKey) private var reminders = true
    @AppStorage(BackupCoordinator.externalKey) private var exported = 0.0
    @AppStorage("backup.reminderStart") private var start = 0.0
    #endif
    private var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.7.0" }

    var body: some View {
        Form {
            Section("Preferences") {
                Button { picking = true } label: { LabeledContent("Base currency", value: model.settings.base) }
                Picker("App language", selection: setting(\.language)) {
                    Text("System").tag("System")
                    Text(verbatim: "简体中文").tag("zh-Hans")
                    Text(verbatim: "English").tag("en")
                }
                Picker("Appearance", selection: setting(\.appearance)) {
                    ForEach(["System", "Light", "Dark"], id: \.self) { Text(LocalizedStringKey($0)).tag($0) }
                }.accessibilityIdentifier("settings.appearance")
                Toggle("Hide amounts", isOn: setting(\.hidden))
                Toggle("Haptic feedback", isOn: setting(\.haptics))
                NavigationLink("Quick entry") { QuickEntrySettings() }.accessibilityIdentifier("settings.shortcuts")
                NavigationLink("Fee rules") { FeeRulesView() }.accessibilityIdentifier("settings.fees")
            }
            Section {
                LabeledContent("Wallets", value: "\(model.wallets.count)")
                LabeledContent("Entries", value: "\(model.entries.count)")
                #if !WW_RESCUE
                NavigationLink { BackupHome(model: model) } label: {
                    Label("Backup & Restore", systemImage: "externaldrive.badge.timemachine")
                        .foregroundStyle(ColorTokens.jade)
                }.accessibilityIdentifier("settings.backup")
                if reminders && model.hasBackupContent && start > 0 &&
                    Date.now.timeIntervalSince1970 - max(exported, start) > 30 * 86400 {
                    Text("Keep an encrypted copy outside this app.").font(.footnote).foregroundStyle(.secondary)
                    Button("Turn off backup reminders") { reminders = false }.font(.footnote)
                }
                #endif
                Button("Clear local data", role: .destructive) { confirm = true }
            } header: { Text("Data management") }
              footer: { Text("Your ledger stays on this device unless you export it. Refreshing rates downloads public quotes.") }
            Section("About") {
                BrandStamp().foregroundStyle(ColorTokens.jade)
                Text("A personal ledger for balances across currencies and accounts.").font(.subheadline)
                LabeledContent("Version", value: version)
            }
        }
        .scrollContentBackground(.hidden).background(ColorTokens.paper)
        .navigationTitle("Settings")
        #if !WW_RESCUE
        .disabled(BackupCoordinator.shared.exclusive)
        .onAppear { if start == 0 { start = Date.now.timeIntervalSince1970 } }
        #endif
        .sheet(isPresented: $picking) { CurrencyPicker(selected: model.settings.base) { code in model.prefer { $0.base = code } } }
        .alert("Erase all local data?", isPresented: $confirm) {
            Button("Cancel", role: .cancel) {}
            Button("Erase everything", role: .destructive) {
                #if !WW_RESCUE
                Task {
                    do { try await BackupCoordinator.shared.clear(model) }
                    catch { model.failure = .save }
                }
                #endif
            }
        } message: { Text("A safety copy is required before clearing a nonempty ledger. Wallets, entries and settings will reset. Backups are kept.") }
    }

    private func setting<T>(_ key: ReferenceWritableKeyPath<AppSettings, T>) -> Binding<T> {
        Binding(get: { model.settings[keyPath: key] }, set: { value in model.prefer { $0[keyPath: key] = value } })
    }
}

private struct QuickEntrySettings: View {
    @Environment(LedgerViewModel.self) private var model
    @Environment(\.openURL) private var openURL
    @AppStorage(QuickLedger.preferenceKey) private var preferred = ""
    private let quickEntryURL = URL(string: "https://www.icloud.com/shortcuts/5869fe521375469db6c5c2ecbb1c2837")
    private let quickExpenseURL = URL(string: "https://www.icloud.com/shortcuts/13745f2593194bd68861e6a794ec886f")

    var body: some View {
        Form {
            Section("Quick entry") {
                ShortcutsLink()
                Picker("Default expense wallet", selection: $preferred) {
                    Text("No preference").tag("")
                    ForEach(model.wallets) { wallet in
                        Label("\(wallet.name) · \(wallet.code)", systemImage: WalletSymbol.resolve(wallet.icon)).tag(wallet.id.uuidString)
                    }
                }
            }
            Section {
                if let quickEntryURL, let quickExpenseURL {
                    Button("Add quick entry shortcut") { addShortcut(from: quickEntryURL) }
                    Button("Add quick expense shortcut") { addShortcut(from: quickExpenseURL) }
                    Menu("Copy shortcut link") {
                        Button("Quick entry") { UIPasteboard.general.url = quickEntryURL }
                        Button("Quick expense") { UIPasteboard.general.url = quickExpenseURL }
                    }
                }
            } header: {
                Text("iCloud Shortcuts")
            } footer: {
                Text("If an imported action is unavailable after signing, use the built-in shortcuts above.")
            }
            Section("Using quick entry") {
                Text("Choose Quick entry for income, expense or transfer. Quick expense skips the type question. The preferred wallet appears first.")
                Text("Leave Note empty to skip it. In the shortcut editor you can set a wallet, category or Ask Each Time for Note.")
            }
            Section("Action Button") {
                Text("In Settings > Action Button, choose Shortcut, then select Quick entry or your saved shortcut.")
            }
            Section("Back Tap") {
                Text("Save Quick entry as a shortcut. In Settings > Accessibility > Touch > Back Tap, choose Double Tap or Triple Tap and select it.")
            }
            Section("Control Center and Siri") {
                Text("On iOS 18 or later, add the Shortcut control and choose your saved shortcut. You can also ask Siri to run it by name.")
            }
        }
        #if !WW_RESCUE
        .onChange(of: preferred) { _, _ in BackupCoordinator.shared.schedule(model) }
        #endif
        .navigationTitle("Quick entry")
        .navigationBarTitleDisplayMode(.inline)
        .scrollContentBackground(.hidden).background(ColorTokens.paper)
    }
    private func addShortcut(from shareURL: URL) {
        // This is the same handoff used by the iCloud page's import button on iPhone.
        guard let importURL = URL(string: "workflow://shortcuts/\(shareURL.lastPathComponent)") else {
            openURL(shareURL)
            return
        }
        openURL(importURL) { accepted in
            if !accepted { openURL(shareURL) }
        }
    }

}
