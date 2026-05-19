import SwiftUI

@main
struct TokenVisualizerApp: App {
    @State private var appModel = AppModel()

    var body: some Scene {
        MenuBarExtra("Token Visualizer", systemImage: appModel.menuBarSymbolName) {
            MenuBarRootView()
                .environment(appModel)
        }
        .menuBarExtraStyle(.window)

        Window("Token Visualizer", id: "studio") {
            StudioView()
                .environment(appModel)
                .frame(minWidth: 1240, minHeight: 700)
        }
        .windowResizability(.contentSize)
    }
}
