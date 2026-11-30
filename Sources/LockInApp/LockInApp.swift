import SwiftUI

@main
struct LockInApp: App {
    @State private var model = AppModel()
    var body: some Scene {
        WindowGroup {
            AppShell(model: model)
        }
        #if os(macOS)
        .defaultSize(width: 1240, height: 850)
        #endif
    }
}
