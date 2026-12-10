import SwiftUI

enum WalletSymbol {
    static let defaultName = UIImage(systemName: "wallet.bifold") == nil ? "wallet.pass" : "wallet.bifold"
    static func resolve(_ name: String) -> String { name == "wallet.bifold" ? defaultName : name }
}

struct MoneyText: View {
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduced
    let amount: Decimal
    let code: String
    var hidden = false

    var body: some View {
        Text(verbatim: hidden ? "••••" : CurrencyFormatter.money(amount, code, locale))
            .monospacedDigit()
            .contentTransition(reduced || hidden ? .opacity : .numericText())
            .animation(MotionSystem.spring(reduced), value: amount)
            .animation(MotionSystem.fade(reduced), value: hidden)
            .animation(MotionSystem.fade(reduced), value: code)
            .privacySensitive()
            .accessibilityLabel(hidden ? Text("Amount hidden") : Text(verbatim: CurrencyFormatter.money(amount, code, locale)))
    }
}

struct WalletGlyph: View {
    let icon: String
    let tint: String
    var body: some View {
        Image(systemName: WalletSymbol.resolve(icon)).font(.headline)
            .foregroundStyle(ColorTokens.color(tint))
            .frame(width: 42, height: 42)
            .background(ColorTokens.color(tint).opacity(0.14), in: RoundedRectangle(cornerRadius: CornerRadius.row))
            .accessibilityHidden(true)
    }
}

struct EmptyPanel: View {
    let icon: String
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.gap) {
            Image(systemName: WalletSymbol.resolve(icon)).font(.title2).foregroundStyle(ColorTokens.jade).accessibilityHidden(true)
            Text(title).font(Typography.section)
            Text(detail).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(Spacing.inset)
        .background(ColorTokens.panel, in: RoundedRectangle(cornerRadius: CornerRadius.card))
    }
}

struct EntryRow: View {
    let entry: Transaction
    let hidden: Bool
    var walletID: UUID? = nil

    private var incomingTransfer: Bool {
        guard let walletID else { return false }
        return entry.kindName == EntryKind.transfer.rawValue && entry.destination?.id == walletID
    }

    private var displayedAmount: Decimal? {
        if incomingTransfer { return Decimal(string: entry.receivedText, locale: AmountFormatter.posix) }
        guard let value = Decimal(string: entry.amountText, locale: AmountFormatter.posix) else { return nil }
        if entry.kindName == EntryKind.transfer.rawValue {
            return -(value + (Decimal(string: entry.feeText, locale: AmountFormatter.posix) ?? 0))
        }
        return entry.kindName == EntryKind.income.rawValue ? value : -value
    }
    var body: some View {
        HStack(spacing: Spacing.gap) {
            Image(systemName: entry.kindName == EntryKind.transfer.rawValue ? "arrow.left.arrow.right" :
                    (entry.kindName == EntryKind.income.rawValue ? "arrow.down.left" : "arrow.up.right"))
                .font(.subheadline.weight(.semibold)).foregroundStyle(ColorTokens.jade)
            VStack(alignment: .leading, spacing: 4) {
                if let category = entry.category { Text(verbatim: category.name).font(.body.weight(.medium)) }
                else { Text("Transfer").font(.body.weight(.medium)) }
                Text(verbatim: [entry.wallet?.name, entry.destination?.name].compactMap { $0 }.joined(separator: " → "))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                if let amount = displayedAmount {
                    MoneyText(amount: amount, code: incomingTransfer ? entry.destinationCode ?? entry.code : entry.code, hidden: hidden)
                }
                Text(entry.date, format: .dateTime.month().day()).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 5)
        .accessibilityElement(children: .combine)
    }
}

struct FormError: View {
    let error: LedgerError?
    var body: some View {
        if let error {
            Label(LocalizedStringKey(error.rawValue), systemImage: "exclamationmark.circle")
                .foregroundStyle(.red).accessibilityAddTraits(.isStaticText)
        }
    }
}
