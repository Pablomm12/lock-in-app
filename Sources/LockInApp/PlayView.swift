import SwiftUI
import LockInCore

struct PlayView: View {
    let model: AppModel
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .largeTitle) private var timerSize = 58

    var body: some View {
        PageScroll {
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                let balance = model.playSnapshot
                VStack(alignment: .leading, spacing: 24) {
                    PageHeading(eyebrow: "League / time balance", title: balance.isLocked ? "Time to lock in." : "Play with a boundary.", subtitle: "Enjoy the game. Keep space for the things you want to build.")
                    AdaptiveColumns(forceStack: typeSize.isAccessibilitySize) {
                        playWindow(balance)
                        PlayRulesPanel()
                    }
                }
            }
            Button("Manage allowance in Settings") { model.page = .settings }.buttonStyle(QuietButtonStyle())
        }
    }

    private func playWindow(_ balance: PlayBalance) -> some View {
        Surface {
            VStack(alignment: .leading, spacing: 22) {
                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 12) {
                        Eyebrow(text: balance.isLocked ? "Recovery / Productive time" : "Allowance / League")
                        Label(balance.isLocked ? "PLAY WINDOW LOCKED" : balance.isPlaying ? "PLAY TIMER RUNNING" : "PLAY WINDOW READY", systemImage: balance.isLocked ? "lock.fill" : "gamecontroller")
                            .font(.headline).foregroundStyle(balance.isLocked ? Palette.warning : Palette.accent)
                            .fixedSize(horizontal: false, vertical: true)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                    PixelGlyph(kind: balance.isLocked ? .lock : .game)
                        .foregroundStyle(balance.isLocked ? Palette.warning : Palette.accent)
                        .frame(width: 54, height: 54)
                }
                DottedRule()
                Text(Self.clock(balance.isLocked ? balance.remainingRecoverySeconds : balance.remainingPlaySeconds))
                    .font(.system(size: timerSize, weight: .semibold, design: .monospaced)).monospacedDigit()
                    .minimumScaleFactor(0.5).lineLimit(1)
                    .accessibilityLabel(balance.isLocked ? "Productive time still needed" : "Play time remaining")
                    .accessibilityValue(Self.spokenTime(balance.isLocked ? balance.remainingRecoverySeconds : balance.remainingPlaySeconds))
                Text(balance.isLocked ? "Log 3 new hours of productive work to earn your next play window." : "Remaining in your \(balance.allowanceMinutes / 60)-hour League allowance.")
                    .font(.callout).foregroundStyle(Palette.muted)
                if balance.isLocked {
                    VStack(alignment: .leading, spacing: 12) {
                        Eyebrow(text: "Productive recovery")
                        SegmentedMeter(fraction: balance.creditedSeconds / PlayBalance.recoverySeconds)
                        Text("\(Int(balance.creditedSeconds / 60)) / 180 productive minutes recorded").font(.caption.monospaced())
                    }.accessibilityElement(children: .combine)
                    Button("Choose a productive task") { model.page = .today }.buttonStyle(PrimaryButtonStyle())
                } else {
                    SegmentedMeter(fraction: balance.remainingPlaySeconds / (Double(balance.allowanceMinutes) * 60))
                    Button { model.togglePlay() } label: {
                        Label(balance.isPlaying ? "Pause play timer" : "Start play timer", systemImage: balance.isPlaying ? "pause.fill" : "play.fill")
                    }.buttonStyle(PrimaryButtonStyle()).disabled(model.storageBlocked)
                }
                if let pending = balance.pendingAllowanceMinutes {
                    DottedRule()
                    Text("Next earned window: \(pending / 60) hours. The current window keeps its original limit.").font(.caption).foregroundStyle(Palette.muted)
                }
            }
        }
    }

    private static func clock(_ seconds: TimeInterval) -> String {
        let bounded = Int(min(18_000, max(0, seconds.rounded(.up))))
        return String(format: "%02d:%02d:%02d", bounded / 3600, (bounded % 3600) / 60, bounded % 60)
    }

    private static func spokenTime(_ seconds: TimeInterval) -> String {
        let bounded = Int(min(18_000, max(0, seconds.rounded(.up))))
        return "\(bounded / 3600) hours, \((bounded % 3600) / 60) minutes, \(bounded % 60) seconds"
    }
}

private struct PlayRulesPanel: View {
    var body: some View {
        Surface {
            VStack(alignment: .leading, spacing: 18) {
                TerminalSectionHeader(title: "The deal", detail: "4 steps")
                DottedRule()
                Text("1. Start the timer whenever you play. Pause when you stop; closing Lock In keeps it running.")
                Text("2. At the limit, the timer stops counting play and marks the window locked.")
                Text("3. Log study, project work, job preparation or other productive work in any track. Only recorded time after the lock counts, and overlapping logs count once.")
                Text("4. Three new productive hours restore a full play window. Earlier work and extra recovery time are not banked.")
                DottedRule()
                Text("This is a manual accountability timer. It does not detect or block the League client.").font(.caption).foregroundStyle(Palette.muted)
            }.font(.callout)
        }
    }
}

struct PlayAllowanceSettings: View {
    let model: AppModel
    var body: some View {
        // Calendar availability changes without a model mutation at the local week boundary.
        TimelineView(.periodic(from: .now, by: 60)) { _ in
            let balance = model.playSnapshot
            let canChange = model.canChangePlayAllowance
            Surface {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .top, spacing: 12) {
                        PixelGlyph(kind: .game).foregroundStyle(Palette.accent).frame(width: 28, height: 28)
                        TerminalSectionHeader(title: "League play allowance", detail: "\(balance.allowanceMinutes / 60)h active")
                    }
                    DottedRule()
                    Text("Hours per play window").font(.callout)
                    Picker("Hours per play window", selection: Binding(
                        get: { balance.pendingAllowanceMinutes ?? balance.allowanceMinutes },
                        set: { model.changePlayAllowance($0) }
                    )) {
                        ForEach(PlayBalance.allowedMinutes, id: \.self) { Text("\($0 / 60) hours").tag($0) }
                    }.pickerStyle(.segmented).labelsHidden().disabled(model.storageBlocked || !canChange)
                    Text(canChange ? "You can change this once per Monday-to-Sunday week in your local time zone." : "This week's change is used. You can choose again next local Monday.")
                        .font(.caption).foregroundStyle(Palette.muted)
                    Text("Once play has started, a change applies to the next earned window. The current limit and its 3-hour productive recovery stay in place.")
                        .font(.caption).foregroundStyle(Palette.muted)
                    Button("Open play balance") { model.page = .play }.buttonStyle(QuietButtonStyle())
                }
            }
        }
    }
}
