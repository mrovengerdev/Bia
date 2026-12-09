import CoreText
import SwiftUI

// MARK: - Palette (00 System: "Graphic realism", light lab scheme)

extension Color {
    /// Paper ground #F2F1EC — canvas.
    static let biaPaper = Color(hex: 0xF2F1EC)
    /// Bench #E7E6DF — panels.
    static let biaBench = Color(hex: 0xE7E6DF)
    /// Rule #CFCEC6 — lines, empty ticks.
    static let biaRule = Color(hex: 0xCFCEC6)
    /// Ink #0E0F0E — type, specimen cards.
    static let biaInk = Color(hex: 0x0E0F0E)
    /// Signal green #2BE37A — primary action.
    static let biaGreen = Color(hex: 0x2BE37A)
    /// Muted #5E625B — mono labels.
    static let biaMuted = Color(hex: 0x5E625B)

    /// Base-pair set: semantic black + green ramp. Used for progress ticks, chart series and the
    /// Sample → Sequence → Analysis → Care pipeline legend.
    static let biaAdenine = Color(hex: 0x0E0F0E)
    static let biaCytosine = Color(hex: 0x00B85C)
    static let biaGuanine = Color(hex: 0x8EF0B0)
    static let biaThymine = Color(hex: 0xB9BDB4)

    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

// MARK: - Type

/// Bundled OFL fonts (Fonts/*.ttf), registered at launch so no Info.plist `UIAppFonts` is needed.
enum BiaFonts {
    static func register() {
        guard let urls = Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) else { return }
        CTFontManagerRegisterFontURLs(urls as CFArray, .process, true, nil)
    }
}

extension Font {
    /// Display — Archivo Expanded 900. Pair with `.textCase(.uppercase)`.
    static func biaDisplay(_ size: CGFloat) -> Font {
        .custom("ArchivoRoman-ExpandedBlack", fixedSize: size)
    }

    /// Numerals — Barlow Condensed 700.
    static func biaNumeral(_ size: CGFloat) -> Font {
        .custom("BarlowCondensed-Bold", fixedSize: size)
    }

    enum MonoWeight { case regular, semibold, bold }

    /// Labels — JetBrains Mono. Pair with `MonoText` for uppercase + 0.14em tracking.
    static func biaMono(_ size: CGFloat, _ weight: MonoWeight = .regular) -> Font {
        switch weight {
        case .regular: .custom("JetBrainsMonoRoman-Regular", fixedSize: size)
        case .semibold: .custom("JetBrainsMono-SemiBold", fixedSize: size)
        case .bold: .custom("JetBrainsMonoRoman-Bold", fixedSize: size)
        }
    }

    enum BodyWeight { case regular, medium, semibold }

    /// Body — Inter 400–600. Scales with Dynamic Type relative to `.body`.
    static func biaBody(_ size: CGFloat, _ weight: BodyWeight = .regular) -> Font {
        switch weight {
        case .regular: .custom("Inter-Regular", size: size, relativeTo: .body)
        case .medium: .custom("Inter-Medium", size: size, relativeTo: .body)
        case .semibold: .custom("Inter-SemiBold", size: size, relativeTo: .body)
        }
    }
}

/// Uppercase JetBrains Mono label with CSS-style `letter-spacing` expressed in em.
struct MonoText: View {
    let text: String
    var size: CGFloat = 10
    var weight: Font.MonoWeight = .regular
    var color: Color = .biaMuted
    var trackingEm: CGFloat = 0.14

    init(_ text: String, size: CGFloat = 10, weight: Font.MonoWeight = .regular, color: Color = .biaMuted, trackingEm: CGFloat = 0.14) {
        self.text = text
        self.size = size
        self.weight = weight
        self.color = color
        self.trackingEm = trackingEm
    }

    var body: some View {
        Text(text.uppercased())
            .font(.biaMono(size, weight))
            .tracking(size * trackingEm)
            .foregroundStyle(color)
    }
}

/// Uppercase Archivo Expanded headline (e.g. "REPORT READY", "CARE PLAN").
struct DisplayText: View {
    let text: String
    var size: CGFloat
    var color: Color = .biaInk

    init(_ text: String, size: CGFloat, color: Color = .biaInk) {
        self.text = text
        self.size = size
        self.color = color
    }

    var body: some View {
        Text(text.uppercased())
            .font(.biaDisplay(size))
            .tracking(-0.01 * size)
            .foregroundStyle(color)
    }
}

// MARK: - Components

