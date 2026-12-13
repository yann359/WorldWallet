import SwiftUI
import Charts

struct TransactionsHome: View {
    @Environment(LedgerViewModel.self) private var model
    @State private var calculator = false
    @State private var prepared: EntryDraft?
    @State private var entrySheet: EntryDraft?
    @State private var addingWallet = false

    var body: some View {
        TransactionReport(add: add)
        .navigationTitle("Transactions").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Calculator", systemImage: "function") { calculator = true }.accessibilityIdentifier("ledger.calculator")
            }
            ToolbarItem(placement: .primaryAction) { Button("Add entry", systemImage: "plus") { add() }.accessibilityIdentifier("ledger.add") } }
        .sheet(isPresented: $calculator, onDismiss: { entrySheet = prepared; prepared = nil }) {
            CalculatorView { kind, amount in
                var draft = EntryDraft(kind: kind, wallet: model.wallets.first?.id)
                draft.amount = amount
                prepared = draft
            }
        }
        .sheet(item: $entrySheet) { draft in EntryEditor(draft: draft) }
        .sheet(isPresented: $addingWallet) { WalletEditor(base: model.settings.base) }
    }

    private func add() { if model.wallets.isEmpty { addingWallet = true } else { entrySheet = EntryDraft(wallet: model.wallets.first?.id) } }
}

struct FlowChart: View {
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.locale) private var locale
    let code: String
    let totals: FlowTotals
    let hidden: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: code).font(Typography.code)
            LabeledContent("Income") { MoneyText(amount: totals.income, code: code, hidden: hidden) }
            LabeledContent("Expense") { MoneyText(amount: totals.expense, code: code, hidden: hidden) }
            if !hidden {
                Chart {
                    BarMark(x: .value("Value", NSDecimalNumber(decimal: totals.income).doubleValue),
                            y: .value("Type", String(localized: "Income", locale: locale))).foregroundStyle(ColorTokens.jade)
                    BarMark(x: .value("Value", NSDecimalNumber(decimal: totals.expense).doubleValue),
                            y: .value("Type", String(localized: "Expense", locale: locale))).foregroundStyle(ColorTokens.color("clay"))
                }.chartYAxis(.hidden).chartXAxis(.hidden).frame(height: 36).accessibilityHidden(true)
                    .animation(MotionSystem.spring(reduced), value: totals)
            }
        }.padding(.vertical, 5)
    }
}
