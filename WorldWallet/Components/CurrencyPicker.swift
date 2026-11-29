import SwiftUI

struct CurrencyPicker: View {
    @Environment(LedgerViewModel.self) private var model
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduced
    let selected: String
    let choose: (String) -> Void
    @State private var query = ""

    private var matches: [Currency] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if term.isEmpty { return Currency.all }
        return Currency.all.filter {
            $0.code.localizedCaseInsensitiveContains(term) || $0.englishName.localizedCaseInsensitiveContains(term)
                || $0.name(in: locale).localizedStandardContains(term)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if query.isEmpty {
                    codes(model.settings.favorites, title: "Favorites")
                    codes(model.settings.recent, title: "Recently used")
                }
                Section("All currencies") {
                    ForEach(matches) { currency in row(currency) }
                }
            }
            .overlay { if matches.isEmpty { ContentUnavailableView.search(text: query) } }
            .searchable(text: $query, prompt: "Currency name or code")
            .animation(MotionSystem.fade(reduced), value: query)
            .navigationTitle("Choose currency")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }.presentationDragIndicator(.visible)
    }

    @ViewBuilder private func codes(_ values: [String], title: LocalizedStringKey) -> some View {
        if !values.isEmpty {
            Section { ForEach(values, id: \.self) { code in if let currency = Currency.byCode[code] { row(currency) } } }
                header: { Text(title) }
        }
    }

    private func row(_ currency: Currency) -> some View {
        HStack {
            Button {
                model.prefer { settings in
                    settings.recent = Array(([currency.code] + settings.recent.filter { $0 != currency.code }).prefix(8))
                }
                choose(currency.code)
                dismiss()
            } label: {
                HStack(spacing: Spacing.gap) {
                    Text(verbatim: currency.code).font(Typography.code).frame(minWidth: 36, alignment: .leading)
                    VStack(alignment: .leading) {
                        Text(verbatim: currency.name(in: locale))
                        Text(verbatim: currency.symbol(in: locale)).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if selected == currency.code { Image(systemName: "checkmark").foregroundStyle(ColorTokens.jade) }
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("currency.\(currency.code)")
            Button {
                withAnimation(MotionSystem.spring(reduced)) {
                    model.prefer { settings in
                        if settings.favorites.contains(currency.code) { settings.favorites.removeAll { $0 == currency.code } }
                        else { settings.favorites.append(currency.code) }
                    }
                }
            } label: {
                Image(systemName: model.settings.favorites.contains(currency.code) ? "star.fill" : "star")
                    .frame(width: 44, height: 44)
            }.buttonStyle(.borderless)
                .accessibilityLabel(model.settings.favorites.contains(currency.code) ? Text("Remove favorite") : Text("Add favorite"))
        }
    }
}
