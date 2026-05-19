import SceneKit
import SwiftUI

struct VisualizationSceneView: NSViewRepresentable {
    let snapshot: TokenSnapshot
    @Binding var cameraDistance: Double
    var showsTaskLabels: Bool = false
    var allowsCameraControl: Bool = true
    @Binding var autoRotate: Bool
    var resetTrigger: Int = 0

    static let minCameraDistance: Double = 8
    static let maxCameraDistance: Double = 28
    static let zoomStep: Double = 1.4

    init(
        snapshot: TokenSnapshot,
        cameraDistance: Binding<Double>,
        showsTaskLabels: Bool = false,
        allowsCameraControl: Bool = true,
        autoRotate: Binding<Bool> = .constant(true),
        resetTrigger: Int = 0
    ) {
        self.snapshot = snapshot
        _cameraDistance = cameraDistance
        self.showsTaskLabels = showsTaskLabels
        self.allowsCameraControl = allowsCameraControl
        _autoRotate = autoRotate
        self.resetTrigger = resetTrigger
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self, cameraDistanceBinding: $cameraDistance)
    }

    func makeNSView(context: Context) -> SCNView {
        let view = SCNView()
        view.scene = TokenSceneBuilder.build(
            snapshot: snapshot,
            cameraDistance: cameraDistance,
            showsTaskLabels: showsTaskLabels,
            autoRotate: autoRotate
        )
        view.backgroundColor = .clear
        view.allowsCameraControl = allowsCameraControl
        view.autoenablesDefaultLighting = false
        view.antialiasingMode = .multisampling4X
        view.pointOfView = view.scene?.rootNode.childNode(withName: "main-camera", recursively: true)
        view.delegate = context.coordinator

        context.coordinator.attach(to: view)
        return view
    }

    func updateNSView(_ nsView: SCNView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.cameraDistanceBinding = $cameraDistance

        let needsRebuild = context.coordinator.lastSnapshotSignature != snapshotSignature
        if needsRebuild {
            nsView.scene = TokenSceneBuilder.build(
                snapshot: snapshot,
                cameraDistance: cameraDistance,
                showsTaskLabels: showsTaskLabels,
                autoRotate: autoRotate
            )
            nsView.pointOfView = nsView.scene?.rootNode.childNode(withName: "main-camera", recursively: true)
            context.coordinator.lastSnapshotSignature = snapshotSignature
        } else {
            TokenSceneBuilder.updateCameraDistance(cameraDistance, in: nsView.scene)
            TokenSceneBuilder.setAutoRotate(autoRotate, in: nsView.scene)
        }

        nsView.allowsCameraControl = allowsCameraControl

        if context.coordinator.lastResetTrigger != resetTrigger {
            TokenSceneBuilder.resetCamera(in: nsView.scene, distance: cameraDistance)
            context.coordinator.lastResetTrigger = resetTrigger
        }
    }

    private var snapshotSignature: String {
        "\(snapshot.totalTokens)-\(snapshot.totalCost)-\(snapshot.models.count)-\(showsTaskLabels)"
    }

    final class Coordinator: NSObject, SCNSceneRendererDelegate {
        var parent: VisualizationSceneView
        var cameraDistanceBinding: Binding<Double>
        weak var view: SCNView?
        var lastSnapshotSignature: String?
        var lastResetTrigger: Int = 0
        private var scrollMonitor: Any?

        init(parent: VisualizationSceneView, cameraDistanceBinding: Binding<Double>) {
            self.parent = parent
            self.cameraDistanceBinding = cameraDistanceBinding
        }

        deinit {
            if let scrollMonitor {
                NSEvent.removeMonitor(scrollMonitor)
            }
        }

        func attach(to view: SCNView) {
            self.view = view
            if scrollMonitor == nil {
                scrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
                    guard let self, let view = self.view, event.window == view.window else { return event }
                    let frame = view.convert(view.bounds, to: nil)
                    guard frame.contains(NSEvent.mouseLocation) else { return event }
                    let delta = event.scrollingDeltaY
                    guard abs(delta) > 0.1 else { return event }
                    let step = VisualizationSceneView.zoomStep
                    let current = self.cameraDistanceBinding.wrappedValue
                    let next = delta > 0
                        ? max(VisualizationSceneView.minCameraDistance, current - step)
                        : min(VisualizationSceneView.maxCameraDistance, current + step)
                    self.cameraDistanceBinding.wrappedValue = next
                    TokenSceneBuilder.updateCameraDistance(next, in: view.scene)
                    return event
                }
            }
        }

        func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
            guard let cameraNode = renderer.pointOfView else { return }
            let distance = Double(cameraNode.position.z)
            if abs(cameraDistanceBinding.wrappedValue - distance) > 0.05 {
                cameraDistanceBinding.wrappedValue = distance
            }
        }
    }
}

extension VisualizationSceneView {
    static func zoomIn(_ distance: inout Double) {
        distance = max(minCameraDistance, distance - zoomStep)
    }

    static func zoomOut(_ distance: inout Double) {
        distance = min(maxCameraDistance, distance + zoomStep)
    }

    static func resetView(distance: inout Double, defaultDistance: Double, scene: SCNScene?) {
        distance = defaultDistance
        TokenSceneBuilder.resetCamera(in: scene, distance: defaultDistance)
    }
}

struct InteractiveVisualizationScene: View {
    let snapshot: TokenSnapshot
    var defaultCameraDistance: Double = 16
    var showsTaskLabels: Bool = false
    var allowsCameraControl: Bool = true
    var showsControls: Bool = true
    var showsAutoRotate: Bool = true

    @State private var cameraDistance: Double
    @State private var autoRotate: Bool = true
    @State private var resetTrigger: Int = 0

    init(
        snapshot: TokenSnapshot,
        defaultCameraDistance: Double = 16,
        showsTaskLabels: Bool = false,
        allowsCameraControl: Bool = true,
        showsControls: Bool = true,
        showsAutoRotate: Bool = true
    ) {
        self.snapshot = snapshot
        self.defaultCameraDistance = defaultCameraDistance
        self.showsTaskLabels = showsTaskLabels
        self.allowsCameraControl = allowsCameraControl
        self.showsControls = showsControls
        self.showsAutoRotate = showsAutoRotate
        _cameraDistance = State(initialValue: defaultCameraDistance)
    }

    var body: some View {
        ZStack {
            VisualizationSceneView(
                snapshot: snapshot,
                cameraDistance: $cameraDistance,
                showsTaskLabels: showsTaskLabels,
                allowsCameraControl: allowsCameraControl,
                autoRotate: $autoRotate,
                resetTrigger: resetTrigger
            )

            if showsControls {
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        SceneControlsOverlay(
                            onZoomIn: { VisualizationSceneView.zoomIn(&cameraDistance) },
                            onZoomOut: { VisualizationSceneView.zoomOut(&cameraDistance) },
                            onReset: {
                                cameraDistance = defaultCameraDistance
                                resetTrigger += 1
                            },
                            showsAutoRotate: showsAutoRotate,
                            autoRotate: $autoRotate
                        )
                        .padding(16)
                    }
                }
            }
        }
    }
}
