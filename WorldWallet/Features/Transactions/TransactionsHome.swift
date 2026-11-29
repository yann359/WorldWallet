import SwiftUI
import Charts

private enum Period: String, CaseIterable, Identifiable {
    case all = "All dates", month = "This month", week = "This week", custom = "Custom dates"
    var id: Self { self }
}
private struct SearchRequest: Equatable { var filter: EntryFilter; var revision: Int }

struct TransactionsHome: View {
    @Environment(LedgerViewModel.self) private var model
    @Environment(\.calendar) private var calendar
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var query = ""
    @State private var account: UUID?
    @State private var currency: String?
    @State private var period = Period.all
    @State private var start = Date.now
    @State private var end = Date.now
    @State private var result = SearchResult()
    @State private var limit = 60
    @State private var calculator = false
    @State private var prepared: EntryDraft?
    @State private var adding = false
    @State private var addingWallet = false
    @State private var showFilters = false

    private var request: SearchRequest {
        let interval: DateInterval?
        switch period {
        case .all: interval = nil
        case .month, .week: interval = calendar.dateInterval(of: period == .month ? .month : .weekOfYear, for: .now)
        case .custom:
            let first = calendar.startOfDay(for: min(start, end))
            let last = calendar.startOfDay(for: max(start, end))
            interval = DateInterval(start: first, end: calendar.date(byAdding: .day, value: 1, to: last) ?? last)
        }
        return SearchRequest(filter: EntryFilter(query: query.trimmingCharacters(in: .whitespacesAndNewlines), wallet: account,
                                                currency: currency, interval: interval), revision: model.revision)
    }

    var body: some View {
        List {
            if !model.entries.isEmpty {
                Section {
                    DisclosureGroup("Filters", isExpanded: $showFilters) {
                        Picker("Date range", selection: $period) {
                            ForEach(Period.allCases) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
                        }
                        if period == .custom {
                            DatePicker("Start date", selection: $start, displayedComponents: .date)
                            DatePicker("End date", selection: $end, in: start..., displayedComponents: .date)
                        }
                        Picker("Wallet", selection: $account) {
                            Text("All wallets").tag(nil as UUID?)
                            ForEach(model.wallets) { Text(verbatim: $0.name).tag(Optional($0.id)) }
                        }
                        Picker("Currency", selection: $currency) {
                            Text("All currencies").tag(nil as String?)
                            ForEach(Set(model.wallets.map(\.code)).sorted(), id: \.self) { Text(verbatim: $0).tag(Optional($0)) }
                        }
                        Button("Reset filters") { account = nil; currency = nil; period = .all; query = "" }
                    }.accessibilityIdentifier("ledger.filters")
                }
                if !result.totals.isEmpty {
                    Section("Cash flow by currency") {
                        ForEach(result.totals.keys.sorted(), id: \.self) { code in
                            if let totals = result.totals[code] { FlowChart(code: code, totals: totals, hidden: model.settings.hidden) }
                        }
                    }
                }
            }
            Section("Entries") {
                if model.entries.isEmpty {
                    EmptyPanel(icon: "square.and.pencil", title: "No entries yet", detail: "Record income, an expense, or a transfer between wallets.")
                    Button(model.wallets.isEmpty ? "Add wallet" : "Add entry") { add() }
                } else if result.ids.isEmpty {
                    ContentUnavailableView.search(text: query)
                } else {
                    ForEach(result.ids.prefix(limit), id: \.self) { id in
                        if let entry = model.entriesByID[id] {
                            NavigationLink { EntryDetail(entry: entry) } label: { EntryRow(entry: entry, hidden: model.settings.hidden) }
                            .accessibilityIdentifier("ledger.entry.\(entry.category?.name ?? entry.kindName)")
                        }
                    }
                    if result.ids.count > limit { Button("Show more") { limit += 60 } }
                }
            }
        }
        .scrollContentBackground(.hidden).background(ColorTokens.paper)
        .searchable(text: $query, prompt: "Search entries")
        .navigationTitle("Transactions")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Calculator", systemImage: "function") { calculator = true }.accessibilityIdentifier("ledger.calculator")
            }
            ToolbarItem(placement: .primaryAction) { Button("Add entry", systemImage: "plus") { add() }.accessibilityIdentifier("ledger.add") } }
        .sheet(isPresented: $calculator, onDismiss: { if prepared != nil { adding = true } }) {
            CalculatorView { kind, amount in
                var draft = EntryDraft(kind: kind, wallet: model.wallets.first?.id)
                draft.amount = amount
                prepared = draft
            }
        }
        .sheet(isPresented: $adding, onDismiss: { prepared = nil }) { EntryEditor(draft: prepared ?? EntryDraft(wallet: model.wallets.first?.id)) }
        .sheet(isPresented: $addingWallet) { WalletEditor(base: model.settings.base) }
        .onChange(of: start) { _, value in if end < value { end = value } }
        .task(id: request) {
            let filter = request.filter
            let rows = model.searchRows
            if !filter.query.isEmpty { try? await Task.sleep(for: .milliseconds(140)) }
            guard !Task.isCancelled else { return }
            let work = Task.detached(priority: .userInitiated) { try SearchResult.build(rows, filter: filter) }
            let next = await withTaskCancellationHandler { try? await work.value } onCancel: { work.cancel() }
            guard let next, !Task.isCancelled else { return }
            withAnimation(MotionSystem.fade(reduced)) { result = next; limit = 60 }
        }
    }

    private func add() { if model.wallets.isEmpty { addingWallet = true } else { adding = true } }
}

private struct FlowChart: View {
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
