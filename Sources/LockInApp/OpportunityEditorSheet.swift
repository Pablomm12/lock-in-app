import SwiftUI
import LockInCore

struct OpportunityEvidenceDraft: Identifiable {
    let id: UUID
    var title: String
    var url: String
    init(id: UUID = UUID(), title: String = "", url: String = "") {
        self.id = id; self.title = title; self.url = url
    }
}

struct OpportunityEditorDraft: Identifiable {
    let id: UUID
    /// Exact saved value reviewed when the editor opened; nil means creation.
    let baseline: CareerOpportunity?
    var isNew: Bool { baseline == nil }
    var company: String
    var role: String
    var stage: OpportunityStage
    var roleURL: String
    var nextAction: String
    var hasDate: Bool
    var date: Date
    var notes: String
    var evidence: [OpportunityEvidenceDraft]

    init(record: CareerOpportunity? = nil, date: Date) {
        id = record?.id ?? UUID(); baseline = record
        company = record?.company ?? ""; role = record?.role ?? ""; stage = record?.stage ?? .saved
        roleURL = record?.roleURL?.absoluteString ?? ""; nextAction = record?.nextAction ?? ""
        hasDate = record?.nextActionDate != nil; self.date = record?.nextActionDate ?? date
        notes = record?.notes ?? ""
        evidence = record?.evidence.map { OpportunityEvidenceDraft(id: $0.id, title: $0.title, url: $0.url.absoluteString) } ?? []
    }

    func conflictMessage(in records: [CareerOpportunity]) -> String? {
        guard records.first(where: { $0.id == id }) != baseline else { return nil }
        if baseline == nil {
            return "An opportunity with this identity is already saved. Your draft is still here. Copy any changes you want to keep, then return to your opportunities."
        }
        if records.contains(where: { $0.id == id }) {
            return "This opportunity changed while you were editing. Your draft is still here. Copy any changes you want to keep, then return to the opportunity and open Edit again."
        }
        return "This opportunity is no longer saved. Your draft is still here. Copy any changes you want to keep, then return to your opportunities."
    }

    func opportunity() throws -> CareerOpportunity {
        let links = try evidence.map {
            guard let url = try OpportunityPipeline.validatedURL($0.url) else {
                throw OpportunityError.invalid("Add a URL for each evidence link, or remove the empty link.")
            }
            return OpportunityEvidence(id: $0.id, title: $0.title.trimmingCharacters(in: .whitespacesAndNewlines), url: url)
        }
        let record = CareerOpportunity(
            id: id, company: company.trimmingCharacters(in: .whitespacesAndNewlines),
            role: role.trimmingCharacters(in: .whitespacesAndNewlines), stage: stage,
            roleURL: try OpportunityPipeline.validatedURL(roleURL), nextAction: nextAction,
            nextActionDate: hasDate ? date : nil, notes: notes, evidence: links
        )
        try record.validate()
        return record
    }
}

struct OpportunityEditorSheet: View {
    let model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var draft: OpportunityEditorDraft
    @State private var errorMessage: String?
    @State private var confirmingDiscard = false
    private let initial: OpportunityEditorDraft

    init(model: AppModel, initial: OpportunityEditorDraft) {
        self.model = model; self.initial = initial
        // A deliberate one-time editing copy; cancellation never mutates saved records.
        _draft = State(initialValue: initial)
    }

