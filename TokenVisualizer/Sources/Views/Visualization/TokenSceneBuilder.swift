import SceneKit
import AppKit

/// "The Architecture of AI" — San Francisco cityscape visualization.
/// Real SF building footprints from OSM, hero landmark buildings, active animations.
/// No glow, no neon — clean PBR materials, architectural lighting.
struct TokenSceneBuilder {

    // MARK: - Tile Cache (shared across all buildings)

    private static nonisolated(unsafe) var tileCache: [String: NSImage] = [:]
    private static let tileCacheQueue = DispatchQueue(label: "com.tokenvisualizer.tiles")

    private static func loadMapTile(x: Int, y: Int, z: Int, satellite: Bool) async -> NSImage {
        let key = "\(satellite ? "sat" : "map")-\(z)-\(x)-\(y)"
        if let cached = tileCacheQueue.sync(execute: { tileCache[key] }) {
            return cached
        }

        let template = satellite
            ? "https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}"
            : "https://tile.openstreetmap.org/{z}/{x}/{y}.png"

        let urlStr = template
            .replacingOccurrences(of: "{z}", with: String(z))
            .replacingOccurrences(of: "{x}", with: String(x))
            .replacingOccurrences(of: "{y}", with: String(y))

        guard let url = URL(string: urlStr) else {
            return fallbackTexture()
        }

        var req = URLRequest(url: url)
        req.setValue("TokenVisualizer/1.0", forHTTPHeaderField: "User-Agent")

        do {
            let (data, _) = try await URLSession.shared.data(for: req)
            if let img = NSImage(data: data) {
                tileCacheQueue.sync { tileCache[key] = img }
                return img
            }
        } catch {}

        return fallbackTexture()
    }

    private static func fallbackTexture() -> NSImage {
        let size = CGSize(width: 256, height: 256)
        let img = NSImage(size: size)
        img.lockFocus()
        guard let ctx = NSGraphicsContext.current?.cgContext else {
            img.unlockFocus()
            return img
        }
        ctx.setFillColor(NSColor(white: 0.55, alpha: 1.0).cgColor)
        ctx.fill(CGRect(origin: .zero, size: size))
        ctx.setFillColor(NSColor(white: 0.15, alpha: 1.0).cgColor)
        let windowW: CGFloat = 20
        let windowH: CGFloat = 28
        var y: CGFloat = 16
        while y < size.height - windowH {
            var x: CGFloat = 16
            while x < size.width - windowW {
                ctx.fill(CGRect(x: x, y: y, width: windowW, height: windowH))
                x += windowW + 10
            }
            y += windowH + 12
        }
        img.unlockFocus()
        return img
    }

    private static func mapMaterial(for worldX: Float, worldZ: Float, width: Float, depth: Float, height: Float, satellite: Bool) async -> SCNMaterial {
        let mat = SCNMaterial()
        mat.lightingModel = .physicallyBased

        let n = pow(2.0, Double(17))
        let tileX = Int(floor((Double(worldX) / 256.0 + 0.5) * n))
        let tileY = Int(floor((0.5 - Double(worldZ) / 256.0) * n))
        let tile = await loadMapTile(x: tileX, y: tileY, z: 17, satellite: satellite)

        mat.diffuse.contents = tile
        mat.metalness.contents = 0.1
        mat.roughness.contents = 0.7

        return mat
    }

    // MARK: - Public

    static func buildScene(for summary: UsageSummary) -> SCNScene {
        let scene = SCNScene()
        scene.background.contents = NSColor(red: 0.04, green: 0.04, blue: 0.07, alpha: 1.0)

        setupLighting(in: scene)
        setupCamera(in: scene)

        if summary.isEmpty {
            addEmptyState(to: scene)
        } else {
            buildSFCity(in: scene, summary: summary)
        }

        return scene
    }

    // MARK: - Lighting (architectural, no emissive)

    private static func setupLighting(in scene: SCNScene) {
        let ambient = SCNLight()
        ambient.type = .ambient
        ambient.color = NSColor(white: 0.08, alpha: 1)
        ambient.intensity = 150
        let ambientNode = SCNNode(); ambientNode.light = ambient
        scene.rootNode.addChildNode(ambientNode)

        let key = SCNLight()
        key.type = .directional
        key.color = NSColor(white: 0.95, alpha: 1)
        key.intensity = 800
        key.castsShadow = true
        key.shadowRadius = 6
        key.shadowColor = NSColor(white: 0, alpha: 0.5)
        key.shadowMode = .deferred
        let keyNode = SCNNode(); keyNode.light = key
        keyNode.position = SCNVector3(15, 30, 20)
        keyNode.eulerAngles = SCNVector3(-Float.pi / 3, Float.pi / 4, 0)
        scene.rootNode.addChildNode(keyNode)

        let fill = SCNLight()
        fill.type = .directional
        fill.color = NSColor(red: 0.5, green: 0.55, blue: 0.7, alpha: 1)
        fill.intensity = 200
        let fillNode = SCNNode(); fillNode.light = fill
        fillNode.eulerAngles = SCNVector3(-Float.pi / 4, -Float.pi * 0.6, 0)
        scene.rootNode.addChildNode(fillNode)

        let bounce = SCNLight()
        bounce.type = .directional
        bounce.color = NSColor(white: 0.3, alpha: 1)
        bounce.intensity = 80
        let bounceNode = SCNNode(); bounceNode.light = bounce
        bounceNode.eulerAngles = SCNVector3(Float.pi / 2, 0, 0)
        scene.rootNode.addChildNode(bounceNode)
    }

    // MARK: - Camera (cinematic path, no orbit)

