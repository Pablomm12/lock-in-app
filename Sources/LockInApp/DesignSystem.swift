import SwiftUI
import LockInCore

enum Palette {
    static let background = Color(red: 0.055, green: 0.065, blue: 0.060)
    static let surface = Color(red: 0.095, green: 0.108, blue: 0.100)
    static let raised = Color(red: 0.125, green: 0.14, blue: 0.128)
    static let lime = Color(red: 0.82, green: 0.94, blue: 0.49)
    static let muted = Color(red: 0.59, green: 0.64, blue: 0.60)
    static let line = Color.white.opacity(0.08)
}

extension Track {
    var color: Color {
        switch self {
        case .agentic: Palette.lime
        case .security: Color(red: 0.72, green: 0.65, blue: 0.96)
        case .sysdesign: Color(red: 0.97, green: 0.72, blue: 0.49)
        case .go: Color(red: 0.43, green: 0.78, blue: 0.89)
        case .career: Color(red: 0.94, green: 0.57, blue: 0.65)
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
        content.padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.surface, in: RoundedRectangle(cornerRadius: 22))
            .overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(Palette.line) }
    }
}

struct Eyebrow: View {
    let text: String
    var body: some View {
        Text(text.uppercased()).font(.caption.weight(.semibold)).tracking(2)
            .foregroundStyle(Palette.muted)
    }
}

struct PageHeading: View {
    let eyebrow: String
    let title: String
    let subtitle: String
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Eyebrow(text: eyebrow)
            Text(title).font(.largeTitle.weight(.semibold)).tracking(-1.2)
            Text(subtitle).font(.body).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct TrackBadge: View {
    let track: Track
    var body: some View {
        Label(track.shortTitle, systemImage: track.symbol)
            .font(.caption.weight(.medium)).foregroundStyle(track.color)
            .padding(.horizontal, 10).padding(.vertical, 7)
            .background(track.color.opacity(0.09), in: Capsule())
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.callout.weight(.semibold))
            .padding(.horizontal, 18).padding(.vertical, 13)
            .foregroundStyle(Palette.background)
            .background(Palette.lime.opacity(enabled ? (configuration.isPressed ? 0.75 : 1) : 0.3), in: RoundedRectangle(cornerRadius: 12))
    }
}

struct QuietButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.callout.weight(.medium))
            .padding(.horizontal, 16).padding(.vertical, 13)
            .foregroundStyle(enabled ? Color.primary : Palette.muted)
            .background(Color.white.opacity(configuration.isPressed ? 0.1 : 0.04), in: RoundedRectangle(cornerRadius: 12))
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.line) }
    }
}

struct MetricTile: View {
    let value: String
    let title: String
    let symbol: String
    var body: some View {
        Surface {
            VStack(alignment: .leading, spacing: 18) {
                Image(systemName: symbol).foregroundStyle(Palette.lime).font(.title3)
                Text(value).font(.title.weight(.semibold)).monospacedDigit()
                Text(title).font(.caption).foregroundStyle(Palette.muted)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct Ring: View {
    let fraction: Double
    let color: Color
    var lineWidth: CGFloat = 5
    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.12), lineWidth: lineWidth)
            Circle().trim(from: 0, to: min(1, max(0, fraction)))
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .accessibilityHidden(true)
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
            VStack(alignment: .leading, spacing: 28) { content }
                .frame(maxWidth: 1120)
                .padding(.horizontal, 24).padding(.vertical, 32)
                .frame(maxWidth: .infinity)
        }.background(Palette.background)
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