    var body: some View {
        NavigationStack {
            let conflict = draft.conflictMessage(in: model.opportunities)
            OpportunityEditorForm(
                draft: $draft, errorMessage: conflict ?? errorMessage,
                returnToOpportunity: conflict == nil ? nil : { confirmingDiscard = true }
            )
                .navigationTitle(draft.isNew ? "Save an opportunity" : "Edit opportunity")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { confirmingDiscard = true }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save", action: save).disabled(model.storageBlocked || conflict != nil)
                    }
                }
        }
        .interactiveDismissDisabled()
        .confirmationDialog("Discard these changes?", isPresented: $confirmingDiscard, titleVisibility: .visible) {
            Button("Discard changes", role: .destructive) { dismiss() }
            Button("Keep editing", role: .cancel) { }
        } message: { Text("Unsaved edits in this window will be discarded. Your saved opportunities stay as they are.") }
        .terminalAppearance()
        #if os(macOS)
        .frame(minWidth: 360, idealWidth: 640, minHeight: 540, idealHeight: 780)
        #endif
    }

    private func save() {
        do {
            let record = try draft.opportunity()
            if model.saveOpportunity(record, replacing: initial.baseline) { dismiss() }
            else { errorMessage = model.issue?.message ?? "Your change could not be saved."; model.issue = nil }
        } catch {
            model.report("Opportunity was not saved", error.localizedDescription)
            errorMessage = error.localizedDescription
            model.issue = nil
        }
    }
}

struct OpportunityEditorForm: View {
    @Binding var draft: OpportunityEditorDraft
    var errorMessage: String?
    var returnToOpportunity: (() -> Void)?

    var body: some View {
        Form {
            if let errorMessage {
                Section {
                    Label(errorMessage, systemImage: "exclamationmark.circle")
                        .foregroundStyle(Palette.warning).accessibilityLabel("Could not save. \(errorMessage)")
                    if let returnToOpportunity {
                        Button("Return to opportunities…", action: returnToOpportunity)
                    }
                }
            }
            Section {
                TextField("Company", text: $draft.company, axis: .vertical)
                TextField("Role", text: $draft.role, axis: .vertical)
                Picker("Stage", selection: $draft.stage) {
                    ForEach(OpportunityStage.allCases) { Text($0.title).tag($0) }
                }
                OpportunityURLField(title: "Role URL (optional)", text: $draft.roleURL)
            } header: { Text("The opportunity") } footer: {
                Text("Company and role are required (120 and 160 characters). Links must use HTTP or HTTPS without sign-in details.")
            }
            Section {
                TextField("Next action (optional)", text: $draft.nextAction, axis: .vertical)
                Toggle("Choose a next-action date", isOn: $draft.hasDate)
                if draft.hasDate { DatePicker("Next action", selection: $draft.date, displayedComponents: .date) }
            } header: { Text("One small next step") } footer: {
                Text("Up to 500 characters. Dates are for your plans; earlier dates remain available.")
            }
            Section {
                TextEditor(text: $draft.notes).scrollContentBackground(.hidden).background(Palette.surface)
                    .frame(minHeight: 120).accessibilityLabel("Opportunity notes")
                Text("\(draft.notes.count.formatted()) / 10,000 characters").font(.caption).foregroundStyle(Palette.muted)
            } header: { Text("Notes (optional)") }
            Section {
                ForEach($draft.evidence) { $link in
                    VStack(alignment: .leading, spacing: 12) {
                        TextField("Evidence title", text: $link.title, axis: .vertical)
                        OpportunityURLField(title: "Evidence URL", text: $link.url)
                        Button("Remove link", role: .destructive) {
                            draft.evidence.removeAll { $0.id == link.id }
                        }.accessibilityLabel("Remove \(link.title.isEmpty ? "evidence link" : link.title)")
                    }.padding(.vertical, 6)
                }
                Button { draft.evidence.append(OpportunityEvidenceDraft()) } label: {
                    Label("Add evidence link", systemImage: "plus")
                }.disabled(draft.evidence.count >= 20)
            } header: { Text("Project evidence (optional)") } footer: {
                Text("Up to 20 links, with titles up to 120 characters. Nothing opens or sends while you edit. Notes and links stay local and are included in your backups.")
            }
        }
        .formStyle(.grouped).scrollContentBackground(.hidden).background(Palette.background)
    }
}

private struct OpportunityURLField: View {
    let title: String
    @Binding var text: String
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.caption).foregroundStyle(Palette.muted)
            TextField("https://example.com", text: $text, axis: .vertical)
                .labelsHidden().accessibilityLabel(title).autocorrectionDisabled()
                #if os(iOS)
                .keyboardType(.URL).textInputAutocapitalization(.never)
                #endif
        }.padding(.vertical, 4)
    }
}
