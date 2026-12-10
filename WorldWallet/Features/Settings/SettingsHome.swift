import SwiftUI
import AppIntents

struct SettingsHome: View {
    @Environment(LedgerViewModel.self) private var model
    @State private var picking = false
    @State private var confirm = false
    private var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.3.0" }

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
                Button("Clear local data", role: .destructive) { confirm = true }
            } header: { Text("Data management") }
              footer: { Text("Wallets and entries stay on this device. Refreshing rates downloads public quotes.") }
            Section("About") {
                BrandStamp().foregroundStyle(ColorTokens.jade)
                Text("A personal ledger for balances across currencies and accounts.").font(.subheadline)
                LabeledContent("Version", value: version)
            }
        }
        .scrollContentBackground(.hidden).background(ColorTokens.paper)
        .navigationTitle("Settings")
        .sheet(isPresented: $picking) { CurrencyPicker(selected: model.settings.base) { code in model.prefer { $0.base = code } } }
        .alert("Erase all local data?", isPresented: $confirm) {
            Button("Cancel", role: .cancel) {}
            Button("Erase everything", role: .destructive) { do { try model.clear() } catch { model.failure = .save } }
        } message: { Text("This permanently removes wallets, entries, categories and saved rates, and resets preferences.") }
    }

    private func setting<T>(_ key: ReferenceWritableKeyPath<AppSettings, T>) -> Binding<T> {
        Binding(get: { model.settings[keyPath: key] }, set: { value in model.prefer { $0[keyPath: key] = value } })
    }
}

private struct QuickEntrySettings: View {
    @Environment(LedgerViewModel.self) private var model
    @AppStorage(QuickLedger.preferenceKey) private var preferred = ""
    // Set only after importing and running the published workflow on a second device.
    private let sharedWorkflowURL: URL? = nil

    var body: some View {
        Form {
            Section("Quick entry") {
                ShortcutsLink()
                if let url = sharedWorkflowURL {
                    Link("Add quick entry shortcut", destination: url)
                    Button("Copy shortcut link") { UIPasteboard.general.url = url }
                } else {
                    Text("The iCloud sharing link is pending. Open App Shortcuts above to use Quick entry now.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Picker("Default expense wallet", selection: $preferred) {
                    Text("No preference").tag("")
                    ForEach(model.wallets) { wallet in
                        Label("\(wallet.name) · \(wallet.code)", systemImage: WalletSymbol.resolve(wallet.icon)).tag(wallet.id.uuidString)
                    }
                }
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
        .navigationTitle("Quick entry")
        .navigationBarTitleDisplayMode(.inline)
        .scrollContentBackground(.hidden).background(ColorTokens.paper)
    }
}
