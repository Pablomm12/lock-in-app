import SwiftUI
import Charts
import LockInCore

struct PlanView: View {
    let model: AppModel
    @State private var filter: Track?

    private var tasks: [PlanTask] { model.weekTasks.filter { filter == nil || $0.track == filter } }

    var body: some View {
        PageScroll {
            PageHeading(eyebrow: "A direction, not a deadline", title: "Make it your practice.", subtitle: model.state.plan.title)
            HStack {
                WeekPicker(model: model)
                Spacer()
                Text("\(model.weekTasks.filter { model.isCompleted($0) }.count) of \(model.weekTasks.count) complete")
                    .font(.caption).foregroundStyle(Palette.muted)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    filterButton(nil)
                    ForEach(Track.allCases) { track in filterButton(track) }
                }
            }
            if tasks.isEmpty {
                ContentUnavailableView("A little room to explore", systemImage: "leaf", description: Text("No tasks for this track in the selected week. Choose another track or import a plan in Settings."))
            } else {
                LazyVStack(spacing: 10) {
                    ForEach(tasks) { task in
                        TaskRow(task: task, completed: model.isCompleted(task), writesBlocked: model.storageBlocked,
                                toggle: { model.toggleTask(task) }, focus: { model.focusOn(task) })
                    }
                }
            }
            Label("Your source plan stays untouched. Checkmarks live only in Lock In.", systemImage: "doc.badge.shield.checkmark")
                .font(.caption).foregroundStyle(Palette.muted)
        }
    }

    private func filterButton(_ track: Track?) -> some View {
        Button { filter = track } label: {
            HStack(spacing: 7) {
                if let track { Circle().fill(track.color).frame(width: 6, height: 6) }
                Text(track?.shortTitle ?? "All tracks")
            }
            .font(.caption.weight(.medium)).padding(.horizontal, 14).padding(.vertical, 11)
            .foregroundStyle(filter == track ? Palette.background : Color.primary)
            .background(filter == track ? Palette.lime : Palette.surface, in: Capsule())
        }.buttonStyle(.plain).accessibilityAddTraits(filter == track ? .isSelected : [])
    }
}

struct TaskRow: View {
    let task: PlanTask
    let completed: Bool
    let writesBlocked: Bool
    let toggle: () -> Void
    let focus: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Button(action: toggle) {
                Image(systemName: completed ? "checkmark.circle.fill" : "circle")
                    .font(.title2).foregroundStyle(completed ? task.track.color : Palette.muted)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .buttonStyle(.plain).disabled(writesBlocked || task.sourceCompleted)
            .accessibilityLabel(task.sourceCompleted ? "Completed in source plan" : completed ? "Mark incomplete: \(task.title)" : "Mark complete: \(task.title)")
            .accessibilityValue(completed ? "Complete" : "Incomplete")
            VStack(alignment: .leading, spacing: 10) {
                Text(task.title).font(.body.weight(.medium)).foregroundStyle(completed ? Palette.muted : Color.primary)
                    .strikethrough(completed, color: Palette.muted.opacity(0.5)).fixedSize(horizontal: false, vertical: true)
                HStack {
                    TrackBadge(track: task.track)
                    if task.sourceCompleted { Text("From source").font(.caption2).foregroundStyle(Palette.muted) }
                }
            }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 6)
            Button(action: focus) {
                Image(systemName: "scope").frame(minWidth: 44, minHeight: 44)
            }.buttonStyle(.plain).foregroundStyle(Palette.muted).disabled(writesBlocked)
                .accessibilityLabel("Focus on \(task.title)").help("Set as focus task")
        }
        .padding(16).background(Palette.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Palette.line) }
    }
}

struct ProgressViewScreen: View {
    let model: AppModel

