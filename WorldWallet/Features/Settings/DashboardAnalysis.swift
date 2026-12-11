import SwiftUI
import Charts

private extension Decimal {
    var chartValue: Double { NSDecimalNumber(decimal: self).doubleValue }
}

struct ReportHeadline: View {
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceMotion) private var reduced
    let report: DashboardReport
    let code: String
    let hidden: Bool
    @State private var compare = false

    var body: some View {
        let now = report.totals, last = report.previous
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Net cash flow", systemImage: "arrow.up.arrow.down")
                Spacer()
                Text(verbatim: code).font(Typography.code)
            }.font(.subheadline.weight(.medium)).foregroundStyle(ColorTokens.mint)
            HStack {
                MoneyText(amount: now.net, code: code, hidden: hidden).font(Typography.figure)
                    .lineLimit(1).minimumScaleFactor(0.5)
                Spacer(minLength: 2)
                delta(now.net, last.net)
            }
            Divider().overlay(.white.opacity(0.25))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .topLeading), count: type.isAccessibilitySize ? 1 : 3),
                      alignment: .leading, spacing: 14) {
                metric("Income", now.income, last.income)
                metric("Expense", now.expense, last.expense)
                metric("Transfer", now.transfer, last.transfer)
                metric("Daily expense", report.daily, last.expense / Decimal(report.priorDays))
                metric("Fee", now.fees, last.fees)
                metric("Total entries", Decimal(now.count), Decimal(last.count), count: true)
            }
            if let prior = report.prior {
                Button { withAnimation(MotionSystem.spring(reduced)) { compare.toggle() } } label: {
                    HStack {
                        Image(systemName: "calendar")
                        Text("Previous period")
                        Spacer()
                        Text(prior.start, format: .dateTime.month().day())
                        Text("–")
                        Text(prior.end.addingTimeInterval(-1), format: .dateTime.month().day())
                        Image(systemName: compare ? "chevron.up" : "chevron.down")
                    }.font(.caption).foregroundStyle(ColorTokens.mint).frame(minHeight: 32).contentShape(Rectangle())
                }.buttonStyle(TactileStyle())
                if compare {
                    Text("Compared through today. No percentage for a zero baseline or missing rates.")
                        .font(.caption).foregroundStyle(ColorTokens.mint)
                    if !hidden {
                        HStack {
                            Text("Net cash flow"); Spacer()
                            MoneyText(amount: last.net, code: code)
                        }.font(.subheadline)
                    }
                }
            }
        }.padding(Spacing.inset).foregroundStyle(.white)
            .background(ColorTokens.ink, in: RoundedRectangle(cornerRadius: CornerRadius.card))
            .accessibilityIdentifier("dashboard.headline")
    }

    private func metric(_ label: LocalizedStringKey, _ value: Decimal, _ prior: Decimal, count: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption).foregroundStyle(ColorTokens.mint)
            Text(verbatim: hidden && !count ? "••••" : value.formatted(.number.precision(.fractionLength(count ? 0 : Currency.byCode[code]?.minorUnits ?? 2)).locale(locale)))
                .font(.subheadline.weight(.semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.55)
                .contentTransition(reduced || hidden ? .identity : .numericText()).privacySensitive()
            delta(value, prior)
        }
    }

    @ViewBuilder private func delta(_ value: Decimal, _ previous: Decimal) -> some View {
        if report.prior != nil && !hidden {
            let change = report.comparable ? ReportTotals.change(value, previous) : nil
            Text(verbatim: change.map { ($0 > 0 ? "+" : "") + $0.formatted(.percent.precision(.fractionLength(1)).locale(locale)) } ?? "—")
                .font(.caption2.monospacedDigit()).foregroundStyle(.white.opacity(0.78))
                .lineLimit(1).minimumScaleFactor(0.65).privacySensitive()
        }
    }
}

private enum AnalysisTab: String, CaseIterable {
    case trends = "Trends", categories = "Categories", wallets = "Wallet", history = "History"
}

