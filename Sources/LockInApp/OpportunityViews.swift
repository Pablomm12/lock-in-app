import SwiftUI
import LockInCore

struct OpportunitiesSheet: View {
    let model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var stage: OpportunityStage?
    @State private var editor: OpportunityEditorDraft?

    var body: some View {
        NavigationStack {
            OpportunityBoardContent(
                records: model.opportunities, actions: model.opportunityActions,
                search: $search, stage: $stage,
                add: { editor = OpportunityEditorDraft(date: model.currentDate) }
            )
            .navigationTitle("Career opportunities")
            .searchable(text: $search, prompt: "Company, role, action or notes")
            .navigationDestination(for: UUID.self) { id in
                OpportunityDetailView(model: model, id: id)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Button { editor = OpportunityEditorDraft(date: model.currentDate) } label: {
                        Label("Add opportunity", systemImage: "plus")
                    }.disabled(model.storageBlocked)
                }
            }
            .sheet(item: $editor) { draft in OpportunityEditorSheet(model: model, initial: draft) }
        }
        .terminalAppearance()
        #if os(macOS)
        .frame(minWidth: 360, idealWidth: 880, minHeight: 520, idealHeight: 760)
        #endif
    }
}

struct OpportunityBoardContent: View {
    let records: [CareerOpportunity]
    let actions: [CareerOpportunity]
    @Binding var search: String
    @Binding var stage: OpportunityStage?
    var add: () -> Void

    private var matches: [CareerOpportunity] {
        OpportunityPipeline.matching(records, search: search, stage: stage)
    }

    var body: some View {
        PageScroll {
            PageHeading(eyebrow: "Career / Your next chapter", title: "Make room for possibility.",
                        subtitle: "Keep the roles that interest you and choose one small next action. At your pace.")
            EvenGrid(minimumWidth: 110, maximumColumns: 5) {
                ForEach(OpportunityStage.allCases) { item in
                    Button { stage = stage == item ? nil : item } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(records.filter { $0.stage == item }.count.formatted())
                                .font(.title2.weight(.semibold)).monospacedDigit()
                            Text(item.title).font(.caption)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading).padding(14)
                        .background(stage == item ? Palette.raised : Palette.surface)
                        .overlay { Rectangle().strokeBorder(stage == item ? Palette.accent : Palette.line) }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(item.title), \(records.filter { $0.stage == item }.count) opportunities")
                    .accessibilityAddTraits(stage == item ? .isSelected : [])
                }
            }
            if records.isEmpty {
                Surface {
                    VStack(alignment: .leading, spacing: 18) {
                        PixelGlyph(kind: .flag).frame(width: 48, height: 48).foregroundStyle(Track.career.color)
                        Text("A possibility starts here.").font(.title2.weight(.medium))
                        Text("Save a role you are curious about. Add a next step when you are ready; a date is optional.")
                            .foregroundStyle(Palette.muted)
                        Button("Save your first opportunity", action: add).buttonStyle(PrimaryButtonStyle())
                    }
                }
            } else {
                if search.isEmpty, stage == nil, !actions.isEmpty {
                    Surface {
                        VStack(alignment: .leading, spacing: 16) {
                            TerminalSectionHeader(title: "Next actions", detail: "Your chosen pace")
                            DottedRule()
                            ForEach(Array(actions.prefix(3))) { record in
                                NavigationLink(value: record.id) {
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text(record.nextAction).font(.headline)
                                        Text("\(record.company) · \(record.role)").font(.caption).foregroundStyle(Palette.muted)
                                        OpportunityDateLabel(date: record.nextActionDate)
                                    }.frame(maxWidth: .infinity, alignment: .leading)
                                }.buttonStyle(.plain)
                                .accessibilityHint("Opens this opportunity")
                            }
                            Text("Earlier plans stay here too. Adjust a date whenever it helps.")
                                .font(.caption).foregroundStyle(Palette.muted)
                        }
                    }
                }
                Picker("Stage", selection: $stage) {
                    Text("All stages").tag(Optional<OpportunityStage>.none)
                    ForEach(OpportunityStage.allCases) { Text($0.title).tag(Optional($0)) }
                }.pickerStyle(.menu)
                if matches.isEmpty {
                    Surface {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("No matching opportunities.").font(.headline)
                            Text("Try another search or stage.").foregroundStyle(Palette.muted)
                            Button("Show all") { search = ""; stage = nil }.buttonStyle(QuietButtonStyle())
                        }
                    }
                } else {
                    LazyVStack(spacing: 14) {
                        ForEach(matches) { record in
                            NavigationLink(value: record.id) { OpportunityRow(record: record) }
                                .buttonStyle(.plain).accessibilityHint("Opens details and actions")
                        }
                    }
                }
            }
            Label("Private on this device. Included in your exported backups.", systemImage: "internaldrive")
                .font(.caption).foregroundStyle(Palette.muted)
        }
    }
}

