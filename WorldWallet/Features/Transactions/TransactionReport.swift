import SwiftUI

enum DashboardPane: String, CaseIterable { case overview = "Overview", list = "List", table = "Table" }
private enum ReportSheet: Identifiable, Hashable {
    case filters, dates, export
    var id: Self { self }
}
private struct ReportRequest: Equatable {
    var filter: DashboardFilter
    var revision: Int
    var base: String
    var calendar: Calendar
    var today: Date
    var retry: Int
}

struct TransactionReport: View {
    let add: () -> Void
    @Environment(LedgerViewModel.self) private var model
    @Environment(\.calendar) private var calendar
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var filter = DashboardFilter()
    @State private var pane = DashboardPane.list
    @State private var beforeDrill: DashboardFilter?
    @State private var sheet: ReportSheet?
    @State private var searching = false
    @FocusState private var focused: Bool
    @State private var report: DashboardReport?
    @State private var shown: ReportRequest?
    @State private var retry = 0
    @State private var failed = false
    @State private var now = Date.now
    @State private var columns = Set(StatementColumn.allCases)
    @State private var selected: UUID?

    private var request: ReportRequest {
        ReportRequest(filter: filter, revision: model.revision, base: model.settings.base,
                      calendar: calendar, today: calendar.startOfDay(for: now), retry: retry)
    }