typealias ReportDrill = ((inout DashboardFilter) -> Void) -> Void

struct DashboardAnalysis: View {
    @Environment(LedgerViewModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.calendar) private var calendar
    @State private var tab = AnalysisTab.trends
    @State private var annual = false
    @State private var expenses = true
    let report: DashboardReport
    @Binding var scale: TimeScale
    let drill: ReportDrill
    private var code: String { model.settings.base }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Picker("Analysis", selection: $tab) {
                ForEach(AnalysisTab.allCases, id: \.self) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
            }.pickerStyle(.segmented)
            if model.settings.hidden { Label("Amounts hidden", systemImage: "eye.slash").foregroundStyle(.secondary) }
            else {
                switch tab {
                case .trends:
                    HStack {
                        SectionTitle("Cash flow")
                        Picker("Group by", selection: $scale) {
                            ForEach(TimeScale.allCases, id: \.self) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
                        }.labelsHidden()
                    }
                    TrendChart(buckets: report.points, code: code, scale: scale, drill: drill).id(scale)
                case .categories:
                    Picker("Category breakdown", selection: $expenses) {
                        Text("Expense").tag(true); Text("Income").tag(false)
                    }.pickerStyle(.segmented)
                    CategoryChart(slices: expenses ? report.expenses : report.income, code: code,
                                  kind: expenses ? .expense : .income, drill: drill).id(expenses)
                case .wallets: walletAnalysis
                case .history: history
                }
            }
        }.padding(16).background(ColorTokens.panel, in: RoundedRectangle(cornerRadius: CornerRadius.card))
            .animation(MotionSystem.spring(reduced), value: tab)
            .animation(MotionSystem.fade(reduced), value: expenses)
            .sensoryFeedback(.selection, trigger: tab) { _, _ in model.settings.haptics }
    }

    private var walletAnalysis: some View {
        LazyVStack(alignment: .leading, spacing: 14) {
            SectionTitle("Wallet activity")
            Text("Usage counts both wallets in a transfer.").font(.caption).foregroundStyle(.secondary)
            ForEach(report.wallets) { wallet in
                Button { drill { $0.wallet = wallet.id } } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        let share = Double(wallet.totals.count) / Double(max(report.touches, 1))
                        HStack {
                            Text(verbatim: wallet.name).font(.headline)
                            Spacer()
                            Text(verbatim: "\(wallet.totals.count) · " + share.formatted(.percent.precision(.fractionLength(1))))
                                .font(Typography.code)
                        }
                        ProgressView(value: share)
                        amount("Income", wallet.totals.income)
                        amount("Expense", wallet.totals.expense)
                        if wallet.totals.transfer != 0 { amount("Sent", wallet.totals.transfer) }
                        if wallet.received != 0 { amount("Received", wallet.received) }
                        if wallet.totals.fees != 0 { amount("Fee", wallet.totals.fees) }
                    }.contentShape(Rectangle())
                }.buttonStyle(TactileStyle())
                Divider()
            }
            if !report.flows.isEmpty {
                SectionTitle("Money movement")
                ForEach(report.flows) { flow in
                    HStack {
                        Text(verbatim: flow.label)
                        Spacer()
                        Text(verbatim: "×\(flow.count)").foregroundStyle(.secondary)
                        MoneyText(amount: flow.amount, code: code)
                    }.font(.subheadline)
                }
            }
        }
    }

    private var history: some View {
        let buckets = annual ? report.years : report.months
        return LazyVStack(alignment: .leading, spacing: 12) {
            Picker("Summary", selection: $annual) { Text("Monthly").tag(false); Text("Yearly").tag(true) }.pickerStyle(.segmented)
            TrendChart(buckets: buckets, code: code, scale: annual ? .year : .month, drill: drill).id(annual)
            ForEach(buckets.reversed()) { bucket in
                let t = bucket.totals
                Divider()
                Button { drill { $0.focus(bucket.interval, calendar: calendar) } } label: {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            if annual { Text(bucket.id, format: .dateTime.year()) }
                            else { Text(bucket.id, format: .dateTime.year().month()) }
                            Spacer(); Image(systemName: "chevron.right").font(.caption)
                        }.font(.headline)
                        amount("Net cash flow", t.net)
                        amount("Income", t.income); amount("Expense", t.expense); amount("Transfer", t.transfer)
                    }.contentShape(Rectangle())
                }.buttonStyle(TactileStyle())
            }
        }
    }

    private func amount(_ key: LocalizedStringKey, _ value: Decimal) -> some View {
        HStack {
            Text(key).foregroundStyle(.secondary); Spacer()
            MoneyText(amount: value, code: code)
        }.font(.subheadline)
    }
}

