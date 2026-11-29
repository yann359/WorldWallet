import SwiftUI

struct EntryDetail: View {
    @Environment(LedgerViewModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    let entry: Transaction
    @State private var edit = false
    @State private var confirm = false
    var body: some View {
        List {
            Section {
                LabeledContent("Entry type") { Text(LocalizedStringKey(entry.kindName)) }
                LabeledContent("Wallet", value: entry.wallet?.name ?? "")
                money("Amount", entry.amountText, entry.code)
                if let category = entry.category { LabeledContent("Category", value: category.name) }
                if let code = entry.destinationCode {
                    LabeledContent("Destination wallet", value: entry.destination?.name ?? "")
                    money("Amount received", entry.receivedText, code)
                    if model.receipts[entry.id] == nil { money("Fee", entry.feeText, entry.code) }
                    if let raw = entry.rateText, let rate = Decimal(string: raw, locale: AmountFormatter.posix) {
                        LabeledContent("Actual rate", value: model.settings.hidden ? "••••" : "1 \(entry.code) = \(CurrencyFormatter.rate(rate, locale)) \(code)")
                    }
                }
                LabeledContent("Entry date") { Text(entry.date, format: .dateTime.year().month().day().hour().minute()) }
                if !entry.note.isEmpty { LabeledContent("Notes", value: entry.note) }
            }
            if let receipt = model.receipts[entry.id], let quote = receipt.quote {
                Section("Posting details") {
                    FeeBreakdown(quote: quote, source: entry.code, target: entry.destinationCode ?? entry.code, hidden: model.settings.hidden)
                    LabeledContent("Fee wallet", value: model.wallets.first { $0.id == receipt.feeWallet }?.name ?? "")
                }
            }
            if !model.isProtected(entry.id) { Section { Button("Delete entry", role: .destructive) { confirm = true } } }
        }
        .navigationTitle("Entry details")
        .toolbar { if !model.isProtected(entry.id) { Button("Edit") { edit = true } } }
        .sheet(isPresented: $edit) { EntryEditor(draft: model.transferDraft(entry), existing: entry) }
        .confirmationDialog("Delete this entry and update its wallet balances?", isPresented: $confirm, titleVisibility: .visible) {
            Button("Delete entry", role: .destructive) {
                do { try model.deleteEntry(entry); dismiss() } catch { model.failure = .save }
            }
        }
    }

    @ViewBuilder private func money(_ label: LocalizedStringKey, _ text: String, _ code: String) -> some View {
        if let value = Decimal(string: text, locale: AmountFormatter.posix) {
            LabeledContent { MoneyText(amount: value, code: code, hidden: model.settings.hidden) } label: { Text(label) }
        }
    }
}