    private static func setupCamera(in scene: SCNScene) {
        let camera = SCNCamera()
        camera.fieldOfView = 65
        camera.zNear = 0.1
        camera.zFar = 1000
        camera.wantsHDR = false
        camera.motionBlurIntensity = 0.2
        camera.fStop = 2.8
        camera.focusDistance = 200

        let cameraNode = SCNNode()
        cameraNode.camera = camera

        // Position to view entire SF Peninsula from elevated angle
        // Peninsula spans ~296 x 265 scene units
        cameraNode.position = SCNVector3(0, CGFloat(SFCoordinateConverter.sceneHeight) * 1.2, CGFloat(SFCoordinateConverter.sceneWidth) * 0.8)
        cameraNode.eulerAngles = SCNVector3(-0.5, 0, 0)
        cameraNode.name = "mainCamera"
        scene.rootNode.addChildNode(cameraNode)

        // Simplified camera path for map-like view
        animateCameraPath(cameraNode)
    }

    private static func animateCameraPath(_ camera: SCNNode) {
        // Adjusted path to cover the full SF Peninsula
        let pathPositions: [SCNVector3] = [
            SCNVector3(0, CGFloat(SFCoordinateConverter.sceneHeight) * 1.2, CGFloat(SFCoordinateConverter.sceneWidth) * 0.8),
            SCNVector3(-CGFloat(SFCoordinateConverter.sceneWidth) * 0.4, CGFloat(SFCoordinateConverter.sceneHeight) * 0.8, CGFloat(SFCoordinateConverter.sceneWidth) * 0.6),
            SCNVector3(-CGFloat(SFCoordinateConverter.sceneWidth) * 0.2, CGFloat(SFCoordinateConverter.sceneHeight) * 0.5, CGFloat(SFCoordinateConverter.sceneWidth) * 0.3),
            SCNVector3(CGFloat(SFCoordinateConverter.sceneWidth) * 0.2, CGFloat(SFCoordinateConverter.sceneHeight) * 0.6, CGFloat(SFCoordinateConverter.sceneWidth) * 0.5),
            SCNVector3(CGFloat(SFCoordinateConverter.sceneWidth) * 0.4, CGFloat(SFCoordinateConverter.sceneHeight) * 0.9, CGFloat(SFCoordinateConverter.sceneWidth) * 0.7),
            SCNVector3(0, CGFloat(SFCoordinateConverter.sceneHeight) * 1.2, CGFloat(SFCoordinateConverter.sceneWidth) * 0.8)
        ]

        var sequence: [SCNAction] = []
        for (i, pos) in pathPositions.enumerated() {
            let move = SCNAction.move(to: pos, duration: 12.0)
            move.timingMode = .easeInEaseOut
            sequence.append(move)
            if i < pathPositions.count - 1 {
                let wait = SCNAction.wait(duration: 2.0)
                sequence.append(wait)
            }
        }

        let fullPath = SCNAction.sequence(sequence)
        camera.runAction(SCNAction.repeatForever(fullPath))
    }

    // MARK: - SF City Builder

    private static func buildSFCity(in scene: SCNScene, summary: UsageSummary) {
        let city = SCNNode()
        city.name = "sfCity"
        scene.rootNode.addChildNode(city)

        addCityGround(to: city)
        addCityInfrastructure(to: city)

        // Add landmark buildings
        addLandmarkBuildings(to: city, summary: summary)

        // Add central spire
        addCentralSpire(to: city, summary: summary)

        // Add particle streams between landmarks
        addInterLandmarkStreams(to: city, summary: summary)

        // Add fallback background buildings (procedural SF-style)
        addFallbackBuildings(to: city, summary: summary)

        // Add animated cars on streets
        addAnimatedCars(to: city)
    }

    // MARK: - City Ground

    private static func addCityGround(to city: SCNNode) {
        let ground = SCNFloor()
        ground.reflectivity = 0.2
        ground.reflectionFalloffEnd = 40

        let groundMat = SCNMaterial()
        groundMat.diffuse.contents = SFCoordinateConverter.createSFPeninsulaGroundTexture()
        groundMat.diffuse.wrapS = .clamp
        groundMat.diffuse.wrapT = .clamp
        groundMat.metalness.contents = 0.0
        groundMat.roughness.contents = 0.95
        groundMat.lightingModel = .physicallyBased
        ground.materials = [groundMat]

        let groundNode = SCNNode(geometry: ground)
        // Scale to match SF Peninsula dimensions in scene units
        let groundWidth = CGFloat(SFCoordinateConverter.sceneWidth)
        let groundHeight = CGFloat(SFCoordinateConverter.sceneHeight)
        groundNode.scale = SCNVector3(groundWidth, 1, groundHeight)
        groundNode.position = SCNVector3(0, 0, 0)
        city.addChildNode(groundNode)

        addCityBlocks(to: city)
        addBayWater(to: city)
    }

    // MARK: - Street Grid Texture

    private static func createStreetGridTexture() -> NSImage {
        let size = CGSize(width: 512, height: 512)
        let nsImage = NSImage(size: size)
        nsImage.lockFocus()

        guard let context = NSGraphicsContext.current?.cgContext else {
            nsImage.unlockFocus()
            return nsImage
        }

        // Dark asphalt base
        context.setFillColor(NSColor(white: 0.12, alpha: 1.0).cgColor)
        context.fill(CGRect(origin: .zero, size: size))

        // Street grid lines
        context.setStrokeColor(NSColor(white: 0.18, alpha: 1.0).cgColor)
        context.setLineWidth(24.0)
        let blockSize: CGFloat = 64
        for i in 0..<9 {
            let pos = CGFloat(i) * blockSize
            // Vertical streets
            context.move(to: CGPoint(x: pos, y: 0))
            context.addLine(to: CGPoint(x: pos, y: 512))
            // Horizontal streets
            context.move(to: CGPoint(x: 0, y: pos))
            context.addLine(to: CGPoint(x: 512, y: pos))
        }
        context.strokePath()

        // Lane markings on streets
        context.setStrokeColor(NSColor(white: 0.35, alpha: 0.5).cgColor)
        context.setLineWidth(1.5)
        context.setLineDash(phase: 0, lengths: [8, 12])
        for i in 1..<9 {
            let pos = CGFloat(i) * blockSize
            context.move(to: CGPoint(x: pos, y: 0))
            context.addLine(to: CGPoint(x: pos, y: 512))
            context.move(to: CGPoint(x: 0, y: pos))
            context.addLine(to: CGPoint(x: 512, y: pos))
        }
        context.strokePath()

        // Intersection boxes (slightly lighter)
        context.setFillColor(NSColor(white: 0.15, alpha: 1.0).cgColor)
        context.setLineDash(phase: 0, lengths: [])
        for i in 0..<8 {
            for j in 0..<8 {
                let rect = CGRect(x: CGFloat(i) * blockSize + 2, y: CGFloat(j) * blockSize + 2, width: blockSize - 4, height: blockSize - 4)
                context.stroke(rect, width: 1.0)
            }
        }

        nsImage.unlockFocus()
        return nsImage
    }

