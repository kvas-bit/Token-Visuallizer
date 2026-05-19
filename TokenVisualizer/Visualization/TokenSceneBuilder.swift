import AppKit
import SceneKit

enum TokenSceneBuilder {
    static func build(snapshot: TokenSnapshot, cameraDistance: Double, showsTaskLabels: Bool) -> SCNScene {
        let scene = SCNScene()
        scene.background.contents = NSColor(calibratedRed: 0.05, green: 0.05, blue: 0.07, alpha: 1.0)

        let cameraNode = SCNNode()
        cameraNode.camera = {
            let camera = SCNCamera()
            camera.fieldOfView = 24
            camera.wantsHDR = true
            camera.bloomIntensity = 0.18
            return camera
        }()
        cameraNode.position = SCNVector3(0, 3.0, cameraDistance)
        cameraNode.eulerAngles = SCNVector3(-0.22, 0, 0)
        scene.rootNode.addChildNode(cameraNode)

        scene.rootNode.addChildNode(makeAmbientLight())
        scene.rootNode.addChildNode(makeKeyLight())
        scene.rootNode.addChildNode(makeFillLight())
        scene.rootNode.addChildNode(makePedestal())
        scene.rootNode.addChildNode(makeProviderSystem(snapshot: snapshot, showsTaskLabels: showsTaskLabels))

        return scene
    }

    private static func makeProviderSystem(snapshot: TokenSnapshot, showsTaskLabels: Bool) -> SCNNode {
        let container = SCNNode()
        let summaries = snapshot.providerSummaries
        let latestPoint = snapshot.timeline.last
        let latestByProvider = Dictionary(uniqueKeysWithValues: latestPoint?.providerUsages.map { ($0.provider, $0.tokens) } ?? [])
        let maxLatestTokens = max(latestByProvider.values.max() ?? 0, 1)

        for (index, summary) in summaries.enumerated() {
            let recentRatio = Double(latestByProvider[summary.provider] ?? 0) / Double(maxLatestTokens)
            let orbitRadius = Float(1.55 + Double(index) * 0.72 + (1.0 - recentRatio) * 0.35)
            let angle = (Double(index) / Double(max(summaries.count, 1))) * (.pi * 2) - .pi / 2
            let x = Float(cos(angle)) * orbitRadius
            let z = Float(sin(angle)) * orbitRadius

            let providerNode = makeProviderNode(summary: summary, snapshot: snapshot)
            providerNode.position = SCNVector3(x, 0, z)
            container.addChildNode(providerNode)

            let orbitNode = makeOrbitRing(radius: CGFloat(orbitRadius), provider: summary.provider)
            container.addChildNode(orbitNode)

            if showsTaskLabels {
                let labelNode = makeProviderLabel(provider: summary.provider)
                labelNode.position = SCNVector3(x - 0.26, -0.18, z + 0.28)
                container.addChildNode(labelNode)
            }
        }

        container.runAction(.repeatForever(.rotateBy(x: 0, y: CGFloat.pi * 2, z: 0, duration: 120)))
        return container
    }

    private static func makeProviderNode(summary: ProviderSummary, snapshot: TokenSnapshot) -> SCNNode {
        let container = SCNNode()
        let radius = max(0.22, min(CGFloat(summary.cost) / 28.0, 0.92))
        let providerTasks = taskDistribution(for: summary.provider, in: snapshot)
        let primaryTask = providerTasks.first?.kind ?? .coding

        let sphere = SCNSphere(radius: radius)
        sphere.segmentCount = 80
        sphere.firstMaterial = sphereMaterial(for: summary.provider, task: primaryTask)

        let sphereNode = SCNNode(geometry: sphere)
        sphereNode.position = SCNVector3(0, Float(radius + 0.12), 0)
        sphereNode.castsShadow = true
        container.addChildNode(sphereNode)

        for (index, task) in providerTasks.enumerated() {
            let ring = SCNTorus(ringRadius: radius + 0.08 + CGFloat(index) * 0.07, pipeRadius: max(0.014, CGFloat(task.share) * 0.11))
            ring.firstMaterial = ringMaterial(for: summary.provider, task: task.kind)

            let ringNode = SCNNode(geometry: ring)
            ringNode.position = SCNVector3(0, Float(radius + 0.12), 0)
            ringNode.eulerAngles.x = .pi / 2
            container.addChildNode(ringNode)
        }

        let base = SCNCylinder(radius: radius + 0.22, height: 0.06)
        base.radialSegmentCount = 80
        base.firstMaterial = baseMaterial(for: summary.provider)

        let baseNode = SCNNode(geometry: base)
        baseNode.position.y = 0.03
        container.addChildNode(baseNode)

        return container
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
            .prefix(3)
            .map { $0 }
    }

