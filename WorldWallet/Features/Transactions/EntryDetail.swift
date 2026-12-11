import SwiftUI

struct EntryDetail: View {
    @Environment(LedgerViewModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    let entry: Transaction
    var reportRow: ReportRow? = nil
    @State private var edit = false
    @State private var confirm = false
    @State private var adjusting = false
    @State private var actual = ""
    @State private var feeError: LedgerError?
    var body: some View {
        List {
            Section {
                if let row = reportRow {
                    LabeledContent("Record source") { Text(LocalizedStringKey(row.origin.rawValue)) }
                    if let linked = row.linkedTo, let parent = model.entriesByID[linked] {
                        NavigationLink("Related entry") { EntryDetail(entry: parent) }
                    }
                    if let operation = row.entry.facts.operation {
                        LabeledContent("Operation") { Text(LocalizedStringKey(operation)) }
                    }
                    if let day = row.entry.facts.quotedDay, let rate = row.entry.facts.savedRate, let base = row.entry.facts.savedBase {
                        LabeledContent("Saved reference rate", value: model.settings.hidden ? "••••" : "\(day) · \(CurrencyFormatter.rate(rate, locale)) \(base)/\(entry.code)")
                    }
                }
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
                    FeeBreakdown(quote: quote, source: entry.code, target: entry.destinationCode ?? entry.code, hidden: model.settings.hidden, kind: EntryKind(rawValue: entry.kindName) ?? .transfer)
                    if receipt.occurrence != nil {
                        Button("Record actual fee") { actual = ""; feeError = nil; adjusting = true }
                    }
                    LabeledContent("Fee wallet", value: model.wallets.first { $0.id == receipt.feeWallet }?.name ?? "")
                }
            }
            if !model.isProtected(entry.id) { Section { Button("Delete entry", role: .destructive) { confirm = true } } }
        }
        .navigationTitle("Entry details")
        .toolbar { if !model.isProtected(entry.id) { Button("Edit") { edit = true } } }
        .sheet(isPresented: $edit) { EntryEditor(draft: model.transferDraft(entry), existing: entry) }
        .sheet(isPresented: $adjusting) {
            NavigationStack {
                Form {
                    TextField("Actual fee", text: $actual).keyboardType(.decimalPad)
                    if let q = model.receipts[entry.id]?.quote, let source = entry.wallet, let target = entry.destination,
                       let payer = model.receipts[entry.id]?.feeWallet,
                       let value = try? AmountFormatter.parse(actual, scale: Currency.byCode[q.feeCode]?.minorUnits ?? 2, locale: locale),
                       let next = try? FeeCalculationService.quote(principal: q.principal, source: source.code, target: target.code,
                            rate: q.rate, feeCode: q.feeCode, feeRate: q.feeRate, samePayer: payer == source.id,
                            mode: q.mode, actual: value, rule: q.rule, reference: q.referenceRate) {
                        FeeBreakdown(quote: next, source: source.code, target: target.code)
                    }
                    FormError(error: feeError)
                }.navigationTitle("Record actual fee")
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) { Button("Cancel") { adjusting = false } }
                        ToolbarItem(placement: .confirmationAction) { Button("Save") {
                            do { try model.confirmInvestmentFee(entry, fee: actual, locale: locale); adjusting = false }
                            catch { feeError = error as? LedgerError ?? .save }
                        } }
                    }
            }.presentationDragIndicator(.visible)
        }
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
