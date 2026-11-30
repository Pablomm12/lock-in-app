import SwiftUI
import LockInCore

struct FocusPanel: View {
    let model: AppModel
    @State private var confirmingReset = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            panel(at: model.currentDate)
        }
        .confirmationDialog("Reset this session?", isPresented: $confirmingReset, titleVisibility: .visible) {
            Button("Reset without logging", role: .destructive) { model.resetFocus() }
            Button("Keep session", role: .cancel) { }
        } message: { Text("Time from this session will be discarded. Completed sessions count only after you choose Log session.") }
    }

    private func panel(at date: Date) -> some View {
        let duration = model.focus.displayDuration
        let durationSeconds = duration * 60
        let remaining = min(durationSeconds, max(0, model.focus.session.remainingSeconds(at: date)))
        let finished = model.focus.session.isFinished(at: date)
        let logged = model.focusWasLogged
        return Surface {
            VStack(spacing: 22) {
                HStack {
                    Eyebrow(text: "Focus / One thing at a time")
                    Spacer()
                    Rectangle().fill(model.focus.session.isRunning && !finished ? Palette.lime : Palette.muted)
                        .frame(width: 6, height: 6).accessibilityHidden(true)
                }
                DottedRule()
                VStack(spacing: 14) {
                    PixelGlyph(kind: logged ? .check : .focus).frame(width: 70, height: 70).foregroundStyle(Palette.accent)
                    Text(String(format: "%02d:%02d", remaining / 60, remaining % 60))
                        .font(.system(.largeTitle, design: .monospaced, weight: .semibold)).monospacedDigit().tracking(3)
                        .lineLimit(1).minimumScaleFactor(0.5)
                    Text(logged ? "NICELY DONE" : finished ? "TAKE A BREATH" : model.focus.session.isRunning ? "ONE THING AT A TIME" : "AT YOUR OWN PACE")
                        .font(.system(.caption2, design: .monospaced)).tracking(1.4).foregroundStyle(Palette.muted)
                    SegmentedMeter(fraction: 1 - Double(remaining) / Double(durationSeconds))
                }.frame(maxWidth: .infinity).padding(.vertical, 6)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Focus timer")
                .accessibilityValue(logged ? "Session logged" : "\(remaining / 60) minutes, \(remaining % 60) seconds remaining")

                VStack(spacing: 12) {
                    Picker("Duration", selection: Binding(get: { model.focus.displayDuration }, set: { model.configureFocus(duration: $0) })) {
                        ForEach(FocusRecord.durations, id: \.self) { Text("\($0)m").tag($0) }
                    }.pickerStyle(.segmented).labelsHidden()
                    Picker("Focus track", selection: Binding(get: { model.focus.track }, set: { model.configureFocus(track: $0) })) {
                        ForEach(Track.allCases) { Text($0.title).tag($0) }
                    }
                    Picker("Task", selection: Binding<String?>(get: { model.focus.taskID }, set: { model.configureFocus(taskID: $0, replaceTask: true) })) {
                        Text("Free study").tag(String?.none)
                        ForEach(model.state.plan.tasks.filter { $0.track == model.focus.track }) { task in
                            Text("W\(task.week) · \(task.title)").tag(Optional(task.id))
                        }
                        if let id = model.focus.taskID, !model.state.plan.tasks.contains(where: { $0.id == id }) {
                            Text("Task from previous plan").tag(Optional(id))
                        }
                    }
                }.disabled(model.focusSelectionLocked || model.storageBlocked)

                if logged {
                    Label("\(duration) minutes added to your history", systemImage: "checkmark.circle.fill")
                        .font(.caption).foregroundStyle(Palette.lime)
                    Button("New session") { model.resetFocus() }.buttonStyle(PrimaryButtonStyle()).disabled(model.storageBlocked)
                } else if finished && model.focus.hasStarted {
                    Button { model.logFinishedFocus() } label: { Label("Log session · \(duration) min", systemImage: "checkmark") }
                        .buttonStyle(PrimaryButtonStyle()).disabled(model.storageBlocked)
                    Button("Discard session") { confirmingReset = true }.buttonStyle(.plain).font(.caption).foregroundStyle(Palette.muted)
                        .disabled(model.storageBlocked)
                } else {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 10) { focusButtons }
                        VStack(spacing: 10) { focusButtons }
                    }.disabled(model.storageBlocked)
                    Text("Nothing to prove. Just a moment to practice.").font(.caption).foregroundStyle(Palette.muted).multilineTextAlignment(.center)
                }
            }
        }
    }

    @ViewBuilder private var focusButtons: some View {
        Button { model.toggleFocus() } label: {
            Label(model.focus.session.isRunning ? "Pause" : model.focus.hasStarted ? "Resume focus" : "Start focus", systemImage: model.focus.session.isRunning ? "pause.fill" : "play.fill")
        }.buttonStyle(PrimaryButtonStyle())
        Button {
            if model.focus.hasStarted { confirmingReset = true } else { model.resetFocus() }
        } label: { Image(systemName: "arrow.counterclockwise").accessibilityLabel("Reset focus timer") }
            .buttonStyle(QuietButtonStyle())
    }
}

struct StudyLogSheet: View {
    let model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var track: Track = .agentic
    @State private var taskID: String?
    @State private var minutes = 25
    @State private var note = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Small steps count.").font(.title2.weight(.semibold))
                    Text("Capture what you practiced. Checking off a task is a separate choice.").foregroundStyle(.secondary)
                }
                Section("Your session") {
                    Picker("Track", selection: $track) {
                        ForEach(Track.allCases) { Text($0.title).tag($0) }
                    }.onChange(of: track) { taskID = nil }
                    Picker("Task (optional)", selection: $taskID) {
                        Text("Free study").tag(String?.none)
                        ForEach(model.state.plan.tasks.filter { $0.track == track }) { task in
                            Text("W\(task.week) · \(task.title)").tag(Optional(task.id))
                        }
                    }
                    Stepper("\(minutes) minutes", value: $minutes, in: 1...480, step: 5)
                    TextField("Minutes", value: $minutes, format: .number)
                        #if os(iOS)
                        .keyboardType(.numberPad)
                        #endif
                }
                Section("A note for future you") {
                    TextField("What clicked? What will you try next?", text: $note, axis: .vertical).lineLimit(3...6)
                    Text("Stored on this device and included in a data export.").font(.caption).foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .background(Palette.background)
            .navigationTitle("Log study")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save session") {
                        if model.logStudy(track: track, taskID: taskID, minutes: minutes, note: note) { dismiss() }
                    }.disabled(model.storageBlocked || !(1...480).contains(minutes))
                }
            }
        }
        .terminalAppearance()
        #if os(macOS)
        .frame(width: 540, height: 600)
        #endif
    }
}
