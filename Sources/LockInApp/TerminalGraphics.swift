import SwiftUI

/// Original, static bitmaps drawn as vector squares. Decorative; adjacent text carries meaning.
struct PixelGlyph: View {
    enum Kind { case sprout, focus, flag, check, game, lock }
    let kind: Kind
    @Environment(\.displayScale) private var displayScale

    private var rows: [String] {
        switch kind {
        case .sprout:
            ["000000000000000", "000000000011100", "000000000111100", "001110001111000", "001111001110000", "000111101000000", "000011111000000", "000000110000000", "000000110000000", "000000110000000", "000000110000000", "000011111100000", "001111111111000", "011111111111100", "000000000000000"]
        case .focus:
            ["111100000001111", "100000000000001", "100000010000001", "100001111100001", "000011000110000", "000110000011000", "000100010001000", "001100111001100", "000100010001000", "000110000011000", "000011000110000", "100001111100001", "100000010000001", "100000000000001", "111100000001111"]
        case .flag:
            ["000000000000000", "001111111111100", "001101101101100", "001011011011100", "001101101101100", "001011011011100", "001111111111100", "001000000000000", "001000000000000", "001000000000000", "001000000000000", "001000000000000", "001000000000000", "011100000000000", "000000000000000"]
        case .check:
            ["000000000000000", "000000000000000", "000000000001100", "000000000011100", "000000000111000", "000000001110000", "001100011100000", "001110111000000", "000111110000000", "000011100000000", "000001000000000", "000000000000000", "000000000000000", "000000000000000", "000000000000000"]
        case .game:
            ["000000000000000", "000000000000000", "000111111111000", "001110000011100", "011000000000110", "011001000100110", "110011100010011", "110001000100011", "110000000000011", "110001111100011", "110011000110011", "011110000011110", "001100000001100", "000000000000000", "000000000000000"]
        case .lock:
            ["000000000000000", "000001111100000", "000011000110000", "000110000011000", "000110000011000", "000110000011000", "001111111111100", "001100000001100", "001100111001100", "001100111001100", "001100010001100", "001100010001100", "001100000001100", "001111111111100", "000000000000000"]
        }
    }

    var body: some View {
        Canvas { context, size in
            let cell = floor(min(size.width, size.height) / 15 * displayScale) / displayScale
            let origin = CGPoint(x: (size.width - cell * 15) / 2, y: (size.height - cell * 15) / 2)
            for (y, row) in rows.enumerated() {
                for (x, bit) in row.enumerated() where bit == "1" {
                    let rect = CGRect(x: origin.x + CGFloat(x) * cell, y: origin.y + CGFloat(y) * cell, width: cell, height: cell)
                    context.fill(Path(rect), with: .foreground)
                }
            }
        }.accessibilityHidden(true).allowsHitTesting(false)
    }
}

struct DottedRule: View {
    @Environment(\.displayScale) private var displayScale
    var body: some View {
        Canvas { context, size in
            let dot = max(1 / displayScale, 2)
            for x in stride(from: CGFloat.zero, to: size.width, by: 7) {
                context.fill(Path(CGRect(x: x, y: 1, width: dot, height: dot)), with: .color(Palette.line))
            }
        }.frame(height: 4).accessibilityHidden(true)
    }
}

/// Read-only meter; expose its numeric value in the containing row's accessibility label.
struct SegmentedMeter: View {
    let fraction: Double
    var color: Color = Palette.accent
    var segments = 20

    var body: some View {
        Canvas { context, size in
            let count = max(1, segments)
            let gap: CGFloat = 3
            let width = max(0, (size.width - CGFloat(count - 1) * gap) / CGFloat(count))
            let filled = Int((min(1, max(0, fraction.isFinite ? fraction : 0)) * Double(count)).rounded(.up))
            for index in 0..<count {
                let rect = CGRect(x: CGFloat(index) * (width + gap), y: 0, width: width, height: size.height)
                if index < filled { context.fill(Path(rect), with: .color(color)) }
                else { context.stroke(Path(rect.insetBy(dx: 0.5, dy: 0.5)), with: .color(color.opacity(0.35)), lineWidth: 1) }
            }
        }.frame(height: 12).accessibilityHidden(true)
    }
}

struct TerminalSectionHeader: View {
    let title: String
    let detail: String
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline) { heading; Spacer(minLength: 12); readout }
            VStack(alignment: .leading, spacing: 8) { heading; readout }
        }
    }
    private var heading: some View { Text(title).font(.headline).accessibilityAddTraits(.isHeader) }
    private var readout: some View { Text(detail.uppercased()).font(.caption).foregroundStyle(Palette.muted) }
}
