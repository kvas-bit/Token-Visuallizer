import SceneKit
import AppKit

struct TokenSceneBuilder {

    // MARK: - Public

    static func buildScene(for summary: UsageSummary) -> SCNScene {
        let scene = SCNScene()
        scene.background.contents = NSColor(red: 0.02, green: 0.02, blue: 0.06, alpha: 1.0)

        setupLighting(in: scene)
        setupCamera(in: scene)

        if summary.isEmpty {
            addEmptyState(to: scene)
        } else {
            buildCity(in: scene, summary: summary)
        }

        return scene
    }

    // MARK: - Lighting

    private static func setupLighting(in scene: SCNScene) {
        // Soft ambient
        let ambient = SCNLight()
        ambient.type = .ambient
        ambient.color = NSColor(white: 0.05, alpha: 1)
        let ambientNode = SCNNode(); ambientNode.light = ambient
        scene.rootNode.addChildNode(ambientNode)

        // Key directional
        let key = SCNLight()
        key.type = .directional
        key.color = NSColor(white: 0.9, alpha: 1)
        key.castsShadow = true
        key.shadowRadius = 8
        key.shadowColor = NSColor(white: 0, alpha: 0.7)
        key.shadowMode = .deferred
        let keyNode = SCNNode(); keyNode.light = key
        keyNode.position = SCNVector3(10, 20, 15)
        keyNode.eulerAngles = SCNVector3(-Float.pi / 3, Float.pi / 4, 0)
        scene.rootNode.addChildNode(keyNode)

        // Rim light for drama
        let rim = SCNLight()
        rim.type = .directional
        rim.color = NSColor(red: 0.3, green: 0.5, blue: 1.0, alpha: 0.4)
        let rimNode = SCNNode(); rimNode.light = rim
        rimNode.eulerAngles = SCNVector3(Float.pi / 6, -Float.pi * 0.75, 0)
        scene.rootNode.addChildNode(rimNode)
    }

    // MARK: - Camera

