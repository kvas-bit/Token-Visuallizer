import SceneKit

struct TokenSceneBuilder {
    static func buildScene(for summary: UsageSummary) -> SCNScene {
        let scene = SCNScene()
        scene.background.contents = NSColor(red: 0.05, green: 0.05, blue: 0.05, alpha: 1.0)

        // Add lighting
        let ambientLight = SCNLight()
        ambientLight.type = .ambient
        ambientLight.intensity = 200
        let ambientNode = SCNNode()
        ambientNode.light = ambientLight
        scene.rootNode.addChildNode(ambientNode)

        let directionalLight = SCNLight()
        directionalLight.type = .directional
        directionalLight.intensity = 800
        directionalLight.castsShadow = true
        let directionalNode = SCNNode()
        directionalNode.light = directionalLight
        directionalNode.position = SCNVector3(5, 8, 8)
        directionalNode.eulerAngles = SCNVector3(-Float.pi / 4, Float.pi / 4, 0)
        scene.rootNode.addChildNode(directionalNode)

        // Handle empty state
        if summary.isEmpty {
            addEmptyStateVisualization(to: scene)
            setupCamera(in: scene)
            return scene
        }

        // Create container for rotation animation
        let containerNode = SCNNode()
        scene.rootNode.addChildNode(containerNode)

        // Determine max tokens for scaling
        let maxTokens = summary.providers.map { $0.totalTokens }.max() ?? 1
        let maxTokensDouble = Double(maxTokens)

        // Build provider columns
        var columnIndex: Int = 0
        for provider in summary.providers {
            let height = max(0.2, Double(provider.totalTokens) / maxTokensDouble * 3.0)
            let column = buildProviderColumn(
                provider: provider,
                height: height,
                index: columnIndex
            )
            containerNode.addChildNode(column)
            columnIndex += 1
        }

        // Add ground plane
        let groundGeometry = SCNBox(width: 20, height: 0.1, length: 20, chamferRadius: 0)
        let groundMaterial = SCNMaterial()
        groundMaterial.diffuse.contents = NSColor(red: 0.08, green: 0.08, blue: 0.08, alpha: 1.0)
        groundGeometry.materials = [groundMaterial]
        let groundNode = SCNNode(geometry: groundGeometry)
        groundNode.position = SCNVector3(0, -0.2, 0)
        containerNode.addChildNode(groundNode)

        // Add task strata visualization (optional detail)
        if !summary.tasks.isEmpty {
            addTaskStrata(to: containerNode, from: summary)
        }

        // Add rotation animation
        let rotationAction = SCNAction.repeatForever(
            SCNAction.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 20)
        )
        containerNode.runAction(rotationAction)

        // Setup camera
        setupCamera(in: scene)

