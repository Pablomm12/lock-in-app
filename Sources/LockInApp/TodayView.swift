import SwiftUI
import LockInCore

struct TodayView: View {
    let model: AppModel
    @Binding var showingLog: Bool
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var showingOpportunities = false

    var body: some View {
        PageScroll {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 24) {
                    heading.fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: 0)
                    WeekPicker(model: model)
                }
                VStack(alignment: .leading, spacing: 20) { heading; WeekPicker(model: model) }
            }
            if model.state.plan == .sample {
                Surface {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 20) { starterPlanContent }
                        VStack(alignment: .leading, spacing: 16) { starterPlanContent }
                    }
                }
            }
            if let notice = model.notice {
                Label(notice, systemImage: "checkmark.circle")
                    .font(.callout).foregroundStyle(Palette.lime)
                    .accessibilityAddTraits(.updatesFrequently)
            }
            TrackReadouts(model: model)
            AdaptiveColumns(forceStack: typeSize.isAccessibilitySize) {
                VStack(spacing: 20) {
                    nextStep
                    boss
                }
                FocusPanel(model: model)
            }
            CareerTodayCard(model: model) { showingOpportunities = true }
            weeklyRhythm
            HStack(spacing: 10) {
                Image(systemName: "leaf").foregroundStyle(Palette.lime)
                Text("Consistency leaves room for rest.").foregroundStyle(Palette.muted)
            }.font(.caption).frame(maxWidth: .infinity).padding(.vertical, 8)
        }
        .sheet(isPresented: $showingOpportunities) { OpportunitiesSheet(model: model) }
    }

    private var heading: some View {
        PageHeading(eyebrow: "Today / Your next chapter", title: "One step. Then the next.", subtitle: "One small step is enough to begin. Let's make space for it.")
    }

    @ViewBuilder private var starterPlanContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("You're exploring a starter plan", systemImage: "leaf").font(.headline).foregroundStyle(Palette.lime)
            Text("These tasks are fictional. Bring your own Markdown when you're ready.").font(.callout).foregroundStyle(Palette.muted)
        }.frame(maxWidth: .infinity, alignment: .leading)
        Button("Import your plan") { model.page = .settings }.buttonStyle(QuietButtonStyle())
    }

    private var nextStep: some View {
        Surface {
            VStack(alignment: .leading, spacing: 20) {
                TerminalSectionHeader(title: "Next small step", detail: "01 / Focus")
                DottedRule()
                if let task = model.nextTask {
                    TrackBadge(track: task.track)
                    Text(task.title).font(.title2.weight(.medium)).fixedSize(horizontal: false, vertical: true)
                    Text("You don't have to do everything. Start with this.")
                        .font(.callout).foregroundStyle(Palette.muted)
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 10) { taskButtons(task) }
                        VStack(alignment: .leading, spacing: 10) { taskButtons(task) }
                    }
                } else {
                    PixelGlyph(kind: .check).frame(width: 60, height: 60).foregroundStyle(Palette.accent)
                    Text("Room to breathe.").font(.title2.weight(.medium))
                    Text("This week's tasks are complete. Revisit something you enjoyed, or choose another week.")
                        .foregroundStyle(Palette.muted)
                    Button("Explore your plan") { model.page = .plan }.buttonStyle(QuietButtonStyle())
                }
            }
        }
    }

    @ViewBuilder private func taskButtons(_ task: PlanTask) -> some View {
        Button { model.focusOn(task) } label: { Label("Set focus", systemImage: "play.fill") }
            .buttonStyle(PrimaryButtonStyle()).disabled(model.storageBlocked)
        Button { model.toggleTask(task) } label: { Label("Mark done", systemImage: "checkmark") }
            .buttonStyle(QuietButtonStyle()).disabled(model.storageBlocked)
    }

    private var boss: some View {
        Surface {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    PixelGlyph(kind: .flag).frame(width: 28, height: 28).foregroundStyle(Palette.accent)
                    Eyebrow(text: "Weekly boss")
                    Spacer()
                    Text("W\(model.state.selectedWeek)").font(.system(.caption, design: .monospaced)).foregroundStyle(Palette.muted)
                }
                if let task = model.weeklyBoss {
                    Text(task.title).font(.headline).fixedSize(horizontal: false, vertical: true)
                    ViewThatFits(in: .horizontal) {
                        HStack { bossStatus(task) }
                        VStack(alignment: .leading, spacing: 10) { bossStatus(task) }
                    }
                } else {
                    Text("Import a plan to choose your next milestone.").foregroundStyle(Palette.muted)
                }
            }
        }
    }

    @ViewBuilder private func bossStatus(_ task: PlanTask) -> some View {
        Text("Your week's closing milestone").font(.caption).foregroundStyle(Palette.muted)
        Label(model.isCompleted(task) ? "Done" : "In your plan", systemImage: model.isCompleted(task) ? "checkmark.square.fill" : "square")
            .font(.caption).foregroundStyle(task.track.color)
    }

    private var weeklyRhythm: some View {
        Surface {
            VStack(alignment: .leading, spacing: 22) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Your weekly rhythm").font(.title3.weight(.semibold))
                    Spacer()
                    Button("Log study") { showingLog = true }.font(.callout).disabled(model.storageBlocked)
                }
                let summary = model.summary
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) { weeklyMinutes(summary.weeklyMinutes) }
                    VStack(alignment: .leading, spacing: 6) { weeklyMinutes(summary.weeklyMinutes) }
                }
                VStack(spacing: 0) {
                    SegmentedMeter(fraction: Double(summary.weeklyMinutes) / Double(max(1, model.state.weeklyGoalMinutes)))
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Weekly study target")
                .accessibilityValue("\(summary.weeklyMinutes) of \(model.state.weeklyGoalMinutes) minutes")
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 24) { rhythmMetrics(xp: summary.totalXP, streak: summary.streak) }
                    VStack(alignment: .leading, spacing: 12) { rhythmMetrics(xp: summary.totalXP, streak: summary.streak) }
                }.font(.caption).foregroundStyle(Palette.muted)
            }
        }
    }

    @ViewBuilder private func weeklyMinutes(_ minutes: Int) -> some View {
        Text("\(minutes)").font(.largeTitle.weight(.semibold)).monospacedDigit()
        Text("/ \(model.state.weeklyGoalMinutes) min this calendar week").font(.callout).foregroundStyle(Palette.muted)
    }

    @ViewBuilder private func rhythmMetrics(xp: Int, streak: Int) -> some View {
        Label("\(xp) XP earned", systemImage: "sparkle")
        Label("\(streak) day streak", systemImage: "flame")
    }
}

struct TrackReadouts: View {
    let model: AppModel
    var body: some View {
        EvenGrid(minimumWidth: 118, maximumColumns: 5) {
            ForEach(Track.allCases) { track in
                let tasks = model.weekTasks.filter { $0.track == track }
                let completed = tasks.filter { model.isCompleted($0) }.count
                let fraction = model.summary.trackProgress[track] ?? 0
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Image(systemName: track.symbol).font(.callout).foregroundStyle(track.color)
                        Spacer(minLength: 0)
                        Text(String(format: "%02d", completed)).font(.title2.weight(.semibold)).foregroundStyle(track.color)
                    }
                    Text(track.shortTitle).font(.caption.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                    SegmentedMeter(fraction: fraction, color: track.color, segments: 10)
                    Text("\(completed) / \(tasks.count) tasks").font(.system(.caption2, design: .monospaced)).foregroundStyle(Palette.muted)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).padding(14)
                .background(Palette.surface)
                .overlay { Rectangle().strokeBorder(Palette.line) }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(track.title), \(completed) of \(tasks.count) tasks complete in week \(model.state.selectedWeek)")
            }
        }
    }
}
