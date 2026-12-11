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
                        }.frame(width: width)
                    }.frame(width: width)
                }.background(ColorTokens.panel).accessibilityIdentifier("statement.table")
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                        if sort.byAmount {
                            ForEach(report.rows) { row in item(row) }
                        } else {
                            ForEach(report.dates, id: \.self) { day in
                                Section {
                                    ForEach(report.days[day] ?? []) { row in item(row) }
                                } header: {
                                    Text(day, format: .dateTime.year().month().day().weekday())
                                        .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                                        .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 9)
                                        .background(ColorTokens.paper)
                                }
                            }
                        }
                    }.padding(.horizontal, Spacing.inset).padding(.bottom, Spacing.section)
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
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 9) {
                    Image(systemName: row.kind == .transfer ? "arrow.left.arrow.right" : row.kind == .income ? "arrow.down.left" : "arrow.up.right")
                        .font(.subheadline.bold()).foregroundStyle(ColorTokens.jade)
                    title(row).font(.body.weight(.medium)).lineLimit(1)
                    Spacer(minLength: 3)
                    MoneyText(amount: row.kind == .expense ? -row.amount : row.amount, code: row.entry.code, hidden: hidden)
                        .font(.body.weight(.medium)).lineLimit(1).minimumScaleFactor(0.7)
                }
                HStack {
                    Text(verbatim: row.path)
                    Spacer()
                    if row.kind == .transfer, let code = row.entry.destinationCode {
                        amount(row.entry.facts.received, code)
                    } else { Text(LocalizedStringKey(row.origin.rawValue)) }
                }.font(.caption).foregroundStyle(.secondary)
                HStack {
                    if sort.byAmount { Text(row.entry.date, format: .dateTime.year().month().day()) }
                    Text(row.entry.date, format: .dateTime.hour().minute())
                    if !row.entry.facts.note.isEmpty { Text(verbatim: row.entry.facts.note).lineLimit(1) }
                    Spacer(minLength: 2)
                    if row.entry.facts.charged > 0 && !row.feeOnly {
                        Text("Fee")
                        amount(row.entry.facts.charged, row.entry.facts.feeCode ?? row.entry.code)
                    }
                }.font(.caption2).foregroundStyle(.secondary)
            }.padding(14).background(ColorTokens.panel, in: RoundedRectangle(cornerRadius: CornerRadius.row))
                .accessibilityElement(children: .combine)
        }.buttonStyle(TactileStyle()).padding(.bottom, 7)
            .accessibilityIdentifier("statement.entry." + (row.entry.facts.category ?? row.kind.rawValue))
    }
}
