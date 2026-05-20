import SceneKit
import AppKit

/// Builds textured hero landmark buildings for OpenAI, Anthropic, and Google.
/// Each landmark has distinctive architecture and PBR materials without emissive glow.
/// Building heights and features scale with actual token usage data.
struct HeroLandmarkBuilder {

    // MARK: - Token Scaling Helpers

    /// Computed building height multiplier based on token count.
    /// Uses logarithmic scaling so huge usage differences don't create absurd heights.
    static func heightMultiplier(for tokens: Int) -> Float {
        guard tokens > 0 else { return 1.0 }
        let base = Float(tokens) / 10000.0
        return max(1.0, 1.0 + log10(base + 1.0) * 0.8)
    }

    /// Creates a tinted material that becomes more saturated with higher token counts.
    /// Provider: "OpenAI" -> warm red/orange, "Anthropic" -> cool gray, "Google" -> blue
    static func providerMaterial(provider: String, intensity: Float) -> SCNMaterial {
        let mat = SCNMaterial()
        mat.lightingModel = .physicallyBased
        mat.metalness.contents = 0.1
        mat.roughness.contents = 0.7

        let saturated = min(1.0, intensity)

        switch provider.lowercased() {
        case "openai":
            // Warm red/orange tint - more saturated with higher intensity
            let r = 0.55 + 0.25 * saturated
            let g = 0.35 - 0.15 * saturated
            let b = 0.25 - 0.15 * saturated
            mat.diffuse.contents = NSColor(red: CGFloat(r), green: CGFloat(g), blue: CGFloat(b), alpha: 1.0)
        case "anthropic":
            // Cool gray tint - darker with higher intensity
            let gray = 0.42 - 0.12 * saturated
            mat.diffuse.contents = NSColor(white: CGFloat(gray), alpha: 1.0)
        case "google":
            // Blue tint - more vivid with higher intensity
            let r = 0.55 - 0.25 * saturated
            let g = 0.65 - 0.20 * saturated
            let b = 0.75 + 0.15 * saturated
            mat.diffuse.contents = NSColor(red: CGFloat(r), green: CGFloat(g), blue: CGFloat(b), alpha: 1.0)
        default:
            mat.diffuse.contents = NSColor(white: 0.5, alpha: 1.0)
        }

        return mat
    }

    /// Returns token count for a specific provider from the providers array.
    static func tokens(for provider: String, in providers: [ProviderAggregate]) -> Int {
        providers.first(where: { $0.provider.lowercased() == provider.lowercased() })?.totalTokens ?? 0
    }

    // MARK: - Procedural Textures for Landmarks

    private static func createBrickTextureWithWindows() -> NSImage {
        let size = CGSize(width: 512, height: 512)
        let img = NSImage(size: size)
        img.lockFocus()
        guard let ctx = NSGraphicsContext.current?.cgContext else {
            img.unlockFocus()
            return img
        }

        // Brick base
        ctx.setFillColor(NSColor(red: 0.52, green: 0.32, blue: 0.22, alpha: 1.0).cgColor)
        ctx.fill(CGRect(origin: .zero, size: size))

        // Brick rows with mortar
        let brickH: CGFloat = 28
        let brickW: CGFloat = 64
        let mortarW: CGFloat = 4
        ctx.setFillColor(NSColor(red: 0.18, green: 0.15, blue: 0.12, alpha: 1.0).cgColor)
        var row = 0
        var y: CGFloat = 0
        while y < size.height {
            let offset = (row % 2 == 0) ? 0 : brickW / 2
            var x: CGFloat = -offset
            while x < size.width + brickW {
                ctx.fill(CGRect(x: x, y: y, width: brickW, height: mortarW))
                ctx.fill(CGRect(x: x, y: y, width: mortarW, height: brickH))
                x += brickW + mortarW
            }
            y += brickH + mortarW
            row += 1
        }

        // Windows on texture
        ctx.setFillColor(NSColor(white: 0.12, alpha: 1.0).cgColor)
        let windowW: CGFloat = 40
        let windowH: CGFloat = 56
        var wy: CGFloat = 50
        while wy < size.height - windowH {
            var wx: CGFloat = 40
            while wx < size.width - windowW {
                // Window with frame
                ctx.fill(CGRect(x: wx, y: wy, width: windowW, height: windowH))
                ctx.setStrokeColor(NSColor(red: 0.35, green: 0.28, blue: 0.20, alpha: 1.0).cgColor)
                ctx.setLineWidth(3)
                ctx.stroke(CGRect(x: wx - 2, y: wy - 2, width: windowW + 4, height: windowH + 4))
                wx += windowW + 50
            }
            wy += windowH + 40
        }

        img.unlockFocus()
        return img
    }

