import SwiftUI

/// The day as a 24-hour ring, midnight on top: rust where coffee and iron would meet, dots for doses.
struct DayDial<Center: View>: View {
    let doseMinutes: [Int]
    let gap: Int
    let nowMinute: Int
    let summary: String
    @ViewBuilder let center: Center

    private let width: CGFloat = 20

    var body: some View {
        ZStack {
            Circle().stroke(Palette.track, lineWidth: width)
            ForEach(Array(doseMinutes.flatMap { DialArc.around(minute: $0, gap: gap) }.enumerated()), id: \.offset) { _, arc in
                Circle()
                    .trim(from: arc.from, to: arc.to)
                    .stroke(Palette.rust, style: StrokeStyle(lineWidth: width))
                    .rotationEffect(.degrees(-90))
            }
            ForEach(doseMinutes, id: \.self) { minute in
                mark(minute) { Circle().fill(.white).frame(width: 10, height: 10) }
            }
            mark(nowMinute) {
                Capsule().fill(Palette.ink).frame(width: 4, height: width + 12)
            }
            center.padding(width + 14)
        }
        .padding(width / 2 + 6)
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text(verbatim: summary))
    }

    private func mark<Mark: View>(_ minute: Int, @ViewBuilder _ content: () -> Mark) -> some View {
        let mark = content()
        return GeometryReader { geo in
            mark
                .position(x: geo.size.width / 2, y: 0)
                .rotationEffect(.degrees(Double(minute) / 1440 * 360))
        }
    }
}
