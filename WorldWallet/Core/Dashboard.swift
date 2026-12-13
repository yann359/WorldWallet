import Foundation

enum RecordOrigin: String, CaseIterable, Sendable {
    case manual = "Manual entry", shortcut = "Shortcuts", recurring = "Recurring investment", legacy = "Source not recorded"
}

/// Value-only fields on the existing disposable search index. No SwiftData object crosses actors.
struct EntryFacts: Sendable {
    var origin: RecordOrigin = .legacy
    var categoryID: UUID?
    var category: String?
    var note = ""
    var received: Decimal = 0
    var rate: Decimal?
    var savedBase: String?
    var savedRate: Decimal?
    var quotedDay: String?
    var chargeID: UUID?
    var charged: Decimal = 0
    var feeCode: String?
    var feeRate: Decimal?
    var operation: String?
}

enum DashboardPeriod: String, CaseIterable, Sendable {
    case today = "Today", week = "This week", month = "This month", quarter = "This quarter"
    case year = "This year", all = "All dates", custom = "Custom dates"
}

enum TimeScale: String, CaseIterable, Sendable {
    case day = "Daily", week = "Weekly", month = "Monthly", year = "Yearly"
    var unit: Calendar.Component {
        switch self {
        case .day: return .day
        case .week: return .weekOfYear
        case .month: return .month
        case .year: return .year
        }
    }
}

enum ReportOrder: String, CaseIterable, Sendable {
    case latest = "Newest first", earliest = "Oldest first", largest = "Amount high to low", smallest = "Amount low to high"
    var byAmount: Bool { self == .largest || self == .smallest }
}

enum ReportCategory: Hashable, Sendable {
    case named(UUID), fee, uncategorized
}

struct DashboardFilter: Equatable, Sendable {
    var period = DashboardPeriod.all
    var from = Date.now
    var through = Date.now
    var kind: EntryKind?
    var wallet: UUID?
    var currency: String?
    var category: ReportCategory?
    var origin: RecordOrigin?
    var lower: Decimal?
    var upper: Decimal?
    var text = ""
    var sort = ReportOrder.latest
    var scale = TimeScale.day
    var constrained: Bool {
        wallet != nil || currency != nil || category != nil || origin != nil || lower != nil || upper != nil ||
        !text.isEmpty || kind != nil || period != .all
    }

    mutating func focus(_ interval: DateInterval, calendar: Calendar) {
        period = .custom
        from = calendar.startOfDay(for: interval.start)
        through = calendar.startOfDay(for: interval.end.addingTimeInterval(-1))
    }

    // Half-open local calendar boundaries handle daylight-saving days and the final date's last fraction of a second.
    func windows(now: Date, calendar c: Calendar) -> (current: DateInterval?, prior: DateInterval?) {
        func add(_ unit: Calendar.Component, _ value: Int, _ date: Date) -> Date {
            c.date(byAdding: unit, value: value, to: date) ?? date
        }
        let today = c.startOfDay(for: now)
        let end = add(.day, 1, today)
        let start: Date, prior: Date
        switch period {
        case .all: return (nil, nil)
        case .custom:
            let first = c.startOfDay(for: min(from, through))
            let last = add(.day, 1, c.startOfDay(for: max(from, through)))
            let days = c.dateComponents([.day], from: first, to: last).day ?? 1
            return (DateInterval(start: first, end: last), DateInterval(start: add(.day, -days, first), end: first))
        case .today: start = today; prior = add(.day, -1, start)
        case .week:
            start = c.dateInterval(of: .weekOfYear, for: today)?.start ?? today
            prior = add(.day, -7, start)
        case .month, .quarter:
            let month = c.dateInterval(of: .month, for: today)?.start ?? today
            start = period == .month ? month : add(.month, -((c.component(.month, from: month) - 1) % 3), month)
            prior = add(.month, period == .month ? -1 : -3, start)
        case .year:
            start = c.dateInterval(of: .year, for: today)?.start ?? today
            prior = add(.year, -1, start)
        }
        let elapsed = c.dateComponents([.day], from: start, to: end).day ?? 1
        return (DateInterval(start: start, end: end), DateInterval(start: prior, end: min(start, add(.day, elapsed, prior))))
    }
}

