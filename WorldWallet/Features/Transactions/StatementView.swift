import SwiftUI

enum StatementColumn: String, CaseIterable {
    case date = "Entry date", amount = "Amount", type = "Entry type", category = "Category"
    case currency = "Currency", wallet = "Wallet", destination = "Destination wallet"
    case received = "Amount received", rate = "Actual rate", fee = "Fee", note = "Notes", origin = "Record source"
    var required: Bool { self == .date || self == .amount }
    var numeric: Bool { [.amount, .received, .rate, .fee].contains(self) }
    var width: CGFloat {
        switch self {
        case .date: return 142
        case .note: return 240
        case .type, .currency: return 100
        default: return 164
        }
    }
}

struct StatementView: View {
    @Environment(\.locale) private var locale
    let report: DashboardReport
    let table: Bool
    @Binding var sort: ReportOrder
    let columns: Set<StatementColumn>
    let hidden: Bool
    let open: (UUID) -> Void

    var body: some View {
        Group {
            if table {
                ScrollView(.horizontal) {
                    ScrollView(.vertical) {
                        LazyVStack(spacing: 0, pinnedViews: [.sectionHeaders]) {
                            Section {
                                ForEach(report.rows) { row in
                                    Button { open(row.id) } label: {
                                        HStack(spacing: 0) {
                                            ForEach(visible, id: \.self) { column in
                                                cell(column, row).frame(width: column.width, alignment: column.numeric ? .trailing : .leading)
                                                    .padding(.horizontal, 8)
                                            }
                                        }.font(.subheadline.monospacedDigit()).lineLimit(2)
                                            .frame(minHeight: 54).contentShape(Rectangle()).accessibilityElement(children: .combine)
                                    }.buttonStyle(.plain).overlay(alignment: .bottom) { Divider() }
                                }
                            } header: { header }
                        }.frame(width: width).padding(.bottom, 48)
                    }.frame(width: width)
                }.background(ColorTokens.panel).accessibilityIdentifier("statement.table")
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        if report.dates.isEmpty {
                            ForEach(report.rows) { row in item(row) }
                        } else {
                            ForEach(report.dates, id: \.self) { day in
                                Section {
                                    ForEach(report.days[day] ?? []) { row in item(row) }
                                } header: {
                                    StatementDayHeader(day: day, flows: report.dailyFlows[day] ?? [:], hidden: hidden)
                                }
                            }
                        }
                    }.padding(.horizontal, Spacing.inset).padding(.bottom, 48)
                }
            }
        }.scrollDismissesKeyboard(.interactively)
    }

    private var visible: [StatementColumn] { StatementColumn.allCases.filter(columns.contains) }
    private var width: CGFloat { visible.reduce(0) { $0 + $1.width + 16 } }

    private var header: some View {
        HStack(spacing: 0) {
            ForEach(visible, id: \.self) { column in
                Group {
                    if column.required {
                        Button {
                            if column == .date { sort = sort == .latest ? .earliest : .latest }
                            else { sort = sort == .largest ? .smallest : .largest }
                        } label: {
                            HStack(spacing: 5) {
                                Text(LocalizedStringKey(column.rawValue))
                                if sort.byAmount == (column == .amount) {
                                    Image(systemName: sort == .largest || sort == .latest ? "arrow.down" : "arrow.up")
                                }
                            }
                        }
                    } else { Text(LocalizedStringKey(column.rawValue)) }
                }.frame(width: column.width, alignment: column.numeric ? .trailing : .leading).padding(.horizontal, 8)
            }
        }.font(.caption.bold()).frame(minHeight: 44).background(.regularMaterial)
    }

    @ViewBuilder private func title(_ row: ReportRow) -> some View {
        if row.category == .fee { Text("Fee") }
        else if let name = row.entry.facts.category { Text(verbatim: name) }
        else if row.kind == .transfer { Text("Transfer") }
        else { Text("Uncategorized") }
    }

    @ViewBuilder private func cell(_ column: StatementColumn, _ row: ReportRow) -> some View {
        let e = row.entry
        switch column {
        case .date: Text(e.date, format: .dateTime.year().month().day().hour().minute())
        case .type: Text(LocalizedStringKey(row.kind.rawValue))
        case .category: title(row)
        case .amount: amount(row.amount, e.code)
        case .currency: Text(verbatim: e.code)
        case .wallet: Text(verbatim: row.wallet)
        case .destination: Text(verbatim: row.destination ?? "—")
        case .received:
            if let code = e.destinationCode { amount(e.facts.received, code) } else { Text("—") }
        case .rate:
            if let rate = e.facts.rate, let code = e.destinationCode {
                Text(verbatim: hidden ? "••••" : "\(CurrencyFormatter.rate(rate, locale)) \(code)/\(e.code)")
            } else { Text("—") }
        case .fee:
            if row.fee > 0 { amount(row.fee, e.code) }
            else if e.facts.charged > 0 && e.facts.chargeID != nil {
                VStack(alignment: .trailing) {
                    amount(e.facts.charged, e.facts.feeCode ?? e.code)
                    Text("Separate entry").font(.caption2).foregroundStyle(.secondary)
                }
            } else { Text("—") }
        case .note: Text(verbatim: e.facts.note.isEmpty ? "—" : e.facts.note)
        case .origin: Text(LocalizedStringKey(row.origin.rawValue))
        }
    }

    private func amount(_ value: Decimal, _ code: String) -> some View {
        let digits = Currency.byCode[code]?.minorUnits ?? 2
        let text = value.formatted(.number.precision(.fractionLength(digits)).locale(locale))
        return Text(verbatim: hidden ? "••••" : "\(text) \(code)")
            .monospacedDigit().minimumScaleFactor(0.7).privacySensitive()
    }

    private func item(_ row: ReportRow) -> some View {
        Button { open(row.id) } label: {
            StatementLine(row: row, hidden: hidden, showDate: report.dates.isEmpty)
        }
        .buttonStyle(TactileStyle())
        .accessibilityIdentifier("statement.entry." + (row.entry.facts.category ?? row.kind.rawValue))
    }
}