    private static func createConcreteTextureWithLines() -> NSImage {
        let size = CGSize(width: 512, height: 512)
        let img = NSImage(size: size)
        img.lockFocus()
        guard let ctx = NSGraphicsContext.current?.cgContext else {
            img.unlockFocus()
            return img
        }

        // Concrete base
        ctx.setFillColor(NSColor(white: 0.42, alpha: 1.0).cgColor)
        ctx.fill(CGRect(origin: .zero, size: size))

        // Horizontal form lines
        ctx.setStrokeColor(NSColor(white: 0.35, alpha: 1.0).cgColor)
        ctx.setLineWidth(3)
        for y in stride(from: 0, to: size.height, by: 48) {
            ctx.move(to: CGPoint(x: 0, y: y))
            ctx.addLine(to: CGPoint(x: size.width, y: y))
        }
        ctx.strokePath()

        // Vertical joints
        ctx.setStrokeColor(NSColor(white: 0.38, alpha: 0.6).cgColor)
        ctx.setLineWidth(1.5)
        for x in stride(from: 0, to: size.width, by: 64) {
            ctx.move(to: CGPoint(x: x, y: 0))
            ctx.addLine(to: CGPoint(x: x, y: size.height))
        }
        ctx.strokePath()

        // Noise/grain
        ctx.setFillColor(NSColor(white: 0.38, alpha: 0.2).cgColor)
        for _ in 0..<1000 {
            let px = CGFloat.random(in: 0..<size.width)
            let py = CGFloat.random(in: 0..<size.height)
            let ps = CGFloat.random(in: 1...4)
            ctx.fill(CGRect(x: px, y: py, width: ps, height: ps))
        }

        img.unlockFocus()
        return img
    }

    // MARK: - OpenAI — Pioneer Building (Historic Italianate) — EXAGGERATED 2.5x

