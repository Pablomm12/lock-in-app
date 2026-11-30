import SwiftUI
import UniformTypeIdentifiers
import LockInCore

struct ImportDraft: Identifiable {
    let id = UUID()
    let markdown: String
}

enum SettingsReview: Identifiable {
    case plan(ImportDraft), source(LocalPlanPreview), restore(RestoreDraft)
    var id: UUID {
        switch self {
        case let .plan(value): value.id
        case let .source(value): value.id
        case let .restore(value): value.id
        }
    }
}

private struct JSONExport: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    let data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self.data = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

struct SettingsView: View {
    let model: AppModel
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .paper
    @State private var importing = false
    @State private var connectingSource = false
    @State private var restoring = false
    @State private var draft: ImportDraft?
    @State private var exportDocument: JSONExport?
    @State private var exporting = false
    @State private var confirmingExport = false
    @State private var confirmingReset = false
    @State private var confirmingRecovery = false
    @State private var confirmingDisconnect = false
    @State private var exportSucceeded = false

    var body: some View {
        PageScroll {
            PageHeading(eyebrow: "Make room for your rhythm", title: "A practice that fits you.", subtitle: "Your plan, your pace, your data.")
            appearanceSettings
            if model.storageBlocked { recovery }
            planImport
            #if os(macOS)
            sourceConnection
            #endif
            target
            PlayAllowanceSettings(model: model)
            dataControls
            Surface {
                VStack(alignment: .leading, spacing: 14) {
                    Label("Quiet by design", systemImage: "leaf").font(.headline).foregroundStyle(Palette.lime)
                    Text("Lock In reads a copy of your Markdown. It never writes to the source file or vault. Your plan and study history are stored locally on this device.")
                    Text("No date gates. No overdue labels. Choose the week that makes sense for you.")
                        .foregroundStyle(Palette.muted)
                }.font(.callout)
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.text, .plainText], allowsMultipleSelection: false) { result in
            readMarkdown(result)
        }
        .sheet(item: reviewBinding) { review in
            switch review {
            case let .plan(draft): ImportPlanSheet(model: model, markdown: draft.markdown)
            case let .source(preview): SourcePlanReviewSheet(model: model, preview: preview)
            case let .restore(draft): RestoreReviewSheet(model: model, draft: draft)
            }
        }
        .fileImporter(isPresented: $restoring, allowedContentTypes: [.json], allowsMultipleSelection: false) { result in
            do {
                guard let url = try result.get().first else { return }
                draft = nil
                model.prepareRestore(fileURL: url)
            } catch {
                if !isCancellation(error) { model.report("Backup could not be opened", "Choose a readable Lock In JSON backup and try again.") }
            }
        }
        .fileExporter(isPresented: $exporting, document: exportDocument, contentType: .json, defaultFilename: "Lock-In-data") { result in
            switch result {
            case .success: exportSucceeded = true
            case .failure(let error): if !isCancellation(error) { model.report("Export was not saved", "Choose a writable destination and try again. \(error.localizedDescription)") }
            }
        }
        .confirmationDialog("Export your local data?", isPresented: $confirmingExport, titleVisibility: .visible) {
            Button("Choose export location") {
                guard let data = model.exportData() else { return }
                exportDocument = JSONExport(data: data)
                exporting = true
            }
            Button("Cancel", role: .cancel) { }
        } message: { Text("The JSON includes plan task text, study dates, and your session notes. Choose a private location if they contain personal information. Source file locations are never included.") }
        .confirmationDialog("Reset your study history?", isPresented: $confirmingReset, titleVisibility: .visible) {
            Button("Reset local progress", role: .destructive) { model.resetProgress() }
            Button("Keep my progress", role: .cancel) { }
        } message: { Text("This removes local checkmarks, study sessions, XP and focus timer progress. Your plan, source checkmarks, weekly target and League play balance are kept. Export first if you want a copy.") }
        .confirmationDialog("Back up and start fresh?", isPresented: $confirmingRecovery, titleVisibility: .visible) {
            Button("Back up and recover", role: .destructive) { model.backupAndRecover() }
            Button("Keep files untouched", role: .cancel) { }
        } message: { Text("Lock In will first copy its local data files to unique .backup files beside app storage, then create a fresh starter plan. Existing backups are kept. This never touches imported Markdown.") }
        .confirmationDialog("Disconnect the source?", isPresented: $confirmingDisconnect, titleVisibility: .visible) {
            Button("Disconnect source", role: .destructive) { model.disconnectSource() }
            Button("Keep connected", role: .cancel) { }
        } message: { Text("This removes only the private saved file connection. Your imported plan, checkmarks, study history and League balance are kept. The source file stays untouched.") }
    }