struct ReportRow: Identifiable, Sendable {
    let entry: SearchEntry
    let wallet: String
    let destination: String?
    let origin: RecordOrigin
    let linkedTo: UUID?
    let feeOnly: Bool
    let value: Decimal?
    let feeValue: Decimal?
    var id: UUID { entry.id }
    var kind: EntryKind { feeOnly ? .expense : entry.kind }
    var amount: Decimal { feeOnly ? entry.fee : entry.amount }
    var category: ReportCategory {
        if feeOnly || linkedTo != nil { return .fee }
        return entry.facts.categoryID.map(ReportCategory.named) ?? .uncategorized
    }
    // Linked charges are already ordinary expense rows. Only embedded fees add to the parent's expense.
    var embedded: Decimal { feeOnly || linkedTo != nil ? 0 : feeValue ?? 0 }
    var originalFee: Decimal { feeOnly || linkedTo != nil || !feeCounted ? 0 : entry.fee }
    var symbol: String {
        if category == .fee { return "percent" }
        if kind == .transfer { return "arrow.left.arrow.right" }
        return EntrySymbol.category(entry.facts.category)
    }

    var purpose: String? {
        let note = entry.facts.note.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !note.isEmpty, note != "—", note != "-", !feeOnly,
              !(category == .fee && note == "Fee"),
              note.caseInsensitiveCompare(entry.facts.category ?? "") != .orderedSame,
              note.caseInsensitiveCompare(wallet) != .orderedSame else { return nil }
        return note
    }
    var fee: Decimal { linkedTo != nil || feeOnly ? amount : (feeCounted ? entry.fee : 0) }
    var feeCounted = true
    var path: String { [wallet, destination].compactMap { $0 }.joined(separator: " → ") }
}

struct ReportTotals: Sendable, Equatable {
    var income: Decimal = 0
    var expense: Decimal = 0
    var transfer: Decimal = 0
    var fees: Decimal = 0
    var count = 0
    var missing = 0
    var net: Decimal { income - expense }
    mutating func include(_ row: ReportRow) {
        count += 1
        if row.value == nil || row.feeValue == nil { missing += 1 }
        let amount = row.value ?? 0
        switch row.kind {
        case .income: income += amount
        case .expense: expense += amount
        case .transfer: transfer += amount
        }
        expense += row.embedded
        fees += row.feeValue ?? 0
    }
    static func change(_ current: Decimal, _ prior: Decimal) -> Decimal? {
        prior == 0 ? nil : (current - prior) / abs(prior)
    }
}

struct ReportBucket: Identifiable, Sendable {
    let interval: DateInterval
    let totals: ReportTotals
    var id: Date { interval.start }
}
struct CategorySlice: Identifiable, Sendable {
    let id: ReportCategory
    let name: String?
    let amount: Decimal
}
struct WalletActivity: Identifiable, Sendable {
    let id: UUID
    let name: String
    var totals = ReportTotals()
    var received: Decimal = 0
}
struct TransferRoute: Hashable, Sendable {
    let from: UUID
    let to: UUID
}
struct ReportFlow: Identifiable, Sendable {
    let id: TransferRoute
    let label: String
    var amount: Decimal = 0
    var count = 0
}
struct DashboardReport: Sendable {
    var rows: [ReportRow] = []
    var days: [Date: [ReportRow]] = [:]
    var dates: [Date] = []
    var dailyFlows: [Date: [String: FlowTotals]] = [:]
    var currencyFlows: [String: FlowTotals] = [:]
    var totals = ReportTotals()
    var previous = ReportTotals()
    var current: DateInterval?
    var prior: DateInterval?
    var dayCount = 1
    var priorDays = 1
    var missingCodes = Set<String>()
    var excludedByRange = 0
    var points: [ReportBucket] = []
    var months: [ReportBucket] = []
    var years: [ReportBucket] = []
    var expenses: [CategorySlice] = []
    var income: [CategorySlice] = []
    var wallets: [WalletActivity] = []
    var flows: [ReportFlow] = []
    var touches = 0
    var daily: Decimal { totals.expense / Decimal(dayCount) }
    var comparable: Bool { prior != nil && totals.missing == 0 && previous.missing == 0 && excludedByRange == 0 }
}

struct DashboardLedger: Sendable {
    let entries: [SearchEntry]
    let names: [UUID: String]
    let base: String

