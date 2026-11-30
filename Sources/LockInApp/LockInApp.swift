import SwiftUI

@main
struct LockInApp: App {
    @State private var model = AppModel()
    var body: some Scene {
        WindowGroup {
            AppShell(model: model)
                .preferredColorScheme(.dark)
                .tint(Palette.lime)
        }
        #if os(macOS)
        .defaultSize(width: 1240, height: 850)
        #endif
    }
}