private struct StatementDayHeader: View {
    @Environment(\.locale) private var locale
    let day: Date
    let flows: [String: FlowTotals]
    let hidden: Bool

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                date.fixedSize()
                Spacer(minLength: 0)
                amounts.fixedSize(horizontal: true, vertical: false)
            }
            VStack(alignment: .leading, spacing: 4) { date; amounts }
        }
        .font(.caption).foregroundStyle(.secondary)
        .padding(.top, 12).padding(.bottom, 7)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("statement.day")
    }

    private var date: some View {
        Text(day, format: .dateTime.year().month().day().weekday(.abbreviated))
            .fontWeight(.semibold).foregroundStyle(.primary)
    }

    private var amounts: some View {
        VStack(alignment: .leading, spacing: 3) {
            if flows.isEmpty {
                Text("Transfers only · no income or expense")
            }
            ForEach(flows.keys.sorted(), id: \.self) { code in
                if let flow = flows[code] {
                    let income = hidden ? "••••" : CurrencyFormatter.money(flow.income, code, locale)
                    let expense = hidden ? "••••" : CurrencyFormatter.money(flow.expense, code, locale)
                    (Text("Income") + Text(verbatim: " \(income)   ") + Text("Expense") + Text(verbatim: " \(expense)"))
                        .monospacedDigit().privacySensitive()
                }
            }
        }
    }
}

private struct StatementLine: View {
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var type
    let row: ReportRow
    let hidden: Bool
    let showDate: Bool

    private var accent: Color {
        switch row.kind {
        case .income: return ColorTokens.jade
        case .expense: return ColorTokens.adaptive(.init(red: 0.58, green: 0.27, blue: 0.20, alpha: 1),
                                                   .init(red: 0.97, green: 0.65, blue: 0.53, alpha: 1))
        case .transfer: return ColorTokens.adaptive(.init(red: 0.13, green: 0.37, blue: 0.53, alpha: 1),
                                                    .init(red: 0.53, green: 0.78, blue: 0.97, alpha: 1))
        }
    }

    private var category: Text {
        if row.category == .fee { return Text("Fee") }
        if row.kind == .transfer { return Text("Transfer") }
        if let name = row.entry.facts.category, !name.isEmpty { return Text(verbatim: name) }
        return Text("Uncategorized")
    }

    private var heading: Text {
        if let purpose = row.purpose { return Text(verbatim: purpose) }
        return category
    }

    private var account: Text {
        let path = Text(verbatim: row.feeOnly ? row.wallet : row.path)
        if row.purpose != nil { return category + Text(verbatim: " · ") + path }
        return path
    }

    private var money: some View {
        let sign = row.kind == .expense ? "−" : row.kind == .income ? "+" : "→ "
        return Text(verbatim: hidden ? "••••" : sign + CurrencyFormatter.money(row.amount, row.entry.code, locale))
            .font(.body.weight(.semibold)).monospacedDigit().foregroundStyle(accent)
            .lineLimit(1).minimumScaleFactor(0.65).privacySensitive()
            .accessibilityLabel(Text(LocalizedStringKey(row.kind.rawValue)) + Text(verbatim: " ") +
                (hidden ? Text("Amount hidden") : Text(verbatim: CurrencyFormatter.money(row.amount, row.entry.code, locale))))
    }

    private var metadata: some View {
        HStack(spacing: 5) {
            if showDate { Text(row.entry.date, format: .dateTime.year().month().day()) }
            Text(row.entry.date, format: .dateTime.hour().minute())
            Text(verbatim: "·")
            Text(LocalizedStringKey(row.origin.rawValue))
        }
        .font(.caption2).foregroundStyle(.secondary)
    }

    @ViewBuilder private var extra: some View {
        if row.kind == .transfer, let code = row.entry.destinationCode, row.entry.facts.received > 0 {
            HStack(spacing: 4) {
                Text("Amount received")
                MoneyText(amount: row.entry.facts.received, code: code, hidden: hidden)
            }
        }
        if row.entry.facts.charged > 0 && !row.feeOnly {
            HStack(spacing: 4) {
                Text("Fee")
                MoneyText(amount: row.entry.facts.charged, code: row.entry.facts.feeCode ?? row.entry.code, hidden: hidden)
            }
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: row.symbol)
                .font(.system(size: 16, weight: .medium)).foregroundStyle(accent)
                .frame(width: 36, height: 36).background(accent.opacity(0.11), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                if type.isAccessibilitySize {
                    heading.font(.body.weight(.medium))
                    money
                } else {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            heading.font(.body.weight(.medium)).lineLimit(1).frame(minWidth: 72, alignment: .leading)
                            Spacer(minLength: 0)
                            money.fixedSize(horizontal: true, vertical: false)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            heading.font(.body.weight(.medium)).lineLimit(2)
                            money
                        }
                    }
                }
                account.font(.subheadline).foregroundStyle(.secondary).lineLimit(type.isAccessibilitySize ? nil : 2)
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        metadata
                        Spacer(minLength: 0)
                        extra
                    }.fixedSize(horizontal: true, vertical: false)
                    VStack(alignment: .leading, spacing: 3) { metadata; extra }
                }.font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 13).padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ColorTokens.panel, in: RoundedRectangle(cornerRadius: CornerRadius.row, style: .continuous))
        .contentShape(Rectangle()).padding(.bottom, 5)
        .accessibilityElement(children: .combine)
    }
}