private struct OpportunityRow: View {
    let record: CareerOpportunity
    var body: some View {
        Surface {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text(record.company).font(.headline)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right").font(.caption).accessibilityHidden(true)
                }
                Text(record.role).font(.title3.weight(.medium)).fixedSize(horizontal: false, vertical: true)
                Label(record.stage.title, systemImage: record.stage == .closed ? "archivebox" : "briefcase")
                    .font(.caption).foregroundStyle(Track.career.color)
                if !record.nextAction.isEmpty {
                    DottedRule()
                    Text(record.nextAction).font(.callout).fixedSize(horizontal: false, vertical: true)
                    OpportunityDateLabel(date: record.nextActionDate)
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct OpportunityDateLabel: View {
    let date: Date?
    var body: some View {
        Group {
            if let date { Label(date.formatted(date: .abbreviated, time: .omitted), systemImage: "calendar") }
            else { Label("Whenever you are ready", systemImage: "leaf") }
        }.font(.caption).foregroundStyle(Palette.muted)
    }
}

struct OpportunityDetailView: View {
    let model: AppModel
    let id: UUID
    @Environment(\.dismiss) private var dismiss
    @State private var editor: OpportunityEditorDraft?
    @State private var deletionReview: CareerOpportunity?
    @State private var actionError: String?

    private var record: CareerOpportunity? { model.opportunities.first { $0.id == id } }

    var body: some View {
        Group {
            if let record {
                OpportunityDetailContent(record: record) {
                    Picker("Stage", selection: Binding(get: { self.record?.stage ?? record.stage }, set: {
                        if !model.setOpportunityStage(id: id, stage: $0) { captureError() }
                    })) {
                        ForEach(OpportunityStage.allCases) { Text($0.title).tag($0) }
                    }.disabled(model.storageBlocked)
                    if record.stage != .closed {
                        Button("Close and archive") {
                            if !model.setOpportunityStage(id: id, stage: .closed) { captureError() }
                        }.buttonStyle(QuietButtonStyle()).disabled(model.storageBlocked)
                    } else {
                        Text("Closed opportunities stay saved. Choose another stage to reopen.")
                            .font(.caption).foregroundStyle(Palette.muted)
                    }
                    Button("Delete opportunity…", role: .destructive) { deletionReview = record }
                        .disabled(model.storageBlocked)
                }
            } else {
                ContentUnavailableView("Opportunity unavailable", systemImage: "briefcase",
                                       description: Text("Return to the pipeline and choose a current opportunity."))
            }
        }
        .navigationTitle("Opportunity")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Edit") {
                    if let record { editor = OpportunityEditorDraft(record: record, date: model.currentDate) }
                }.disabled(record == nil || model.storageBlocked)
            }
        }
        .sheet(item: $editor) { draft in OpportunityEditorSheet(model: model, initial: draft) }
        .confirmationDialog("Delete this opportunity?", isPresented: Binding(
            get: { deletionReview != nil }, set: { if !$0 { deletionReview = nil } }
        ), titleVisibility: .visible, presenting: deletionReview) { reviewed in
            Button("Delete opportunity", role: .destructive) {
                if model.deleteOpportunity(reviewed: reviewed) { dismiss() } else { captureError() }
            }
            Button("Keep opportunity", role: .cancel) { }
        } message: { reviewed in
            Text("\(reviewed.role) at \(reviewed.company) and its notes and evidence links will be removed. Close and archive keeps the record instead.")
        }
        .alert("Change was not saved", isPresented: Binding(get: { actionError != nil }, set: { if !$0 { actionError = nil } })) {
            Button("OK", role: .cancel) { actionError = nil }
        } message: { Text(actionError ?? "") }
    }

