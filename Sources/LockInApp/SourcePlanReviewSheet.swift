import SwiftUI
import LockInCore

struct SourcePlanReviewSheet: View {
    let model: AppModel
    let preview: LocalPlanPreview
    @Environment(\.dismiss) private var dismiss
    @State private var confirmingApply = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(preview.plan.title).font(.title2.weight(.semibold))
                    Text("\(preview.plan.tasks.count) tasks · \(preview.plan.weeks.count) weeks")
                        .font(.callout).foregroundStyle(Palette.muted)
                    Text("\(preview.changes.added.count) added · \(preview.changes.removed.count) removed · \(preview.changes.completionChanged.count) source checkmarks changed")
                        .font(.headline)
                    Text("Study logs, League balance and local checkmarks for matching task IDs are kept. A renamed or moved task has a new ID. Source checkmarks reflect this snapshot; a local checkmark still keeps a matching task complete.")
                        .font(.callout).foregroundStyle(Palette.muted)
                    if preview.previousPlan.title != preview.plan.title {
                        Text("Plan title: \(preview.previousPlan.title) → \(preview.plan.title)").font(.callout)
                    }
                    changesSection("Added", tasks: preview.changes.added)
                    changesSection("Removed", tasks: preview.changes.removed)
                    changesSection("Source checkmarks changed", tasks: preview.changes.completionChanged)
                    DottedRule()
                    changesSection("Reviewed snapshot", tasks: preview.plan.tasks)
                    if let message = model.sourceMessage {
                        Text(message).font(.callout).foregroundStyle(.orange)
                    }
                    Label("Read-only access. The source stays untouched.", systemImage: "lock.shield")
                        .font(.caption).foregroundStyle(Palette.muted)
                }.padding(24)
            }
            .background(Palette.background)
            .navigationTitle(preview.isNewConnection ? "Review connection" : "Review refresh")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { model.cancelSourcePreview(id: preview.id); dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(preview.isNewConnection ? "Connect and apply…" : "Apply snapshot…") { confirmingApply = true }
                        .disabled(model.storageBlocked || model.sourcePreview?.id != preview.id)
                }
            }
        }
        .confirmationDialog("Apply this reviewed snapshot?", isPresented: $confirmingApply, titleVisibility: .visible) {
            Button(preview.isNewConnection ? "Save connection and apply" : "Apply reviewed snapshot") {
                if model.applySourcePreview(id: preview.id) { dismiss() }
            }
            Button("Keep reviewing", role: .cancel) { }
        } message: {
            Text("Only the reviewed snapshot is applied, even if the source changes while you review. Removed tasks lose local checkmarks; their study logs remain. No source file is modified.")
        }
        .terminalAppearance()
        #if os(macOS)
        .frame(width: 650, height: 670)
        #endif
    }

    private func changesSection(_ title: String, tasks: [PlanTask]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)
            if tasks.isEmpty {
                Text("None").font(.callout).foregroundStyle(Palette.muted)
            }
            ForEach(tasks) { task in
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: task.sourceCompleted ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(task.track.color)
                        .accessibilityLabel(task.sourceCompleted ? "Source checked" : "Source unchecked")
                    VStack(alignment: .leading, spacing: 5) {
                        Text(task.title)
                        Text("Week \(task.week) · \(task.track.title)").font(.caption).foregroundStyle(Palette.muted)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
            }
        }
    }
}
