import SwiftUI
import UIKit

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: 1)
    }

    init(_ pair: PaletteHex.Pair) {
        self.init(UIColor { UIColor(Color(hex: $0.userInterfaceStyle == .dark ? pair.dark : pair.light)) })
    }
}

/// Warm paper and iron red. The hero at the top of Today has its own colors (`DialTheme`).
enum Palette {
    static let bg = Color(PaletteHex.bg)
    static let card = Color(PaletteHex.card)
    static let ink = Color(PaletteHex.ink)
    static let muted = Color(PaletteHex.muted)
    static let line = Color(PaletteHex.line)
    static let accent = Color(PaletteHex.accent)
    static let accentSoft = Color(PaletteHex.accentSoft)
    static let fill = Color(PaletteHex.fill)
    static let good = Color(PaletteHex.good)
    static let goodSoft = Color(PaletteHex.goodSoft)
    static let idle = Color(PaletteHex.idle)
}

extension DialTheme {
    var background: LinearGradient {
        LinearGradient(colors: colors.map { Color(hex: $0) }, startPoint: .top, endPoint: .bottom)
    }

    var glowColors: [Color] { glow.map { Color(hex: $0) } }
}

/// The 24-hour ring, midnight on top. Shared by the app and the widgets.
struct DialRing: View {
    let arcs: [DialArc]
    /// Fractions of the day with a dose.
    let doses: [Double]
    let now: Double
    let theme: DialTheme
    var width: CGFloat = 22

    var body: some View {
        ZStack {
            Circle().stroke(.white.opacity(0.16), lineWidth: width)
            ForEach(Array(arcs.enumerated()), id: \.offset) { _, arc in
                Circle()
                    .trim(from: arc.from, to: arc.to)
                    .stroke(AngularGradient(colors: theme.glowColors + [theme.glowColors[0]], center: .center),
                            style: StrokeStyle(lineWidth: width, lineCap: .butt))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: theme.glowColors[1].opacity(0.55), radius: width / 2.5)
            }
            ForEach(doses, id: \.self) { dose in
                mark(dose) { Circle().fill(.white).frame(width: width * 0.45, height: width * 0.45) }
            }
            mark(now) {
                Capsule().fill(.white).frame(width: max(3, width / 6), height: width + 10)
                    .shadow(color: .black.opacity(0.3), radius: 2)
            }
        }
        .padding(width / 2 + 5)
        .aspectRatio(1, contentMode: .fit)
    }

    private func mark<Mark: View>(_ fraction: Double, @ViewBuilder _ content: () -> Mark) -> some View {
        let mark = content()
        return GeometryReader { geo in
            mark
                .position(x: geo.size.width / 2, y: 0)
                .rotationEffect(.degrees(fraction * 360))
        }
    }
}

extension GlanceData {
    /// What the ring shows today: planned times until a dose is logged, the real time after.
    func ring(now: Date, calendar: Calendar) -> (arcs: [DialArc], doses: [Double], now: Double) {
        let today = DayKey.of(now, calendar: calendar)
        let logs = doses.filter { $0.day == today }
        func minute(_ date: Date) -> Int {
            calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date)
        }
        let planned = timeline.doses(on: now, calendar: calendar)
            .filter { dose in !logs.contains { $0.slot == dose.slot } }
            .map { minute($0.at) }
        let minutes = Array(Set(planned + logs.compactMap(\.takenAt).map(minute))).sorted()
        let gap = rules.filter { $0.isActive && !$0.item.isMedicine }.map(\.minutes).max() ?? 0
        return (minutes.flatMap { DialArc.around(minute: $0, gap: gap) }, minutes.map { Double($0) / 1440 },
                Double(minute(now)) / 1440)
    }
}