private struct TrendChart: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.accessibilityReduceMotion) private var reduced
    let buckets: [ReportBucket]
    let code: String
    let scale: TimeScale
    let drill: ReportDrill
    @State private var index: Int?
    @State private var page = 0
    @State private var drawn = false
    private let pageSize = 32
    private var lastPage: Int { max(0, (buckets.count - 1) / pageSize) }
    private var window: ArraySlice<ReportBucket> {
        let end = max(0, buckets.count - min(page, lastPage) * pageSize)
        return buckets[max(0, end - pageSize)..<end]
    }
    private var highlighted: ReportBucket? {
        if let index, window.indices.contains(index) { return buckets[index] }
        return window.last
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if lastPage > 0 {
                HStack {
                    Button("Earlier") { page += 1; index = nil }.disabled(page >= lastPage)
                    Spacer()
                    Button("Later") { page -= 1; index = nil }.disabled(page == 0)
                }.font(.caption)
            }
            if let bucket = highlighted {
                graph
                Button {
                    drill { $0.focus(bucket.interval, calendar: calendar) }
                } label: {
                    VStack(alignment: .leading, spacing: 7) {
                        HStack {
                            Text(bucket.id, format: .dateTime.year().month().day())
                            let end = bucket.interval.end.addingTimeInterval(-1)
                            if !calendar.isDate(bucket.id, inSameDayAs: end) {
                                Text("–"); Text(end, format: .dateTime.month().day())
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                        }.font(.caption.weight(.semibold))
                        legend("Income", bucket.totals.income, ColorTokens.jade)
                        legend("Expense", bucket.totals.expense, ColorTokens.color("clay"))
                        legend("Transfer", bucket.totals.transfer, ColorTokens.color("ocean"))
                    }.contentShape(Rectangle())
                }.buttonStyle(TactileStyle()).accessibilityIdentifier("dashboard.bucket")
            }
        }.onAppear { withAnimation(MotionSystem.spring(reduced)) { drawn = true } }
            .onChange(of: buckets.last?.id) { _, _ in index = nil; page = 0 }
    }

    private var graph: some View {
        Chart {
            ForEach(window.indices, id: \.self) { i in
                let t = buckets[i].totals
                BarMark(x: .value("Period", i), y: .value("Income", drawn ? t.income.chartValue : 0))
                    .position(by: .value("Type", "Income")).foregroundStyle(ColorTokens.jade).cornerRadius(3)
                BarMark(x: .value("Period", i), y: .value("Expense", drawn ? t.expense.chartValue : 0))
                    .position(by: .value("Type", "Expense")).foregroundStyle(ColorTokens.color("clay")).cornerRadius(3)
                BarMark(x: .value("Period", i), y: .value("Transfer", drawn ? t.transfer.chartValue : 0))
                    .position(by: .value("Type", "Transfer")).foregroundStyle(ColorTokens.color("ocean")).cornerRadius(3)
            }
            if let index, window.indices.contains(index) {
                RuleMark(x: .value("Period", index)).foregroundStyle(Color.secondary.opacity(0.5))
            }
        }.chartXScale(domain: (Double(window.startIndex) - 0.5)...(Double(window.endIndex) - 0.5))
            .chartXAxis {
                AxisMarks(values: Array(stride(from: window.startIndex, to: window.endIndex, by: max(1, (window.count + 3) / 4)))) { value in
                    if let i = value.as(Int.self), buckets.indices.contains(i) {
                        AxisValueLabel {
                            switch scale {
                            case .year: Text(buckets[i].id, format: .dateTime.year())
                            case .month: Text(buckets[i].id, format: .dateTime.year(.twoDigits).month(.twoDigits))
                            case .day, .week: Text(buckets[i].id, format: .dateTime.month(.twoDigits).day())
                            }
                        }
                    }
                }
            }
            .chartLegend(.hidden).chartXSelection(value: Binding<Int?>(get: { index }, set: { value in
                if let value, window.indices.contains(value) { index = value }
            }))
            .frame(height: 154).animation(MotionSystem.spring(reduced), value: page)
            .accessibilityLabel("Cash flow")
    }

    private func legend(_ title: LocalizedStringKey, _ amount: Decimal, _ color: Color) -> some View {
        HStack {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(title).foregroundStyle(.secondary)
            Spacer(); MoneyText(amount: amount, code: code)
        }.font(.subheadline)
    }
}

