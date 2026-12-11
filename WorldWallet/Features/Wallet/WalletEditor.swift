import SwiftUI

struct WalletEditor: View {
    @Environment(LedgerViewModel.self) private var model
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    private let existing: Wallet?
    @State private var draft: WalletDraft
    @State private var eligibility: EligibilityOverride?
    @State private var picking = false
    @State private var error: LedgerError?
    @State private var submitted = false
    @FocusState private var editingOpening: Bool
    private let icons = ["wallet.bifold", "banknote", "creditcard", "building.columns", "globe", "chart.line.uptrend.xyaxis", "airplane", "bitcoinsign.circle"]

    init(wallet: Wallet? = nil, base: String) {
        existing = wallet
        _draft = State(initialValue: WalletDraft(wallet, base: base))
    }
    var body: some View {
        NavigationStack {
            Form {
                Section("Wallet identity") {
                    TextField("Wallet name", text: $draft.name)
                    Picker("Account type", selection: $draft.type) {
                        ForEach(AccountType.allCases) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
                    }
                    if let existing {
                        Picker("Investment eligibility", selection: Binding(get: {
                            eligibility ?? model.classifications[existing.id].flatMap { EligibilityOverride(rawValue: $0.choice) } ?? .automatic
                        }, set: { eligibility = $0 })) {
                            ForEach(EligibilityOverride.allCases, id: \.self) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
                        }
                    }
                    if draft.type == .other { TextField("Custom account type", text: $draft.customType) }
                }
                Section {
                    Button { picking = true } label: { LabeledContent("Currency", value: draft.code) }
                        .disabled(existing.map { model.currencyLocked($0.id) } ?? false)
                    HStack {
                        TextField("Opening balance", text: $draft.opening)
                            .keyboardType(.decimalPad)
                            .focused($editingOpening)
                            .accessibilityLabel("Opening balance")
                        if editingOpening {
                            Button {
                                if draft.opening.hasPrefix("-") { draft.opening.removeFirst() }
                                else { draft.opening.insert("-", at: draft.opening.startIndex) }
                            } label: {
                                Image(systemName: "plus.forwardslash.minus")
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Toggle balance sign")
                        }
                    }
                } header: { Text("Balance") } footer: { Text("Current balance includes the opening balance and all recorded entries.") }
                if let wallet = existing,
                   model.classification(wallet) != nil || model.plans.contains(where: { $0.walletID == wallet.id && $0.enabled }) {
                    Section {
                        NavigationLink {
                            let plan = model.plans.first { $0.walletID == wallet.id }
                            let terms = plan.flatMap { try? JSONDecoder().decode(PlanTerms.self, from: $0.terms) }
                                ?? RecurringInvestmentService.defaults(wallet, model: model)
                            InvestmentPlanView(wallet: wallet, terms: terms, enabled: plan?.enabled ?? false,
                                               rule: model.feeRules.first { $0.id == terms.ruleID })
                        } label: { Label("Recurring investment", systemImage: "calendar.badge.clock") }
                        .accessibilityIdentifier("wallet.plan")
                    }
                }
                Section("Appearance") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 45))]) {
                        ForEach(icons, id: \.self) { icon in
                            Button { draft.icon = icon } label: {
                                Image(systemName: WalletSymbol.resolve(icon)).frame(width: 44, height: 44)
                                    .background(draft.icon == icon ? ColorTokens.jade.opacity(0.14) : .clear, in: RoundedRectangle(cornerRadius: 9))
                            }.buttonStyle(.borderless).accessibilityLabel(LocalizedStringKey(icon))
                                .accessibilityAddTraits(draft.icon == icon ? .isSelected : [])
                        }
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 42))]) {
                        ForEach(ColorTokens.colors, id: \.self) { key in
                            Button { draft.tint = key } label: {
                                Circle().fill(ColorTokens.color(key)).frame(width: 30, height: 30)
                                    .overlay { if draft.tint == key { Image(systemName: "checkmark").foregroundStyle(.white) } }
                                    .frame(width: 42, height: 44)
                            }.buttonStyle(.borderless).accessibilityLabel(LocalizedStringKey(key))
                                .accessibilityAddTraits(draft.tint == key ? .isSelected : [])
                        }
                    }
                }
                Section("Notes") { TextField("Optional note", text: $draft.note, axis: .vertical) }
                FormError(error: error)
            }.scrollDismissesKeyboard(.interactively)
            .navigationTitle(existing == nil ? "Add wallet" : "Edit wallet").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") {
                    guard !submitted else { return }
                    do { try model.saveWallet(draft, editing: existing, locale: locale, eligibility: eligibility); submitted = true; dismiss() }
                    catch { self.error = (error as? LedgerError) ?? .save }
                }.disabled(submitted || draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) }
            }
            .sheet(isPresented: $picking) { CurrencyPicker(selected: draft.code) { draft.code = $0 } }
        }.presentationDragIndicator(.visible)
    }
}

struct WalletOrder: View {
    @Environment(LedgerViewModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var error: LedgerError?
    var body: some View {
        NavigationStack {
            List {
                ForEach(model.wallets) { wallet in Label(wallet.name, systemImage: WalletSymbol.resolve(wallet.icon)) }
                    .onMove { offsets, index in
                        var reordered = model.wallets
                        reordered.move(fromOffsets: offsets, toOffset: index)
                        do { try model.reorder(reordered) } catch { self.error = .save }
                    }
                FormError(error: error)
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Reorder wallets")
            .toolbar { Button("Done") { dismiss() } }
        }.presentationDragIndicator(.visible)
    }
}