    // MARK: - City Blocks

    private static func addCityBlocks(to city: SCNNode) {
        let blockMat = SCNMaterial()
        blockMat.diffuse.contents = NSColor(white: 0.08, alpha: 1.0)
        blockMat.metalness.contents = 0.0
        blockMat.roughness.contents = 0.9
        blockMat.lightingModel = .physicallyBased

        let blockSize: Float = 12
        let streetWidth: Float = 8
        let blockSpacing = blockSize + streetWidth
        var blockX: Float = -120.0
        while blockX < 120.0 {
            var blockZ: Float = -120.0
            while blockZ < 120.0 {
                // Skip areas near landmarks
                let positions = HeroLandmarkBuilder.landmarkPositions()
                var skip = false
                for (_, pos) in positions {
                    let dx = blockX - pos.x
                    let dz = blockZ - pos.z
                    let distSq = dx*dx + dz*dz
                    if distSq < 400 { skip = true; break }
                }
                if !skip {
                    let block = SCNBox(width: CGFloat(blockSize), height: 0.02, length: CGFloat(blockSize), chamferRadius: 0.02)
                    block.materials = [blockMat]
                    let blockNode = SCNNode(geometry: block)
                    blockNode.position = SCNVector3(CGFloat(blockX + blockSize/2), 0.01, CGFloat(blockZ + blockSize/2))
                    city.addChildNode(blockNode)
                }
                blockZ += blockSpacing
            }
            blockX += blockSpacing
        }
    }

    // MARK: - SF Bay Water

    private static func addBayWater(to city: SCNNode) {
        let waterMat = SCNMaterial()
        waterMat.diffuse.contents = NSColor(red: 0.02, green: 0.06, blue: 0.12, alpha: 0.9)
        waterMat.metalness.contents = 0.1
        waterMat.roughness.contents = 0.1
        waterMat.lightingModel = .physicallyBased
        waterMat.transparency = 0.6

        // East edge water
        let waterE = SCNBox(width: 40, height: 0.15, length: 300, chamferRadius: 0)
        waterE.materials = [waterMat]
        let waterENode = SCNNode(geometry: waterE)
        waterENode.position = SCNVector3(180, -0.05, 0)
        city.addChildNode(waterENode)

        // South edge water
        let waterS = SCNBox(width: 400, height: 0.15, length: 40, chamferRadius: 0)
        waterS.materials = [waterMat]
        let waterSNode = SCNNode(geometry: waterS)
        waterSNode.position = SCNVector3(0, -0.05, -180)
        city.addChildNode(waterSNode)
    }

    private static func addCityInfrastructure(to city: SCNNode) {
        // Street grid
        let streetMat = SCNMaterial()
        streetMat.diffuse.contents = NSColor(white: 0.10, alpha: 1.0)
        streetMat.metalness.contents = 0.0
        streetMat.roughness.contents = 0.95
        streetMat.lightingModel = .physicallyBased

        for i in 0..<5 {
            let angle = Float.pi / 4 + Float(i) * Float.pi / 8
            let street = SCNBox(width: 0.2, height: 0.02, length: 50, chamferRadius: 0)
            street.materials = [streetMat]
            let streetNode = SCNNode(geometry: street)
            streetNode.position = SCNVector3(0, 0.01, 0)
            streetNode.eulerAngles.y = CGFloat(angle)
            city.addChildNode(streetNode)
        }

        // District base platforms
        let positions = HeroLandmarkBuilder.landmarkPositions()
        for (_, pos) in positions {
            let platform = SCNBox(width: 8, height: 0.15, length: 8, chamferRadius: 0.05)
            let platformMat = SCNMaterial()
            platformMat.diffuse.contents = NSColor(red: 0.06, green: 0.06, blue: 0.08, alpha: 1.0)
            platformMat.metalness.contents = 0.2
            platformMat.roughness.contents = 0.8
            platformMat.lightingModel = .physicallyBased
            platform.materials = [platformMat]
            let platformNode = SCNNode(geometry: platform)
            platformNode.position = SCNVector3(CGFloat(pos.x), 0.075, CGFloat(pos.z))
            city.addChildNode(platformNode)
        }
    }

    // MARK: - OSM Background Buildings

    private static func addOSMBuildings(to city: SCNNode, from buildings: [SFDataLoader.BuildingData]) {
        let cityGroup = SCNNode()
        cityGroup.name = "osmBuildings"
        city.addChildNode(cityGroup)

        let materialCache: [String: SCNMaterial] = [
            "commercial": createBuildingMaterial(type: "commercial"),
            "residential": createBuildingMaterial(type: "residential"),
            "yes": createBuildingMaterial(type: "default"),
            "default": createBuildingMaterial(type: "default")
        ]

        var addedCount = 0
        for building in buildings.prefix(250) {
            let centroid = SFDataLoader.centroid(of: building.coordinates)
            let bbox = SFDataLoader.boundingBox(of: building.coordinates)

            let width = max(bbox.width, 1.5)
            let length = max(bbox.length, 1.5)
            let height = building.height

            let box = SCNBox(width: CGFloat(width), height: CGFloat(height), length: CGFloat(length), chamferRadius: 0.04)

            let key = building.buildingType ?? "default"
            let material = materialCache[key] ?? materialCache["default"]!
            box.materials = [material]

            let node = SCNNode(geometry: box)
            node.position = SCNVector3(CGFloat(centroid.x), CGFloat(height / 2), CGFloat(centroid.z))
            cityGroup.addChildNode(node)

            addedCount += 1
            if addedCount >= 250 { break }
        }
    }