    // Capture the presentation identity for this render. A delayed dismissal from
    // an older sheet must never clear a newly prepared review or another route.
    // Internal visibility lets regression tests exercise the binding used by .sheet.
    var reviewBinding: Binding<SettingsReview?> {
        let presented: SettingsReview?
        if let restore = model.restoreDraft { presented = .restore(restore) }
        else if let source = model.sourcePreview { presented = .source(source) }
        else { presented = draft.map(SettingsReview.plan) }
        return Binding(get: { presented }, set: { review in
            if review == nil {
                switch presented {
                case let .plan(old): if draft?.id == old.id { draft = nil }
                case let .source(old): model.cancelSourcePreview(id: old.id)
                case let .restore(old): model.cancelRestorePreview(id: old.id)
                case nil: break
                }
            }
        })
    }

    private var appearanceSettings: some View {
        Surface {
            VStack(alignment: .leading, spacing: 18) {
                TerminalSectionHeader(title: "Your display", detail: "Appearance")
                DottedRule()
                Picker("Appearance", selection: $appearance) {
                    ForEach(AppAppearance.allCases) { Text($0.title).tag($0) }
                }.pickerStyle(.segmented)
                Text("Paper for a warm page. Night for a quiet screen. Your choice stays on this device.")
                    .font(.callout).foregroundStyle(Palette.muted)
            }
        }
    }

    private var recovery: some View {
        Surface {
            VStack(alignment: .leading, spacing: 18) {
                Label("Your saved data is protected", systemImage: "exclamationmark.shield").font(.headline).foregroundStyle(.orange)
                Text(model.storageMessage).font(.callout).foregroundStyle(Palette.muted)
                ViewThatFits(in: .horizontal) {
                    HStack { recoveryButtons }
                    VStack(alignment: .leading) { recoveryButtons }
                }
            }
        }
    }

    @ViewBuilder private var recoveryButtons: some View {
        Button("Retry loading") { model.retryStorage() }.buttonStyle(QuietButtonStyle())
        Button("Back up and recover…") { confirmingRecovery = true }.buttonStyle(QuietButtonStyle())
    }

