import SwiftUI
import UIKit

enum StatementFormat: String, CaseIterable { case csv, xlsx, pdf }
enum StatementError: Error { case spreadsheetLimit, unavailable }

struct StatementExportSheet: View {
    @Environment(LedgerViewModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    let report: DashboardReport
    let ledger: DashboardLedger
    let revision: Int
    @State private var all = false
    @State private var format = StatementFormat.csv
    @State private var file: SharedStatement?
    @State private var problem: LocalizedStringKey?
    @State private var exporting = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Scope", selection: $all) {
                        Text("Filtered entries").tag(false)
                        Text("All entries").tag(true)
                    }.pickerStyle(.inline)
                    LabeledContent("Entries", value: String(all ? ledger.entries.count : report.rows.count))
                    Picker("Format", selection: $format) {
                        ForEach(StatementFormat.allCases, id: \.self) { Text(verbatim: $0.rawValue.uppercased()).tag($0) }
                    }.pickerStyle(.segmented)
                } footer: {
                    Text("Exports include unmasked amounts and notes. Only share with trusted recipients.")
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 8) {
                    if let problem { Text(problem).font(.footnote).foregroundStyle(.red) }
                    Button { exporting = true } label: {
                        HStack {
                            Label("Create and share", systemImage: "square.and.arrow.up")
                            if exporting { ProgressView() }
                        }.frame(maxWidth: .infinity, minHeight: 34)
                    }.buttonStyle(.borderedProminent).accessibilityIdentifier("statement.share")
                }.padding(.horizontal, Spacing.inset).padding(.vertical, 10).background(.regularMaterial)
            }
            .disabled(exporting)
            .navigationTitle("Export statement").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
        .presentationDetents([.large]).presentationDragIndicator(.visible)
        .sheet(item: $file) { item in
            ShareStatement(url: item.url).onDisappear { item.remove() }
        }
        .task(id: exporting) { if exporting { await create() } }
        .onChange(of: model.revision) { _, _ in dismiss() }
    }

    @MainActor private func create() async {
        problem = nil
        defer { exporting = false }
        let selected = format, everything = all, language = locale
        let work = Task.detached(priority: .userInitiated) { [ledger, report] in
            let data = everything ? try ledger.report(DashboardFilter(period: .all)) : report
            let export = StatementWriter(report: data, base: ledger.base, locale: language)
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("WW-Statement-" + UUID().uuidString)
                .appendingPathExtension(selected.rawValue)
            do {
                let bytes = try export.render(selected)
                try Task.checkCancellation()
                try bytes.write(to: url, options: [.atomic, .completeFileProtection])
                return SharedStatement(url: url)
            } catch { try? FileManager.default.removeItem(at: url); throw error }
        }
        do {
            let item = try await withTaskCancellationHandler { try await work.value } onCancel: { work.cancel() }
            guard !Task.isCancelled, model.revision == revision else { item.remove(); return }
            file = item
        } catch StatementError.spreadsheetLimit {
            problem = "Excel limits exceeded. Use CSV to keep all text."
        } catch { problem = "Couldn’t create the file. Check available storage." }
    }
}

private struct SharedStatement: Identifiable, Sendable {
    let url: URL
    var id: URL { url }
    func remove() { try? FileManager.default.removeItem(at: url) }
}

private struct ShareStatement: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