    private static func createBuildingMaterial(type: String) -> SCNMaterial {
        let mat = SCNMaterial()
        mat.lightingModel = .physicallyBased

        switch type {
        case "commercial", "brick":
            mat.diffuse.contents = createBrickTexture()
            mat.metalness.contents = 0.0
            mat.roughness.contents = 0.85
        case "residential":
            mat.diffuse.contents = NSColor(white: 0.65, alpha: 1.0)
            mat.metalness.contents = 0.0
            mat.roughness.contents = 0.8
        case "concrete":
            mat.diffuse.contents = createConcreteTexture()
            mat.metalness.contents = 0.0
            mat.roughness.contents = 0.92
        case "glass":
            mat.diffuse.contents = createGlassTexture()
            mat.metalness.contents = 0.85
            mat.roughness.contents = 0.05
            mat.transparency = 0.2
        case "stone":
            mat.diffuse.contents = createStoneTexture()
            mat.metalness.contents = 0.05
            mat.roughness.contents = 0.7
        default:
            mat.diffuse.contents = NSColor(white: 0.50, alpha: 1.0)
            mat.metalness.contents = 0.1
            mat.roughness.contents = 0.75
        }

        return mat
    }

    // MARK: - Procedural Textures

    private static func createBrickTexture() -> NSImage {
        let size = CGSize(width: 256, height: 256)
        let nsImage = NSImage(size: size)
        nsImage.lockFocus()

        guard let context = NSGraphicsContext.current?.cgContext else {
            nsImage.unlockFocus()
            return nsImage
        }

        // Brick base
        context.setFillColor(NSColor(red: 0.52, green: 0.32, blue: 0.22, alpha: 1.0).cgColor)
        context.fill(CGRect(origin: .zero, size: size))

        // Brick rows with mortar
        let brickH: CGFloat = 14
        let brickW: CGFloat = 32
        let mortarW: CGFloat = 2

        context.setFillColor(NSColor(red: 0.18, green: 0.15, blue: 0.12, alpha: 1.0).cgColor)

        var row = 0
        var y: CGFloat = 0
        while y < size.height {
            let offset = (row % 2 == 0) ? 0 : brickW / 2
            var x: CGFloat = -offset
            while x < size.width + brickW {
                context.fill(CGRect(x: x, y: y, width: brickW, height: mortarW))
                context.fill(CGRect(x: x, y: y, width: mortarW, height: brickH))
                x += brickW + mortarW
            }
            y += brickH + mortarW
            row += 1
        }

        // Subtle color variation per brick
        context.setFillColor(NSColor(red: 0.48, green: 0.29, blue: 0.19, alpha: 0.3).cgColor)
        for bx in stride(from: 0, to: size.width, by: brickW + mortarW) {
            for by in stride(from: 0, to: size.height, by: brickH + mortarW) {
                context.fill(CGRect(x: bx + 1, y: by + 1, width: brickW - 2, height: brickH - 2))
            }
        }

        nsImage.unlockFocus()
        return nsImage
    }

    private static func createConcreteTexture() -> NSImage {
        let size = CGSize(width: 256, height: 256)
        let nsImage = NSImage(size: size)
        nsImage.lockFocus()

        guard let context = NSGraphicsContext.current?.cgContext else {
            nsImage.unlockFocus()
            return nsImage
        }

        // Base concrete
        context.setFillColor(NSColor(white: 0.50, alpha: 1.0).cgColor)
        context.fill(CGRect(origin: .zero, size: size))

        // Horizontal form lines
        context.setStrokeColor(NSColor(white: 0.42, alpha: 1.0).cgColor)
        context.setLineWidth(1.0)
        for y in stride(from: 0, to: size.height, by: 24) {
            context.move(to: CGPoint(x: 0, y: y))
            context.addLine(to: CGPoint(x: size.width, y: y))
        }
        context.strokePath()

        // Vertical joints
        context.setStrokeColor(NSColor(white: 0.45, alpha: 0.6).cgColor)
        for x in stride(from: 0, to: size.width, by: 64) {
            context.move(to: CGPoint(x: x, y: 0))
            context.addLine(to: CGPoint(x: x, y: size.height))
        }
        context.strokePath()

        // Noise/grain
        context.setFillColor(NSColor(white: 0.48, alpha: 0.15).cgColor)
        for _ in 0..<800 {
            let px = CGFloat.random(in: 0..<size.width)
            let py = CGFloat.random(in: 0..<size.height)
            let ps = CGFloat.random(in: 1...3)
            context.fill(CGRect(x: px, y: py, width: ps, height: ps))
        }

        nsImage.unlockFocus()
        return nsImage
    }

    private static func createGlassTexture() -> NSImage {
        let size = CGSize(width: 256, height: 256)
        let nsImage = NSImage(size: size)
        nsImage.lockFocus()

        guard let context = NSGraphicsContext.current?.cgContext else {
            nsImage.unlockFocus()
            return nsImage
        }

        // Blue-gray glass base
        context.setFillColor(NSColor(red: 0.55, green: 0.65, blue: 0.75, alpha: 0.85).cgColor)
        context.fill(CGRect(origin: .zero, size: size))

        // Vertical mullions (window frames)
        context.setStrokeColor(NSColor(white: 0.25, alpha: 0.8).cgColor)
        context.setLineWidth(2.0)
        for x in stride(from: 0, to: size.width, by: 32) {
            context.move(to: CGPoint(x: x, y: 0))
            context.addLine(to: CGPoint(x: x, y: size.height))
        }
        context.strokePath()

        // Horizontal mullions
        for y in stride(from: 0, to: size.height, by: 48) {
            context.move(to: CGPoint(x: 0, y: y))
            context.addLine(to: CGPoint(x: size.width, y: y))
        }
        context.strokePath()

        // Reflection highlight
        context.setFillColor(NSColor(white: 0.95, alpha: 0.2).cgColor)
        context.fill(CGRect(x: 8, y: size.height - 40, width: 60, height: 30))

        nsImage.unlockFocus()
        return nsImage
    }