    /// Creates the Pioneer Building style landmark for OpenAI.
    /// Historic Italianate architecture: tall brick, ornate cornice, arched windows.
    /// EXAGGERATED: 2.5x larger for visual prominence.
    /// - Parameters:
    ///   - node: The scene node to attach the building to.
    ///   - tokens: Token count for this provider; scales building height and tint.
    ///   - providers: Full provider list for calculating intensity (0.0 to 1.0).
    static func buildOpenAILandmark(onto node: SCNNode, tokens: Int = 0, providers: [ProviderAggregate] = []) {
        let baseHeight: Float = 62.0  // was 25, now 2.5x
        let baseWidth: Float = 6.25  // was 2.5, now 2.5x
        let baseDepth: Float = 8.75  // was 3.5, now 2.5x

        // Scale building based on token count
        let scale = heightMultiplier(for: tokens)
        let buildingHeight = baseHeight * scale
        let buildingWidth = baseWidth * scale
        let buildingDepth = baseDepth * scale

        // Calculate tint intensity based on relative share
        let intensity: Float
        if let dominant = providers.max(by: { $0.totalTokens < $1.totalTokens }), dominant.totalTokens > 0 {
            let ownTokens = Float(tokens)
            intensity = min(1.0, ownTokens / Float(dominant.totalTokens) * 0.8)
        } else {
            intensity = 0.0
        }

        // Main brick body with provider-tinted material
        let body = SCNBox(width: CGFloat(buildingWidth), height: CGFloat(buildingHeight), length: CGFloat(buildingDepth), chamferRadius: 0.08)
        let brickMat = providerMaterial(provider: "OpenAI", intensity: intensity)
        brickMat.metalness.contents = 0.0
        brickMat.roughness.contents = 0.85
        body.materials = [brickMat]
        let bodyNode = SCNNode(geometry: body)
        bodyNode.position = SCNVector3(0, CGFloat(buildingHeight / 2), 0)
        node.addChildNode(bodyNode)

        // Satellite texture on front face
        let frontMat = SCNMaterial()
        frontMat.diffuse.contents = createBrickTextureWithWindows()
        frontMat.metalness.contents = 0.1
        frontMat.roughness.contents = 0.7
        frontMat.lightingModel = .physicallyBased
        // Apply to all faces as multi-material
        body.materials = [frontMat, frontMat, frontMat, frontMat, frontMat, frontMat]

        // Ornate cornice at top
        let cornice = SCNBox(width: CGFloat(buildingWidth + 0.4), height: CGFloat(1.5 * scale), length: CGFloat(buildingDepth + 0.4), chamferRadius: 0.05)
        let corniceMat = SCNMaterial()
        corniceMat.diffuse.contents = NSColor(red: 0.45, green: 0.28, blue: 0.18, alpha: 1.0)  // darker brick
        corniceMat.metalness.contents = 0.0
        corniceMat.roughness.contents = 0.8
        corniceMat.lightingModel = .physicallyBased
        cornice.materials = [corniceMat]
        let corniceNode = SCNNode(geometry: cornice)
        corniceNode.position = SCNVector3(0, CGFloat(buildingHeight + 0.75 * scale), 0)
        node.addChildNode(corniceNode)

        // Arched window row (mid-building) — now taller
        let windowRow = SCNBox(width: CGFloat(buildingWidth - 0.2), height: CGFloat(3.0 * scale), length: 0.15, chamferRadius: 0.02)
        let windowMat = SCNMaterial()
        windowMat.diffuse.contents = NSColor(white: 0.15, alpha: 1.0)  // dark openings
        windowMat.metalness.contents = 0.0
        windowMat.roughness.contents = 1.0
        windowMat.lightingModel = .physicallyBased
        windowRow.materials = [windowMat]
        let windowRowNode = SCNNode(geometry: windowRow)
        windowRowNode.position = SCNVector3(0, CGFloat(buildingHeight * 0.5), CGFloat(buildingDepth / 2 + 0.08))
        node.addChildNode(windowRowNode)

        // Rusticated base (stone foundation) — now taller
        let base = SCNBox(width: CGFloat(buildingWidth + 0.2), height: CGFloat(7.5 * scale), length: CGFloat(buildingDepth + 0.2), chamferRadius: 0.06)
        let baseMat = SCNMaterial()
        baseMat.diffuse.contents = NSColor(red: 0.50, green: 0.48, blue: 0.45, alpha: 1.0)  // stone gray
        baseMat.metalness.contents = 0.05
        baseMat.roughness.contents = 0.9
        baseMat.lightingModel = .physicallyBased
        base.materials = [baseMat]
        let baseNode = SCNNode(geometry: base)
        baseNode.position = SCNVector3(0, CGFloat(3.75 * scale), 0)
        node.addChildNode(baseNode)

        // Flat ornament band
        let band = SCNBox(width: CGFloat(buildingWidth + 0.15), height: CGFloat(0.6 * scale), length: CGFloat(buildingDepth + 0.15), chamferRadius: 0.02)
        let bandMat = SCNMaterial()
        bandMat.diffuse.contents = NSColor(red: 0.60, green: 0.50, blue: 0.35, alpha: 1.0)  // limestone
        bandMat.metalness.contents = 0.0
        bandMat.roughness.contents = 0.7
        bandMat.lightingModel = .physicallyBased
        band.materials = [bandMat]
        let bandNode = SCNNode(geometry: band)
        bandNode.position = SCNVector3(0, CGFloat(buildingHeight * 0.35), 0)
        node.addChildNode(bandNode)

        // Extra decorative floors
        for floor in 0..<3 {
            let floorBox = SCNBox(width: CGFloat(buildingWidth - 0.1), height: CGFloat(0.3 * scale), length: CGFloat(buildingDepth - 0.1), chamferRadius: 0.02)
            floorBox.materials = [brickMat]
            let floorNode = SCNNode(geometry: floorBox)
            floorNode.position = SCNVector3(0, CGFloat(10.0 * scale + Float(floor) * 15.0 * scale), 0)
            node.addChildNode(floorNode)
        }
    }

