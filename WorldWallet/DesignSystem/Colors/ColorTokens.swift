import SwiftUI

enum ColorTokens {
    static func adaptive(_ light: UIColor, _ dark: UIColor) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }
    static let paper = adaptive(UIColor(red: 0.965, green: 0.965, blue: 0.941, alpha: 1),
                                UIColor(red: 0.055, green: 0.081, blue: 0.082, alpha: 1))
    static let panel = adaptive(.white, UIColor(red: 0.095, green: 0.13, blue: 0.13, alpha: 1))
    static let jade = adaptive(UIColor(red: 0.045, green: 0.37, blue: 0.30, alpha: 1),
                               UIColor(red: 0.48, green: 0.84, blue: 0.70, alpha: 1))
    static let ink = Color(red: 0.045, green: 0.18, blue: 0.17)
    static let mint = Color(red: 0.76, green: 0.92, blue: 0.76)
    static let colors = ["jade", "ocean", "iris", "clay", "ochre", "slate"]
    static func color(_ key: String) -> Color {
        switch key {
        case "ocean": .init(red: 0.18, green: 0.44, blue: 0.60)
        case "iris": .init(red: 0.46, green: 0.38, blue: 0.61)
        case "clay": .init(red: 0.67, green: 0.35, blue: 0.27)
        case "ochre": .init(red: 0.55, green: 0.43, blue: 0.17)
        case "slate": .init(red: 0.35, green: 0.42, blue: 0.46)
        default: .init(red: 0.08, green: 0.45, blue: 0.35)
        }
    }
}
