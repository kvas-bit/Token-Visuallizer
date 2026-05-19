import AppKit
import SceneKit

enum TokenSceneBuilder {
    private static let sculptureNodeName = "sculpture-system"
    private static let autoRotateActionKey = "auto-rotate"

    static func build(
        snapshot: TokenSnapshot,
        cameraDistance: Double,
        showsTaskLabels: Bool,
        autoRotate: Bool = true
    ) -> SCNScene {
        let scene = SCNScene()
        scene.background.contents = NSColor(calibratedRed: 0.04, green: 0.04, blue: 0.055, alpha: 1.0)

        let cameraNode = SCNNode()
        cameraNode.name = "main-camera"
        cameraNode.camera = {
            let camera = SCNCamera()
            camera.fieldOfView = 28
            camera.wantsHDR = true
            camera.bloomIntensity = 0.14
            camera.zNear = 0.1
            camera.zFar = 200
            return camera
        }()
        cameraNode.position = SCNVector3(0, 2.8, Float(cameraDistance))
        cameraNode.eulerAngles = SCNVector3(-0.28, 0, 0)
        scene.rootNode.addChildNode(cameraNode)

        scene.rootNode.addChildNode(makeAmbientLight())
        scene.rootNode.addChildNode(makeKeyLight())
        scene.rootNode.addChildNode(makeFillLight())
        scene.rootNode.addChildNode(makeRimLight())
        scene.rootNode.addChildNode(makePedestal())
        scene.rootNode.addChildNode(makeProviderTowers(snapshot: snapshot, showsTaskLabels: showsTaskLabels, autoRotate: autoRotate))

        return scene
    }

    static func updateCameraDistance(_ distance: Double, in scene: SCNScene?) {
        guard let cameraNode = scene?.rootNode.childNode(withName: "main-camera", recursively: true) else { return }
        cameraNode.position.z = CGFloat(distance)
    }

    static func setAutoRotate(_ enabled: Bool, in scene: SCNScene?) {
        guard let sculpture = scene?.rootNode.childNode(withName: sculptureNodeName, recursively: false) else { return }
        sculpture.removeAction(forKey: autoRotateActionKey)
        if enabled {
            sculpture.runAction(.repeatForever(.rotateBy(x: 0, y: CGFloat.pi * 2, z: 0, duration: 90)), forKey: autoRotateActionKey)
        }
    }

    static func resetCamera(in scene: SCNScene?, distance: Double) {
        guard let cameraNode = scene?.rootNode.childNode(withName: "main-camera", recursively: true) else { return }
        SCNTransaction.begin()
        SCNTransaction.animationDuration = 0.35
        cameraNode.position = SCNVector3(0, 2.8, Float(distance))
        cameraNode.eulerAngles = SCNVector3(-0.28, 0, 0)
        SCNTransaction.commit()

        if let sculpture = scene?.rootNode.childNode(withName: sculptureNodeName, recursively: false) {
            SCNTransaction.begin()
            SCNTransaction.animationDuration = 0.35
            sculpture.eulerAngles = SCNVector3Zero
            SCNTransaction.commit()
        }
    }

    private static func makeProviderTowers(snapshot: TokenSnapshot, showsTaskLabels: Bool, autoRotate: Bool) -> SCNNode {
        let container = SCNNode()
        container.name = sculptureNodeName

        let summaries = snapshot.providerSummaries
        guard !summaries.isEmpty else { return container }

        let maxTokens = max(summaries.map(\.tokens).max() ?? 1, 1)
        let spacing: Float = 1.65
        let totalWidth = Float(summaries.count - 1) * spacing
        let startX = -totalWidth / 2

        for (index, summary) in summaries.enumerated() {
            let x = startX + Float(index) * spacing
            let heightRatio = Double(summary.tokens) / Double(maxTokens)
            let towerNode = makeTower(for: summary, snapshot: snapshot, heightRatio: heightRatio)
            towerNode.position = SCNVector3(x, 0, 0)
            container.addChildNode(towerNode)

            if showsTaskLabels {
                let labelNode = makeTowerLabel(summary: summary, heightRatio: heightRatio)
                labelNode.position = SCNVector3(x, 0, 0.72)
                container.addChildNode(labelNode)
            }
        }

        if autoRotate {
            container.runAction(.repeatForever(.rotateBy(x: 0, y: CGFloat.pi * 2, z: 0, duration: 90)), forKey: autoRotateActionKey)
        }

        return container
    }