    // MARK: - Anthropic — Ando-Inspired Concrete Tower — EXAGGERATED 3x

    /// Creates a Tadao Ando-inspired concrete tower for Anthropic.
    /// EXAGGERATED: 3x larger for visual dominance.
    /// Stark concrete mass with single dramatic light slit, no decorative elements.
    /// - Parameters:
    ///   - node: The scene node to attach the building to.
    ///   - tokens: Token count for this provider; scales building height and tint.
    ///   - providers: Full provider list for calculating intensity (0.0 to 1.0).
    static func buildAnthropicLandmark(onto node: SCNNode, tokens: Int = 0, providers: [ProviderAggregate] = []) {
        let baseHeight: Float = 84.0  // was 28, now 3x
        let baseSize: Float = 9.0  // was 3, now 3x

        // Scale building based on token count
        let scale = heightMultiplier(for: tokens)
        let buildingHeight = baseHeight * scale
        let buildingSize = baseSize * scale

        // Calculate tint intensity based on relative share
        let intensity: Float
        if let dominant = providers.max(by: { $0.totalTokens < $1.totalTokens }), dominant.totalTokens > 0 {
            let ownTokens = Float(tokens)
            intensity = min(1.0, ownTokens / Float(dominant.totalTokens) * 0.8)
        } else {
            intensity = 0.0
        }

        // Main concrete mass with provider-tinted material
        let body = SCNBox(width: CGFloat(buildingSize), height: CGFloat(buildingHeight), length: CGFloat(buildingSize), chamferRadius: 0.15)
        let concreteMat = providerMaterial(provider: "Anthropic", intensity: intensity)
        concreteMat.metalness.contents = 0.0
        concreteMat.roughness.contents = 0.92
        body.materials = [concreteMat]
        let bodyNode = SCNNode(geometry: body)
        bodyNode.position = SCNVector3(0, CGFloat(buildingHeight / 2), 0)
        node.addChildNode(bodyNode)

        // Concrete texture with form lines
        let texMat = SCNMaterial()
        texMat.diffuse.contents = createConcreteTextureWithLines()
        texMat.metalness.contents = 0.05
        texMat.roughness.contents = 0.9
        texMat.lightingModel = .physicallyBased
        body.materials = [texMat, texMat, texMat, texMat, texMat, texMat]

        // Light slit — dramatic vertical void cut through building (scaled)
        let slitWidth: Float = 0.45 * scale  // was 0.15, scaled
        let slitHeight: Float = buildingHeight * 0.75
        let slit = SCNBox(width: CGFloat(slitWidth), height: CGFloat(slitHeight), length: CGFloat(slitWidth), chamferRadius: 0.02)
        let slitMat = SCNMaterial()
        slitMat.diffuse.contents = NSColor(white: 0.02, alpha: 1.0)  // near-black void
        slitMat.metalness.contents = 0.0
        slitMat.roughness.contents = 1.0
        slitMat.lightingModel = .physicallyBased
        slit.materials = [slitMat]
        let slitNode = SCNNode(geometry: slit)
        let slitX = buildingSize * 0.3
        let slitY = buildingHeight * 0.5
        let slitZ = buildingSize * 0.25
        slitNode.position = SCNVector3(CGFloat(slitX), CGFloat(slitY), CGFloat(slitZ))
        node.addChildNode(slitNode)

        // Horizontal form line — concrete punctuation (scaled)
        let formLine = SCNBox(width: CGFloat(buildingSize + 0.3), height: CGFloat(0.36 * scale), length: CGFloat(buildingSize + 0.3), chamferRadius: 0.02)
        let formMat = SCNMaterial()
        formMat.diffuse.contents = NSColor(white: 0.35, alpha: 1.0)  // shadow line
        formMat.metalness.contents = 0.0
        formMat.roughness.contents = 0.95
        formMat.lightingModel = .physicallyBased
        formLine.materials = [formMat]
        let formLineNode = SCNNode(geometry: formLine)
        formLineNode.position = SCNVector3(0, CGFloat(buildingHeight * 0.42), 0)
        node.addChildNode(formLineNode)

        // Second form line higher up
        let formLine2 = SCNBox(width: CGFloat(buildingSize + 0.2), height: CGFloat(0.24 * scale), length: CGFloat(buildingSize + 0.2), chamferRadius: 0.02)
        formLine2.materials = [formMat]
        let formLine2Node = SCNNode(geometry: formLine2)
        formLine2Node.position = SCNVector3(0, CGFloat(buildingHeight * 0.7), 0)
        node.addChildNode(formLine2Node)

        // Reflecting pool at base (cached tokens metaphor)
        let pool = SCNFloor()
        pool.reflectivity = 0.85
        pool.reflectionFalloffEnd = 6
        let poolMat = SCNMaterial()
        poolMat.diffuse.contents = NSColor(white: 0.04, alpha: 0.92)
        poolMat.metalness.contents = 0.0
        poolMat.roughness.contents = 0.0
        poolMat.lightingModel = .physicallyBased
        pool.materials = [poolMat]
        let poolNode = SCNNode(geometry: pool)
        poolNode.position = SCNVector3(0, 0.02, CGFloat(buildingSize * 0.8))
        poolNode.scale = SCNVector3(2.0, 1, 2.0)
        node.addChildNode(poolNode)
    }

