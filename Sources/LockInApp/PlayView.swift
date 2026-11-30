import SwiftUI
import LockInCore

struct PlayView: View {
    let model: AppModel
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            let balance = model.playSnapshot
            PageScroll {
                PageHeading(eyebrow: "League / time balance", title: balance.isLocked ? "Time to lock in." : "Play with a boundary.", subtitle: "Enjoy the game. Keep space for the things you want to build.")
                Surface {
                    VStack(alignment: .leading, spacing: 24) {
                        Label(balance.isLocked ? "PLAY WINDOW LOCKED" : balance.isPlaying ? "PLAY TIMER RUNNING" : "PLAY WINDOW READY", systemImage: balance.isLocked ? "lock.fill" : "gamecontroller")
                            .font(.headline).foregroundStyle(balance.isLocked ? Color.orange : Palette.lime)
                        Text(Self.clock(balance.isLocked ? balance.remainingRecoverySeconds : balance.remainingPlaySeconds))
                            .font(.system(size: 58, weight: .medium, design: .monospaced)).minimumScaleFactor(0.5).lineLimit(1)
                            .accessibilityLabel(balance.isLocked ? "Productive time still needed" : "Play time remaining")
                            .accessibilityValue(Self.spokenTime(balance.isLocked ? balance.remainingRecoverySeconds : balance.remainingPlaySeconds))
                        Text(balance.isLocked ? "Log 3 new hours of productive work to earn your next play window." : "Remaining in your \(balance.allowanceMinutes / 60)-hour League allowance.")
                            .foregroundStyle(Palette.muted)
                        if balance.isLocked {
                            SwiftUI.ProgressView(value: min(1, balance.creditedSeconds / PlayBalance.recoverySeconds)).tint(Palette.lime)
                            Text("\(Int(balance.creditedSeconds / 60)) / 180 productive minutes recorded").font(.caption.monospaced())
                            Button("Choose a productive task") { model.page = .today }.buttonStyle(PrimaryButtonStyle())
                        } else {
                            Button { model.togglePlay() } label: {
                                Label(balance.isPlaying ? "Pause play timer" : "Start play timer", systemImage: balance.isPlaying ? "pause.fill" : "play.fill")
                            }.buttonStyle(PrimaryButtonStyle()).disabled(model.storageBlocked)
                        }
                        if let pending = balance.pendingAllowanceMinutes {
                            Text("Next earned window: \(pending / 60) hours. The current window keeps its original limit.").font(.caption).foregroundStyle(Palette.muted)
                        }
                    }
                }
                Surface {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("THE DEAL").font(.headline.monospaced())
                        Text("1. Start the timer whenever you play. Pause when you stop; closing Lock In keeps it running.")
                        Text("2. At the limit, the timer stops counting play and marks the window locked.")
                        Text("3. Log study, project work, job preparation or other productive work in any track. Only recorded time after the lock counts, and overlapping logs count once.")
                        Text("4. Three new productive hours restore a full play window. Earlier work and extra recovery time are not banked.")
                        Text("This is a manual accountability timer. It does not detect or block the League client.").font(.caption).foregroundStyle(Palette.muted)
                    }.font(.callout)
                }
                Button("Manage allowance in Settings") { model.page = .settings }.buttonStyle(QuietButtonStyle())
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

struct PlayAllowanceSettings: View {
    let model: AppModel
    var body: some View {
        let balance = model.playSnapshot
        Surface {
            VStack(alignment: .leading, spacing: 18) {
                Label("League play allowance", systemImage: "gamecontroller").font(.title3.weight(.semibold))
                Picker("Hours per play window", selection: Binding(
                    get: { balance.pendingAllowanceMinutes ?? balance.allowanceMinutes },
                    set: { model.changePlayAllowance($0) }
                )) {
                    ForEach(PlayBalance.allowedMinutes, id: \.self) { Text("\($0 / 60) hours").tag($0) }
                }.pickerStyle(.segmented).disabled(model.storageBlocked || !model.canChangePlayAllowance)
                Text(model.canChangePlayAllowance ? "You can change this once per Monday-to-Sunday week in your local time zone." : "This week's change is used. You can choose again next local Monday.")
                    .font(.caption).foregroundStyle(Palette.muted)
                Text("Once play has started, a change applies to the next earned window. The current limit and its 3-hour productive recovery stay in place.")
                    .font(.caption).foregroundStyle(Palette.muted)
                Button("Open play balance") { model.page = .play }.buttonStyle(QuietButtonStyle())
            }
        }
    }
}
