import SwiftUI

struct EntryEditor: View {
    @Environment(LedgerViewModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduced
    let existing: Transaction?
    @State private var draft: EntryDraft
    @State private var error: LedgerError?
    @State private var submitted = false

    init(draft: EntryDraft, existing: Transaction? = nil) {
        self.existing = existing
        _draft = State(initialValue: draft)
    }
    private var source: Wallet? { model.wallets.first { $0.id == draft.source } }
    private var target: Wallet? { model.wallets.first { $0.id == draft.target } }

    var body: some View {
        NavigationStack {
            Form {
                Picker("Entry type", selection: $draft.kind) {
                    ForEach(EntryKind.allCases) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
                }.pickerStyle(.segmented)
                    .onChange(of: draft.kind) { _, _ in draft.category = ""; error = nil }
                Section("Account and amount") {
                    accountPicker("Wallet", selection: $draft.source, wallets: model.wallets)
                    amountField(draft.kind == .transfer ? "Amount sent" : "Amount", text: $draft.amount, code: source?.code)
                    if draft.kind == .transfer {
                        accountPicker("Destination wallet", selection: $draft.target, wallets: model.wallets.filter { $0.id != draft.source })
                        if let target, target.code != source?.code {
                            amountField("Amount received", text: $draft.received, code: target.code)
                            if let source, let sent = parsed(draft.amount, source.code), sent > 0,
                               let received = parsed(draft.received, target.code), received > 0 {
                                LabeledContent("Actual rate", value: "1 \(source.code) = \(CurrencyFormatter.rate(received / sent, locale)) \(target.code)")
                            }
                        }
                        amountField("Fee", text: $draft.fee, code: source?.code)
                    }
                }
                if draft.kind != .transfer {
                    Section {
                        TextField("Category name", text: $draft.category)
                        let options = model.categories.filter { $0.kindName == draft.kind.rawValue }
                        if !options.isEmpty {
                            Menu("Choose existing category") { ForEach(options) { item in Button(item.name) { draft.category = item.name } } }
                        }
                    } header: { Text("Category") } footer: { Text("A new name creates a category for this entry type.") }
                }
                Section {
                    DatePicker("Entry date", selection: $draft.date)
                    TextField("Optional note", text: $draft.note, axis: .vertical)
                }
                FormError(error: error)
            }.scrollDismissesKeyboard(.interactively)
                .animation(MotionSystem.spring(reduced), value: draft.kind)
                .onChange(of: draft.source) { _, new in if draft.target == new { draft.target = nil } }
                .navigationTitle(existing == nil ? "Add entry" : "Edit entry").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) { Button("Save") {
                        guard !submitted else { return }
                        do { try model.saveEntry(draft, editing: existing, locale: locale); submitted = true; dismiss() }
                        catch { self.error = (error as? LedgerError) ?? .save }
                    }.disabled(submitted || draft.source == nil || draft.amount.isEmpty) }
                }
        }.presentationDragIndicator(.visible)
    }

    private func parsed(_ text: String, _ code: String) -> Decimal? {
        try? AmountFormatter.parse(text, scale: Currency.byCode[code]?.minorUnits ?? 2, locale: locale)
    }

    private func accountPicker(_ label: LocalizedStringKey, selection: Binding<UUID?>, wallets: [Wallet]) -> some View {
        Picker(selection: selection) {
            Text("Choose wallet").tag(nil as UUID?)
            ForEach(wallets) { wallet in Text(verbatim: "\(wallet.name) · \(wallet.code)").tag(Optional(wallet.id)) }
        } label: { Text(label) }
    }

    private func amountField(_ title: LocalizedStringKey, text: Binding<String>, code: String?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            HStack {
                TextField("0", text: text).keyboardType(.decimalPad).font(.title3.monospacedDigit()).accessibilityLabel(title)
                Text(verbatim: code ?? "").font(Typography.code)
            }
        }
    }
}
