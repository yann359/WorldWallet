import SwiftUI

struct WalletDetail: View {
    private enum Editor: String, Identifiable { case wallet, entry; var id: Self { self } }
    @Environment(LedgerViewModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let wallet: Wallet
    @State private var editor: Editor?
    @State private var confirm = false

    var body: some View {
        List {
            Section {
                HStack(spacing: Spacing.gap) {
                    WalletGlyph(icon: wallet.icon, tint: wallet.tint)
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Current balance").font(.caption).foregroundStyle(.secondary)
                        MoneyText(amount: model.balances[wallet.id] ?? 0, code: wallet.code, hidden: model.settings.hidden)
                            .font(Typography.figure)
                    }
                }
                LabeledContent("Currency", value: wallet.code)
                LabeledContent("Account type") { Text(LocalizedStringKey(wallet.typeName)) }
                if let opening = Decimal(string: wallet.openingText, locale: AmountFormatter.posix) {
                    LabeledContent("Opening balance") { MoneyText(amount: opening, code: wallet.code, hidden: model.settings.hidden) }
                }
                LabeledContent("Created") { Text(wallet.createdAt, format: .dateTime.year().month().day()) }
                if !wallet.note.isEmpty { LabeledContent("Notes", value: wallet.note) }
            }
            Section("Recent activity") {
                Button("Add entry", systemImage: "plus") { editor = .entry }
                let recent = model.entries.lazy.filter { $0.wallet?.id == wallet.id || $0.destination?.id == wallet.id }.prefix(10)
                if recent.isEmpty { Text("No entries yet").foregroundStyle(.secondary) }
                ForEach(Array(recent)) { entry in
                    NavigationLink { EntryDetail(entry: entry) } label: { EntryRow(entry: entry, hidden: model.settings.hidden, walletID: wallet.id) }
                }
            }
            Section {
                Button("Delete wallet", role: .destructive) { confirm = true }.accessibilityIdentifier("wallet.delete")
            } footer: { Text("A wallet with entries must keep its history until you delete those entries.") }
        }.navigationTitle(wallet.name)
            .toolbar { Button("Edit") { editor = .wallet }.accessibilityIdentifier("wallet.edit") }
            .confirmationDialog("Delete this wallet?", isPresented: $confirm, titleVisibility: .visible) {
                Button("Delete wallet", role: .destructive) {
                    do { try model.deleteWallet(wallet); dismiss() } catch { model.failure = (error as? LedgerError) ?? .save }
                }
            }
            .sheet(item: $editor) { route in
                switch route {
                case .wallet: WalletEditor(wallet: wallet, base: wallet.code)
                case .entry: EntryEditor(draft: EntryDraft(wallet: wallet.id))
                }
            }
    }
}