    private static func createStoneTexture() -> NSImage {
        let size = CGSize(width: 256, height: 256)
        let nsImage = NSImage(size: size)
        nsImage.lockFocus()

        guard let context = NSGraphicsContext.current?.cgContext else {
            nsImage.unlockFocus()
            return nsImage
        }

        // Limestone base
        context.setFillColor(NSColor(red: 0.58, green: 0.55, blue: 0.50, alpha: 1.0).cgColor)
        context.fill(CGRect(origin: .zero, size: size))

        // Stone block pattern
        context.setStrokeColor(NSColor(white: 0.45, alpha: 1.0).cgColor)
        context.setLineWidth(1.5)

        let blockH: CGFloat = 20
        var y: CGFloat = 0
        var row = 0
        while y < size.height {
            context.move(to: CGPoint(x: 0, y: y))
            context.addLine(to: CGPoint(x: size.width, y: y))
            var x: CGFloat = (row % 2 == 0) ? 0 : -30
            while x < size.width + 60 {
                context.move(to: CGPoint(x: x, y: y))
                context.addLine(to: CGPoint(x: x, y: y + blockH))
                x += 60
            }
            y += blockH
            row += 1
        }
        context.strokePath()

        // Subtle weathering
        context.setFillColor(NSColor(white: 0.52, alpha: 0.2).cgColor)
        for _ in 0..<400 {
            let px = CGFloat.random(in: 0..<size.width)
            let py = CGFloat.random(in: 0..<size.height)
            let ps = CGFloat.random(in: 1...4)
            context.fill(CGRect(x: px, y: py, width: ps, height: ps))
        }

        nsImage.unlockFocus()
        return nsImage
    }

    private static func addFallbackBuildings(to city: SCNNode, summary: UsageSummary) {
        let fallbackGroup = SCNNode()
        fallbackGroup.name = "fallbackBuildings"
        city.addChildNode(fallbackGroup)

        let positions = HeroLandmarkBuilder.landmarkPositions()

        let blockSize: Float = 14
        let streetWidth: Float = 7
        let blockSpacing = blockSize + streetWidth

        var buildingTypes: [(type: String, minH: Float, maxH: Float, mat: SCNMaterial)] = [
            ("brick", 8, 25, createBuildingMaterial(type: "commercial")),
            ("concrete", 12, 45, createBuildingMaterial(type: "concrete")),
            ("glass", 20, 65, createBuildingMaterial(type: "glass")),
            ("residential", 5, 15, createBuildingMaterial(type: "residential")),
            ("stone", 10, 30, createBuildingMaterial(type: "stone"))
        ]

        var blockX: Float = -110.0
        while blockX < 110.0 {
            var blockZ: Float = -110.0
            while blockZ < 110.0 {
                var skip = false
                for (_, pos) in positions {
                    let dx = blockX - pos.x
                    let dz = blockZ - pos.z
                    let distSq = dx*dx + dz*dz
                    if distSq < 484 { skip = true; break }
                }
                if !skip {
                    let buildingsInBlock = Int.random(in: 3...6)
                    for b in 0..<buildingsInBlock {
                        let bx = blockX + Float.random(in: 1...blockSize - 2)
                        let bz = blockZ + Float.random(in: 1...blockSize - 2)

                        let typeIdx = Int.random(in: 0..<buildingTypes.count)
                        let typeInfo = buildingTypes[typeIdx]
                        let height = Float.random(in: typeInfo.minH...typeInfo.maxH)
                        let width = Float.random(in: 2...5)
                        let depth = Float.random(in: 2...4.5)

                        let box = SCNBox(width: CGFloat(width), height: CGFloat(height), length: CGFloat(depth), chamferRadius: 0.04)
                        box.materials = [typeInfo.mat]

                        let node = SCNNode(geometry: box)
                        node.position = SCNVector3(CGFloat(bx), CGFloat(height / 2), CGFloat(bz))
                        fallbackGroup.addChildNode(node)
                    }
                }
                blockZ += blockSpacing
            }
            blockX += blockSpacing
        }
    }

    // MARK: - Landmark Buildings

    private static func addLandmarkBuildings(to city: SCNNode, summary: UsageSummary) {
        let landmarks = SCNNode()
        landmarks.name = "landmarks"
        city.addChildNode(landmarks)

        let positions = HeroLandmarkBuilder.landmarkPositions()

        // Extract per-provider token counts
        let openAITokens = summary.providers.first(where: { $0.provider.lowercased() == "openai" })?.totalTokens ?? 0
        let anthropicTokens = summary.providers.first(where: { $0.provider.lowercased() == "anthropic" })?.totalTokens ?? 0
        let googleTokens = summary.providers.first(where: { $0.provider.lowercased() == "google" })?.totalTokens ?? 0

        // OpenAI — Pioneer Building (historic Italianate)
        let openAINode = SCNNode()
        openAINode.name = "OpenAI"
        HeroLandmarkBuilder.buildOpenAILandmark(onto: openAINode, tokens: openAITokens, providers: summary.providers)
        if let pos = positions["OpenAI"] {
            openAINode.position = SCNVector3(CGFloat(pos.x), 0, CGFloat(pos.z))
        }
        landmarks.addChildNode(openAINode)
        addBreathingAnimation(to: openAINode, speedMultiplier: breathingSpeed(for: openAITokens))
        addCompanySign(to: openAINode, company: "OPENAI", color: NSColor(red: 0.77, green: 0.36, blue: 0.15, alpha: 1.0), spireHeight: 70 * HeroLandmarkBuilder.heightMultiplier(for: openAITokens))

        // Anthropic — Ando concrete tower
        let anthropicNode = SCNNode()
        anthropicNode.name = "Anthropic"
        HeroLandmarkBuilder.buildAnthropicLandmark(onto: anthropicNode, tokens: anthropicTokens, providers: summary.providers)
        if let pos = positions["Anthropic"] {
            anthropicNode.position = SCNVector3(CGFloat(pos.x), 0, CGFloat(pos.z))
        }
        landmarks.addChildNode(anthropicNode)
        addBreathingAnimation(to: anthropicNode, speedMultiplier: breathingSpeed(for: anthropicTokens))
        addPoolRipple(to: anthropicNode)
        addCompanySign(to: anthropicNode, company: "ANTHROPIC", color: NSColor(red: 0.35, green: 0.38, blue: 0.44, alpha: 1.0), spireHeight: 92 * HeroLandmarkBuilder.heightMultiplier(for: anthropicTokens))

        // Google — Foster glass tower
        let googleNode = SCNNode()
        googleNode.name = "Google"
        HeroLandmarkBuilder.buildGoogleLandmark(onto: googleNode, tokens: googleTokens, providers: summary.providers)
        if let pos = positions["Google"] {
            googleNode.position = SCNVector3(CGFloat(pos.x), 0, CGFloat(pos.z))
        }
        landmarks.addChildNode(googleNode)
        addWorkingConveyors(to: googleNode)
        addCompanySign(to: googleNode, company: "GOOGLE", color: NSColor(red: 0.26, green: 0.52, blue: 0.96, alpha: 1.0), spireHeight: 104 * HeroLandmarkBuilder.heightMultiplier(for: googleTokens))
    }

