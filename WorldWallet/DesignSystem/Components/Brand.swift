import SwiftUI

/// Two folded longitude lines form the W on the icon and in the balance panel.
struct MeridianMark: Shape {
    func path(in rect: CGRect) -> Path {
        let points = [(0.08, 0.23), (0.32, 0.80), (0.50, 0.38), (0.68, 0.80), (0.92, 0.23)]
        var path = Path()
        for (i, point) in points.enumerated() {
            let xy = CGPoint(x: rect.minX + rect.width * point.0, y: rect.minY + rect.height * point.1)
            if i == 0 { path.move(to: xy) } else { path.addLine(to: xy) }
        }
        return path
    }
}

struct BrandStamp: View {
    var body: some View {
        HStack(spacing: 7) {
            MeridianMark().stroke(style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                .frame(width: 23, height: 20)
            Text(verbatim: "WORLD WALLET").font(Typography.code).tracking(1.8)
        }
        .accessibilityElement(children: .combine)
    }
}

struct SectionTitle: View {
    let title: LocalizedStringKey
    init(_ title: LocalizedStringKey) { self.title = title }
    var body: some View { Text(title).font(Typography.section).frame(maxWidth: .infinity, alignment: .leading) }
}
