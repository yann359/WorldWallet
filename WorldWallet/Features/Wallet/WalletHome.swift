import SwiftUI
import Charts

private enum WalletSheet: String, Identifiable {
    case create, currency, order, income, expense
    var id: Self { self }
}

struct WalletHome: View {
    @Environment(LedgerViewModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Namespace private var namespace
    @State private var sheet: WalletSheet?
    @State private var expandedWallet: UUID?

    var body: some View {
        let portfolio = Portfolio(model: model)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Spacing.section) {
                balanceCard(portfolio)
                if !model.wallets.isEmpty {
                    HStack {
                        quick("Income", "plus", .income)
                        quick("Expense", "minus", .expense)
                    }
                }
                HStack {
                    SectionTitle("My wallets")
                    if model.wallets.count > 1 { Button("Reorder") { sheet = .order }.font(.subheadline) }
                }
                if model.wallets.isEmpty {
                    EmptyPanel(icon: "wallet.bifold", title: "Create your first wallet",
                               detail: "Start with cash, a bank card, or a balance you track yourself.")
                    Button("Add wallet") { sheet = .create }
                        .buttonStyle(.borderedProminent)
                        .accessibilityIdentifier("wallet.add.first")
                } else {
                    ForEach(model.wallets) { wallet in walletCard(wallet) }
                }
                if !model.wallets.isEmpty { AllocationChart(portfolio: portfolio) }
                SectionTitle("Recent activity")
                if model.entries.isEmpty {
                    EmptyPanel(icon: "list.bullet.rectangle", title: "No entries yet", detail: "Your latest entries will appear here.")
                } else {
                    ForEach(model.entries.prefix(5)) { entry in
                        NavigationLink { EntryDetail(entry: entry) } label: { EntryRow(entry: entry, hidden: model.settings.hidden) }
                            .buttonStyle(.plain)
                    }
                }
            }.padding(Spacing.inset).animation(MotionSystem.spring(reduced), value: model.revision)
        }
        .background(ColorTokens.paper).navigationTitle("Wallet")
        .toolbar { ToolbarItem(placement: .primaryAction) { Button("Add wallet", systemImage: "plus") { sheet = .create }.accessibilityIdentifier("wallet.add.toolbar") } }
        .refreshable { await model.refresh() }
        .sheet(item: $sheet) { route in
            switch route {
            case .create: WalletEditor(base: model.settings.base)
            case .order: WalletOrder()
            case .currency: CurrencyPicker(selected: model.settings.base) { code in model.prefer { $0.base = code } }
            case .income, .expense: EntryEditor(draft: EntryDraft(kind: route == .income ? .income : .expense, wallet: model.wallets.first?.id))
            }
        }
    }

    private func walletCard(_ wallet: Wallet) -> some View {
        let open = expandedWallet == wallet.id
        return VStack(alignment: .leading, spacing: Spacing.gap) {
            Button {
                withAnimation(MotionSystem.spring(reduced)) { expandedWallet = open ? nil : wallet.id }
            } label: {
                HStack(spacing: Spacing.gap) {
                    WalletGlyph(icon: wallet.icon, tint: wallet.tint)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: wallet.name).font(Typography.section)
                        Text(verbatim: wallet.code).font(Typography.code).foregroundStyle(.secondary)
                    }
                    Spacer()
                    MoneyText(amount: model.balances[wallet.id] ?? 0, code: wallet.code, hidden: model.settings.hidden)
                    Image(systemName: "chevron.down").font(.caption2).foregroundStyle(.secondary)
                        .rotationEffect(.degrees(open ? 180 : 0))
                }.contentShape(Rectangle())
            }.buttonStyle(TactileStyle()).accessibilityIdentifier("wallet.card.\(wallet.name)")
            if open {
                Divider()
                LabeledContent("Account type") { Text(LocalizedStringKey(wallet.typeName)) }
                if !wallet.note.isEmpty { Text(verbatim: wallet.note).font(.subheadline).foregroundStyle(.secondary) }
                NavigationLink {
                    WalletDetail(wallet: wallet).walletTransition(wallet.id, in: namespace, reduced: reduced)
                } label: {
                    HStack { Text("Wallet details"); Spacer(); Image(systemName: "arrow.up.right") }
                        .font(.subheadline.weight(.semibold)).frame(minHeight: 44)
                }.buttonStyle(TactileStyle()).foregroundStyle(ColorTokens.jade).accessibilityIdentifier("wallet.details")
            }
        }.padding(14)
            .background(ColorTokens.panel, in: RoundedRectangle(cornerRadius: CornerRadius.row))
            .walletSource(wallet.id, in: namespace, reduced: reduced)
            .transition(reduced ? .opacity : .opacity.combined(with: .move(edge: .top)))
    }

    private func quick(_ title: LocalizedStringKey, _ icon: String, _ route: WalletSheet) -> some View {
        Button { sheet = route } label: {
            Label(title, systemImage: icon).font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(ColorTokens.panel, in: RoundedRectangle(cornerRadius: CornerRadius.row))
        }.buttonStyle(TactileStyle())
    }

    private func balanceCard(_ p: Portfolio) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack { BrandStamp(); Spacer()
                Button { withAnimation(MotionSystem.fade(reduced)) { model.prefer { $0.hidden.toggle() } } } label: {
                    Image(systemName: model.settings.hidden ? "eye.slash" : "eye").frame(width: 44, height: 44)
                }.accessibilityLabel(model.settings.hidden ? Text("Show amounts") : Text("Hide amounts"))
                    .accessibilityIdentifier("wallet.privacy")
            }.foregroundStyle(ColorTokens.mint)
            Text("Net assets").font(.subheadline)
            if model.settings.hidden { Text(verbatim: "••••").font(Typography.figure).accessibilityLabel("Amount hidden") }
            else if let total = p.total { MoneyText(amount: total, code: model.settings.base).font(Typography.figure) }
            else { Text("Valuation unavailable").font(.title2.weight(.medium)) }
            HStack(alignment: .bottom) {
                Button { sheet = .currency } label: {
                    HStack { Text(verbatim: model.settings.base).font(Typography.code); Image(systemName: "chevron.down").font(.caption2) }
                        .padding(.horizontal, 11).frame(minHeight: 36).overlay(Capsule().stroke(.white.opacity(0.35)))
                }.accessibilityLabel(Text("Base currency") + Text(verbatim: " \(model.settings.base)"))
                Spacer()
                if !p.missing.isEmpty {
                    VStack(alignment: .trailing) { Text("Missing rates"); Text(verbatim: p.missing.joined(separator: ", ")) }.font(.caption)
                } else if !p.sources.isEmpty {
                    Text(verbatim: p.sources.joined(separator: "\n")).font(.caption2).multilineTextAlignment(.trailing)
                }
            }
        }.padding(Spacing.inset).foregroundStyle(.white)
            .background(LinearGradient(colors: [ColorTokens.ink, Color(red: 0.08, green: 0.30, blue: 0.26)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: CornerRadius.card))
            .shadow(color: Shadows.card, radius: 6, y: 3)
    }
}

