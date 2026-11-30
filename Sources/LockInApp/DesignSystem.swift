import SwiftUI
import LockInCore
#if os(macOS)
import AppKit
#else
import UIKit
#endif

enum AppAppearance: String, CaseIterable, Identifiable {
    case paper, night
    static let storageKey = "lockin.appearance"
    var id: String { rawValue }
    var title: String { self == .paper ? "Paper" : "Night" }
    var colorScheme: ColorScheme { self == .paper ? .light : .dark }
}

private struct TerminalAppearance: ViewModifier {
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .paper
    func body(content: Content) -> some View {
        content
            .fontDesign(.monospaced)
            .foregroundStyle(Palette.ink)
            .tint(Palette.accent)
            .preferredColorScheme(appearance.colorScheme)
    }
}

extension View {
    func terminalAppearance() -> some View { modifier(TerminalAppearance()) }
}

enum Palette {
    static let background = adaptive(0xEDE7D5, 0x101211)
    static let surface = adaptive(0xF6F0DF, 0x171A18)
    static let raised = adaptive(0xE3DCC8, 0x252A26)
    static let ink = adaptive(0x292D25, 0xF1EEDC)
    static let accent = adaptive(0x394A30, 0xD2E5A0)
    static let warning = adaptive(0x825326, 0xEAC18B)
    static let lime = accent
    static let muted = adaptive(0x62644F, 0xA6AD9E)
    static let line = adaptive(0xA39F88, 0x586052)

    static func adaptive(_ paper: UInt32, _ night: UInt32) -> Color {
        #if os(macOS)
        Color(nsColor: NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? night : paper
            return NSColor(srgbRed: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255, alpha: 1)
        })
        #else
        Color(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? night : paper
            return UIColor(red: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255, alpha: 1)
        })
        #endif
    }
}

extension Track {
    var color: Color {
        switch self {
        case .agentic: Palette.lime
        case .security: Palette.adaptive(0x685078, 0xC5AFE1)
        case .sysdesign: Palette.adaptive(0x825326, 0xEAC18B)
        case .go: Palette.adaptive(0x2D6570, 0x98CFD3)
        case .career: Palette.adaptive(0x854D55, 0xE4A7AF)
        }
    }
    var shortTitle: String {
        switch self {
        case .agentic: "Agentic AI"
        case .security: "Security"
        case .sysdesign: "System Design"
        case .go: "Go / Open Source"
        case .career: "Career"
        }
    }
}

struct Surface<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        content.padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.surface)
            .overlay { Rectangle().strokeBorder(Palette.line, lineWidth: 1) }
    }
}

struct Eyebrow: View {
    let text: String
    var body: some View {
        Text(text.uppercased()).font(.system(.caption, design: .monospaced, weight: .semibold)).tracking(1.4)
            .foregroundStyle(Palette.muted)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct PageHeading: View {
    let eyebrow: String
    let title: String
    let subtitle: String
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 18) {
                VStack(alignment: .leading, spacing: 12) {
                    Eyebrow(text: eyebrow)
                    Text(title).font(.system(.largeTitle, design: .monospaced, weight: .semibold)).tracking(-1.5)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }.frame(maxWidth: .infinity, alignment: .leading)
                PixelGlyph(kind: .sprout).foregroundStyle(Palette.accent).frame(width: 56, height: 56).padding(.top, 2)
            }
            Text(subtitle).font(.callout).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
            DottedRule()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct TrackBadge: View {
    let track: Track
    var body: some View {
        Label(track.shortTitle, systemImage: track.symbol)
            .font(.system(.caption, design: .monospaced, weight: .medium)).foregroundStyle(track.color)
            .padding(.horizontal, 8).padding(.vertical, 6)
            .background(track.color.opacity(0.07))
            .overlay { Rectangle().strokeBorder(track.color.opacity(0.4)) }
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(.callout, design: .monospaced, weight: .semibold))
            .padding(.horizontal, 16).padding(.vertical, 13)
            .frame(minHeight: 44)
            .foregroundStyle(Palette.background)
            .background(Palette.accent.opacity(enabled ? (configuration.isPressed ? 0.75 : 1) : 0.3))
    }
}

struct QuietButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(.callout, design: .monospaced, weight: .medium))
            .padding(.horizontal, 16).padding(.vertical, 13)
            .frame(minHeight: 44)
            .foregroundStyle(enabled ? Palette.ink : Palette.muted)
            .background(configuration.isPressed ? Palette.raised : Palette.surface)
            .overlay { Rectangle().strokeBorder(Palette.line) }
    }
}