    private static func makeTower(for summary: ProviderSummary, snapshot: TokenSnapshot, heightRatio: Double) -> SCNNode {
        let container = SCNNode()
        let shape = shapeForProvider(summary.provider)
        let footprint = footprintSize(for: shape)
        let maxHeight: CGFloat = 2.4 + CGFloat(heightRatio) * 3.6
        let taskLayers = taskDistribution(for: summary.provider, in: snapshot)

        let base = makeFootprintGeometry(shape: shape, width: footprint, depth: footprint)
        base.firstMaterial = baseMaterial(for: summary.provider)
        let baseNode = SCNNode(geometry: base)
        baseNode.position.y = 0.04
        container.addChildNode(baseNode)

        var currentY: CGFloat = 0.08
        if taskLayers.isEmpty {
            let block = makeLayerGeometry(shape: shape, width: footprint * 0.88, depth: footprint * 0.88, height: maxHeight)
            block.firstMaterial = layerMaterial(for: summary.provider, task: .coding)
            let node = SCNNode(geometry: block)
            node.position.y = currentY + maxHeight / 2
            node.castsShadow = true
            container.addChildNode(node)
        } else {
            for (layerIndex, task) in taskLayers.enumerated() {
                let layerHeight = max(0.12, maxHeight * CGFloat(task.share))
                let inset = CGFloat(layerIndex) * 0.04
                let block = makeLayerGeometry(
                    shape: shape,
                    width: footprint * 0.88 - inset,
                    depth: footprint * 0.88 - inset,
                    height: layerHeight
                )
                block.firstMaterial = layerMaterial(for: summary.provider, task: task.kind)

                let node = SCNNode(geometry: block)
                node.position.y = currentY + layerHeight / 2
                node.castsShadow = true
                container.addChildNode(node)

                let seam = SCNBox(width: footprint * 0.94, height: 0.012, length: footprint * 0.94, chamferRadius: 0)
                seam.firstMaterial = seamMaterial(for: summary.provider)
                let seamNode = SCNNode(geometry: seam)
                seamNode.position.y = currentY
                container.addChildNode(seamNode)

                currentY += layerHeight
            }
        }

        let cap = makeLayerGeometry(shape: shape, width: footprint * 0.72, depth: footprint * 0.72, height: 0.08)
        cap.firstMaterial = capMaterial(for: summary.provider)
        let capNode = SCNNode(geometry: cap)
        capNode.position.y = currentY + 0.04
        container.addChildNode(capNode)

        return container
    }

    private static func shapeForProvider(_ provider: Provider) -> TokenShape {
        switch provider {
        case .openAI: .pillar
        case .anthropic: .crystalStack
        case .cursor: .ringedPolyhedron
        case .google: .shardCluster
        }
    }

    private static func footprintSize(for shape: TokenShape) -> CGFloat {
        switch shape {
        case .pillar: 0.52
        case .crystalStack: 0.48
        case .ringedPolyhedron: 0.50
        case .shardCluster: 0.46
        }
    }

    private static func makeFootprintGeometry(shape: TokenShape, width: CGFloat, depth: CGFloat) -> SCNGeometry {
        switch shape {
        case .pillar:
            return SCNBox(width: width + 0.12, height: 0.08, length: depth + 0.12, chamferRadius: 0.02)
        case .crystalStack:
            return SCNCylinder(radius: width * 0.58, height: 0.08)
        case .ringedPolyhedron:
            return SCNBox(width: width + 0.08, height: 0.08, length: depth + 0.08, chamferRadius: 0.04)
        case .shardCluster:
            return SCNBox(width: width + 0.06, height: 0.08, length: depth + 0.06, chamferRadius: 0.01)
        }
    }

    private static func makeLayerGeometry(shape: TokenShape, width: CGFloat, depth: CGFloat, height: CGFloat) -> SCNGeometry {
        switch shape {
        case .pillar:
            return SCNBox(width: width, height: height, length: depth, chamferRadius: 0.015)
        case .crystalStack:
            let prism = SCNCylinder(radius: width * 0.52, height: height)
            prism.radialSegmentCount = 6
            return prism
        case .ringedPolyhedron:
            return SCNBox(width: width, height: height, length: depth, chamferRadius: 0.06)
        case .shardCluster:
            return SCNBox(width: width * 0.94, height: height, length: depth * 1.06, chamferRadius: 0.008)
        }
    }