    func report(_ filter: DashboardFilter, now: Date = .now, calendar c: Calendar = .current) throws -> DashboardReport {
        var result = DashboardReport()
        let windows = filter.windows(now: now, calendar: c)
        result.current = windows.current
        result.prior = windows.prior
        let precision = Currency.byCode[base]?.minorUnits ?? 2
        var parents: [UUID: SearchEntry] = [:]
        for (i, entry) in entries.enumerated() {
            if i.isMultiple(of: 256) { try Task.checkCancellation() }
            if let id = entry.facts.chargeID { parents[id] = entry }
        }
        let term = filter.text.trimmingCharacters(in: .whitespacesAndNewlines)
        var months: [Date: ReportTotals] = [:], years: [Date: ReportTotals] = [:], points: [Date: ReportTotals] = [:]
        var expenses: [ReportCategory: Decimal] = [:], income: [ReportCategory: Decimal] = [:]
        var categories: [ReportCategory: String] = [:]
        var activity: [UUID: WalletActivity] = [:], routes: [TransferRoute: ReportFlow] = [:]
        var first: Date?, last: Date?
        var cachedDay: DateInterval?, month = now, year = now, point = now

        func factor(_ e: SearchEntry) -> Decimal? {
            if e.code == base { return 1 }
            if e.destinationCode == base, e.facts.received > 0, e.amount > 0 { return e.facts.received / e.amount }
            if e.facts.savedBase == base, let value = e.facts.savedRate, value > 0 { return value }
            if e.facts.feeCode == base, let value = e.facts.feeRate, value > 0 { return value }
            return nil
        }
        func convert(_ amount: Decimal, _ rate: Decimal?) -> Decimal? {
            if amount == 0 { return 0 }
            guard let rate, rate > 0 else { return nil }
            let product = amount * rate
            guard !product.isNaN else { return nil }
            return AmountFormatter.rounded(product, scale: precision)
        }
        for (i, e) in entries.enumerated() {
            if i.isMultiple(of: 128) { try Task.checkCancellation() }
            let previous = windows.current.map { e.date < $0.start || e.date >= $0.end } ?? false
            if previous {
                guard let p = windows.prior, e.date >= p.start, e.date < p.end else { continue }
            }
            let parent = parents[e.id]
            let origin = parent?.facts.origin ?? e.facts.origin
            if let selected = filter.origin, selected != origin { continue }
            let feeOnly = e.fee > 0 && (filter.category == .fee || filter.kind == .expense)
            let includeEmbedded = filter.wallet.map { $0 == e.source } ?? true
            let includeCurrency = filter.currency.map { $0 == e.code } ?? true
            if !includeEmbedded && (feeOnly || filter.wallet != e.destination) { continue }
            if !includeCurrency && (feeOnly || filter.currency != e.destinationCode) { continue }
            if let kind = filter.kind, kind != (feeOnly ? .expense : e.kind) { continue }
            if !term.isEmpty && !e.text.localizedStandardContains(term) && parent?.text.localizedStandardContains(term) != true { continue }
            var rate = factor(e)
            if rate == nil, let parent, let sourceRate = factor(parent) {
                if e.code == parent.code { rate = sourceRate }
                else if let feeRate = parent.facts.feeRate, feeRate > 0 { rate = sourceRate / feeRate }
            }
            let amount = feeOnly ? e.fee : e.amount
            let value = !feeOnly && e.destinationCode == base && e.facts.received > 0 ? e.facts.received : convert(amount, rate)
            let fee = parent != nil || feeOnly ? amount : (includeEmbedded && includeCurrency ? e.fee : 0)
            let row = ReportRow(entry: e, wallet: names[e.source] ?? "—", destination: e.destination.flatMap { names[$0] },
                                origin: origin, linkedTo: parent?.id, feeOnly: feeOnly, value: value, feeValue: convert(fee, rate),
                                feeCounted: includeEmbedded && includeCurrency)
            if let category = filter.category, category != row.category { continue }
            if filter.lower != nil || filter.upper != nil {
                guard let value else {
                    if !previous { result.excludedByRange += 1; result.missingCodes.insert(e.code) }
                    else { result.previous.missing += 1 }
                    continue
                }
                if let lower = filter.lower, value < lower { continue }
                if let upper = filter.upper, value > upper { continue }
            }
            if previous { result.previous.include(row); continue }
            if row.value == nil || row.feeValue == nil { result.missingCodes.insert(e.code) }
            result.totals.include(row)
            result.rows.append(row)
            if cachedDay.map({ e.date < $0.start || e.date >= $0.end }) ?? true {
                cachedDay = c.dateInterval(of: .day, for: e.date)
                month = c.dateInterval(of: .month, for: e.date)?.start ?? e.date
                year = c.dateInterval(of: .year, for: e.date)?.start ?? e.date
                point = c.dateInterval(of: filter.scale.unit, for: e.date)?.start ?? e.date
            }
            let day = cachedDay?.start ?? e.date
            // Original amounts are independent of historical pricing. A separate charge
            // is already an expense row. Count an embedded fee once, never the principal.
            if row.kind != .transfer || row.originalFee > 0 {
                var flow = FlowTotals()
                flow.include(row.kind, row.amount)
                flow.expense += row.originalFee
                result.dailyFlows[day, default: [:]][e.code, default: FlowTotals()].add(flow)
                result.currencyFlows[e.code, default: FlowTotals()].add(flow)
            }
            first = min(first ?? day, day); last = max(last ?? day, day)
            points[point, default: ReportTotals()].include(row)
            months[month, default: ReportTotals()].include(row)
            years[year, default: ReportTotals()].include(row)
            var source = activity[e.source] ?? WalletActivity(id: e.source, name: row.wallet)
            source.totals.include(row)
            activity[e.source] = source
            result.touches += 1
            if row.kind == .transfer, let target = e.destination {
                var other = activity[target] ?? WalletActivity(id: target, name: row.destination ?? "—")
                other.totals.count += 1
                other.received += value ?? 0
                if value == nil { other.totals.missing += 1 }
                activity[target] = other
                result.touches += 1
                let route = TransferRoute(from: e.source, to: target)
                routes[route, default: ReportFlow(id: route, label: row.path)].count += 1
                routes[route]?.amount += value ?? 0
            }
            if case .named = row.category { categories[row.category] = e.facts.category }
            if let value, value > 0 {
                if row.kind == .income { income[row.category, default: 0] += value }
                if row.kind == .expense { expenses[row.category, default: 0] += value }
            }
            if row.embedded > 0 { expenses[.fee, default: 0] += row.embedded }
        }
        try Task.checkCancellation()
        if let first, let last, result.current == nil {
            result.current = DateInterval(start: first, end: c.date(byAdding: .day, value: 1, to: last) ?? last)
        }
        func length(_ interval: DateInterval?) -> Int {
            guard let interval else { return 1 }
            return max(1, c.dateComponents([.day], from: interval.start, to: interval.end).day ?? 1)
        }
        result.dayCount = length(result.current)
        result.priorDays = length(result.prior)
        if filter.sort.byAmount {
            result.rows.sort { lhs, rhs in
                guard let a = lhs.value, let b = rhs.value else { return lhs.value != nil }
                return filter.sort == .largest ? a > b : a < b
            }
        } else {
            result.rows.sort { filter.sort == .latest ? $0.entry.date > $1.entry.date : $0.entry.date < $1.entry.date }
            result.days = Dictionary(grouping: result.rows) { c.startOfDay(for: $0.entry.date) }
            result.dates = result.days.keys.sorted { filter.sort == .latest ? $0 > $1 : $0 < $1 }
        }
        func buckets(_ table: [Date: ReportTotals], _ unit: Calendar.Component) -> [ReportBucket] {
            table.keys.sorted().compactMap { key in
                guard let bucket = c.dateInterval(of: unit, for: key),
                      let clipped = result.current?.intersection(with: bucket), let totals = table[key] else { return nil }
                return ReportBucket(interval: clipped, totals: totals)
            }
        }
        func ranked(_ values: [ReportCategory: Decimal]) -> [CategorySlice] {
            values.map { CategorySlice(id: $0.key, name: categories[$0.key], amount: $0.value) }
                .sorted { $0.amount == $1.amount ? ($0.name ?? "") < ($1.name ?? "") : $0.amount > $1.amount }
        }
        result.points = buckets(points, filter.scale.unit)
        result.months = buckets(months, .month)
        result.years = buckets(years, .year)
        result.expenses = ranked(expenses); result.income = ranked(income)
        result.wallets = activity.values.sorted { $0.totals.count == $1.totals.count ? $0.name < $1.name : $0.totals.count > $1.totals.count }
        result.flows = routes.values.sorted { $0.amount == $1.amount ? $0.label < $1.label : $0.amount > $1.amount }
        return result
    }
}