    // MARK: - Token-Based Animation Helpers

    /// Returns a breathing speed multiplier based on token count.
    /// Higher tokens = faster breathing (more activity).
    private static func breathingSpeed(for tokens: Int) -> Float {
        guard tokens > 0 else { return 1.0 }
        let base = Float(tokens) / 50000.0
        return max(0.5, min(2.0, 1.0 + log10(base + 1.0) * 0.3))
    }

    // MARK: - Company Signage

    private static func addCompanySign(to node: SCNNode, company: String, color: NSColor, spireHeight: Float) {
        // 3D floating text sign
        let signText = SCNText(string: company, extrusionDepth: 0.12)
        signText.font = NSFont.systemFont(ofSize: 3.5, weight: .bold)
        signText.flatness = 0.08
        signText.chamferRadius = 0.02

        let signMat = SCNMaterial()
        signMat.diffuse.contents = color
        signMat.metalness.contents = 0.25
        signMat.roughness.contents = 0.5
        signMat.lightingModel = .physicallyBased
        signText.materials = [signMat]

        let signNode = SCNNode(geometry: signText)
        signNode.position = SCNVector3(-2.5, spireHeight + 4, 0)
        signNode.scale = SCNVector3(0.5, 0.5, 0.5)

        // Billboard constraint — always faces camera on Y axis
        let billboard = SCNBillboardConstraint()
        billboard.freeAxes = [.Y]
        signNode.constraints = [billboard]

        node.addChildNode(signNode)

        // Glowing base plate beneath sign (architectural, not emissive)
        let plate = SCNBox(width: 7, height: 0.08, length: 2.0, chamferRadius: 0.04)
        let plateMat = SCNMaterial()
        plateMat.diffuse.contents = color.withAlphaComponent(0.55)
        plateMat.metalness.contents = 0.3
        plateMat.roughness.contents = 0.6
        plateMat.lightingModel = .physicallyBased
        plate.materials = [plateMat]
        let plateNode = SCNNode(geometry: plate)
        plateNode.position = SCNVector3(0, spireHeight + 0.04, 0)
        node.addChildNode(plateNode)

        // Vertical support column from building to plate
        let col = SCNBox(width: 0.1, height: 4, length: 0.1, chamferRadius: 0.02)
        col.materials = [plateMat]
        let colNode = SCNNode(geometry: col)
        colNode.position = SCNVector3(0, spireHeight + 2, 0)
        node.addChildNode(colNode)
    }

    // MARK: - Central Spire

    private static func addCentralSpire(to city: SCNNode, summary: UsageSummary) {
        let spireNode = SCNNode()
        spireNode.name = "centralSpire"
        HeroLandmarkBuilder.buildCentralSpire(onto: spireNode, tokens: summary.totalTokens)
        spireNode.position = SCNVector3(0, 0, 0)
        city.addChildNode(spireNode)

        // Rising particles from spire
        let stream = SCNParticleSystem()
        let rate = CGFloat(Float(summary.totalTokens) / 100000.0 * 15.0)
        stream.birthRate = max(3, min(rate, 25))
        stream.particleLifeSpan = 3.5
        stream.particleSize = 0.06
        stream.emittingDirection = SCNVector3(0, 1, 0)
        stream.emissionDuration = .infinity
        stream.blendMode = .additive
        stream.particleColor = NSColor(white: 0.6, alpha: 0.4)
        stream.particleColorVariation = SCNVector4(0.05, 0.05, 0.05, 0)
        stream.acceleration = SCNVector3(0, 0.05, 0)

        let emitter = SCNNode()
        emitter.addParticleSystem(stream)
        emitter.position = SCNVector3(0, 0.5, 0)
        spireNode.addChildNode(emitter)
    }

    // MARK: - Inter-Landmark Particle Streams

