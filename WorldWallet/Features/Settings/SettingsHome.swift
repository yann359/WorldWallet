import SwiftUI

struct SettingsHome: View {
    @Environment(LedgerViewModel.self) private var model
    @State private var picking = false
    @State private var confirm = false
    private var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.2.0" }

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
