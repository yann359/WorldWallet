import Foundation

enum PlanFrequency: String, CaseIterable, Codable {
    case daily = "Daily", trading = "Trading days", weekly = "Weekly", monthly = "Monthly", custom = "Every N days"
}

enum TradingMarket: String, CaseIterable, Codable {
    case shanghai = "Shanghai Stock Exchange", newYork = "New York Stock Exchange"
    var zone: String { self == .shanghai ? "Asia/Shanghai" : "America/New_York" }
    // Exchange-published full-day closures. Early closes are trading days.
    func open(year: Int, month: Int, day: Int, weekday: Int) throws -> Bool {
        let md = month * 100 + day
        switch self {
        case .shanghai:
            guard year == 2026 else { throw LedgerError.calendar }
            let closed = [101...103, 215...223, 404...406, 501...505, 619...621, 925...927, 1001...1007]
            return weekday != 1 && weekday != 7 && !closed.contains { $0.contains(md) }
        case .newYork:
            let holidays: [Int: Set<Int>] = [
                2026: [101,119,216,403,525,619,703,907,1126,1225],
                2027: [101,118,215,326,531,618,705,906,1125,1224],
                2028: [117,221,414,529,619,704,904,1123,1225]]
            guard let closed = holidays[year] else { throw LedgerError.calendar }
            return weekday != 1 && weekday != 7 && !closed.contains(md)
        }
    }
}

struct InvestmentSchedule: Codable, Equatable {
    var start = Date.now
    var frequency = PlanFrequency.daily
    var interval = 2
    var market = TradingMarket.shanghai
    var zone = TimeZone.current.identifier
    var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(identifier: frequency == .trading ? market.zone : zone) ?? .gmt
        return value
    }
    func first(onOrAfter date: Date) -> Date {
        let cal = calendar
        let base = cal.startOfDay(for: start)
        let today = cal.startOfDay(for: max(start, date))
        var day = today
        while true {
            let days = cal.dateComponents([.day], from: base, to: day).day ?? 0
            let include: Bool
            switch frequency {
            case .weekly: include = days.isMultiple(of: 7)
            case .custom: include = days.isMultiple(of: max(1, interval))
            case .monthly:
                let desired = cal.component(.day, from: start)
                include = cal.component(.day, from: day) == min(desired, cal.range(of: .day, in: .month, for: day)!.count)
            default: include = true
            }
            if include, let slot = cal.date(bySettingHour: cal.component(.hour, from: start),
                                             minute: cal.component(.minute, from: start), second: 0, of: day,
                                             matchingPolicy: .nextTimePreservingSmallerComponents, repeatedTimePolicy: .first),
               slot >= date { return slot }
            day = cal.date(byAdding: .day, value: 1, to: day)!
        }
    }
    func isBookable(_ slot: Date) throws -> Bool {
        guard frequency == .trading else { return true }
        let parts = calendar.dateComponents([.year,.month,.day,.weekday], from: slot)
        return try market.open(year: parts.year!, month: parts.month!, day: parts.day!, weekday: parts.weekday!)
    }
    func following(_ slot: Date) -> Date { first(onOrAfter: slot.addingTimeInterval(1)) }
    func nextSession(from cursor: Date) throws -> Date {
        var date = cursor
        while try !isBookable(date) { date = following(date) }
        return date
    }
}

enum InvestmentClass: String {
    case investment, crypto
    static func classify(type: String, name: String) -> Self? {
        if type == "Investment" { return .investment }
        if type == "Crypto platform" { return .crypto }
        let label = (type + " " + name).lowercased()
        if ["微信","wechat","支付宝","alipay","银行卡","现金","bank card","cash"].contains(where: name.lowercased().contains) { return nil }
        if ["比特币","以太坊","币安","binance","btc","eth","crypto"].contains(where: label.contains) { return .crypto }
        if ["基金","股票","纳斯达克","标普","半导体","etf","nasdaq","s&p","fund","stock","semiconductor"].contains(where: label.contains) { return .investment }
        return nil
    }
}