    private static func addInterLandmarkStreams(to city: SCNNode, summary: UsageSummary) {
        let positions = HeroLandmarkBuilder.landmarkPositions()
        let providers = ["OpenAI", "Anthropic", "Google"]

        // Per-provider token counts for particle rate scaling
        let providerTokens: [String: Int] = [
            "OpenAI": summary.providers.first(where: { $0.provider.lowercased() == "openai" })?.totalTokens ?? 0,
            "Anthropic": summary.providers.first(where: { $0.provider.lowercased() == "anthropic" })?.totalTokens ?? 0,
            "Google": summary.providers.first(where: { $0.provider.lowercased() == "google" })?.totalTokens ?? 0
        ]

        for i in 0..<providers.count {
            for j in (i + 1)..<providers.count {
                guard let posA = positions[providers[i]],
                      let posB = positions[providers[j]] else { continue }

                // Use average of the two providers' tokens for this stream's rate
                let tokensA = providerTokens[providers[i]] ?? 0
                let tokensB = providerTokens[providers[j]] ?? 0
                let streamTokens = (tokensA + tokensB) / 2

                let stream = SCNParticleSystem()
                let rate = CGFloat(Float(streamTokens) / 50000.0 * 15.0)
                stream.birthRate = max(2, min(rate, 18))
                stream.particleLifeSpan = 4.0
                stream.particleSize = 0.045
                stream.emittingDirection = SCNVector3(0, 0.15, -1)
                stream.emissionDuration = .infinity
                stream.blendMode = .additive
                stream.particleColor = NSColor(white: 0.65, alpha: 0.35)
                stream.particleColorVariation = SCNVector4(0.08, 0.08, 0.08, 0)
                stream.acceleration = SCNVector3(0, 0.08, 0)

                let emitterA = SCNNode()
                emitterA.addParticleSystem(stream)
                emitterA.position = SCNVector3(CGFloat(posA.x), 3.0, CGFloat(posA.z))
                city.addChildNode(emitterA)

                let streamB = SCNParticleSystem()
                streamB.birthRate = stream.birthRate * 0.7
                streamB.particleLifeSpan = 4.0
                streamB.particleSize = 0.04
                streamB.emittingDirection = SCNVector3(0, 0.15, -1)
                streamB.emissionDuration = .infinity
                streamB.blendMode = .additive
                streamB.particleColor = NSColor(white: 0.6, alpha: 0.3)
                streamB.particleColorVariation = SCNVector4(0.08, 0.08, 0.08, 0)
                streamB.acceleration = SCNVector3(0, 0.08, 0)

                let emitterB = SCNNode()
                emitterB.addParticleSystem(streamB)
                emitterB.position = SCNVector3(CGFloat(posB.x), 3.0, CGFloat(posB.z))
                city.addChildNode(emitterB)
            }
        }
    }

    // MARK: - Animations

    private static func addBreathingAnimation(to node: SCNNode, speedMultiplier: Float = 1.0) {
        let baseDuration: Double = 2.5
        let adjustedDuration = Double(1.0 / speedMultiplier) * baseDuration

        for child in node.childNodes {
            guard child.geometry != nil else { continue }
            let breatheIn = SCNAction.scale(to: 1.012, duration: adjustedDuration)
            breatheIn.timingMode = .easeInEaseOut
            let breatheOut = SCNAction.scale(to: 1.0, duration: adjustedDuration)
            breatheOut.timingMode = .easeInEaseOut
            let breathe = SCNAction.sequence([breatheIn, breatheOut])
            child.runAction(SCNAction.repeatForever(breathe))
        }
    }

    private static func addPoolRipple(to node: SCNNode) {
        for child in node.childNodes {
            if child.geometry is SCNFloor {
                let ripple = SCNAction.sequence([
                    SCNAction.scale(to: 1.03, duration: 2.0),
                    SCNAction.scale(to: 1.0, duration: 2.0)
                ])
                child.runAction(SCNAction.repeatForever(ripple))
            }
        }
    }

    private static func addWorkingConveyors(to node: SCNNode) {
        for child in node.childNodes {
            if let box = child.geometry as? SCNBox {
                let w = box.width
                let h = box.height
                if w > 2.0 && h < 0.15 && h > 0.05 {
                    let moveRight = SCNAction.moveBy(x: 0.5, y: 0, z: 0, duration: 1.5)
                    let moveLeft = SCNAction.moveBy(x: -0.5, y: 0, z: 0, duration: 1.5)
                    moveRight.timingMode = .linear
                    moveLeft.timingMode = .linear
                    let cycle = SCNAction.sequence([moveRight, moveLeft])
                    child.runAction(SCNAction.repeatForever(cycle))
                }
            }
        }
    }

    // MARK: - Empty State

    private static func addEmptyState(to scene: SCNScene) {
        let block = SCNBox(width: 3.0, height: 3.0, length: 3.0, chamferRadius: 0.25)
        let mat = SCNMaterial()
        mat.diffuse.contents = NSColor(white: 0.72, alpha: 1.0)
        mat.metalness.contents = 0.0
        mat.roughness.contents = 0.85
        mat.lightingModel = .physicallyBased
        block.materials = [mat]
        let blockNode = SCNNode(geometry: block)
        blockNode.position = SCNVector3(0, 1.5, 0)
        blockNode.runAction(SCNAction.repeatForever(SCNAction.rotateBy(x: 0.2, y: 1, z: 0.1, duration: 5)))
        scene.rootNode.addChildNode(blockNode)

        let slit = SCNBox(width: 0.08, height: 3.0, length: 0.08, chamferRadius: 0.02)
        let slitMat = SCNMaterial()
        slitMat.diffuse.contents = NSColor(white: 0.05, alpha: 1.0)
        slitMat.metalness.contents = 0.0
        slitMat.roughness.contents = 1.0
        slitMat.lightingModel = .physicallyBased
        slit.materials = [slitMat]
        let slitNode = SCNNode(geometry: slit)
        slitNode.position = SCNVector3(0.6, 1.5, 0.6)
        blockNode.addChildNode(slitNode)
    }

    // MARK: - Animated Cars on Streets