    private func captureError() { actionError = model.issue?.message; model.issue = nil }
}

struct OpportunityDetailContent<Actions: View>: View {
    let record: CareerOpportunity
    @ViewBuilder var actions: Actions

    var body: some View {
        PageScroll {
            PageHeading(eyebrow: "Career / \(record.stage.title)", title: record.role, subtitle: record.company)
            Surface {
                VStack(alignment: .leading, spacing: 16) {
                    TerminalSectionHeader(title: "One next step", detail: record.stage.title)
                    DottedRule()
                    Text(record.nextAction.isEmpty ? "Choose a next action when it feels useful." : record.nextAction)
                        .font(.headline).textSelection(.enabled)
                    OpportunityDateLabel(date: record.nextActionDate)
                    if let url = record.roleURL { OpportunityLinkButton(title: "Open role", url: url) }
                }
            }
            Surface {
                VStack(alignment: .leading, spacing: 16) {
                    TerminalSectionHeader(title: "Notes", detail: "For you")
                    Text(record.notes.isEmpty ? "A little context can help your future self." : record.notes)
                        .foregroundStyle(record.notes.isEmpty ? Palette.muted : Palette.ink)
                        .textSelection(.enabled)
                }
            }
            Surface {
                VStack(alignment: .leading, spacing: 16) {
                    TerminalSectionHeader(title: "Project evidence", detail: "Your work")
                    if record.evidence.isEmpty {
                        Text("Link a project, write-up or demo you would like to share.").foregroundStyle(Palette.muted)
                    }
                    ForEach(record.evidence) { link in OpportunityLinkButton(title: link.title, url: link.url) }
                    Text("Links open in your browser only when you choose them.").font(.caption).foregroundStyle(Palette.muted)
                }
            }
            Surface { VStack(alignment: .leading, spacing: 18) { actions } }
        }
    }
}

private struct OpportunityLinkButton: View {
    let title: String
    let url: URL
    @Environment(\.openURL) private var openURL
    var body: some View {
        Button {
            if (try? OpportunityPipeline.validateURL(url)) != nil { openURL(url) }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                Label(title, systemImage: "arrow.up.right.square").font(.headline)
                Text(url.host() ?? "Web link").font(.caption).foregroundStyle(Palette.muted)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }.buttonStyle(QuietButtonStyle()).accessibilityHint("Opens \(url.host() ?? "link") in your browser")
    }
}

struct CareerTodayCard: View {
    let model: AppModel
    let open: () -> Void
    var body: some View {
        Surface {
            VStack(alignment: .leading, spacing: 16) {
                TerminalSectionHeader(title: "Career opportunities", detail: "Your next chapter")
                DottedRule()
                if let next = model.opportunityActions.first {
                    Text(next.nextAction).font(.headline)
                    Text("\(next.company) · \(next.role)").font(.callout).foregroundStyle(Palette.muted)
                    OpportunityDateLabel(date: next.nextActionDate)
                } else {
                    Text("Keep a little space for possibility.").font(.headline)
                    Text("Save roles, connect your work and choose a next step when you are ready.")
                        .font(.callout).foregroundStyle(Palette.muted)
                }
                Button(action: open) {
                    Label("Open opportunities", systemImage: "briefcase")
                }.buttonStyle(QuietButtonStyle())
            }
        }
    }
}
