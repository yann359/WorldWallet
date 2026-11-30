import SwiftUI
import UIKit

struct CalculatorView: View {
    @Environment(LedgerViewModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss
    @State private var engine = CalculatorEngine()
    @State private var history = false
    @State private var feedback = 0
    @State private var last = ""
    let use: (EntryKind, String) -> Void
    private let keys = [["AC","±","%","÷"],["7","8","9","×"],["4","5","6","−"],["1","2","3","+"],["⌫","0",".","="]]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .trailing, spacing: 14) {
                    Text(verbatim: engine.expression).font(.body.monospacedDigit()).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    Text(verbatim: engine.result).font(.system(size: 52, weight: .medium, design: .serif))
                        .lineLimit(1).minimumScaleFactor(0.36).monospacedDigit()
                        .contentTransition(reduced ? .identity : .numericText()).accessibilityIdentifier("calc.result")
                    if engine.error { Text("Invalid calculation").foregroundStyle(.red) }
                    Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                        ForEach(keys, id: \.self) { row in
                            GridRow {
                                ForEach(row, id: \.self) { key in
                                    Button { press(key) } label: {
                                        Text(verbatim: key).font(.title2.weight(.medium))
                                            .frame(maxWidth: .infinity, minHeight: 50)
                                            .background(key == "=" ? ColorTokens.jade : ColorTokens.panel, in: RoundedRectangle(cornerRadius: 14))
                                            .foregroundStyle(key == "=" ? (scheme == .dark ? ColorTokens.ink : Color.white) : Color.primary)
                                    }.buttonStyle(TactileStyle()).accessibilityIdentifier("calc." + key)
                                }
                            }
                        }
                    }
                    HStack {
                        Button("Copy result", systemImage: "doc.on.doc") { UIPasteboard.general.string = engine.result }
                            .disabled(engine.result == "—")
                        Spacer()
                        Menu("Use amount", systemImage: "arrow.up.right") {
                            ForEach(EntryKind.allCases) { kind in
                                Button(LocalizedStringKey(kind.rawValue)) { use(kind, engine.result); dismiss() }
                            }
                        }.disabled(model.wallets.isEmpty || (Decimal(string: engine.result, locale: AmountFormatter.posix) ?? 0) <= 0)
                    }.font(.subheadline)
                    DisclosureGroup("Calculation history", isExpanded: $history) {
                        ForEach(model.calculations) { item in
                            Button {
                                engine = CalculatorEngine()
                                engine.restore(item.result)
                            } label: {
                                HStack { Text(verbatim: model.settings.hidden ? "••••" : item.expression); Spacer(); Text(verbatim: model.settings.hidden ? "••••" : item.result).bold() }.padding(.vertical, 4)
                            }
                        }
                    }
                }.padding(Spacing.inset)
            }.background(ColorTokens.paper).navigationTitle("Calculator").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }.presentationDragIndicator(.visible)
            .animation(MotionSystem.spring(reduced), value: history)
            .sensoryFeedback(trigger: feedback) { _, _ in
                guard model.settings.haptics else { return nil }
                if last == "=" { return engine.error ? .error : .success }
                return last == "AC" ? .impact(weight: .medium) : .selection
            }
    }

    private func press(_ key: String) {
        let accepted = withAnimation(MotionSystem.fade(reduced)) { engine.press(key) }
        guard accepted else { return }
        last = key; feedback += 1
        if key == "=", let expression = engine.completedExpression, !engine.error {
            do { try model.remember(expression, result: engine.result) } catch { model.failure = .save }
        }
    }
}
