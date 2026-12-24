import SwiftUI

enum Metrics {
    static let edge: CGFloat = 20
    static let gap: CGFloat = 16
    static let radius: CGFloat = 26
}

struct Card<Content: View>: View {
    var tint: Color = Palette.card
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .background(tint, in: RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous))
    }
}

/// The one main action of a screen.
struct FilledButton: ButtonStyle {
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(Palette.fill.opacity(enabled ? 1 : 0.45), in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// On the hero: white on the gradient.
struct HeroButton: ButtonStyle {
    let theme: DialTheme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Color(hex: theme.colors[0]))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(.white, in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct QuietButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Palette.accent)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(Palette.accentSoft.opacity(configuration.isPressed ? 0.6 : 1), in: Capsule())
    }
}

struct SectionTitle: View {
    let text: LocalizedStringKey

    init(_ text: LocalizedStringKey) { self.text = text }

    var body: some View {
        Text(text).font(.title3.weight(.bold)).foregroundStyle(Palette.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A small label that marks what Plus adds.
struct PlusBadge: View {
    var body: some View {
        Text(verbatim: "PLUS")
            .font(.caption2.weight(.heavy))
            .foregroundStyle(Palette.accent)
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background(Palette.accentSoft, in: Capsule())
            .accessibilityLabel(Text("Part of Ferrily Plus"))
    }
}

/// A number with a caption under it.
struct Stat: View {
    let value: String
    let caption: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: value).font(.system(.title, design: .rounded).weight(.bold)).foregroundStyle(Palette.ink)
                .minimumScaleFactor(0.6).lineLimit(1)
            Text(caption).font(.footnote).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

extension View {
    /// Screens scroll on the paper background with the same margins.
    func screen() -> some View {
        self.padding(.horizontal, Metrics.edge).padding(.vertical, Metrics.gap)
    }
}

extension View {
    /// Liquid Glass on iOS 26 and later, a soft translucent fill before that.
    @ViewBuilder
    func glassPill() -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: Capsule())
        } else {
            self.background(.white.opacity(0.18), in: Capsule())
        }
    }
}
