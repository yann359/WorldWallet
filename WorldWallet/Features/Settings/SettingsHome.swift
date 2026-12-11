import SwiftUI
import AppIntents

struct SettingsHome: View {
    @Environment(LedgerViewModel.self) private var model
    @State private var picking = false
    @State private var confirm = false
    private var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.4.0" }

    var body: some View {
        Form {
            Section {
                NavigationLink {
                    FinancialDashboard()
                } label: {
                    HStack(spacing: Spacing.gap) {
                        WalletGlyph(icon: "chart.bar.xaxis", tint: "jade")
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Financial dashboard").font(.body.weight(.medium))
                            Text("All transactions and financial insights").font(.caption).foregroundStyle(.secondary)
                        }
                    }.padding(.vertical, 3)
                }.accessibilityIdentifier("settings.dashboard")
            }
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
