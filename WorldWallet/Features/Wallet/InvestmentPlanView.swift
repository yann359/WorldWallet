import SwiftUI

struct InvestmentPlanView: View {
    @Environment(LedgerViewModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduced
    let wallet: Wallet
    @State private var terms: PlanTerms
    @State private var enabled: Bool
    @State private var tariff: FeeRule?
    @State private var picking = false
    @State private var error: LedgerError?
    @State private var saving = false
    @State private var replace: InvestmentOccurrence?
    init(wallet: Wallet, terms: PlanTerms, enabled: Bool, rule: FeeRule?) {
        self.wallet = wallet; _terms = State(initialValue: terms)
        _enabled = State(initialValue: enabled); _tariff = State(initialValue: rule)
    }
    private var plan: InvestmentPlan? { model.plans.first { $0.walletID == wallet.id } }
    private var history: [InvestmentOccurrence] { model.occurrences.filter { $0.walletID == wallet.id }.reversed() }
    var body: some View {
        Form {
            Section {
                Toggle("Enable recurring entries", isOn: $enabled)
                Text("Records contributions locally. The investment balance tracks money contributed, not market value.").font(.footnote)
            }
            if enabled || plan != nil {
                Section("Contribution") {
                    HStack { Text("Amount"); TextField("0", text: $terms.amount).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
                    Button { picking = true } label: { LabeledContent("Currency", value: terms.currency) }
                    Picker("Funding wallet", selection: $terms.source) {
                        Text("Choose wallet").tag(nil as UUID?)
                        ForEach(model.wallets.filter { $0.id != wallet.id }) { w in Text(verbatim: "\(w.name) · \(w.code)").tag(Optional(w.id)) }
                    }
                }
                Section("Schedule") {
                    Picker("Frequency", selection: $terms.schedule.frequency) {
                        ForEach(PlanFrequency.allCases, id: \.self) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
                    }
                    if terms.schedule.frequency == .trading {
                        Picker("Trading calendar", selection: $terms.schedule.market) {
                            ForEach(TradingMarket.allCases, id: \.self) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
                        }
                    } else {
                        Picker("Time zone", selection: $terms.schedule.zone) {
                            ForEach(TimeZone.knownTimeZoneIdentifiers, id: \.self) { Text(verbatim: $0).tag($0) }
                        }
                    }
                    if terms.schedule.frequency == .custom { Stepper("Days: \(terms.schedule.interval)", value: $terms.schedule.interval, in: 1...365) }
                    DatePicker("Start date and time", selection: $terms.schedule.start)
                        .environment(\.timeZone, terms.schedule.calendar.timeZone)
                    Text(verbatim: terms.schedule.calendar.timeZone.identifier).font(.caption)
                    if enabled {
                        let date = nextDate
                        if let date {
                            LabeledContent("Next entry") { Text(date, format: .dateTime.year().month().day().hour().minute().timeZone()) }
                                .environment(\.timeZone, terms.schedule.calendar.timeZone)
                        }
                        else { Text(LocalizedStringKey(LedgerError.calendar.rawValue)).foregroundStyle(.secondary) }
                    }
                }
                Section("Fee") {
                    FeeFields(actual: $terms.fee, mode: $terms.feeMode, payer: $terms.feeWallet, rule: $tariff, source: terms.source)
                    DisclosureGroup("Statement exchange rates") {
                        rate("Contribution to source", $terms.fundingRate)
                        rate("Source to destination", $terms.transferRate)
                        rate("Source to fee currency", $terms.payerRate)
                    }
                }
                Section("Posting preview") {
                    switch preview {
                    case .success(let q): FeeBreakdown(quote: q, source: model.wallets.first { $0.id == terms.source }?.code ?? "", target: wallet.code)
                    case .failure(let issue): Text(LocalizedStringKey(issue.rawValue)).foregroundStyle(.secondary)
                    }
                }
            }
            if !history.isEmpty {
                Section("Investment history") {
                    let booked = history.filter { $0.transferID != nil }
                    LabeledContent("Executions", value: "\(booked.count)")
                    let total = booked.compactMap { $0.credited.flatMap { Decimal(string: $0, locale: AmountFormatter.posix) } }.reduce(0, +)
                    LabeledContent("Total contributed") { MoneyText(amount: total, code: wallet.code, hidden: model.settings.hidden) }
                    ForEach(history) { item in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(item.due.formatted()).font(.caption)
                            if let issue = item.problem {
                                Text(LocalizedStringKey(issue))
                                Menu("Resolve pending entry") {
                                    Button("Retry saved terms") { retry(item, useCurrent: false) }
                                    Button("Apply displayed terms to this entry") { replace = item }
                                }
                            } else if let id = item.transferID, let entry = model.entriesByID[id] {
                                NavigationLink { EntryDetail(entry: entry) } label: {
                                    MoneyText(amount: Decimal(string: entry.receivedText) ?? 0, code: wallet.code, hidden: model.settings.hidden)
                                }
                            }
                        }
                    }
                }
            }
            FormError(error: error)
            Button("Save plan") {
                guard !saving else { return }
                saving = true
                Task {
                    defer { saving = false }
                    do {
                        try await RecurringInvestmentService.process(model)
                        terms.ruleID = tariff?.id
                        try RecurringInvestmentService.save(terms, enabled: enabled, wallet: wallet, model: model)
                        dismiss()
                        try await RecurringInvestmentService.process(model)
                    } catch { self.error = error as? LedgerError ?? .save }
                }
            }.disabled(saving).accessibilityIdentifier("plan.save")
        }.navigationTitle("Recurring investment").navigationBarTitleDisplayMode(.inline)
            .animation(MotionSystem.spring(reduced), value: enabled)
            .onChange(of: terms.source) { old, new in
                let previous = model.wallets.first { $0.id == old }?.code
                let current = model.wallets.first { $0.id == new }?.code
                if previous != current {
                    terms.fundingRate = ""; terms.transferRate = ""; terms.payerRate = ""
                    if terms.feeWallet == nil { terms.fee = ""; tariff = nil }
                }
            }
            .onChange(of: terms.currency) { _, _ in terms.fundingRate = "" }
            .onChange(of: terms.feeWallet) { _, _ in terms.fee = ""; terms.payerRate = ""; tariff = nil }
            .sheet(isPresented: $picking) { CurrencyPicker(selected: terms.currency) { terms.currency = $0 } }
            .confirmationDialog("Use these terms for this pending entry?", isPresented: Binding(get: { replace != nil }, set: { if !$0 { replace = nil } })) {
                Button("Confirm") { if let replace { retry(replace, useCurrent: true) } }
            }
    }
    private var nextDate: Date? {
        let schedule = terms.schedule
        let cursor = plan.flatMap { p in (try? JSONDecoder().decode(PlanTerms.self, from: p.terms).schedule) == schedule && p.enabled ? p.cursor : nil }
        return try? schedule.nextSession(from: cursor ?? schedule.first(onOrAfter: plan == nil ? schedule.calendar.startOfDay(for: schedule.start) : .now))
    }
    private var preview: Result<FeeQuote, LedgerError> {
        do { return .success(try RecurringInvestmentService.preview(terms, target: wallet, rule: tariff, date: nextDate ?? .now, model: model)) }
        catch { return .failure(error as? LedgerError ?? .save) }
    }
    private func rate(_ label: LocalizedStringKey, _ value: Binding<String>) -> some View {
        HStack { Text(label); TextField("Automatic", text: value).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
    }
    private func retry(_ item: InvestmentOccurrence, useCurrent: Bool) {
        do {
            terms.ruleID = tariff?.id
            try RecurringInvestmentService.retry(item, model: model, replacement: useCurrent ? terms : nil)
        } catch { self.error = error as? LedgerError ?? .save }
    }
}
