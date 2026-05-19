import SceneKit
import SwiftUI

struct VisualizationSceneView: NSViewRepresentable {
    let snapshot: TokenSnapshot
    var cameraDistance: Double = 16
    var showsTaskLabels: Bool = false
    var allowsCameraControl: Bool = true

    func makeNSView(context: Context) -> SCNView {
        let view = SCNView()
        view.scene = TokenSceneBuilder.build(snapshot: snapshot, cameraDistance: cameraDistance, showsTaskLabels: showsTaskLabels)
        view.backgroundColor = .clear
        view.allowsCameraControl = allowsCameraControl
        view.autoenablesDefaultLighting = false
        view.antialiasingMode = .multisampling4X
        return view
    }

    func updateNSView(_ nsView: SCNView, context: Context) {
        nsView.scene = TokenSceneBuilder.build(snapshot: snapshot, cameraDistance: cameraDistance, showsTaskLabels: showsTaskLabels)
        nsView.allowsCameraControl = allowsCameraControl
    }
}
