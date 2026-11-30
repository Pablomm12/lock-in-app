import SwiftUI
import LockInCore

struct AppShell: View {
    @Bindable var model: AppModel
    @State private var showingLog = false

    var body: some View {
        navigation
            .background(Palette.background)
            .safeAreaInset(edge: .top, spacing: 0) {
                if model.storageBlocked {
                    HStack(spacing: 12) {
                        Image(systemName: "exclamationmark.shield")
                        Text("Local data needs attention. Changes are paused.").font(.callout)
                        Spacer(minLength: 0)
                        Button("Recover") { model.page = .settings }.buttonStyle(.bordered)
                    }
                    .foregroundStyle(.orange).padding(14).background(Palette.surface)
                }
            }
            .sheet(isPresented: $showingLog) { StudyLogSheet(model: model) }
            .alert(model.issue?.title ?? "Something needs attention", isPresented: Binding(
                get: { model.issue != nil }, set: { if !$0 { model.issue = nil } }
            )) {
                Button("OK", role: .cancel) { model.issue = nil }
            } message: { Text(model.issue?.message ?? "") }
            .terminalAppearance()
            #if os(macOS)
            .frame(minWidth: 760, minHeight: 600)
            #endif
    }

    @ViewBuilder private var navigation: some View {
        #if os(macOS)
        NavigationSplitView {
            sidebar.navigationSplitViewColumnWidth(min: 190, ideal: 220, max: 270)
        } detail: {
            destination(model.page)
                .navigationTitle(model.page.rawValue)
                .toolbar { logToolbar }
        }
        #else
        if #available(iOS 18, *) {
            TabView(selection: $model.page) {
                ForEach(AppPage.allCases) { page in
                    Tab(page.rawValue, systemImage: page.symbol, value: page) {
                        NavigationStack { destination(page).toolbar { logToolbar } }
                    }
                }
            }.tabViewStyle(.sidebarAdaptable)
        } else {
            TabView(selection: $model.page) {
                ForEach(AppPage.allCases) { page in
                    NavigationStack { destination(page).toolbar { logToolbar } }
                        .tabItem { Label(page.rawValue, systemImage: page.symbol) }.tag(page)
                }
            }
        }
        #endif
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                PixelGlyph(kind: .focus).foregroundStyle(Palette.accent).frame(width: 32, height: 32)
                Text("LOCK IN").font(.system(.title2, design: .monospaced, weight: .bold)).tracking(-1)
            }.padding(24).padding(.top, 18)
            Text("A LITTLE, EVERY DAY").font(.system(.caption2, design: .monospaced)).tracking(1)
                .foregroundStyle(Palette.muted).padding(.horizontal, 25).padding(.bottom, 20)
            DottedRule().padding(.horizontal, 24).padding(.bottom, 20)
            ForEach(AppPage.allCases) { page in
                Button { model.page = page } label: {
                    HStack(spacing: 13) {
                        Image(systemName: page.symbol).frame(width: 20)
                        Text(page.rawValue)
                        Spacer()
                        if model.page == page { Text("<").fontWeight(.bold).accessibilityHidden(true) }
                    }
                    .font(.callout.weight(model.page == page ? .semibold : .regular))
                    .padding(.horizontal, 16).padding(.vertical, 14)
                    .foregroundStyle(model.page == page ? Palette.background : Palette.ink)
                    .background(model.page == page ? Palette.accent : .clear)
                }
                .buttonStyle(.plain).padding(.horizontal, 14).padding(.bottom, 5)
                .accessibilityAddTraits(model.page == page ? .isSelected : [])
            }
            Spacer()
            VStack(alignment: .leading, spacing: 10) {
                PixelGlyph(kind: .sprout).foregroundStyle(Palette.accent).frame(width: 62, height: 62)
                Text("Build a practice.\nMake room to grow.").font(.callout).lineSpacing(4)
                Text("Your pace is the right pace.").font(.caption).foregroundStyle(Palette.muted)
            }.padding(24)
            DottedRule().padding(.horizontal, 24)
            Label("On this device", systemImage: "internaldrive").font(.caption)
                .foregroundStyle(Palette.muted).padding(24)
        }
        .background(Palette.background)
    }

    @ViewBuilder private func destination(_ page: AppPage) -> some View {
        switch page {
        case .today: TodayView(model: model, showingLog: $showingLog)
        case .plan: PlanView(model: model)
        case .progress: ProgressViewScreen(model: model)
        case .play: PlayView(model: model)
        case .settings: SettingsView(model: model)
        }
    }

    @ToolbarContentBuilder private var logToolbar: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Button { showingLog = true } label: { Label("Log study", systemImage: "plus") }
                .disabled(model.storageBlocked)
                .help("Log a study session")
        }
    }
}