private struct CategoryChart: View {
    @Environment(\.accessibilityReduceMotion) private var reduced
    let slices: [CategorySlice]
    let code: String
    let kind: EntryKind
    let drill: ReportDrill
    @State private var angle: Double?
    @State private var focused: ReportCategory?
    private var total: Decimal { slices.reduce(0) { $0 + $1.amount } }
    private func color(_ i: Int) -> Color { ColorTokens.color(ColorTokens.colors[i % ColorTokens.colors.count]) }

    var body: some View {
        let sum = total
        if slices.isEmpty {
            Text("No priced entries in this category.").font(.subheadline).foregroundStyle(.secondary)
        } else {
            Chart {
                ForEach(slices.indices, id: \.self) { i in
                    SectorMark(angle: .value("Amount", slices[i].amount.chartValue),
                               innerRadius: .ratio(0.7), outerRadius: .ratio(focused == slices[i].id ? 1 : 0.92), angularInset: 1)
                        .cornerRadius(3).foregroundStyle(color(i))
                        .opacity(focused == nil || focused == slices[i].id ? 1 : 0.55)
                }
            }.chartAngleSelection(value: $angle).frame(height: 180)
                .overlay {
                    VStack {
                        if let selected = slices.first(where: { $0.id == focused }) {
                            label(selected).font(.caption)
                            MoneyText(amount: selected.amount, code: code).font(.headline)
                        } else {
                            Text(LocalizedStringKey(kind.rawValue)).font(.caption).foregroundStyle(.secondary)
                            MoneyText(amount: sum, code: code).font(.headline)
                        }
                    }.lineLimit(1).minimumScaleFactor(0.6).frame(width: 110).allowsHitTesting(false)
                }
                .onChange(of: angle) { _, value in
                    guard let value else { return }
                    var offset = 0.0
                    focused = slices.first { slice in offset += slice.amount.chartValue; return offset >= value }?.id
                }.animation(MotionSystem.spring(reduced), value: focused)
            LazyVStack(spacing: 0) {
                ForEach(slices.indices, id: \.self) { i in
                    let slice = slices[i]
                    Button { drill { $0.category = slice.id; $0.kind = kind } } label: {
                        HStack {
                            Circle().fill(color(i)).frame(width: 8, height: 8)
                            label(slice).lineLimit(2)
                            Spacer()
                            Text((slice.amount / sum).formatted(.percent.precision(.fractionLength(1))))
                                .foregroundStyle(.secondary).font(.caption)
                            MoneyText(amount: slice.amount, code: code)
                            Image(systemName: "chevron.right").font(.caption2)
                        }.font(.subheadline).frame(minHeight: 44).contentShape(Rectangle())
                    }.buttonStyle(TactileStyle())
                }
            }
        }
    }

    @ViewBuilder private func label(_ slice: CategorySlice) -> some View {
        if let name = slice.name { Text(verbatim: name) }
        else { Text(slice.id == .fee ? "Fee" : "Uncategorized") }
    }
}