    var body: some View {
        VStack(spacing: 0) {
            if model.entries.isEmpty {
                EmptyPanel(icon: "square.and.pencil", title: "No entries yet",
                           detail: "Record income, an expense, or a transfer between wallets.")
                    .padding(Spacing.inset).accessibilityIdentifier("dashboard.empty")
                Button(model.wallets.isEmpty ? "Add wallet" : "Add entry") { add() }
                    .buttonStyle(.borderedProminent)
                Spacer()
            } else {
                controls
                content
            }
        }
        .background(ColorTokens.paper)
        .navigationDestination(item: $selected) { id in
            if let entry = model.entriesByID[id] {
                EntryDetail(entry: entry, reportRow: report?.rows.first { $0.id == id })
            } else { ContentUnavailableView("Entry deleted", systemImage: "doc") }
        }
        .sheet(item: $sheet) { item in
            switch item {
            case .export:
                if let report { StatementExportSheet(report: report, ledger: model.dashboardLedger, revision: model.revision) }
            case .filters, .dates:
                DashboardFilters(selection: $filter, datesOnly: item == .dates)
            }
        }
        .task(id: request) { await update(request) }
        .onChange(of: phase) { _, next in if next == .active { now = .now } }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in now = .now }
        .animation(MotionSystem.fade(reduced), value: pane)
        .animation(MotionSystem.spring(reduced), value: searching)
        .animation(MotionSystem.fade(reduced), value: model.entries.isEmpty)
        .sensoryFeedback(.selection, trigger: pane) { _, _ in model.settings.haptics }
        .sensoryFeedback(.selection, trigger: filter.kind) { _, _ in model.settings.haptics }
        .sensoryFeedback(.selection, trigger: filter.period) { _, _ in model.settings.haptics }
    }

    private var controls: some View {
        VStack(spacing: 4) {
            HStack(spacing: 0) {
                ForEach(DashboardPane.allCases, id: \.self) { section in
                    Button {
                        if section == .overview, let saved = beforeDrill { filter = saved; beforeDrill = nil }
                        pane = section
                    } label: {
                        VStack(spacing: 7) {
                            Text(LocalizedStringKey(section.rawValue)).font(.subheadline.weight(.semibold))
                                .foregroundStyle(pane == section ? ColorTokens.jade : Color.secondary)
                            Capsule().fill(pane == section ? ColorTokens.jade : Color.clear).frame(width: 24, height: 2)
                        }.frame(maxWidth: .infinity, minHeight: 42).contentShape(Rectangle())
                    }.buttonStyle(TactileStyle()).accessibilityIdentifier("dashboard." + section.rawValue)
                        .accessibilityAddTraits(pane == section ? .isSelected : [])
                }
            }
            HStack(spacing: 1) {
                Menu {
                    ForEach(DashboardPeriod.allCases, id: \.self) { period in
                        Button {
                            if period == .custom { sheet = .dates }
                            else { filter.period = period }
                        } label: {
                            if filter.period == period { Label(LocalizedStringKey(period.rawValue), systemImage: "checkmark") }
                            else { Text(LocalizedStringKey(period.rawValue)) }
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "calendar")
                        if filter.period == .custom {
                            Text(filter.from, format: .dateTime.month().day())
                            Text("–")
                            Text(filter.through, format: .dateTime.month().day())
                        } else { Text(LocalizedStringKey(filter.period.rawValue)) }
                        Image(systemName: "chevron.down").font(.caption2.bold())
                    }.font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                }.accessibilityIdentifier("dashboard.period")
                Spacer(minLength: 0)
                if filter.constrained {
                    Button { reset() } label: { Image(systemName: "arrow.counterclockwise").reportIcon() }
                        .accessibilityLabel("Reset filters").accessibilityIdentifier("dashboard.reset")
                }
                Button { searching.toggle(); focused = searching; if !searching { filter.text = "" } } label: {
                    Image(systemName: searching ? "xmark" : "magnifyingglass").reportIcon()
                }.accessibilityLabel("Search entries").accessibilityIdentifier("dashboard.search")
                Button { sheet = .filters } label: {
                    Image(systemName: filter.constrained ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle").reportIcon()
                }.accessibilityLabel("Filters").accessibilityIdentifier("dashboard.filters")
                Button { sheet = .export } label: {
                    Image(systemName: "square.and.arrow.up").reportIcon()
                }.accessibilityLabel("Export statement").accessibilityIdentifier("dashboard.export")
                    .disabled(shown != request || failed)
            }
            if searching {
                HStack {
                    TextField("Search entries", text: $filter.text).focused($focused).submitLabel(.search)
                    if !filter.text.isEmpty {
                        Button("Clear search", systemImage: "xmark.circle.fill") { filter.text = "" }.labelStyle(.iconOnly)
                    }
                }.padding(11).background(ColorTokens.panel, in: RoundedRectangle(cornerRadius: CornerRadius.row))
                    .transition(reduced ? .opacity : .move(edge: .top).combined(with: .opacity))
            }
            Picker("Entry type", selection: $filter.kind) {
                Text("All").tag(nil as EntryKind?)
                ForEach([EntryKind.expense, .income, .transfer]) { Text(LocalizedStringKey($0.rawValue)).tag(Optional($0)) }
            }.pickerStyle(.segmented).accessibilityIdentifier("dashboard.kind")
        }.padding(.horizontal, Spacing.inset)
    }

    @ViewBuilder private var content: some View {
        if failed {
            ContentUnavailableView {
                Label("Couldn’t load the report", systemImage: "exclamationmark.circle")
            } actions: { Button("Retry") { retry += 1 } }
        } else if let report {
            VStack(spacing: 0) {
                if !report.missingCodes.isEmpty {
                    VStack(alignment: .leading, spacing: 3) {
                        Label("Partial totals · missing historical rates", systemImage: "exclamationmark.triangle")
                        Text(verbatim: report.missingCodes.sorted().joined(separator: ", ") + " → " + model.settings.base)
                        if report.excludedByRange > 0 { Text("Unpriced entries are excluded by amount filters.") }
                    }.font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, Spacing.inset).padding(.bottom, 6)
                }
                if report.rows.isEmpty {
                    ContentUnavailableView {
                        Label("No matching entries", systemImage: "magnifyingglass")
                    } actions: { Button("Show all entries") { reset(); filter.period = .all } }
                } else if pane == .overview {
                    ScrollView {
                        VStack(spacing: Spacing.gap) {
                            ReportHeadline(report: report, code: model.settings.base, hidden: model.settings.hidden)
                            DashboardAnalysis(report: report, scale: $filter.scale, drill: drill)
                            if !report.currencyFlows.isEmpty {
                                DisclosureGroup("Cash flow by currency") {
                                    ForEach(report.currencyFlows.keys.sorted(), id: \.self) { code in
                                        if let flow = report.currencyFlows[code] {
                                            FlowChart(code: code, totals: flow, hidden: model.settings.hidden)
                                        }
                                    }
                                }.padding(Spacing.gap).background(ColorTokens.panel, in: RoundedRectangle(cornerRadius: CornerRadius.card))
                            }
                        }.padding(.horizontal, Spacing.inset).padding(.bottom, Spacing.section)
                    }.scrollDismissesKeyboard(.interactively)
                } else {
                    statementBar(report)
                    StatementView(report: report, table: pane == .table, sort: $filter.sort, columns: columns,
                                  hidden: model.settings.hidden, open: { selected = $0 })
                        .id(pane).transition(.opacity)
                }
            }
            .allowsHitTesting(shown == request)
            .overlay(alignment: .top) { if shown != request { ProgressView().padding(8).background(.regularMaterial, in: Capsule()) } }
            .transition(.opacity)
        } else { ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity) }
    }

    private func statementBar(_ report: DashboardReport) -> some View {
        HStack {
            Text("Entries").font(.caption).foregroundStyle(.secondary)
            Text(verbatim: "\(report.rows.count)").font(Typography.code)
            Spacer()
            Menu {
                Picker("Sort by", selection: $filter.sort) {
                    ForEach(ReportOrder.allCases, id: \.self) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
                }
            } label: {
                Label(LocalizedStringKey(filter.sort.rawValue), systemImage: "arrow.up.arrow.down")
                    .font(.caption.bold()).frame(minHeight: 44)
            }.accessibilityIdentifier("statement.sort")
            if pane == .table {
                Menu {
                    ForEach(StatementColumn.allCases.filter { !$0.required }, id: \.self) { column in
                        Toggle(LocalizedStringKey(column.rawValue), isOn: Binding(get: { columns.contains(column) }, set: { on in
                            if on { columns.insert(column) } else { columns.remove(column) }
                        }))
                    }
                } label: { Image(systemName: "rectangle.split.3x1").reportIcon() }.accessibilityLabel("Visible columns")
            }
        }.frame(minHeight: 44).padding(.horizontal, Spacing.inset)
    }

    private func reset() {
        filter = DashboardFilter(); beforeDrill = nil; searching = false; focused = false
    }

    private func drill(_ change: (inout DashboardFilter) -> Void) {
        beforeDrill = filter
        change(&filter)
        pane = .list
    }

    @MainActor private func update(_ key: ReportRequest) async {
        failed = false
        if key == shown || model.entries.isEmpty { return }
        if !key.filter.text.isEmpty { try? await Task.sleep(for: .milliseconds(150)) }
        guard !Task.isCancelled else { return }
        let ledger = model.dashboardLedger
        let job = Task.detached(priority: .userInitiated) {
            try ledger.report(key.filter, now: key.today, calendar: key.calendar)
        }
        do {
            let result = try await withTaskCancellationHandler { try await job.value } onCancel: { job.cancel() }
            guard !Task.isCancelled, request == key else { return }
            withAnimation(MotionSystem.fade(reduced)) { report = result; shown = key }
        } catch is CancellationError {} catch { if !Task.isCancelled { failed = true } }
    }
}