    private var planImport: some View {
        Surface {
            VStack(alignment: .leading, spacing: 20) {
                Label("Bring your own plan", systemImage: "doc.text").font(.title3.weight(.semibold))
                Text(model.state.plan.title).font(.headline)
                Text("\(model.state.plan.tasks.count) tasks · \(model.state.plan.weeks.count) weeks · five tracks")
                    .font(.caption).foregroundStyle(Palette.muted)
                Text("Choose a Markdown file or paste its contents. You'll review the parsed plan before replacing anything.")
                    .font(.callout).foregroundStyle(Palette.muted)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { importButtons }
                    VStack(alignment: .leading, spacing: 10) { importButtons }
                }
                Text("Format: ### W1, then - [ ] #security Explore a threat model").font(.system(.caption, design: .monospaced)).foregroundStyle(Palette.muted)
                    .textSelection(.enabled)
            }
        }
    }

    @ViewBuilder private var importButtons: some View {
        Button { connectingSource = false; importing = true } label: { Label("Choose Markdown", systemImage: "folder") }
            .buttonStyle(PrimaryButtonStyle()).disabled(model.storageBlocked)
        Button { draft = ImportDraft(markdown: "") } label: { Label("Paste a plan", systemImage: "doc.on.clipboard") }
            .buttonStyle(QuietButtonStyle()).disabled(model.storageBlocked)
    }

    #if os(macOS)
    private var sourceConnection: some View {
        Surface {
            VStack(alignment: .leading, spacing: 18) {
                TerminalSectionHeader(title: "Local source", detail: "Read-only")
                DottedRule()
                Text(model.sourceConfigured ? "Saved source connection" : "Connect a Markdown plan")
                    .font(.headline)
                Text("A connection remembers read-only access on this Mac. Your plan is a local snapshot: refresh when you choose, review additions, removals and source checkmarks, then apply. Lock In never writes to the source or vault.")
                    .font(.callout).foregroundStyle(Palette.muted)
                if let message = model.sourceMessage {
                    Label(message, systemImage: "exclamationmark.triangle")
                        .font(.callout).foregroundStyle(.orange)
                }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { sourceButtons }
                    VStack(alignment: .leading, spacing: 10) { sourceButtons }
                }
                Text("The private connection stays on this device and is excluded from JSON exports. File and paste imports above remain snapshots.")
                    .font(.caption).foregroundStyle(Palette.muted)
            }
        }
    }

    @ViewBuilder private var sourceButtons: some View {
        Button(model.sourceConfigured ? "Reselect Markdown…" : "Connect Markdown…") {
            connectingSource = true
            importing = true
        }.buttonStyle(QuietButtonStyle()).disabled(model.storageBlocked)
        if model.sourceConfigured {
            Button("Preview refresh") { model.previewSourceRefresh() }
                .buttonStyle(QuietButtonStyle()).disabled(model.storageBlocked)
            Button("Disconnect…", role: .destructive) { confirmingDisconnect = true }
        }
    }
    #endif

    private var target: some View {
        Surface {
            VStack(alignment: .leading, spacing: 18) {
                Label("A sustainable weekly target", systemImage: "slider.horizontal.3").font(.title3.weight(.semibold))
                Text("An intention, not a deadline. Adjust it as life changes.").font(.callout).foregroundStyle(Palette.muted)
                Stepper(value: Binding(get: { model.state.weeklyGoalMinutes }, set: { model.setWeeklyGoal($0) }), in: 30...2400, step: 30) {
                    Text("\(model.state.weeklyGoalMinutes) minutes / week").font(.headline).monospacedDigit()
                }.disabled(model.storageBlocked)
            }
        }
    }

    private var dataControls: some View {
        Surface {
            VStack(alignment: .leading, spacing: 20) {
                Label("Your data stays yours", systemImage: "internaldrive").font(.title3.weight(.semibold))
                Text("Export a versioned JSON copy of your plan and study history. Save it wherever you choose.")
                    .font(.callout).foregroundStyle(Palette.muted)
                Button { confirmingExport = true } label: { Label("Export data…", systemImage: "square.and.arrow.up") }
                    .buttonStyle(QuietButtonStyle()).disabled(model.storageBlocked)
                Button { restoring = true } label: { Label("Restore a backup…", systemImage: "arrow.counterclockwise") }
                    .buttonStyle(QuietButtonStyle()).disabled(!model.canRestoreBackup)
                Text(model.focus.hasStarted
                     ? "Log completed focus and choose New session, or discard the current session before restoring."
                     : "Review a JSON backup before replacing study data. Your League obligations stay protected.")
                    .font(.caption).foregroundStyle(Palette.muted)
                if exportSucceeded { Label("Data exported successfully", systemImage: "checkmark.circle").font(.caption).foregroundStyle(Palette.lime) }
                DottedRule()
                Button("Reset local progress…", role: .destructive) { confirmingReset = true }.disabled(model.storageBlocked)
                Text("You'll confirm before anything is removed.").font(.caption).foregroundStyle(Palette.muted)
            }
        }
    }

    private func readMarkdown(_ result: Result<[URL], Error>) {
        do {
            guard let url = try result.get().first else { return }
            #if os(macOS)
            if connectingSource {
                model.previewSourceConnection(to: url)
                return
            }
            #endif
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            // Snapshot imports do not retain source access on either platform.
            let data = try LocalSourceAccess.readSnapshot(url)
            guard let markdown = String(data: data, encoding: .utf8) else {
                model.report("Use UTF-8 Markdown", "Save a UTF-8 copy of this text file and choose it again.")
                return
            }
            draft = ImportDraft(markdown: markdown)
        } catch {
            if !isCancellation(error) { model.report("This file could not be read", LocalSourceAccess.sanitized(error).localizedDescription) }
        }
    }
}

