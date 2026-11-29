import Foundation

/// Keeps operands as text while typing. Percent divides the current operand by 100.
struct CalculatorEngine {
    private(set) var numbers = ["0"]
    private(set) var operators: [String] = []
    private(set) var finished = false
    private(set) var error = false
    private(set) var completedExpression: String?
    private var awaitingOperand = false
    var expression: String {
        if finished, let completedExpression { return completedExpression }
        return numbers.enumerated().map { index, text in
            text + (index < operators.count ? " " + operators[index] + " " : "")
        }.joined()
    }
    var result: String {
        guard !error else { return "—" }
        return (try? evaluate()).map(AmountFormatter.storage) ?? "—"
    }

    @discardableResult mutating func press(_ key: String) -> Bool {
        if key == "AC" { self = Self(); return true }
        if error { self = Self() }
        if finished {
            if key == "=" { return false }
            if key == "." || key.first?.isNumber == true { self = Self() }
            finished = false
            completedExpression = nil
        }
        let last = numbers.count - 1
        switch key {
        case "+", "−", "×", "÷":
            if awaitingOperand { operators[operators.count - 1] = key }
            else { operators.append(key); awaitingOperand = true }
        case "=":
            guard !awaitingOperand else { return false }
            let label = expression
            do { numbers = [AmountFormatter.storage(try evaluate())]; operators = []; finished = true; completedExpression = label }
            catch { error = true }
        case "⌫":
            if awaitingOperand { operators.removeLast(); awaitingOperand = false }
            else {
                numbers[last].removeLast()
                if numbers[last].isEmpty || numbers[last] == "-" { numbers[last] = "0" }
            }
        case "±", "%":
            if awaitingOperand { numbers.append("0"); awaitingOperand = false }
            let index = numbers.count - 1
            if key == "±" {
                numbers[index] = numbers[index].hasPrefix("-") ? String(numbers[index].dropFirst()) : "-" + numbers[index]
            } else if let value = Decimal(string: numbers[index], locale: AmountFormatter.posix) {
                numbers[index] = AmountFormatter.storage(value / 100)
            }
        default:
            guard key == "." || (key.count == 1 && key.first?.isNumber == true) else { return false }
            if awaitingOperand { numbers.append("0"); awaitingOperand = false }
            let index = numbers.count - 1
            guard numbers[index].filter(\.isNumber).count < 28 else { return false }
            if key == "." { guard !numbers[index].contains(".") else { return false }; numbers[index] += "." }
            else if numbers[index] == "0" { numbers[index] = key }
            else if numbers[index] == "-0" { numbers[index] = "-" + key }
            else { numbers[index] += key }
        }
        return true
    }

    mutating func restore(_ text: String) {
        guard let value = Decimal(string: text, locale: AmountFormatter.posix), !value.isNaN else { return }
        self = Self()
        numbers = [AmountFormatter.storage(value)]
        finished = true
    }

    private func evaluate() throws -> Decimal {
        var sum: Decimal = 0
        var term = Decimal.zero
        for (index, token) in numbers.enumerated() {
            guard let value = Decimal(string: token, locale: AmountFormatter.posix) else { throw LedgerError.invalidAmount }
            if index == 0 { term = value; continue }
            switch operators[index - 1] {
            case "×": term *= value
            case "÷": guard value != 0 else { throw LedgerError.invalidAmount }; term /= value
            default: sum += term; term = operators[index - 1] == "−" ? -value : value
            }
            guard !term.isNaN, !sum.isNaN else { throw LedgerError.invalidAmount }
        }
        let total = sum + term
        guard !total.isNaN else { throw LedgerError.invalidAmount }
        return total
    }
}
