import Foundation
import AppKit
import SceneKit

/// Fetches map/satellite tiles and applies them as building textures.
/// Uses OpenStreetMap tile service for map tiles and a satellite imagery source.
struct MapTileTextureLoader {

    // MARK: - Tile URL Builder

    /// Map tile server URLs (free, no API key needed)
    private static let osmTileURL = "https://tile.openstreetmap.org/{z}/{x}/{y}.png"

    /// Satellite imagery via ESRI (free, no API key)
    private static let esriSatURL = "https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}"

    /// Build URL for a tile
    private static func buildURL(_ template: String, z: Int, x: Int, y: Int) -> URL? {
        let urlStr = template
            .replacingOccurrences(of: "{z}", with: String(z))
            .replacingOccurrences(of: "{x}", with: String(x))
            .replacingOccurrences(of: "{y}", with: String(y))
        return URL(string: urlStr)
    }

    // MARK: - Tile Cache

    private static nonisolated(unsafe) var tileCache: [String: NSImage] = [:]
    private static let cacheQueue = DispatchQueue(label: "com.tokenvisualizer.tilecache")

    /// Fetch and cache a single tile
    static func fetchTile(z: Int, x: Int, y: Int, satellite: Bool = false) async throws -> NSImage {
        let template = satellite ? esriSatURL : osmTileURL
        let key = "\(satellite ? "sat" : "map")-\(z)-\(x)-\(y)"

        // Check cache first
        let cached = cacheQueue.sync { tileCache[key] }
        if let img = cached { return img }

        guard let url = buildURL(template, z: z, x: x, y: y) else {
            throw TileError.invalidURL
        }

        var request = URLRequest(url: url)
        request.setValue("TokenVisualizer/1.0", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200 else {
            throw TileError.networkError
        }

        guard let image = NSImage(data: data) else {
            throw TileError.invalidImage
        }

        cacheQueue.sync { tileCache[key] = image }
        return image
    }

    /// Fetch tiles for a region (bounding box in mercator coords)
    /// Returns tiles ready to use as textures
    static func fetchTileGrid(
        minX: Float, maxX: Float,
        minZ: Float, maxZ: Float,
        zoom: Int
    ) async throws -> [[NSImage]] {
        // Convert mercator to tile coordinates
        let n = pow(2.0, Double(zoom))
        let minTileX = Int(floor((Double(minX) / 256.0 + 0.5) * n))
        let maxTileX = Int(floor((Double(maxX) / 256.0 + 0.5) * n))
        let minTileY = Int(floor((0.5 - Double(maxZ) / 256.0) * n))
        let maxTileY = Int(floor((0.5 - Double(minZ) / 256.0) * n))

        var rows: [[NSImage]] = []
        for tileY in minTileY...maxTileY {
            var row: [NSImage] = []
            for tileX in minTileX...maxTileX {
                let tile = try await fetchTile(z: zoom, x: tileX, y: tileY, satellite: true)
                row.append(tile)
            }
            rows.append(row)
        }
        return rows
    }

    /// Load a texture image for a building face given world coords and building dimensions
    /// Uses cached tiles when possible
    static func buildingTexture(
        centerX: Float, centerZ: Float,
        width: Float, depth: Float, height: Float,
        zoom: Int, isRoof: Bool = false
    ) async -> NSImage {
        // For roofs, try satellite view
        // For facades, use OSM map tiles
        let satellite = isRoof

        let n = pow(2.0, Double(zoom))
        let tileX = Int(floor((Double(centerX) / 256.0 + 0.5) * n))
        let tileY = Int(floor((0.5 - Double(centerZ) / 256.0) * n))

        do {
            let tile = try await fetchTile(z: zoom, x: tileX, y: tileY, satellite: satellite)
            return tile
        } catch {
            // Fallback to procedural texture
            return fallbackTexture(width: width, depth: depth, height: height, isRoof: isRoof)
        }
    }

    // MARK: - Fallback Procedural Textures

    static func fallbackTexture(width: Float, depth: Float, height: Float, isRoof: Bool) -> NSImage {
        if isRoof {
            return createRoofTexture(width: width, depth: depth)
        } else {
            return createFacadeTexture(width: width, height: height)
        }
    }

    private static func createRoofTexture(width: Float, depth: Float) -> NSImage {
        let size = CGSize(width: 256, height: 256)
        let nsImage = NSImage(size: size)
        nsImage.lockFocus()

        guard let context = NSGraphicsContext.current?.cgContext else {
            nsImage.unlockFocus()
            return nsImage
        }

        // Gravel/tar roof base
        context.setFillColor(NSColor(white: 0.25, alpha: 1.0).cgColor)
        context.fill(CGRect(origin: .zero, size: size))

        // Roof equipment / HVAC boxes
        context.setFillColor(NSColor(white: 0.30, alpha: 1.0).cgColor)
        for i in 0..<5 {
            let rx = CGFloat.random(in: 20..<236)
            let ry = CGFloat.random(in: 20..<236)
            let rw = CGFloat.random(in: 10...40)
            let rh = CGFloat.random(in: 8...30)
            context.fill(CGRect(x: rx, y: ry, width: rw, height: rh))
        }

        // Roof edge trim
        context.setStrokeColor(NSColor(white: 0.35, alpha: 1.0).cgColor)
        context.setLineWidth(3)
        context.stroke(CGRect(x: 2, y: 2, width: size.width - 4, height: size.height - 4))

        nsImage.unlockFocus()
        return nsImage
    }

    private static func createFacadeTexture(width: Float, height: Float) -> NSImage {
        let size = CGSize(width: 256, height: 256)
        let nsImage = NSImage(size: size)
        nsImage.lockFocus()

        guard let context = NSGraphicsContext.current?.cgContext else {
            nsImage.unlockFocus()
            return nsImage
        }

        // Base facade color
        context.setFillColor(NSColor(white: 0.55, alpha: 1.0).cgColor)
        context.fill(CGRect(origin: .zero, size: size))

        // Window grid
        let windowW: CGFloat = 20
        let windowH: CGFloat = 28
        let marginX: CGFloat = 16
        let marginY: CGFloat = 12

        context.setFillColor(NSColor(white: 0.15, alpha: 1.0).cgColor)

        var y: CGFloat = marginY
        while y < size.height - windowH {
            var x: CGFloat = marginX
            while x < size.width - windowW {
                context.fill(CGRect(x: x, y: y, width: windowW, height: windowH))
                x += windowW + 8
            }
            y += windowH + 10
        }

        // Subtle horizontal banding
        context.setStrokeColor(NSColor(white: 0.48, alpha: 0.3).cgColor)
        context.setLineWidth(1)
        for bandY in stride(from: 0, to: size.height, by: 48) {
            context.move(to: CGPoint(x: 0, y: bandY))
            context.addLine(to: CGPoint(x: size.width, y: bandY))
        }
        context.strokePath()

        nsImage.unlockFocus()
        return nsImage
    }

    // MARK: - Material Creation

    /// Create a PBR material with a map/satellite texture
    static func mapTextureMaterial(width: Float, depth: Float, height: Float, isRoof: Bool) async -> SCNMaterial {
        let mat = SCNMaterial()
        mat.lightingModel = .physicallyBased

        let texture = await buildingTexture(
            centerX: 0, centerZ: 0,
            width: width, depth: depth, height: height,
            zoom: 17, isRoof: isRoof
        )

        mat.diffuse.contents = texture

        if isRoof {
            mat.metalness.contents = 0.0
            mat.roughness.contents = 0.9
        } else {
            mat.metalness.contents = 0.1
            mat.roughness.contents = 0.7
        }

        return mat
    }

    /// Create a multi-face material set for a building box (4 sides + roof + floor)
    static func multiFaceMaterial(buildingWidth: Float, buildingDepth: Float, buildingHeight: Float) async -> [SCNMaterial] {
        let facade = await mapTextureMaterial(width: buildingWidth, depth: buildingDepth, height: buildingHeight, isRoof: false)
        let roof = await mapTextureMaterial(width: buildingWidth, depth: buildingDepth, height: buildingHeight, isRoof: true)

        // All 6 faces: front, back, left, right, top, bottom
        // Front and back get facade texture (with slight variation)
        var front = facade
        front.diffuse.contents = await buildingTexture(centerX: 0, centerZ: 0, width: buildingWidth, depth: buildingDepth, height: buildingHeight, zoom: 18, isRoof: false)

        var back = facade
        back.diffuse.contents = await buildingTexture(centerX: 0.5, centerZ: 0.3, width: buildingWidth, depth: buildingDepth, height: buildingHeight, zoom: 18, isRoof: false)

        // Sides get facade
        let leftSide = await mapTextureMaterial(width: buildingWidth, depth: buildingDepth, height: buildingHeight, isRoof: false)
        let rightSide = await mapTextureMaterial(width: buildingWidth, depth: buildingDepth, height: buildingHeight, isRoof: false)

        // Ground/floor is dark
        let floor = SCNMaterial()
        floor.diffuse.contents = NSColor(white: 0.15, alpha: 1.0)
        floor.metalness.contents = 0.0
        floor.roughness.contents = 0.95
        floor.lightingModel = .physicallyBased

        return [front, back, leftSide, rightSide, roof, floor]
    }

    // MARK: - SF Region Tile Fetch

    /// Fetch tiles for the entire SF peninsula area
    static func fetchSFPeninsulaTiles(satellite: Bool = true) async throws -> [[NSImage]] {
        // SF bounding box in mercator pixels at zoom 12
        let minX: Float = -122.52 * 111320.0 * Float(cos(37.75 * .pi / 180.0))
        let maxX: Float = -122.35 * 111320.0 * Float(cos(37.75 * .pi / 180.0))
        let minZ: Float = 37.70 * 110540.0
        let maxZ: Float = 37.82 * 110540.0

        return try await fetchTileGrid(minX: minX, maxX: maxX, minZ: minZ, maxZ: maxZ, zoom: 12)
    }
}

// MARK: - Errors

enum TileError: Error {
    case invalidURL
    case networkError
    case invalidImage
}