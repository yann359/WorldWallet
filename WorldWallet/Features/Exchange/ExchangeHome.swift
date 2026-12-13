import SwiftUI

struct ExchangeHome: View {
    private enum Side: String, Identifiable { case from, to; var id: Self { self } }
    @Environment(LedgerViewModel.self) private var model
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var from = "USD"
    @State private var to = "CNY"
    @State private var input = "1"
    @State private var active = Side.from
    @State private var picker: Side?
    @State private var swaps = 0
    @State private var conversion: EntryDraft?
    @FocusState private var focus: Side?

    @Environment(\.scenePhase) private var phase
    private var pair: CurrencyPair { CurrencyPair(from: from, to: to) }
    private var table: RateTable { model.quote(for: pair)?.table ?? RateTable(base: from, rates: [:]) }
    private var amount: Decimal? {
        let separator = locale.decimalSeparator ?? "."
        let value = input.hasSuffix(separator) ? String(input.dropLast()) : input
        return try? AmountFormatter.parse(value, scale: 15, locale: locale)
    }
    private func code(_ side: Side) -> String { side == .from ? from : to }
    private func value(_ side: Side) -> String {
        if side == active { return input }
        guard let amount,
              let result = table.convert(amount, from: code(active), to: code(side)) else { return "" }
        let digits = Currency.byCode[code(side)]?.minorUnits ?? 2
        return AmountFormatter.rounded(result, scale: digits).formatted(.number.grouping(.never).precision(.fractionLength(0...digits)).locale(locale))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.section) {
                VStack(spacing: 0) {
                    field(.from, label: "From")
                    HStack {
                        Rectangle().fill(.quaternary).frame(height: 1)
                        Button {
                            focus = nil
                            withAnimation(MotionSystem.spring(reduced)) {
                                let previous = from
                                from = to
                                to = previous
                                swaps += 1
                            }
                        } label: {
                            Image(systemName: "arrow.up.arrow.down").rotationEffect(.degrees(reduced ? 0 : Double(swaps) * 180))
                                .frame(width: 44, height: 44).background(ColorTokens.mint, in: Circle()).foregroundStyle(ColorTokens.ink)
                        }.buttonStyle(TactileStyle()).accessibilityLabel("Swap currencies")
                    }
                    field(.to, label: "To")
                }.padding(Spacing.inset).background(ColorTokens.panel, in: RoundedRectangle(cornerRadius: CornerRadius.card))
                if !input.isEmpty && amount == nil {
                    FormError(error: .invalidAmount)
                }
                VStack(alignment: .leading, spacing: Spacing.gap) {
                    SectionTitle("Reference rate")
                    if let rate = table.rate(from: from, to: to) {
                        Text(verbatim: "1 \(from) = \(CurrencyFormatter.rate(rate, locale)) \(to)")
                            .font(.title3.monospacedDigit()).contentTransition(reduced ? .opacity : .numericText())
                    } else {
                        Text("Rate unavailable for this pair").foregroundStyle(.secondary)
                    }
                    if from != to { QuoteStamp(pair: pair) }
                    Button { Task { await model.refresh(pairs: [pair]) } } label: {
                        HStack { if model.refreshing { ProgressView() } else { Image(systemName: "arrow.clockwise") }
                            Text(model.refreshing ? "Refreshing rates" : "Refresh rates")
                        }
                    }.buttonStyle(.bordered).disabled(model.refreshing || from == to)
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.padding(Spacing.inset)
        }
        .background(ColorTokens.paper).navigationTitle("Exchange")
        .scrollDismissesKeyboard(.interactively)
        .task(id: "\(phase)-\(from)-\(to)") {
            if phase == .active, from != to { await model.refreshIfNeeded([pair]) }
        }
        .refreshable { if from != to { await model.refresh(pairs: [pair]) } }
        .sheet(item: $picker) { side in
            CurrencyPicker(selected: code(side)) { new in if side == .from { from = new } else { to = new } }
        }
        .sheet(item: $conversion) { EntryEditor(draft: $0) }
        .toolbar {
            if from != to, model.wallets.contains(where: { $0.code == from }), model.wallets.contains(where: { $0.code == to }) {
                ToolbarItem(placement: .primaryAction) {
                    Button("Record conversion", systemImage: "square.and.pencil") {
                        let sources = model.wallets.filter { $0.code == from }, targets = model.wallets.filter { $0.code == to }
                        var draft = EntryDraft(kind: .transfer, wallet: sources.count == 1 ? sources[0].id : nil)
                        draft.operation = .exchange
                        draft.target = targets.count == 1 ? targets[0].id : nil
                        draft.amount = value(.from)
                        conversion = draft
                    }
                }
            }
            ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Done") { focus = nil } }
        }
    }

    private func field(_ side: Side, label: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text(label).foregroundStyle(.secondary)
                Spacer()
                Button { focus = nil; picker = side } label: {
                    HStack { Text(verbatim: code(side)).font(.headline); Image(systemName: "chevron.down").font(.caption) }
                }.buttonStyle(.bordered).accessibilityIdentifier(side == .from ? "exchange.from" : "exchange.to")
            }
            TextField("—", text: Binding(get: { value(side) }, set: { active = side; input = $0 }))
                .font(Typography.figure).monospacedDigit().keyboardType(.decimalPad).focused($focus, equals: side)
                .contentTransition(reduced ? .opacity : .numericText())
                .animation(MotionSystem.fade(reduced), value: value(side))
                .accessibilityLabel(label)
                .accessibilityIdentifier(side == .from ? "exchange.source.amount" : "exchange.target.amount")
            Text(verbatim: Currency.byCode[code(side)]?.name(in: locale) ?? code(side))
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct QuoteStamp: View {
    @Environment(LedgerViewModel.self) private var model
    let pair: CurrencyPair
    var body: some View {
        if let quote = model.quote(for: pair) {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: "\(quote.provider) · \(quote.quotedDay)").font(Typography.code)
                Text(quote.usableForValuation() ? "Daily reference · saved on device" : "Historical quote · excluded from asset totals")
                    .font(.caption)
                if model.showingCache(for: pair) { Text("Showing last saved rates").font(.caption) }
            }.foregroundStyle(.secondary)
        } else if !model.refreshing {
            Text("Refresh to download daily reference rates.").font(.footnote).foregroundStyle(.secondary)
        }
    }
}