/// Primary action block: flat fill, 1.5pt ink border, hard 4pt ink offset shadow ("PREVIEW CARE PLAN").
struct BiaButtonStyle: ButtonStyle {
    enum Kind { case green, ink, outline }
    var kind: Kind = .green
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .font(.biaDisplay(15))
            .textCase(.uppercase)
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity, minHeight: 56)
            .padding(.horizontal, 18)
            .background(background)
            .overlay(Rectangle().strokeBorder(Color.biaInk, lineWidth: 1.5))
            .background(
                Rectangle()
                    .fill(kind == .ink ? Color.biaGreen : Color.biaInk)
                    .offset(x: pressed || kind == .outline ? 0 : 4, y: pressed || kind == .outline ? 0 : 4)
            )
            .offset(x: pressed && kind != .outline ? 4 : 0, y: pressed && kind != .outline ? 4 : 0)
            .compositingGroup()
            .opacity(isEnabled ? 1 : 0.35)
            .animation(.snappy(duration: 0.12), value: pressed)
    }

    private var background: Color {
        switch kind {
        case .green: .biaGreen
        case .ink: .biaInk
        case .outline: .biaPaper
        }
    }

    private var foreground: Color {
        switch kind {
        case .green, .outline: .biaInk
        case .ink: .biaGreen
        }
    }
}

extension ButtonStyle where Self == BiaButtonStyle {
    static var biaGreen: BiaButtonStyle { BiaButtonStyle(kind: .green) }
    static var biaInk: BiaButtonStyle { BiaButtonStyle(kind: .ink) }
    static var biaOutline: BiaButtonStyle { BiaButtonStyle(kind: .outline) }
}

/// "03 ACTION QUEUE ———" section header: green mono index tag, display title, trailing rule.
struct BiaSectionHeader: View {
    let number: String
    let title: String

    var body: some View {
        HStack(spacing: 10) {
            Text(number)
                .font(.biaMono(10, .bold))
                .tracking(1.4)
                .foregroundStyle(Color.biaInk)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(Color.biaGreen)
            DisplayText(title, size: 15)
                .lineLimit(1)
                .layoutPriority(1)
            Rectangle().fill(Color.biaInk).frame(height: 1.5)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Four registration-mark corners (14pt arms, 2pt ink) drawn inside the view's bounds.
struct CornerBrackets: View {
    var arm: CGFloat = 14
    var lineWidth: CGFloat = 2
    var inset: CGFloat = 0
    var color: Color = .biaInk

    var body: some View {
        Canvas { ctx, size in
            let l = inset, t = inset, r = size.width - inset, b = size.height - inset
            var p = Path()
            p.move(to: CGPoint(x: l, y: t + arm)); p.addLine(to: CGPoint(x: l, y: t)); p.addLine(to: CGPoint(x: l + arm, y: t))
            p.move(to: CGPoint(x: r - arm, y: t)); p.addLine(to: CGPoint(x: r, y: t)); p.addLine(to: CGPoint(x: r, y: t + arm))
            p.move(to: CGPoint(x: l, y: b - arm)); p.addLine(to: CGPoint(x: l, y: b)); p.addLine(to: CGPoint(x: l + arm, y: b))
            p.move(to: CGPoint(x: r - arm, y: b)); p.addLine(to: CGPoint(x: r, y: b)); p.addLine(to: CGPoint(x: r, y: b - arm))
            ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt, lineJoin: .miter))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Bench panel with 1pt ink border.
struct BiaPanel: ViewModifier {
    var fill: Color = .biaBench
    func body(content: Content) -> some View {
        content
            .background(fill)
            .overlay(Rectangle().strokeBorder(Color.biaInk, lineWidth: 1))
    }
}

extension View {
    func biaPanel(_ fill: Color = .biaBench) -> some View { modifier(BiaPanel(fill: fill)) }

    /// Paper ground behind the whole screen.
    func biaScreen() -> some View {
        background(Color.biaPaper.ignoresSafeArea())
            .foregroundStyle(Color.biaInk)
            .tint(.biaInk)
    }
}

/// Labelled text field: mono caption above, bench box with ink hairline.
struct BiaField<Field: View>: View {
    let label: String
    var footnote: String?
    @ViewBuilder var field: Field

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            MonoText(label, size: 9, weight: .bold, color: .biaMuted)
            field
                .font(.biaBody(17))
                .foregroundStyle(Color.biaInk)
                .padding(.horizontal, 14)
                .frame(minHeight: 50)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.biaBench)
                .overlay(Rectangle().strokeBorder(Color.biaInk, lineWidth: 1))
            if let footnote {
                Text(footnote).font(.biaBody(12)).foregroundStyle(Color.biaMuted)
            }
        }
    }
}