    private static func setupCamera(in scene: SCNScene) {
        let camera = SCNCamera()
        camera.fieldOfView = 60
        camera.zNear = 0.1
        camera.zFar = 500
        camera.wantsHDR = true
        camera.bloomIntensity = 0.8
        camera.bloomBlurRadius = 12
        camera.bloomThreshold = 0.3
        camera.motionBlurIntensity = 0.2

        let cameraNode = SCNNode()
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 12, 22)
        cameraNode.eulerAngles = SCNVector3(-0.4, 0, 0)
        scene.rootNode.addChildNode(cameraNode)
    }

    // MARK: - City builder

    private static func buildCity(in scene: SCNScene, summary: UsageSummary) {
        let city = SCNNode()
        city.name = "city"
        scene.rootNode.addChildNode(city)

        // Ground plane
        addGround(to: city)

        // Grid fog layer
        addGridFloor(to: city)

        let providers = summary.providers.sorted { $0.totalTokens > $1.totalTokens }
        let maxTokens = Double(providers.first?.totalTokens ?? 1)
        let count = providers.count

        // Arrange providers in an arc
        for (i, provider) in providers.enumerated() {
            let angle = arcAngle(index: i, total: count)
            let radius: Float = max(3.0, Float(count) * 0.8)
            let x = radius * sin(angle)
            let z = -radius * cos(angle) + 2.0
            let normalizedHeight = Double(provider.totalTokens) / maxTokens
            let height = Float(0.5 + normalizedHeight * 8.0)

            let district = buildProviderDistrict(
                provider: provider,
                height: height,
                summary: summary
            )
            district.position = SCNVector3(x, 0, z)
            city.addChildNode(district)

            // Glow column rising from building
            addGlowColumn(at: SCNVector3(x, height, z), color: providerAccentColor(provider.provider), to: city)
        }

        // Slow orbit animation
        let orbit = SCNAction.repeatForever(SCNAction.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 40))
        city.runAction(orbit)
    }

    // MARK: - Provider district

    private static func buildProviderDistrict(
        provider: ProviderAggregate,
        height: Float,
        summary: UsageSummary
    ) -> SCNNode {
        let district = SCNNode()
        let color = providerBaseColor(provider.provider)
        let accent = providerAccentColor(provider.provider)

        switch provider.provider {
        case "Anthropic":
            buildFacetedTower(onto: district, height: height, color: color, accent: accent)
        case "OpenAI":
            buildMonolithTower(onto: district, height: height, color: color, accent: accent)
        case "Google":
            buildCrystalSpire(onto: district, height: height, color: color, accent: accent)
        case "Cursor":
            buildStackedSlabs(onto: district, height: height, color: color, accent: accent, count: 5)
        default:
            buildWireframeTower(onto: district, height: height, color: color, accent: accent)
        }

        // Add floating label
        addLabel(text: provider.provider, at: SCNVector3(0, height + 0.6, 0), onto: district)

        // Add token count as a smaller label
        let tokens = formatTokens(provider.totalTokens)
        addLabel(text: tokens, at: SCNVector3(0, height + 1.2, 0), onto: district, fontSize: 28)

        // Pulsing glow at base
        addBasePulse(color: accent, onto: district)

        return district
    }

    // MARK: - Tower shapes

    private static func buildMonolithTower(onto node: SCNNode, height: Float, color: NSColor, accent: NSColor) {
        // Main slab — clean rectangular pillar
        let body = SCNBox(width: 1.2, height: CGFloat(height), length: 1.2, chamferRadius: 0.04)
        applyMaterial(body, diffuse: color, emission: accent.withAlphaComponent(0.08), metalness: 0.7, roughness: 0.15)
        let bodyNode = SCNNode(geometry: body)
        bodyNode.position = SCNVector3(0, height / 2, 0)
        node.addChildNode(bodyNode)

        // Crown
        let crown = SCNBox(width: 1.4, height: 0.15, length: 1.4, chamferRadius: 0.02)
        applyMaterial(crown, diffuse: accent.withAlphaComponent(0.9), emission: accent, metalness: 0.9, roughness: 0.05)
        let crownNode = SCNNode(geometry: crown)
        crownNode.position = SCNVector3(0, height + 0.075, 0)
        node.addChildNode(crownNode)

        // Window grid (emissive strips)
        for row in 0..<Int(height / 0.6) {
            let strip = SCNBox(width: 1.22, height: 0.08, length: 0.01, chamferRadius: 0)
            applyMaterial(strip, diffuse: accent, emission: accent, metalness: 0.0, roughness: 1.0)
            let stripNode = SCNNode(geometry: strip)
            stripNode.position = SCNVector3(0, 0.3 + Float(row) * 0.6, 0.61)
            node.addChildNode(stripNode)
        }
    }

    private static func buildFacetedTower(onto node: SCNNode, height: Float, color: NSColor, accent: NSColor) {
        // Warm faceted prism — use a pyramid stacked on box
        let base = SCNBox(width: 1.0, height: CGFloat(height * 0.85), length: 1.0, chamferRadius: 0.06)
        applyMaterial(base, diffuse: color, emission: accent.withAlphaComponent(0.1), metalness: 0.4, roughness: 0.3)
        let baseNode = SCNNode(geometry: base)
        baseNode.position = SCNVector3(0, height * 0.85 / 2, 0)
        node.addChildNode(baseNode)

        let tip = SCNPyramid(width: 1.0, height: CGFloat(height * 0.25), length: 1.0)
        applyMaterial(tip, diffuse: accent, emission: accent, metalness: 0.6, roughness: 0.1)
        let tipNode = SCNNode(geometry: tip)
        tipNode.position = SCNVector3(0, height * 0.85, 0)
        node.addChildNode(tipNode)

        // Glowing horizontal bands
        let bandCount = max(2, Int(height / 1.5))
        for i in 1..<bandCount {
            let band = SCNTorus(ringRadius: 0.65, pipeRadius: 0.04)
            applyMaterial(band, diffuse: accent, emission: accent, metalness: 0.0, roughness: 0.5)
            let bNode = SCNNode(geometry: band)
            bNode.position = SCNVector3(0, Float(i) * (height * 0.85) / Float(bandCount), 0)
            node.addChildNode(bNode)
        }
    }

    private static func buildCrystalSpire(onto node: SCNNode, height: Float, color: NSColor, accent: NSColor) {
        // Multi-faceted cylinder cluster
        let mainCyl = SCNCylinder(radius: 0.45, height: CGFloat(height))
        applyMaterial(mainCyl, diffuse: color.withAlphaComponent(0.7), emission: accent.withAlphaComponent(0.2), metalness: 0.2, roughness: 0.0)
        let mainNode = SCNNode(geometry: mainCyl)
        mainNode.position = SCNVector3(0, height / 2, 0)
        node.addChildNode(mainNode)

        // Side spires
        let offsets: [(Float, Float, Float)] = [(0.5, 0, 0), (-0.5, 0, 0), (0, 0, 0.5), (0, 0, -0.5)]
        for (i, (ox, _, oz)) in offsets.enumerated() {
            let sideH = height * 0.6
            let side = SCNCylinder(radius: 0.15, height: CGFloat(sideH))
            applyMaterial(side, diffuse: color.withAlphaComponent(0.5), emission: accent.withAlphaComponent(0.15), metalness: 0.1, roughness: 0.0)
            let sideNode = SCNNode(geometry: side)
            sideNode.position = SCNVector3(ox, sideH / 2, oz)
            node.addChildNode(sideNode)
            _ = i
        }

        // Crystal tip
        let tip = SCNPyramid(width: 0.9, height: 1.2, length: 0.9)
        applyMaterial(tip, diffuse: accent, emission: accent, metalness: 0.5, roughness: 0.0)
        let tipNode = SCNNode(geometry: tip)
        tipNode.position = SCNVector3(0, height, 0)
        node.addChildNode(tipNode)
    }

    private static func buildStackedSlabs(onto node: SCNNode, height: Float, color: NSColor, accent: NSColor, count: Int) {
        let slabH = height / Float(count)
        let gap: Float = 0.08

        for i in 0..<count {
            let w = 1.4 - Float(i) * 0.12
            let slab = SCNBox(width: CGFloat(w), height: CGFloat(slabH - gap), length: CGFloat(w), chamferRadius: 0.02)
            let fade = Double(count - i) / Double(count)
            let slabColor = color.blended(withFraction: CGFloat(1 - fade * 0.5), of: accent) ?? color
            applyMaterial(slab, diffuse: slabColor, emission: accent.withAlphaComponent(CGFloat(0.05 + fade * 0.1)), metalness: 0.8, roughness: 0.2)
            let slabNode = SCNNode(geometry: slab)
            slabNode.position = SCNVector3(0, Float(i) * slabH + slabH / 2, 0)
            node.addChildNode(slabNode)
        }
    }

    private static func buildWireframeTower(onto node: SCNNode, height: Float, color: NSColor, accent: NSColor) {
        let tube = SCNTube(innerRadius: 0.38, outerRadius: 0.45, height: CGFloat(height))
        applyMaterial(tube, diffuse: color.withAlphaComponent(0.6), emission: accent.withAlphaComponent(0.2), metalness: 0.5, roughness: 0.4)
        let tubeNode = SCNNode(geometry: tube)
        tubeNode.position = SCNVector3(0, height / 2, 0)
        node.addChildNode(tubeNode)

        // Inner core
        let core = SCNCylinder(radius: 0.08, height: CGFloat(height + 0.5))
        applyMaterial(core, diffuse: accent, emission: accent, metalness: 0.0, roughness: 0.5)
        let coreNode = SCNNode(geometry: core)
        coreNode.position = SCNVector3(0, height / 2, 0)
        node.addChildNode(coreNode)
    }

    // MARK: - Ground + grid

    private static func addGround(to node: SCNNode) {
        let ground = SCNFloor()
        ground.reflectivity = 0.3
        ground.reflectionFalloffEnd = 15
        let mat = SCNMaterial()
        mat.diffuse.contents = NSColor(red: 0.03, green: 0.03, blue: 0.08, alpha: 1.0)
        mat.metalness.contents = 0.9
        mat.roughness.contents = 0.3
        ground.materials = [mat]
        let groundNode = SCNNode(geometry: ground)
        node.addChildNode(groundNode)
    }

    private static func addGridFloor(to node: SCNNode) {
        // Emissive grid lines on the ground plane
        let gridSize: Float = 16
        let step: Float = 2.0
        let lineColor = NSColor(red: 0.1, green: 0.2, blue: 0.5, alpha: 0.4)

        var x: Float = -gridSize / 2
        while x <= gridSize / 2 {
            let line = SCNBox(width: 0.02, height: 0.001, length: CGFloat(gridSize), chamferRadius: 0)
            applyMaterial(line, diffuse: lineColor, emission: lineColor, metalness: 0, roughness: 1)
            let ln = SCNNode(geometry: line)
            ln.position = SCNVector3(x, 0.001, 0)
            node.addChildNode(ln)
            x += step
        }
        var z: Float = -gridSize / 2
        while z <= gridSize / 2 {
            let line = SCNBox(width: CGFloat(gridSize), height: 0.001, length: 0.02, chamferRadius: 0)
            applyMaterial(line, diffuse: lineColor, emission: lineColor, metalness: 0, roughness: 1)
            let ln = SCNNode(geometry: line)
            ln.position = SCNVector3(0, 0.001, z)
            node.addChildNode(ln)
            z += step
        }
    }

    // MARK: - Effects

    private static func addGlowColumn(at position: SCNVector3, color: NSColor, to node: SCNNode) {
        let height: CGFloat = 3.0
        let glow = SCNCylinder(radius: 0.06, height: height)
        applyMaterial(glow, diffuse: color.withAlphaComponent(0.0), emission: color.withAlphaComponent(0.6), metalness: 0, roughness: 1)
        let glowNode = SCNNode(geometry: glow)
        glowNode.position = SCNVector3(x: position.x, y: position.y + height / 2, z: position.z)
        node.addChildNode(glowNode)

        // Fade in/out pulse
        let pulse = SCNAction.sequence([
            SCNAction.fadeOpacity(to: 0.3, duration: 1.5),
            SCNAction.fadeOpacity(to: 1.0, duration: 1.5)
        ])
        glowNode.runAction(SCNAction.repeatForever(pulse))
    }

    private static func addBasePulse(color: NSColor, onto node: SCNNode) {
        let ring = SCNTorus(ringRadius: 0.9, pipeRadius: 0.05)
        applyMaterial(ring, diffuse: color.withAlphaComponent(0.1), emission: color.withAlphaComponent(0.5), metalness: 0, roughness: 1)
        let ringNode = SCNNode(geometry: ring)
        ringNode.position = SCNVector3(0, 0.01, 0)
        node.addChildNode(ringNode)

        let scale = SCNAction.sequence([
            SCNAction.scale(to: 1.3, duration: 1.2),
            SCNAction.group([
                SCNAction.scale(to: 1.0, duration: 1.2),
                SCNAction.fadeOpacity(to: 0.3, duration: 0.8)
            ]),
            SCNAction.fadeOpacity(to: 1.0, duration: 0.0)
        ])
        ringNode.runAction(SCNAction.repeatForever(scale))
    }

    // MARK: - Labels

    private static func addLabel(text: String, at position: SCNVector3, onto node: SCNNode, fontSize: CGFloat = 36) {
        let textGeom = SCNText(string: text, extrusionDepth: 0.05)
        textGeom.font = NSFont.monospacedSystemFont(ofSize: fontSize / 80, weight: .semibold)
        textGeom.flatness = 0.1
        textGeom.firstMaterial?.diffuse.contents = NSColor.white
        textGeom.firstMaterial?.emission.contents = NSColor.white.withAlphaComponent(0.8)
        textGeom.firstMaterial?.isDoubleSided = true

        let textNode = SCNNode(geometry: textGeom)
        // Center the text
        let (min, max) = textNode.boundingBox
        let w = max.x - min.x
        textNode.position = SCNVector3(position.x - w / 2, position.y, position.z)
        textNode.scale = SCNVector3(1, 1, 0.3)
        node.addChildNode(textNode)
    }

    // MARK: - Empty state

    private static func addEmptyState(to scene: SCNScene) {
        let box = SCNBox(width: 2, height: 2, length: 2, chamferRadius: 0.2)
        let mat = SCNMaterial()
        mat.diffuse.contents = NSColor(white: 0.15, alpha: 1)
        mat.emission.contents = NSColor(red: 0.2, green: 0.3, blue: 0.6, alpha: 0.3)
        mat.metalness.contents = 0.5
        mat.roughness.contents = 0.5
        box.materials = [mat]
        let boxNode = SCNNode(geometry: box)
        boxNode.runAction(SCNAction.repeatForever(SCNAction.rotateBy(x: 0.3, y: 1, z: 0.1, duration: 4)))
        scene.rootNode.addChildNode(boxNode)

        let label = SCNText(string: "Collecting data...", extrusionDepth: 0.1)
        label.font = NSFont.monospacedSystemFont(ofSize: 0.25, weight: .regular)
        label.firstMaterial?.diffuse.contents = NSColor(white: 0.5, alpha: 1)
        label.firstMaterial?.isDoubleSided = true
        let labelNode = SCNNode(geometry: label)
        labelNode.position = SCNVector3(-1.6, -1.8, 0)
        scene.rootNode.addChildNode(labelNode)
    }

    // MARK: - Helpers

    private static func applyMaterial(
        _ geom: SCNGeometry,
        diffuse: NSColor,
        emission: NSColor,
        metalness: Double,
        roughness: Double
    ) {
        let mat = SCNMaterial()
        mat.diffuse.contents = diffuse
        mat.emission.contents = emission
        mat.metalness.contents = metalness
        mat.roughness.contents = roughness
        mat.lightingModel = .physicallyBased
        geom.materials = [mat]
    }

    private static func arcAngle(index: Int, total: Int) -> Float {
        guard total > 1 else { return 0 }
        let span = Float.pi * 1.2  // 216° arc
        let start = -span / 2
        return start + Float(index) * span / Float(total - 1)
    }

    private static func providerBaseColor(_ provider: String) -> NSColor {
        switch provider {
        case "Anthropic": return NSColor(red: 0.55, green: 0.25, blue: 0.12, alpha: 1)
        case "OpenAI":    return NSColor(red: 0.12, green: 0.12, blue: 0.14, alpha: 1)
        case "Google":    return NSColor(red: 0.08, green: 0.22, blue: 0.40, alpha: 1)
        case "Cursor":    return NSColor(red: 0.10, green: 0.15, blue: 0.35, alpha: 1)
        default:          return NSColor(red: 0.18, green: 0.18, blue: 0.22, alpha: 1)
        }
    }

    private static func providerAccentColor(_ provider: String) -> NSColor {
        switch provider {
        case "Anthropic": return NSColor(red: 1.0,  green: 0.55, blue: 0.25, alpha: 1)
        case "OpenAI":    return NSColor(red: 0.95, green: 0.95, blue: 0.95, alpha: 1)
        case "Google":    return NSColor(red: 0.25, green: 0.75, blue: 1.00, alpha: 1)
        case "Cursor":    return NSColor(red: 0.35, green: 0.55, blue: 1.00, alpha: 1)
        default:          return NSColor(red: 0.60, green: 0.75, blue: 0.85, alpha: 1)
        }
    }

    private static func formatTokens(_ n: Int) -> String {
        if n >= 1_000_000 { return String(format: "%.1fM", Double(n) / 1_000_000) }
        if n >= 1_000     { return String(format: "%.0fK", Double(n) / 1_000) }
        return "\(n)"
    }
}
