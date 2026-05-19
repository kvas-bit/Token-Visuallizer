import AppKit
import SceneKit
import SwiftUI

@MainActor
struct SculptureView: NSViewRepresentable {
    let summary: UsageSummary

    func makeNSView(context: Context) -> SCNView {
        let scnView = SCNView()
        scnView.backgroundColor = NSColor(red: 0.05, green: 0.05, blue: 0.05, alpha: 1.0)
        scnView.autoenablesDefaultLighting = false
        scnView.allowsCameraControl = true
        scnView.showsStatistics = false
        scnView.preferredFramesPerSecond = 60

        let scene = TokenSceneBuilder.buildScene(for: summary)
        scnView.scene = scene

        return scnView
    }

    func updateNSView(_ nsView: SCNView, context: Context) {
        let scene = TokenSceneBuilder.buildScene(for: summary)
        nsView.scene = scene
    }
}