struct StatementWriter: Sendable {
    let report: DashboardReport
    let base: String
    let locale: Locale
    var chinese: Bool { locale.language.languageCode?.identifier == "zh" }
    func local(_ english: String, _ simplified: String) -> String { chinese ? simplified : english }
    func kind(_ k: EntryKind) -> String {
        switch k { case .expense: return local("Expense","支出"); case .income: return local("Income","收入"); case .transfer: return local("Transfer","转账") }
    }
    func origin(_ o: RecordOrigin) -> String {
        guard chinese else { return o.rawValue }
        switch o { case .manual: return "手动记账"; case .shortcut: return "快捷指令"; case .recurring: return "自动定投"; case .legacy: return "来源未记录" }
    }
    func category(_ row: ReportRow) -> String {
        if row.category == .fee { return local("Fee", "手续费") }
        return row.entry.facts.category ?? (row.kind == .transfer ? "" : local("Uncategorized", "未分类"))
    }
    var headings: [String] {
        chinese ? ["交易时间","类型","分类","金额","币种","钱包","转入钱包","到账金额","到账币种","实际汇率","计入手续费","手续费币种","备注","来源","折算金额 \(base)","折算手续费 \(base)","关联交易 ID","交易 ID","历史参考汇率","参考币种","报价日期","业务类型"] :
        ["Local date","Type","Category","Amount","Currency","Wallet","Destination","Received","Received currency","Actual rate","Fee counted","Fee currency","Notes","Source","Amount \(base)","Fees \(base)","Related ID","Entry ID","Saved rate","Quote currency","Quote date","Operation"]
    }
    private func values(_ row: ReportRow, date: DateFormatter) -> [String] {
        let e = row.entry, f = e.facts
        let decimal = AmountFormatter.storage
        return [date.string(from: e.date), kind(row.kind), category(row), decimal(row.amount), e.code,
                row.wallet, row.destination ?? "", e.destinationCode == nil ? "" : decimal(f.received), e.destinationCode ?? "",
                f.rate.map(decimal) ?? "", decimal(row.fee), row.fee == 0 ? "" : e.code, f.note, origin(row.origin),
                row.value.map(decimal) ?? "", row.feeValue.map(decimal) ?? "", (row.linkedTo ?? f.chargeID)?.uuidString ?? "",
                row.id.uuidString, f.savedRate.map(decimal) ?? "", f.savedBase ?? "", f.quotedDay ?? "", f.operation ?? ""]
    }
    func render(_ format: StatementFormat) throws -> Data {
        let date = DateFormatter()
        date.locale = AmountFormatter.posix; date.calendar = Calendar(identifier: .gregorian)
        date.timeZone = .current; date.dateFormat = "yyyy-MM-dd HH:mm:ss Z"
        switch format {
        case .csv:
            var bytes = Data([0xef, 0xbb, 0xbf])
            func line(_ fields: [String]) {
                let text = fields.map { raw -> String in
                    let first = raw.trimmingCharacters(in: .whitespacesAndNewlines).first
                    let safe = first.map { "=+-@＝＋－＠".contains($0) } == true ? "'" + raw : raw
                    return "\"" + safe.replacingOccurrences(of: "\"", with: "\"\"") + "\""
                }.joined(separator: ",") + "\r\n"
                bytes.append(contentsOf: text.utf8)
            }
            line(headings)
            for row in report.rows { try Task.checkCancellation(); line(values(row, date: date)) }
            return bytes
        case .xlsx:
            return try Spreadsheet.book(headers: headings, count: report.rows.count) { values(report.rows[$0], date: date) }
        case .pdf: return try pdf(date: date)
        }
    }