    var body: some View {
        PageScroll {
            PageHeading(eyebrow: "Look how far you've come", title: "Small steps add up.", subtitle: "A record of your practice, with room for the days in between.")
            let summary = model.summary
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 145), spacing: 14)], spacing: 14) {
                MetricTile(value: "\(summary.totalXP)", title: "XP earned", symbol: "sparkle")
                MetricTile(value: "\(summary.streak)", title: "Day streak", symbol: "flame")
                MetricTile(value: "\(summary.weeklyMinutes)m", title: "This calendar week", symbol: "clock")
                MetricTile(value: "\(summary.completedCount)", title: "Tasks complete", symbol: "checkmark.circle")
            }
            activity
            trackStatistics
            history
        }
    }

    private var activity: some View {
        Surface {
            VStack(alignment: .leading, spacing: 24) {
                HStack {
                    Text("Time well spent").font(.title3.weight(.semibold))
                    Spacer()
                    Text("LAST 7 DAYS").font(.system(.caption2, design: .monospaced)).foregroundStyle(Palette.muted)
                }
                Chart(model.recentDays) { day in
                    BarMark(x: .value("Day", day.date, unit: .day), y: .value("Minutes", day.minutes), width: .ratio(0.45))
                        .foregroundStyle(Palette.lime.gradient).cornerRadius(5)
                        .accessibilityLabel(day.date.formatted(date: .abbreviated, time: .omitted))
                        .accessibilityValue("\(day.minutes) minutes")
                }
                .chartYScale(domain: 0...max(30, (model.recentDays.map(\.minutes).max() ?? 0)))
                .chartXAxis { AxisMarks(values: .stride(by: .day)) { _ in AxisValueLabel(format: .dateTime.weekday(.abbreviated)) } }
                .chartYAxis { AxisMarks(position: .leading) { _ in AxisGridLine().foregroundStyle(Palette.line); AxisValueLabel() } }
                .frame(height: 180)
                Text("Minutes from saved study sessions. Rest days are part of the rhythm.").font(.caption).foregroundStyle(Palette.muted)
            }
        }
    }

    private var trackStatistics: some View {
        Surface {
            VStack(alignment: .leading, spacing: 24) {
                Text("Growing in five directions").font(.title3.weight(.semibold))
                ForEach(Track.allCases) { track in
                    let tasks = model.state.plan.tasks.filter { $0.track == track }
                    let completed = tasks.filter { model.isCompleted($0) }.count
                    let minutes = model.state.checkIns.filter { $0.track == track }.reduce(0) { $0 + $1.minutes }
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 12) {
                            Image(systemName: track.symbol).foregroundStyle(track.color).frame(width: 20)
                            Text(track.shortTitle).font(.callout.weight(.medium))
                            Spacer()
                            Text("\(minutes)m · \(completed)/\(tasks.count) tasks").font(.caption).monospacedDigit().foregroundStyle(Palette.muted)
                        }
                        SwiftUI.ProgressView(value: tasks.isEmpty ? 0 : Double(completed) / Double(tasks.count)).tint(track.color)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(track.title), \(minutes) study minutes, \(completed) of \(tasks.count) tasks complete across all weeks")
                }
            }
        }
    }

    private var history: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("Your study journal").font(.title3.weight(.semibold))
                Spacer()
                Text("\(model.state.checkIns.count) sessions").font(.caption).foregroundStyle(Palette.muted)
            }
            if model.history.isEmpty {
                Surface {
                    VStack(alignment: .leading, spacing: 12) {
                        Image(systemName: "book.closed").font(.title2).foregroundStyle(Palette.lime)
                        Text("Your story starts with one session.").font(.headline)
                        Text("Log study with the + button, or finish a focus session. Your real history will appear here.").foregroundStyle(Palette.muted)
                    }
                }
            } else {
                LazyVStack(spacing: 10) {
                    ForEach(model.history) { entry in HistoryRow(entry: entry, task: model.state.plan.tasks.first { $0.id == entry.taskID }) }
                }
            }
        }
    }
}

private struct HistoryRow: View {
    let entry: CheckIn
    let task: PlanTask?
    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: entry.track.symbol).foregroundStyle(entry.track.color).font(.title3)
                .frame(width: 40, height: 40).background(entry.track.color.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 7) {
                Text(task?.title ?? entry.track.title).font(.callout.weight(.medium))
                Text(entry.date, format: .dateTime.month(.abbreviated).day().hour().minute()).font(.caption).foregroundStyle(Palette.muted)
                if !entry.note.isEmpty { Text(entry.note).font(.callout).foregroundStyle(Palette.muted).textSelection(.enabled) }
            }.frame(maxWidth: .infinity, alignment: .leading)
            Text("\(entry.minutes)m").font(.system(.callout, design: .monospaced)).foregroundStyle(entry.track.color)
        }
        .padding(18).background(Palette.surface, in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }
}
