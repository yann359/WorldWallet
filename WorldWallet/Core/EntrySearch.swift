import Foundation

struct SearchEntry: Sendable {
    let id: UUID
    let source: UUID
    let destination: UUID?
    let code: String
    let destinationCode: String?
    let date: Date
    let kind: EntryKind
    let amount: Decimal
    let text: String
    var fee: Decimal = 0
    var facts = EntryFacts()
}

/// Only a real category drives the icon. Notes never assign a category.
enum EntrySymbol {
    private static let rules: [(String, [String])] = [
        ("cup.and.saucer.fill", ["咖啡", "茶饮", "奶茶", "coffee", "café", "cafe"]),
        ("fork.knife", ["餐饮", "吃饭", "外卖", "午餐", "早餐", "晚餐", "美食", "food", "dining", "lunch", "dinner", "restaurant"]),
        ("cart.fill", ["超市", "生活采购", "买菜", "生鲜", "grocery", "groceries", "supermarket"]),
        ("tram.fill", ["交通", "出行", "地铁", "公交", "打车", "transit", "transport", "taxi", "commute"]),
        ("repeat", ["订阅", "会员", "subscription", "membership"]),
        ("bag.fill", ["购物", "网购", "服饰", "shopping", "clothing"]),
        ("arrow.uturn.backward.circle.fill", ["返现", "退款", "报销", "cashback", "refund", "reimbursement"]),
        ("briefcase.fill", ["工资", "薪资", "奖金", "设计收入", "salary", "payroll", "design project", "freelance"]),
        ("house.fill", ["住房", "房租", "房贷", "rent", "housing"]),
        ("bolt.fill", ["水电", "电费", "utilities", "electricity"]),
        ("cross.case.fill", ["医疗", "健康", "药品", "medical", "health", "pharmacy"]),
        ("airplane", ["旅行", "旅游", "机票", "travel", "flight"]),
        ("gamecontroller.fill", ["娱乐", "游戏", "entertainment", "gaming"]),
        ("book.fill", ["学习", "教育", "学费", "education", "books"]),
        ("gift.fill", ["礼物", "红包", "gift"])
    ]

    static func category(_ name: String?) -> String {
        guard let key = name?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              !key.isEmpty else { return "questionmark.circle" }
        for (symbol, terms) in rules where terms.contains(where: { term in
            term.first?.isASCII == false ? key.contains(term) : key == term || key.hasPrefix(term + " ")
        }) { return symbol }
        return "tag.fill"
    }
}
