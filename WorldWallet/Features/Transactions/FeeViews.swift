import SwiftUI

struct FeeBreakdown: View {
    let quote: FeeQuote
    let source: String
    let target: String
    var hidden = false
    var kind = EntryKind.transfer
    var body: some View {
        Group {
            if let contribution = quote.contribution, contribution.currency != source {
                row("Contribution", contribution.amount, contribution.currency)
                row("Contribution to source", contribution.fundingRate, "\(source)/\(contribution.currency)")
            }
            row("Principal", quote.principal, source)
            row(quote.actualFee && !quote.scheduledEstimate ? "Entered fee" : "Estimated fee", quote.fee, quote.feeCode)
            row("Amount received", quote.received, target)
            if kind == .income {
                row("Fee wallet debit", quote.fee, quote.feeCode)
            } else { row("Source debit", quote.sourceDebit, source) }
            if let rate = quote.feeRate, quote.feeCode != source {
                row("Source to fee currency", rate, "\(quote.feeCode)/\(source)")
            }
            if source != target {
                row("Conversion rate", quote.rate, "\(target)/\(source)")
                if let spread = quote.rateDifference { row("Reference minus applied rate", spread, "\(target)/\(source)") }
            }
            if let rule = quote.rule {
                Text(verbatim: "\(rule.platform) · \(rule.conditions)\n\(rule.source) · \(rule.updated.formatted(date: .abbreviated, time: .omitted))")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
    }
    private func row(_ key: LocalizedStringKey, _ value: Decimal, _ code: String) -> some View {
        LabeledContent(key, value: hidden ? "••••" : "\(AmountFormatter.storage(value)) \(code)")
    }
}

struct FeeFields: View {
    @Environment(LedgerViewModel.self) private var model
    @Binding var actual: String
    @Binding var mode: FeeMode
    @Binding var payer: UUID?
    @Binding var rule: FeeRule?
    let source: UUID?
    var operation: FeeOperation?
    private var code: String? { model.wallets.first { $0.id == (payer ?? source) }?.code }
    var body: some View {
        Picker("Fee wallet", selection: $payer) {
            Text("Source wallet").tag(nil as UUID?)
            ForEach(model.wallets.filter { $0.id != source }) { w in Text(verbatim: "\(w.name) · \(w.code)").tag(Optional(w.id)) }
        }
        Picker("Fee treatment", selection: $mode) {
            ForEach(FeeMode.allCases, id: \.self) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
        }
        Picker("Fee rule", selection: Binding(get: { rule?.id }, set: { id in rule = model.feeRules.first { $0.id == id } })) {
            Text("Manual actual fee").tag(nil as UUID?)
            ForEach(available) { item in Text(verbatim: "\(item.platform) · \(item.conditions)").tag(Optional(item.id)) }
        }
        HStack {
            Text("Actual fee")
            TextField("Unknown", text: $actual).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
            Text(verbatim: code ?? "").font(.caption)
        }
        Text("Enter zero only when confirmed. Exclude fees already reflected in net asset value.")
            .font(.footnote).foregroundStyle(.secondary)
    }
    private var available: [FeeRule] {
        var list = model.feeRules.filter { $0.currency == code && (operation == nil || $0.operation == operation) }
        if let rule, !list.contains(where: { $0.id == rule.id }) { list.append(rule) }
        return list
    }
}

struct FeeRulesView: View {
    @Environment(LedgerViewModel.self) private var model
    @State private var selected: FeeRule?
    var body: some View {
        List {
            ForEach(model.feeRules) { rule in
                Button { selected = rule } label: {
                    VStack(alignment: .leading) { Text(verbatim: rule.platform + " · " + rule.currency); Text(verbatim: rule.conditions).font(.caption) }
                }
                .accessibilityIdentifier("tariff." + rule.platform)
            }
            Button("Add fee rule", systemImage: "plus") { selected = FeeRule() }
            Text("Use the tariff that applies to your account, product and region. No platform rates are prefilled.").font(.footnote)
        }.navigationTitle("Fee rules")
            .sheet(item: $selected) { FeeRuleEditor(rule: $0) }
    }
}

private struct FeeRuleEditor: View {
    @Environment(LedgerViewModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State var rule: FeeRule
    @State private var fixed: String
    @State private var percent: String
    @State private var minimum: String
    @State private var maximum: String
    @State private var tiers: String
    @State private var error: LedgerError?
    @State private var picking = false
    init(rule: FeeRule) {
        _rule = State(initialValue: rule)
        _fixed = State(initialValue: AmountFormatter.storage(rule.fixed))
        _percent = State(initialValue: AmountFormatter.storage(rule.percent))
        _minimum = State(initialValue: rule.minimum.map(AmountFormatter.storage) ?? "")
        _maximum = State(initialValue: rule.maximum.map(AmountFormatter.storage) ?? "")
        _tiers = State(initialValue: rule.tiers.map { "\(AmountFormatter.storage($0.threshold)):\(AmountFormatter.storage($0.percent))" }.joined(separator: "\n"))
    }
    var body: some View {
        NavigationStack {
            Form {
                Section("Applicable tariff") {
                    TextField("Platform", text: $rule.platform)
                    Menu("Choose platform") {
                        ForEach(["Alipay", "Binance", "Wise", "Bybit"], id: \.self) { name in Button(name) { rule.platform = name } }
                    }
                    Picker("Operation", selection: $rule.operation) {
                        ForEach(FeeOperation.allCases, id: \.self) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
                    }
                    Picker("Default for wallet", selection: $rule.defaultWalletID) {
                        Text("Choose per entry").tag(nil as UUID?)
                        ForEach(model.wallets) { wallet in Text(verbatim: wallet.name).tag(Optional(wallet.id)) }
                    }
                    Button { picking = true } label: { LabeledContent("Fee currency", value: rule.currency) }
                    TextField("Applicable conditions", text: $rule.conditions)
                    TextField("Source or statement", text: $rule.source)
                    DatePicker("Tariff updated", selection: $rule.updated, displayedComponents: .date)
                }
                Section("Fee calculation") {
                    field("Fixed fee", $fixed); field("Percentage", $percent)
                    field("Minimum fee", $minimum); field("Maximum fee", $maximum)
                    TextField("Tiers (threshold:percent per line)", text: $tiers, axis: .vertical)
                    Picker("Rounding", selection: $rule.rounding) {
                        ForEach(FeeRounding.allCases, id: \.self) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
                    }
                    Text("Each threshold applies its rate to the entire amount in the fee currency.").font(.footnote)
                }
                FormError(error: error)
            }.navigationTitle("Fee rule").navigationBarTitleDisplayMode(.inline)
                .sheet(isPresented: $picking) { CurrencyPicker(selected: rule.currency) { rule.currency = $0 } }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) { Button("Save") { save() } }
                }
        }
    }
    private func field(_ label: LocalizedStringKey, _ text: Binding<String>) -> some View {
        HStack { Text(label); TextField("Optional", text: text).multilineTextAlignment(.trailing).keyboardType(.decimalPad) }
    }
    private func save() {
        do {
            func decimal(_ text: String) throws -> Decimal { try AmountFormatter.parse(text, scale: 12, locale: locale) }
            rule.fixed = try decimal(fixed); rule.percent = try decimal(percent)
            rule.minimum = minimum.isEmpty ? nil : try decimal(minimum)
            rule.maximum = maximum.isEmpty ? nil : try decimal(maximum)
            rule.tiers = try tiers.split(separator: "\n").map { line in
                let pair = line.split(separator: ":")
                guard pair.count == 2 else { throw LedgerError.tariff }
                return try FeeTier(threshold: decimal(String(pair[0])), percent: decimal(String(pair[1])))
            }
            try model.storeRule(rule); dismiss()
        } catch { self.error = error as? LedgerError ?? .save }
    }
}