private extension Image {
    func reportIcon() -> some View { font(.body.weight(.medium)).frame(width: 40, height: 44).contentShape(Rectangle()) }
}

private struct DashboardFilters: View {
    @Environment(LedgerViewModel.self) private var model
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Binding var selection: DashboardFilter
    let datesOnly: Bool
    @State private var draft: DashboardFilter
    @State private var low = ""
    @State private var high = ""
    @State private var invalid = false

    init(selection: Binding<DashboardFilter>, datesOnly: Bool) {
        _selection = selection
        self.datesOnly = datesOnly
        var value = selection.wrappedValue
        if datesOnly { value.period = .custom }
        _draft = State(initialValue: value)
        _low = State(initialValue: value.lower.map(AmountFormatter.storage) ?? "")
        _high = State(initialValue: value.upper.map(AmountFormatter.storage) ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if !datesOnly {
                        Picker("Date range", selection: $draft.period) {
                            ForEach(DashboardPeriod.allCases, id: \.self) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
                        }
                    }
                    if draft.period == .custom {
                        DatePicker("Start date", selection: $draft.from, displayedComponents: .date)
                            .onChange(of: draft.from) { _, value in draft.through = max(draft.through, value) }
                        DatePicker("End date", selection: $draft.through, in: draft.from..., displayedComponents: .date)
                    }
                }
                if !datesOnly {
                    Section {
                        Picker("Wallet", selection: $draft.wallet) {
                            Text("All wallets").tag(nil as UUID?)
                            ForEach(model.wallets) { w in Text(verbatim: "\(w.name) · \(w.code)").tag(Optional(w.id)) }
                        }
                        Picker("Currency", selection: $draft.currency) {
                            Text("All currencies").tag(nil as String?)
                            ForEach(Set(model.wallets.map(\.code)).sorted(), id: \.self) { Text(verbatim: $0).tag(Optional($0)) }
                        }
                        Picker("Category", selection: $draft.category) {
                            Text("All").tag(nil as ReportCategory?)
                            Text("Fee").tag(Optional(ReportCategory.fee))
                            Text("Uncategorized").tag(Optional(ReportCategory.uncategorized))
                            ForEach(model.categories) { item in
                                (Text(verbatim: item.name + " · ") + Text(LocalizedStringKey(item.kindName)))
                                    .tag(Optional(ReportCategory.named(item.id)))
                            }
                        }
                        Picker("Record source", selection: $draft.origin) {
                            Text("All").tag(nil as RecordOrigin?)
                            ForEach(RecordOrigin.allCases, id: \.self) { Text(LocalizedStringKey($0.rawValue)).tag(Optional($0)) }
                        }
                    }
                    Section {
                        TextField("Minimum amount", text: $low).keyboardType(.decimalPad)
                        TextField("Maximum amount", text: $high).keyboardType(.decimalPad)
                        if invalid { Text("Check the amounts and their order.").foregroundStyle(.red) }
                    } header: { Text("Amount range") + Text(verbatim: " · " + model.settings.base) }
                    footer: { Text("Amount filters and sorting use the base currency.") }
                    Button("Reset filters") { selection = DashboardFilter(); dismiss() }
                }
            }.navigationTitle(datesOnly ? "Custom dates" : "Filters").navigationBarTitleDisplayMode(.inline)
                .animation(MotionSystem.spring(reduced), value: draft.period)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) { Button("Apply") { apply() } }
                }
        }.presentationDetents(datesOnly ? [.medium, .large] : [.large]).presentationDragIndicator(.visible)
    }

    private func apply() {
        do {
            let scale = Currency.byCode[model.settings.base]?.minorUnits ?? 2
            draft.lower = low.isEmpty ? nil : try AmountFormatter.parse(low, scale: scale, locale: locale)
            draft.upper = high.isEmpty ? nil : try AmountFormatter.parse(high, scale: scale, locale: locale)
            if let a = draft.lower, let b = draft.upper, a > b { throw LedgerError.invalidAmount }
            selection = draft; dismiss()
        } catch { invalid = true }
    }
}