    private func pdf(date: DateFormatter) throws -> Data {
        let bounds = CGRect(x: 0, y: 0, width: 595, height: 842)
        let forest = UIColor(red: 0.045, green: 0.18, blue: 0.17, alpha: 1)
        let jade = UIColor(red: 0.045, green: 0.37, blue: 0.30, alpha: 1)
        let muted = UIColor(white: 0.34, alpha: 1)
        let totals = report.totals
        let result = UIGraphicsPDFRenderer(bounds: bounds).pdfData { context in
            var page = 0, y: CGFloat = 0
            func draw(_ string: String, _ x: CGFloat, _ top: CGFloat, _ width: CGFloat, _ size: CGFloat,
                      color: UIColor = .black, bold: Bool = false, right: Bool = false) {
                let style = NSMutableParagraphStyle()
                style.alignment = right ? .right : .left
                style.lineBreakMode = .byTruncatingTail
                let font = UIFont.monospacedDigitSystemFont(ofSize: size, weight: bold ? .semibold : .regular)
                (string as NSString).draw(in: CGRect(x: x, y: top, width: width, height: size * 1.6),
                                           withAttributes: [.font: font, .foregroundColor: color, .paragraphStyle: style])
            }
            func newPage() {
                context.beginPage(); page += 1
                forest.setFill(); context.cgContext.fill(CGRect(x: 0, y: 0, width: 595, height: 78))
                draw("W  /  WORLD WALLET", 32, 19, 280, 12, color: .white, bold: true)
                draw(local("Financial report", "财务报告"), 32, 40, 300, 18, color: .white, bold: true)
                draw("\(base)   /   \(totals.count) " + local("entries", "笔"), 318, 24, 245, 11, color: .white, right: true)
                if let interval = report.current {
                    let period = String(date.string(from: interval.start).prefix(10)) + " – " + String(date.string(from: interval.end.addingTimeInterval(-1)).prefix(10))
                    draw(period, 304, 45, 259, 10, color: .white, right: true)
                }
                draw(local("Private · Local export", "私人财务资料 · 本地导出"), 32, 810, 400, 9, color: muted)
                draw("\(page)", 480, 810, 83, 9, color: muted, right: true)
                y = 95
                if page == 1 {
                    let labels = [local("Income","收入"),local("Expense","支出"),local("Net cash flow","净收支"),local("Transfer","转账"),local("Fees","手续费"),local("Daily expense","日均支出")]
                    let amounts = [totals.income, totals.expense, totals.net, totals.transfer, totals.fees, report.daily]
                    for (i, value) in amounts.enumerated() {
                        let x = 32 + CGFloat(i % 3) * 178, top = y + CGFloat(i / 3) * 44
                        draw(labels[i], x, top, 170, 9, color: muted)
                        let text = CurrencyFormatter.money(value, base, locale)
                        draw(text, x, top + 14, 174, text.count > 18 ? 9 : 13, color: jade, bold: true)
                    }
                    y += 92
                }
                if !report.missingCodes.isEmpty {
                    draw(local("Partial totals · missing rates for ", "部分合计 · 缺少历史汇率 ") + report.missingCodes.sorted().joined(separator: ", "), 32, y, 531, 10, color: .brown)
                    y += 20
                }
                draw(local("Date / Source","时间 / 来源"), 32, y, 132, 10, color: jade, bold: true)
                draw(local("Entry / Wallet","交易 / 钱包"), 166, y, 220, 10, color: jade, bold: true)
                draw(local("Original amount","原币金额"), 392, y, 171, 10, color: jade, bold: true, right: true)
                y += 20
            }
            newPage()
            for row in report.rows {
                if Task.isCancelled { break }
                if y + 66 > 795 { newPage() }
                autoreleasepool {
                    let e = row.entry
                    UIColor(white: 0.88, alpha: 1).setFill()
                    context.cgContext.fill(CGRect(x: 32, y: y, width: 531, height: 0.5))
                    draw(String(date.string(from: e.date).prefix(19)), 32, y + 7, 132, 9)
                    draw(origin(row.origin), 32, y + 23, 132, 9, color: muted)
                    draw(kind(row.kind) + "  " + category(row), 166, y + 6, 210, 11, bold: true)
                    draw(row.path, 166, y + 23, 210, 9, color: muted)
                    draw(AmountFormatter.storage(row.amount) + " " + e.code, 376, y + 6, 187, 10, color: forest, bold: true, right: true)
                    if let code = e.destinationCode {
                        draw("→ " + AmountFormatter.storage(e.facts.received) + " " + code, 376, y + 22, 187, 9, right: true)
                    }
                    var labels = [String]()
                    if let rate = e.facts.rate { labels.append("FX " + CurrencyFormatter.rate(rate, locale)) }
                    if row.fee > 0 { labels.append(local("Fee ", "手续费 ") + AmountFormatter.storage(row.fee) + " " + e.code) }
                    if row.value == nil { labels.append(local("Unpriced","未折算")) }
                    labels.append(e.facts.note.replacingOccurrences(of: "\n", with: " "))
                    draw(labels.joined(separator: "  ·  "), 32, y + 40, 531, 9, color: muted)
                    y += 60
                }
            }
        }
        try Task.checkCancellation()
        return result
    }
}
