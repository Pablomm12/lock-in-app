import SwiftUI
import LockInCore

struct RestoreReviewSheet: View {
    let model: AppModel
    let draft: RestoreDraft
    @Environment(\.dismiss) private var dismiss
    @State private var confirmingRestore = false

    var body: some View {
        NavigationStack {
            ScrollView { RestorePreviewContent(preview: draft.preview).padding(24) }
                .background(Palette.background)
                .navigationTitle("Review backup")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { model.cancelRestorePreview(id: draft.id); dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Restore…") { confirmingRestore = true }
                            .disabled(!model.canRestoreBackup || model.restoreDraft?.id != draft.id)
                    }
                }
        }
        .confirmationDialog("Replace your study data?", isPresented: $confirmingRestore, titleVisibility: .visible) {
            Button("Restore reviewed backup", role: .destructive) {
                if model.confirmRestore(id: draft.id) { dismiss() }
            }
            Button("Keep reviewing", role: .cancel) { }
        } message: {
            Text("This replaces your plan, checkmarks, study history, weekly target and career opportunities, including closed records. Older backups without opportunities clear the pipeline. A copy of existing saved data is kept first. Current League obligations, focus and the connected source stay protected.")
        }
        .terminalAppearance()
        #if os(macOS)
        .frame(width: 760, height: 720)
        #endif
    }
}

/// Read-only comparison; selecting a backup or rendering this view never applies it.
struct RestorePreviewContent: View {
    let preview: BackupRestorePreview
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            PageHeading(
                eyebrow: "Your data, your choice",
                title: "Review your backup.",
                subtitle: "Restoring replaces your local plan, checkmarks, study history, weekly target and career opportunities."
            )
            AdaptiveColumns(forceStack: dynamicTypeSize.isAccessibilitySize) {
                if let current = preview.current {
                    RestoreSummaryCard(title: "Current saved data", summary: current)
                } else {
                    Surface {
                        VStack(alignment: .leading, spacing: 14) {
                            TerminalSectionHeader(title: "Current saved data", detail: "Local")
                            DottedRule()
                            Text("No study file is saved yet.").font(.headline)
                            Text("The backup will become your saved plan and history.")
                                .font(.callout).foregroundStyle(Palette.muted)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                RestoreSummaryCard(title: "After restoring", summary: preview.replacement)
            }
            Surface {
                VStack(alignment: .leading, spacing: 14) {
                    Label("What stays protected", systemImage: "lock.shield")
                        .font(.headline).foregroundStyle(Palette.accent)
                    Text(preview.current == nil
                         ? "There is no saved study file to back up yet."
                         : "A dated copy of your current plan and study history is saved before replacement.")
                        .font(.callout)
                    Text(preview.retainsLocalPlayBalance
                         ? "Your League timer, recovery progress, allowance changes and weekly settings limit stay as they are."
                         : "Any League balance in the backup is restored.")
                        .font(.callout)
                    Text("Restored study sessions do not earn play recovery. Your focus timer and connected plan source stay as they are.")
                        .font(.callout)
                    Text("Saved local checkmarks may include tasks from an earlier plan. Only tasks in the restored plan count toward completion.")
                        .font(.caption).foregroundStyle(Palette.muted)
                }
            }
            Text("Cancel keeps your current data untouched. You will confirm again before anything is replaced.")
                .font(.callout).foregroundStyle(Palette.muted)
        }
    }
}

private struct RestoreSummaryCard: View {
    let title: String
    let summary: BackupRestoreSummary

    var body: some View {
        Surface {
            VStack(alignment: .leading, spacing: 14) {
                TerminalSectionHeader(title: title, detail: "Study data")
                DottedRule()
                Text(summary.planTitle).font(.headline).fixedSize(horizontal: false, vertical: true)
                row("Tasks", value: summary.taskCount)
                row("Completed tasks", value: summary.completedTaskCount)
                row("Saved local checkmarks", value: summary.savedCompletionCount)
                row("Study sessions", value: summary.logCount)
                row("Saved minutes", value: summary.loggedMinutes)
                row("Plan weeks", value: summary.weeks.count)
                row("Selected week", value: summary.selectedWeek)
                row("Weekly target (minutes)", value: summary.weeklyGoalMinutes)
                row("Career opportunities (all stages)", value: summary.opportunityCount)
            }.frame(maxWidth: .infinity, alignment: .topLeading)
        }
    }

    private func row(_ label: String, value: Int) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label).foregroundStyle(Palette.muted)
            Spacer(minLength: 4)
            Text(value.formatted()).monospacedDigit().multilineTextAlignment(.trailing)
        }
        .font(.callout)
        .accessibilityElement(children: .combine)
    }
}