private struct AllocationChart: View {
    @Environment(LedgerViewModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduced
    let portfolio: Portfolio
    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.gap) {
            SectionTitle("Asset mix").accessibilityIdentifier("wallet.allocation")
            if model.settings.hidden { Label("Amounts hidden", systemImage: "eye.slash").foregroundStyle(.secondary) }
            else if portfolio.total == nil { Text("Refresh missing rates to see your asset mix.").foregroundStyle(.secondary) }
            else if portfolio.assets.isEmpty { Text("Positive wallet balances will appear here.").foregroundStyle(.secondary) }
            else {
                Chart(portfolio.assets) { asset in
                    SectorMark(angle: .value("Value", NSDecimalNumber(decimal: asset.amount).doubleValue),
                               innerRadius: .ratio(0.68), angularInset: 1)
                        .foregroundStyle(by: .value("Currency", asset.code))
                        .accessibilityLabel(asset.code)
                }
                .chartForegroundStyleScale(range: ColorTokens.colors.map(ColorTokens.color))
                .chartLegend(position: .bottom, alignment: .leading)
                .frame(minHeight: 180)
                .animation(MotionSystem.spring(reduced), value: portfolio.assets.map(\.amount))
                ForEach(portfolio.assets) { item in
                    HStack { Text(verbatim: item.code).font(Typography.code); Spacer()
                        MoneyText(amount: item.amount, code: model.settings.base)
                    }
                }
            }
        }.padding(Spacing.inset).background(ColorTokens.panel, in: RoundedRectangle(cornerRadius: CornerRadius.card))
    }
}