private func isCancellation(_ error: Error) -> Bool {
    let value = error as NSError
    return value.domain == NSCocoaErrorDomain && value.code == NSUserCancelledError
}

private struct ImportPlanSheet: View {
    let model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var markdown: String
    @State private var preview: StudyPlan?
    @State private var confirmingImport = false
    @State private var validationMessage: String?

    init(model: AppModel, markdown: String) {
        self.model = model
        // The draft is an intentional, one-time seed for this sheet's editor.
        _markdown = State(initialValue: markdown)
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                if let preview {
                    previewContent(preview)
                } else {
                    Text("Paste Markdown with weekly headings and tagged checkboxes.").font(.callout).foregroundStyle(Palette.muted)
                    TextEditor(text: $markdown).font(.system(.body, design: .monospaced))
                        .scrollContentBackground(.hidden).padding(12)
                        .background(Palette.surface)
                        .overlay { Rectangle().strokeBorder(Palette.line) }
                        .accessibilityLabel("Markdown plan contents")
                    if let validationMessage { Text(validationMessage).font(.callout).foregroundStyle(.orange) }
                    Text("Supported tracks: #agentic, #security, #sysdesign, #go, #career. Only recognized tasks are imported; review the preview.")
                        .font(.caption).foregroundStyle(Palette.muted)
                }
            }
            .padding(24).background(Palette.background)
            .navigationTitle(preview == nil ? "Import a plan" : "Review your plan")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    if preview != nil { Button("Use this plan") { confirmingImport = true }.disabled(model.storageBlocked) }
                    else { Button("Preview") { parse() }.disabled(markdown.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) }
                }
            }
        }
        .confirmationDialog("Replace the current plan?", isPresented: $confirmingImport, titleVisibility: .visible) {
            Button("Import reviewed plan") {
                if let preview, model.importPlan(preview) { dismiss() }
            }
            Button("Keep reviewing", role: .cancel) { }
        } message: { Text("Study history is kept. Local checkmarks are kept only for matching task IDs. This reads a copy and never modifies your source.") }
        .terminalAppearance()
        #if os(macOS)
        .frame(width: 650, height: 670)
        #endif
    }

    private func parse() {
        guard markdown.utf8.count <= 2_000_000 else { validationMessage = "Keep your plan below 2 MB. Try a shorter section."; return }
        let parsed = PlanParser.parse(markdown)
        guard !parsed.tasks.isEmpty else {
            validationMessage = "No supported tasks found. Add a ### W1 heading followed by - [ ] #security Explore a threat model."
            return
        }
        preview = parsed
        validationMessage = nil
    }

    private func previewContent(_ plan: StudyPlan) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(plan.title).font(.title2.weight(.semibold))
            Text("\(plan.tasks.count) tasks across \(plan.weeks.count) weeks. Review what will be imported.")
                .font(.callout).foregroundStyle(Palette.muted)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    ForEach(plan.weeks, id: \.self) { week in
                        Text("WEEK \(week)").font(.caption.weight(.semibold)).tracking(2).foregroundStyle(Palette.muted).padding(.top, 10)
                        ForEach(plan.tasks.filter { $0.week == week }) { task in
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: task.sourceCompleted ? "checkmark.circle.fill" : "circle").foregroundStyle(task.track.color)
                                VStack(alignment: .leading, spacing: 7) {
                                    Text(task.title)
                                    Text(task.track.title).font(.caption).foregroundStyle(task.track.color)
                                }
                            }.frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }
            Button("Edit Markdown") { preview = nil }.buttonStyle(QuietButtonStyle())
            Label("Your source stays untouched", systemImage: "lock.shield").font(.caption).foregroundStyle(Palette.muted)
        }
    }
}