    private static func makeProviderLabel(provider: Provider) -> SCNNode {
        let text = SCNText(string: provider.monogram, extrusionDepth: 0.06)
        text.font = NSFont.monospacedSystemFont(ofSize: 0.18, weight: .semibold)
        text.flatness = 0.16
        text.firstMaterial = labelMaterial()

        let node = SCNNode(geometry: text)
        node.scale = SCNVector3(0.42, 0.42, 0.42)
        node.eulerAngles.x = -.pi / 2
        return node
    }

    private static func makeOrbitRing(radius: CGFloat, provider: Provider) -> SCNNode {
        let orbit = SCNTorus(ringRadius: radius, pipeRadius: 0.004)
        orbit.firstMaterial = orbitMaterial(for: provider)

        let node = SCNNode(geometry: orbit)
        node.position.y = 0.02
        node.eulerAngles.x = .pi / 2
        return node
    }

    private static func makePedestal() -> SCNNode {
        let pedestal = SCNCylinder(radius: 4.2, height: 0.08)
        pedestal.radialSegmentCount = 120

        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = NSColor(calibratedWhite: 0.06, alpha: 1.0)
        material.emission.contents = NSColor(calibratedWhite: 0.02, alpha: 1.0)
        material.roughness.contents = 0.88
        material.metalness.contents = 0.12
        pedestal.firstMaterial = material

        let node = SCNNode(geometry: pedestal)
        node.position.y = -0.04
        return node
    }

    private static func makeAmbientLight() -> SCNNode {
        let node = SCNNode()
        let light = SCNLight()
        light.type = .ambient
        light.intensity = 340
        light.color = NSColor(calibratedWhite: 0.86, alpha: 1.0)
        node.light = light
        return node
    }

    private static func makeKeyLight() -> SCNNode {
        let node = SCNNode()
        let light = SCNLight()
        light.type = .directional
        light.intensity = 1150
        light.color = NSColor(calibratedWhite: 0.96, alpha: 1.0)
        light.castsShadow = true
        light.shadowMode = .deferred
        light.shadowRadius = 6
        light.shadowSampleCount = 20
        node.light = light
        node.eulerAngles = SCNVector3(-.pi / 3.1, -.pi / 5.2, 0)
        return node
    }

    private static func makeFillLight() -> SCNNode {
        let node = SCNNode()
        let light = SCNLight()
        light.type = .omni
        light.intensity = 220
        light.color = NSColor(calibratedRed: 0.45, green: 0.48, blue: 0.62, alpha: 1.0)
        node.light = light
        node.position = SCNVector3(0, 1.8, 5.8)
        return node
    }

    private static func sphereMaterial(for provider: Provider, task: TaskKind) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = provider.accentNSColor
        material.emission.contents = provider.accentNSColor.withAlphaComponent(0.20)
        material.roughness.contents = max(0.12, task.roughnessValue * 0.72)
        material.metalness.contents = min(1.0, task.metalnessValue * 0.92)
        return material
    }

    private static func ringMaterial(for provider: Provider, task: TaskKind) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = provider.accentNSColor.withAlphaComponent(0.92)
        material.emission.contents = provider.accentNSColor.withAlphaComponent(0.28)
        material.roughness.contents = max(0.04, task.roughnessValue * 0.56)
        material.metalness.contents = min(1.0, 0.32 + task.metalnessValue * 0.56)
        return material
    }

    private static func baseMaterial(for provider: Provider) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = NSColor(calibratedWhite: 0.08, alpha: 1.0)
        material.emission.contents = provider.accentNSColor.withAlphaComponent(0.16)
        material.roughness.contents = 0.48
        material.metalness.contents = 0.20
        return material
    }

    private static func orbitMaterial(for provider: Provider) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = provider.accentNSColor.withAlphaComponent(0.20)
        return material
    }

    private static func labelMaterial() -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = NSColor(calibratedWhite: 0.92, alpha: 1.0)
        return material
    }
}