        return scene
    }

    // MARK: - Helper Methods

    private static func buildProviderColumn(
        provider: ProviderAggregate,
        height: Double,
        index: Int
    ) -> SCNNode {
        let columnNode = SCNNode()
        let columnColor = providerColor(for: provider.provider)

        // Determine geometry based on provider type
        let xPos = Float(index) * 1.2 - 1.8
        switch provider.provider {
        case "OpenAI":
            let geometry = SCNBox(width: 0.8, height: CGFloat(height), length: 0.8, chamferRadius: 0.05)
            applyMaterial(to: geometry, color: columnColor)
            let node = SCNNode(geometry: geometry)
            node.position = SCNVector3(xPos, Float(height / 2), 0)
            columnNode.addChildNode(node)

        case "Anthropic":
            let geometry = SCNPyramid(width: 0.8, height: CGFloat(height), length: 0.8)
            applyMaterial(to: geometry, color: columnColor)
            let node = SCNNode(geometry: geometry)
            node.position = SCNVector3(xPos, Float(height / 2), 0)
            columnNode.addChildNode(node)

        case "Cursor":
            let slabCount = 3
            let slabHeight = height / Double(slabCount)
            let gapSize = 0.05
            for slabIndex in 0 ..< slabCount {
                let geometry = SCNBox(width: 0.8, height: CGFloat(slabHeight - gapSize), length: 0.8, chamferRadius: 0.02)
                applyMaterial(to: geometry, color: columnColor)
                let node = SCNNode(geometry: geometry)
                let yOffset = Float((Double(slabIndex) * (slabHeight + gapSize)) + slabHeight / 2)
                node.position = SCNVector3(xPos, yOffset, 0)
                columnNode.addChildNode(node)
            }

        case "Google":
            let geometry = SCNCylinder(radius: 0.4, height: CGFloat(height))
            applyMaterial(to: geometry, color: columnColor)
            let node = SCNNode(geometry: geometry)
            node.position = SCNVector3(xPos, Float(height / 2), 0)
            columnNode.addChildNode(node)

        default:
            let geometry = SCNTube(innerRadius: 0.3, outerRadius: 0.4, height: CGFloat(height))
            applyMaterial(to: geometry, color: columnColor)
            let node = SCNNode(geometry: geometry)
            node.position = SCNVector3(xPos, Float(height / 2), 0)
            columnNode.addChildNode(node)
        }

        return columnNode
    }

    private static func providerColor(for provider: String) -> NSColor {
        switch provider {
        case "OpenAI":   return NSColor(red: 0.2, green: 0.2, blue: 0.2, alpha: 1.0)
        case "Anthropic": return NSColor(red: 1.0, green: 0.6, blue: 0.2, alpha: 1.0)
        case "Cursor":   return NSColor(red: 0.2, green: 0.6, blue: 1.0, alpha: 1.0)
        case "Google":   return NSColor(red: 0.2, green: 0.8, blue: 0.3, alpha: 1.0)
        default:         return NSColor(red: 0.5, green: 0.5, blue: 0.5, alpha: 1.0)
        }
    }

    private static func applyMaterial(to geometry: SCNGeometry, color: NSColor) {
        let material = SCNMaterial()
        material.diffuse.contents = color
        material.metalness.contents = 0.3
        material.roughness.contents = 0.5
        geometry.materials = [material]
    }

    private static func addTaskStrata(to node: SCNNode, from summary: UsageSummary) {
        let maxTokens = summary.providers.map { $0.totalTokens }.max() ?? 1
        let maxTokensDouble = Double(maxTokens)

        var cumulativeHeight: Double = 0
        for task in summary.tasks {
            let taskHeight = Double(task.totalTokens) / maxTokensDouble * 3.0 * 0.15 // 15% of tallest column
            let taskColor = taskColor(for: task.task)

            let geometry = SCNTube(innerRadius: 2.5, outerRadius: 2.6, height: 0.05)
            let material = SCNMaterial()
            material.diffuse.contents = taskColor
            material.metalness.contents = 0.2
            material.roughness.contents = 0.6
            geometry.materials = [material]

            let taskNode = SCNNode(geometry: geometry)
            taskNode.position = SCNVector3(0, Float(cumulativeHeight), 0)
            node.addChildNode(taskNode)

            cumulativeHeight += taskHeight + 0.1
        }
    }

    private static func taskColor(for task: String) -> NSColor {
        let hash = task.hashValue
        let hue = CGFloat(abs(hash) % 100) / 100.0
        return NSColor(hue: hue, saturation: 0.6, brightness: 0.8, alpha: 0.7)
    }

    private static func addEmptyStateVisualization(to scene: SCNScene) {
        let geometry = SCNBox(width: 1, height: 1, length: 1, chamferRadius: 0.1)
        let material = SCNMaterial()
        material.diffuse.contents = NSColor(red: 0.15, green: 0.15, blue: 0.15, alpha: 1.0)
        material.isDoubleSided = true
        geometry.materials = [material]

        let node = SCNNode(geometry: geometry)
        node.opacity = 0.5
        scene.rootNode.addChildNode(node)

        // Add text node
        let textGeometry = SCNText(string: "No Data", extrusionDepth: 0.1)
        let textMaterial = SCNMaterial()
        textMaterial.diffuse.contents = NSColor(red: 0.4, green: 0.4, blue: 0.4, alpha: 1.0)
        textGeometry.materials = [textMaterial]
        textGeometry.font = NSFont.systemFont(ofSize: 16, weight: .semibold)

        let textNode = SCNNode(geometry: textGeometry)
        textNode.position = SCNVector3(-0.5, -0.3, 0.6)
        scene.rootNode.addChildNode(textNode)
    }

    private static func setupCamera(in scene: SCNScene) {
        let camera = SCNCamera()
        camera.usesOrthographicProjection = false
        camera.zFar = 1000

        let cameraNode = SCNNode()
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 3, 6)
        cameraNode.eulerAngles = SCNVector3(-Float.pi / 6, 0, 0)
        scene.rootNode.addChildNode(cameraNode)
    }
}