    private static func makeTowerLabel(summary: ProviderSummary, heightRatio: Double) -> SCNNode {
        let text = SCNText(string: summary.provider.monogram, extrusionDepth: 0.04)
        text.font = NSFont.monospacedSystemFont(ofSize: 0.16, weight: .bold)
        text.flatness = 0.12
        text.firstMaterial = labelMaterial()

        let node = SCNNode(geometry: text)
        node.scale = SCNVector3(0.38, 0.38, 0.38)
        node.eulerAngles.x = -.pi / 2
        node.position.y = 0.12 + heightRatio * 0.4
        return node
    }

    private static func taskDistribution(for provider: Provider, in snapshot: TokenSnapshot) -> [(kind: TaskKind, share: Double)] {
        let providerModels = snapshot.models.filter { $0.provider == provider }
        let totalTokens = providerModels.reduce(0) { $0 + $1.totalTokens }
        guard totalTokens > 0 else { return [] }

        return Dictionary(grouping: providerModels, by: \.dominantTask)
            .map { task, models in
                (kind: task, share: Double(models.reduce(0) { $0 + $1.totalTokens }) / Double(totalTokens))
            }
            .sorted { $0.share > $1.share }
    }

    private static func makePedestal() -> SCNNode {
        let pedestal = SCNCylinder(radius: 4.4, height: 0.06)
        pedestal.radialSegmentCount = 96

        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = NSColor(calibratedWhite: 0.05, alpha: 1.0)
        material.emission.contents = NSColor(calibratedWhite: 0.015, alpha: 1.0)
        material.roughness.contents = 0.92
        material.metalness.contents = 0.08
        pedestal.firstMaterial = material

        let node = SCNNode(geometry: pedestal)
        node.position.y = -0.03
        return node
    }

    private static func makeAmbientLight() -> SCNNode {
        let node = SCNNode()
        let light = SCNLight()
        light.type = .ambient
        light.intensity = 380
        light.color = NSColor(calibratedWhite: 0.88, alpha: 1.0)
        node.light = light
        return node
    }

    private static func makeKeyLight() -> SCNNode {
        let node = SCNNode()
        let light = SCNLight()
        light.type = .directional
        light.intensity = 1050
        light.color = NSColor(calibratedWhite: 0.98, alpha: 1.0)
        light.castsShadow = true
        light.shadowMode = .deferred
        light.shadowRadius = 5
        light.shadowSampleCount = 16
        node.light = light
        node.eulerAngles = SCNVector3(-.pi / 3.0, -.pi / 4.5, 0)
        return node
    }

    private static func makeFillLight() -> SCNNode {
        let node = SCNNode()
        let light = SCNLight()
        light.type = .omni
        light.intensity = 260
        light.color = NSColor(calibratedRed: 0.42, green: 0.46, blue: 0.62, alpha: 1.0)
        node.light = light
        node.position = SCNVector3(-2.5, 2.2, 4.5)
        return node
    }

    private static func makeRimLight() -> SCNNode {
        let node = SCNNode()
        let light = SCNLight()
        light.type = .directional
        light.intensity = 420
        light.color = NSColor(calibratedWhite: 0.92, alpha: 1.0)
        node.light = light
        node.eulerAngles = SCNVector3(-.pi / 5.5, .pi / 2.8, 0)
        return node
    }

    private static func layerMaterial(for provider: Provider, task: TaskKind) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = provider.accentNSColor
        material.emission.contents = provider.accentNSColor.withAlphaComponent(0.12 + task.metalnessValue * 0.08)
        material.roughness.contents = max(0.06, task.roughnessValue * 0.78)
        material.metalness.contents = min(1.0, task.metalnessValue * 0.88)
        return material
    }

    private static func baseMaterial(for provider: Provider) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = NSColor(calibratedWhite: 0.07, alpha: 1.0)
        material.emission.contents = provider.accentNSColor.withAlphaComponent(0.18)
        material.roughness.contents = 0.55
        material.metalness.contents = 0.22
        return material
    }

    private static func capMaterial(for provider: Provider) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = provider.accentNSColor.withAlphaComponent(0.95)
        material.emission.contents = provider.accentNSColor.withAlphaComponent(0.32)
        material.roughness.contents = 0.08
        material.metalness.contents = 0.72
        return material
    }

    private static func seamMaterial(for provider: Provider) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = provider.accentNSColor.withAlphaComponent(0.35)
        material.emission.contents = provider.accentNSColor.withAlphaComponent(0.12)
        return material
    }

    private static func labelMaterial() -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = NSColor(calibratedWhite: 0.94, alpha: 1.0)
        material.emission.contents = NSColor(calibratedWhite: 0.35, alpha: 1.0)
        return material
    }
}