    // MARK: - Google — Foster-Inspired Glass Tower — EXAGGERATED 3x

    /// Creates a Norman Foster-inspired glass tower for Google.
    /// EXAGGERATED: 3x larger for visual dominance.
    /// Transparent glass with visible steel structure, precision engineering aesthetic.
    /// - Parameters:
    ///   - node: The scene node to attach the building to.
    ///   - tokens: Token count for this provider; scales building height and tint.
    ///   - providers: Full provider list for calculating intensity (0.0 to 1.0).
    static func buildGoogleLandmark(onto node: SCNNode, tokens: Int = 0, providers: [ProviderAggregate] = []) {
        let baseHeight: Float = 96.0  // was 32, now 3x
        let baseWidth: Float = 6.0  // was 2, now 3x
        let baseDepth: Float = 4.5  // was 1.5, now 3x

        // Scale building based on token count
        let scale = heightMultiplier(for: tokens)
        let buildingHeight = baseHeight * scale
        let buildingWidth = baseWidth * scale
        let buildingDepth = baseDepth * scale

        // Calculate tint intensity based on relative share
        let intensity: Float
        if let dominant = providers.max(by: { $0.totalTokens < $1.totalTokens }), dominant.totalTokens > 0 {
            let ownTokens = Float(tokens)
            intensity = min(1.0, ownTokens / Float(dominant.totalTokens) * 0.8)
        } else {
            intensity = 0.0
        }

        // Main glass tower body with provider-tinted material
        let body = SCNBox(width: CGFloat(buildingWidth), height: CGFloat(buildingHeight), length: CGFloat(buildingDepth), chamferRadius: 0.03)
        let glassMat = providerMaterial(provider: "Google", intensity: intensity)
        glassMat.metalness.contents = 0.85
        glassMat.roughness.contents = 0.05
        glassMat.transparency = 0.2
        glassMat.reflective.contents = NSColor(white: 0.4, alpha: 0.25)
        body.materials = [glassMat]
        let bodyNode = SCNNode(geometry: body)
        bodyNode.position = SCNVector3(0, CGFloat(buildingHeight / 2), 0)
        node.addChildNode(bodyNode)

        // Glass texture with reflection grid
        let texMat = SCNMaterial()
        texMat.diffuse.contents = createGlassTextureWithGrid()
        texMat.metalness.contents = 0.9
        texMat.roughness.contents = 0.05
        texMat.transparency = 0.2
        texMat.lightingModel = .physicallyBased
        texMat.reflective.contents = NSColor(white: 0.4, alpha: 0.25)
        body.materials = [texMat, texMat, texMat, texMat, texMat, texMat]

        // Steel frame — vertical ribs (scaled)
        let ribCount = 6
        for i in 0..<ribCount {
            let rib = SCNBox(width: CGFloat(0.18 * scale), height: CGFloat(buildingHeight), length: CGFloat(0.18 * scale), chamferRadius: 0.03)
            let steelMat = SCNMaterial()
            steelMat.diffuse.contents = NSColor(white: 0.30, alpha: 1.0)
            steelMat.metalness.contents = 0.95
            steelMat.roughness.contents = 0.15
            steelMat.lightingModel = .physicallyBased
            rib.materials = [steelMat]
            let ribNode = SCNNode(geometry: rib)
            let angle = Float.pi * 2 / Float(ribCount) * Float(i)
            let ribX = CGFloat(cos(angle)) * CGFloat(buildingWidth / 2 + 0.1)
            let ribZ = CGFloat(sin(angle)) * CGFloat(buildingDepth / 2 + 0.1)
            ribNode.position = SCNVector3(ribX, CGFloat(buildingHeight / 2), ribZ)
            node.addChildNode(ribNode)
        }

        // Horizontal belt courses at intervals (scaled)
        let beltPositions: [Float] = [0.25, 0.45, 0.65, 0.85]
        for pos in beltPositions {
            let belt = SCNBox(width: CGFloat(buildingWidth + 0.2), height: CGFloat(0.3 * scale), length: CGFloat(buildingDepth + 0.2), chamferRadius: 0.02)
            let beltMat = SCNMaterial()
            beltMat.diffuse.contents = NSColor(white: 0.35, alpha: 1.0)
            beltMat.metalness.contents = 0.95
            beltMat.roughness.contents = 0.1
            beltMat.lightingModel = .physicallyBased
            belt.materials = [beltMat]
            let beltNode = SCNNode(geometry: belt)
            beltNode.position = SCNVector3(0, CGFloat(buildingHeight * pos), 0)
            node.addChildNode(beltNode)
        }

        // Steel cap at top
        let cap = SCNBox(width: CGFloat(buildingWidth + 0.15), height: CGFloat(0.3 * scale), length: CGFloat(buildingDepth + 0.15), chamferRadius: 0.02)
        let capMat = SCNMaterial()
        capMat.diffuse.contents = NSColor(white: 0.40, alpha: 1.0)
        capMat.metalness.contents = 0.95
        capMat.roughness.contents = 0.1
        capMat.lightingModel = .physicallyBased
        cap.materials = [capMat]
        let capNode = SCNNode(geometry: cap)
        capNode.position = SCNVector3(0, CGFloat(buildingHeight + 0.15 * scale), 0)
        node.addChildNode(capNode)

        // Ground level plaza
        let plaza = SCNBox(width: CGFloat(buildingWidth * 2), height: CGFloat(0.15 * scale), length: CGFloat(buildingDepth * 2), chamferRadius: 0.03)
        let plazaMat = SCNMaterial()
        plazaMat.diffuse.contents = NSColor(red: 0.48, green: 0.48, blue: 0.50, alpha: 1.0)  // stone
        plazaMat.metalness.contents = 0.1
        plazaMat.roughness.contents = 0.7
        plazaMat.lightingModel = .physicallyBased
        plaza.materials = [plazaMat]
        let plazaNode = SCNNode(geometry: plaza)
        plazaNode.position = SCNVector3(0, CGFloat(0.075 * scale), 0)
        node.addChildNode(plazaNode)
    }