struct MetricTile: View {
    let value: String
    let title: String
    let symbol: String
    var body: some View {
        Surface {
            VStack(alignment: .leading, spacing: 12) {
                Image(systemName: symbol).foregroundStyle(Palette.accent).font(.callout).accessibilityHidden(true)
                Text(value).font(.system(.title, design: .monospaced, weight: .semibold)).monospacedDigit()
                DottedRule()
                Text(title.uppercased()).font(.caption).foregroundStyle(Palette.muted)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .accessibilityElement(children: .combine)
    }
}

struct WeekPicker: View {
    let model: AppModel
    var body: some View {
        Picker("Current week", selection: Binding(get: { model.state.selectedWeek }, set: { model.selectWeek($0) })) {
            ForEach(model.state.plan.weeks, id: \.self) { week in Text("Week \(week)").tag(week) }
        }
        .pickerStyle(.menu).fixedSize()
        .disabled(model.storageBlocked || model.state.plan.weeks.isEmpty)
        .accessibilityHint("Changes the plan week shown throughout the app")
    }
}

struct PageScroll<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) { content }
                .frame(maxWidth: 1120)
                .padding(.horizontal, 20).padding(.vertical, 28)
                .frame(maxWidth: .infinity)
        }.background(Palette.background).foregroundStyle(Palette.ink).fontDesign(.monospaced)
    }
}

/// Two sibling cards retain identity while reflowing with the offered width.
struct AdaptiveColumns: Layout {
    var forceStack = false
    private let spacing: CGFloat = 20

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = max(1, proposal.width ?? 660)
        let columns = !forceStack && width >= 660
        let childWidth = columns ? (width - spacing) / 2 : width
        let sizes = subviews.map { $0.sizeThatFits(ProposedViewSize(width: childWidth, height: nil)) }
        let height = columns ? (sizes.map(\.height).max() ?? 0) : sizes.reduce(0) { $0 + $1.height } + spacing * CGFloat(max(0, sizes.count - 1))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let columns = !forceStack && bounds.width >= 660
        let childWidth = columns ? (bounds.width - spacing) / 2 : bounds.width
        let childProposal = ProposedViewSize(width: childWidth, height: nil)
        var position = bounds.origin
        for view in subviews {
            view.place(at: position, anchor: .topLeading, proposal: childProposal)
            if columns { position.x += childWidth + spacing }
            else { position.y += view.sizeThatFits(childProposal).height + spacing }
        }
    }
}

/// Fills each row with at most the supplied number of equal-width cards.
struct EvenGrid: Layout {
    var minimumWidth: CGFloat
    var maximumColumns: Int
    var spacing: CGFloat = 12

    private func columns(width: CGFloat, count: Int) -> Int {
        min(maximumColumns, max(1, min(count, Int((width + spacing) / (minimumWidth + spacing)))))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = max(1, proposal.width ?? minimumWidth)
        let count = columns(width: width, count: subviews.count)
        let childWidth = max(1, (width - spacing * CGFloat(count - 1)) / CGFloat(count))
        let height = subviews.map { $0.sizeThatFits(ProposedViewSize(width: childWidth, height: nil)).height }.max() ?? 0
        let rows = (subviews.count + count - 1) / count
        return CGSize(width: width, height: CGFloat(rows) * height + CGFloat(max(0, rows - 1)) * spacing)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let count = columns(width: bounds.width, count: subviews.count)
        let width = max(1, (bounds.width - spacing * CGFloat(count - 1)) / CGFloat(count))
        let height = subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }.max() ?? 0
        for (index, view) in subviews.enumerated() {
            let point = CGPoint(x: bounds.minX + CGFloat(index % count) * (width + spacing), y: bounds.minY + CGFloat(index / count) * (height + spacing))
            view.place(at: point, anchor: .topLeading, proposal: ProposedViewSize(width: width, height: height))
        }
    }
}