    private static func addAnimatedCars(to city: SCNNode) {
        let carGroup = SCNNode()
        carGroup.name = "cars"
        city.addChildNode(carGroup)

        // Street paths (representing major SF streets)
        let streetPaths: [(start: SCNVector3, end: SCNVector3, color: NSColor)] = [
            // North-south streets
            (SCNVector3(-80, 0.15, -50), SCNVector3(-80, 0.15, 50), NSColor(red: 0.9, green: 0.9, blue: 0.9, alpha: 1.0)),
            (SCNVector3(-40, 0.15, -50), SCNVector3(-40, 0.15, 50), NSColor(white: 0.85, alpha: 1.0)),
            (SCNVector3(0, 0.15, -50), SCNVector3(0, 0.15, 50), NSColor(white: 0.9, alpha: 1.0)),
            (SCNVector3(40, 0.15, -50), SCNVector3(40, 0.15, 50), NSColor(white: 0.85, alpha: 1.0)),
            (SCNVector3(80, 0.15, -50), SCNVector3(80, 0.15, 50), NSColor.white),
            // East-west streets
            (SCNVector3(-80, 0.15, -30), SCNVector3(80, 0.15, -30), NSColor.white),
            (SCNVector3(-80, 0.15, 0), SCNVector3(80, 0.15, 0), NSColor(white: 0.9, alpha: 1.0)),
            (SCNVector3(-80, 0.15, 30), SCNVector3(80, 0.15, 30), NSColor.white),
            (SCNVector3(-80, 0.15, 60), SCNVector3(80, 0.15, 60), NSColor(white: 0.85, alpha: 1.0)),
        ]

        for (idx, path) in streetPaths.enumerated() {
            // Create 2-3 cars per street
            let carCount = 2 + (idx % 2)
            for carIdx in 0..<carCount {
                let car = createCar(color: path.color)
                let startOffset = Float(carIdx) * 20.0 + Float.random(in: 0...10)
                let t = CGFloat(startOffset / 100.0)

                // Position along path
                let x = CGFloat(path.start.x) + CGFloat(path.end.x - path.start.x) * t
                let z = CGFloat(path.start.z) + CGFloat(path.end.z - path.start.z) * t
                car.position = SCNVector3(x, 0.15, z)

                // Face direction of travel
                if abs(path.end.x - path.start.x) > abs(path.end.z - path.start.z) {
                    car.eulerAngles.y = (path.end.x > path.start.x) ? 0 : CGFloat.pi
                } else {
                    car.eulerAngles.y = (path.end.z > path.start.z) ? CGFloat.pi / 2 : -CGFloat.pi / 2
                }

                carGroup.addChildNode(car)

                // Animate along path
                animateCar(car, path: path, startOffset: startOffset, reverse: carIdx % 2 == 1)
            }
        }
    }

    private static func createCar(color: NSColor) -> SCNNode {
        let carNode = SCNNode()

        // Car body
        let body = SCNBox(width: 0.8, height: 0.25, length: 1.4, chamferRadius: 0.1)
        let bodyMat = SCNMaterial()
        bodyMat.diffuse.contents = color
        bodyMat.metalness.contents = 0.6
        bodyMat.roughness.contents = 0.4
        bodyMat.lightingModel = .physicallyBased
        body.materials = [bodyMat]
        let bodyNode = SCNNode(geometry: body)
        bodyNode.position = SCNVector3(0, 0.125, 0)
        carNode.addChildNode(bodyNode)

        // Car roof/cabin
        let roof = SCNBox(width: 0.6, height: 0.2, length: 0.7, chamferRadius: 0.05)
        let roofMat = SCNMaterial()
        roofMat.diffuse.contents = NSColor(white: 0.2, alpha: 0.8)
        roofMat.metalness.contents = 0.3
        roofMat.roughness.contents = 0.5
        roofMat.lightingModel = .physicallyBased
        roof.materials = [roofMat]
        let roofNode = SCNNode(geometry: roof)
        roofNode.position = SCNVector3(0, 0.35, -0.1)
        carNode.addChildNode(roofNode)

        // Headlights (emissive, small)
        let headlightMat = SCNMaterial()
        headlightMat.diffuse.contents = NSColor(white: 0.95, alpha: 1.0)
        headlightMat.emission.contents = NSColor(white: 0.8, alpha: 0.6)

        let hl1 = SCNBox(width: 0.1, height: 0.08, length: 0.05, chamferRadius: 0.02)
        hl1.materials = [headlightMat]
        let hl1Node = SCNNode(geometry: hl1)
        hl1Node.position = SCNVector3(-0.25, 0.15, 0.7)
        carNode.addChildNode(hl1Node)

        let hl2 = SCNBox(width: 0.1, height: 0.08, length: 0.05, chamferRadius: 0.02)
        hl2.materials = [headlightMat]
        let hl2Node = SCNNode(geometry: hl2)
        hl2Node.position = SCNVector3(0.25, 0.15, 0.7)
        carNode.addChildNode(hl2Node)

        // Taillights
        let tailMat = SCNMaterial()
        tailMat.diffuse.contents = NSColor(red: 0.8, green: 0.1, blue: 0.1, alpha: 1.0)
        tailMat.emission.contents = NSColor(red: 0.6, green: 0.05, blue: 0.05, alpha: 0.4)

        let tl1 = SCNBox(width: 0.1, height: 0.06, length: 0.05, chamferRadius: 0.02)
        tl1.materials = [tailMat]
        let tl1Node = SCNNode(geometry: tl1)
        tl1Node.position = SCNVector3(-0.3, 0.15, -0.7)
        carNode.addChildNode(tl1Node)

        let tl2 = SCNBox(width: 0.1, height: 0.06, length: 0.05, chamferRadius: 0.02)
        tl2.materials = [tailMat]
        let tl2Node = SCNNode(geometry: tl2)
        tl2Node.position = SCNVector3(0.3, 0.15, -0.7)
        carNode.addChildNode(tl2Node)

        return carNode
    }

    private static func animateCar(_ car: SCNNode, path: (start: SCNVector3, end: SCNVector3, color: NSColor), startOffset: Float, reverse: Bool) {
        let duration: Double = 8.0 + Double.random(in: 0...4)
        let pathLength = sqrt(pow(path.end.x - path.start.x, 2) + pow(path.end.z - path.start.z, 2))
        let adjustedDuration = duration * Double(pathLength) / 100.0

        let forward = SCNAction.move(to: path.end, duration: adjustedDuration)
        forward.timingMode = .linear

        let backward = SCNAction.move(to: path.start, duration: adjustedDuration)
        backward.timingMode = .linear

        let wait = SCNAction.wait(duration: Double(startOffset) / 10.0)

        if reverse {
            let cycle = SCNAction.sequence([wait, backward, forward, SCNAction.wait(duration: 1.0)])
            car.runAction(SCNAction.repeatForever(cycle), forKey: "carAnimation")
        } else {
            let cycle = SCNAction.sequence([wait, forward, backward, SCNAction.wait(duration: 1.0)])
            car.runAction(SCNAction.repeatForever(cycle), forKey: "carAnimation")
        }
    }
}