    private static func createGlassTextureWithGrid() -> NSImage {
        let size = CGSize(width: 512, height: 512)
        let img = NSImage(size: size)
        img.lockFocus()
        guard let ctx = NSGraphicsContext.current?.cgContext else {
            img.unlockFocus()
            return img
        }
        ctx.setFillColor(NSColor(red: 0.55, green: 0.65, blue: 0.75, alpha: 0.85).cgColor)
        ctx.fill(CGRect(origin: .zero, size: size))
        ctx.setStrokeColor(NSColor(white: 0.20, alpha: 0.9).cgColor)
        ctx.setLineWidth(4)
        for x in stride(from: 0, to: size.width, by: 64) {
            ctx.move(to: CGPoint(x: x, y: 0))
            ctx.addLine(to: CGPoint(x: x, y: size.height))
        }
        for y in stride(from: 0, to: size.height, by: 48) {
            ctx.move(to: CGPoint(x: 0, y: y))
            ctx.addLine(to: CGPoint(x: size.width, y: y))
        }
        ctx.strokePath()
        ctx.setFillColor(NSColor(white: 0.95, alpha: 0.3).cgColor)
        ctx.fill(CGRect(x: 20, y: size.height - 80, width: 120, height: 60))
        img.unlockFocus()
        return img
    }

