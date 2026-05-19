import SwiftUI

@main
struct TokenVisualizerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var appModel = AppModel()

    var body: some Scene {
        MenuBarExtra {
            MenuBarRootView()
                .environment(appModel)
        } label: {
            Image(systemName: appModel.menuBarSymbolName)
                .accessibilityLabel("Token Visualizer")
        }
        .menuBarExtraStyle(.window)

        Window("Token Visualizer", id: "studio") {
            StudioView()
                .environment(appModel)
                .frame(minWidth: 1240, minHeight: 700)
        }
        .defaultLaunchBehavior(.suppressed)
        .windowResizability(.contentSize)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}