    // MARK: - Central Token Spire

    /// Creates the central monument Token Spire.
    /// - Parameters:
    ///   - node: The scene node to attach the spire to.
    ///   - tokens: Total token count; scales spire height (height = 15 + log10(tokens/1000) * 5).
    static func buildCentralSpire(onto node: SCNNode, tokens: Int = 0) {
        // Scale spire height with total tokens
        let baseHeight: Float = 15.0
        let scaledHeight: Float
        if tokens > 0 {
            let logScale = log10(Float(tokens) / 1000.0) * 5.0
            scaledHeight = baseHeight + max(0, logScale)
        } else {
            scaledHeight = baseHeight
        }

        // Primary obelisk spire
        let spire = SCNCone(topRadius: 0.08, bottomRadius: 0.5, height: CGFloat(scaledHeight))
        let spireMat = SCNMaterial()
        spireMat.diffuse.contents = NSColor(red: 0.72, green: 0.70, blue: 0.68, alpha: 1.0)  // architectural concrete
        spireMat.metalness.contents = 0.1
        spireMat.roughness.contents = 0.7
        spireMat.lightingModel = .physicallyBased
        spire.materials = [spireMat]
        let spireNode = SCNNode(geometry: spire)
        spireNode.position = SCNVector3(0, CGFloat(scaledHeight / 2), 0)
        node.addChildNode(spireNode)

        // Base platform
        let base = SCNBox(width: 3.0, height: 0.5, length: 3.0, chamferRadius: 0.08)
        let baseMat = SCNMaterial()
        baseMat.diffuse.contents = NSColor(red: 0.60, green: 0.58, blue: 0.56, alpha: 1.0)  // limestone
        baseMat.metalness.contents = 0.0
        baseMat.roughness.contents = 0.85
        baseMat.lightingModel = .physicallyBased
        base.materials = [baseMat]
        let baseNode = SCNNode(geometry: base)
        baseNode.position = SCNVector3(0, 0.25, 0)
        node.addChildNode(baseNode)

        // Slow dignified rotation (12 seconds — contemplative)
        let slowRotate = SCNAction.repeatForever(
            SCNAction.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 12)
        )
        node.runAction(slowRotate)
    }

    // MARK: - Landmark Positioning

    /// Returns the SF coordinates for each landmark using real SF geography.
    /// Positions converted from lat/lon via SFCoordinateConverter.
    static func landmarkPositions() -> [String: (x: Float, z: Float)] {
        var positions: [String: (x: Float, z: Float)] = [:]

        if let openAI = SFCoordinateConverter.landmarkPosition("OpenAI") {
            positions["OpenAI"] = openAI
        }
        if let anthropic = SFCoordinateConverter.landmarkPosition("Anthropic") {
            positions["Anthropic"] = anthropic
        }
        if let google = SFCoordinateConverter.landmarkPosition("Google") {
            positions["Google"] = google
        }

        // Fallback to original positions if conversion fails
        if positions.isEmpty {
            positions = [
                "OpenAI": (x: -60, z: 40),
                "Anthropic": (x: 20, z: 50),
                "Google": (x: 50, z: 35)
            ]
        }

        return positions
    }
}