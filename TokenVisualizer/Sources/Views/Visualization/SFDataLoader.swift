import Foundation

/// Loads San Francisco building data from OpenStreetMap via Overpass API
/// and converts coordinates to local SceneKit meters.
struct SFDataLoader {

    // MARK: - Types

    struct OSMElement: Codable {
        let type: String
        let id: Int64
        let tags: [String: String]?
        let geometry: [[Double]]?
    }

    struct OSMResponse: Codable {
        let elements: [OSMElement]
    }

    struct BuildingData: Identifiable {
        let id: Int64
        let coordinates: [(x: Float, z: Float)]
        let height: Float
        let buildingType: String?
        let name: String?
        let levels: Int?
    }

    // MARK: - Constants

    /// SF reference point (downtown SF)
    private static let refLat: Double = 37.7749
    private static let refLon: Double = -122.4194

    /// Overpass API endpoint
    private static let overpassURL = "https://overpass-api.de/api/interpreter"

    /// Bounding box for SF peninsula: south, west, north, east
    private static let bbox = "37.70,-122.52,37.82,-122.35"

    // MARK: - Public API

    /// Fetch all buildings in SF peninsula from Overpass API
    static func fetchBuildings() async throws -> [BuildingData] {
        let query = """
        [out:json][timeout:60][bbox:\(bbox)];
        way["building"];
        out geom;
        """
        guard var components = URLComponents(string: Self.overpassURL) else {
            throw SFDataError.invalidURL
        }
        components.queryItems = [URLQueryItem(name: "data", value: query)]

        guard let url = components.url else {
            throw SFDataError.invalidURL
        }

        let (data, response) = try await URLSession.shared.data(from: url)

        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200 else {
            throw SFDataError.networkError
        }

        let osmResponse = try JSONDecoder().decode(OSMResponse.self, from: data)
        return osmResponse.elements.compactMap { parseBuilding($0) }
    }

    /// Parse a single OSM element into BuildingData
    private static func parseBuilding(_ element: OSMElement) -> BuildingData? {
        // Only process "way" elements with geometry
        guard element.type == "way",
              let coords = element.geometry,
              coords.count >= 3 else {
            return nil
        }

        // Convert coordinates to local meters
        let localCoords = coords.map { coord -> (x: Float, z: Float) in
            let lon = coord[0]
            let lat = coord[1]
            return mercatorToLocal(lon: lon, lat: lat, refLon: refLon, refLat: refLat)
        }

        // Parse height
        let height = parseHeight(from: element.tags)
        let levels = element.tags?["building:levels"].flatMap { Int($0) }

        return BuildingData(
            id: element.id,
            coordinates: localCoords,
            height: height,
            buildingType: element.tags?["building"],
            name: element.tags?["name"],
            levels: levels
        )
    }

    /// Convert lon/lat to local meters using Mercator approximation
    private static func mercatorToLocal(lon: Double, lat: Double, refLon: Double, refLat: Double) -> (x: Float, z: Float) {
        let latRad = lat * .pi / 180.0
        let refLatRad = refLat * .pi / 180.0

        let cosLat = Float(cos(latRad))
        let cosRefLat = Float(cos(refLatRad))

        let refX = Float(refLon) * 111320.0 * cosRefLat
        let refZ = Float(refLat) * 110540.0

        let x = Float(lon) * 111320.0 * cosLat - refX
        let z = Float(lat) * 110540.0 - refZ

        return (x, z)
    }

    /// Parse height from OSM tags (height tag > building:levels > default)
    private static func parseHeight(from tags: [String: String]?) -> Float {
        guard let tags = tags else { return 15.0 }

        // Try explicit height in meters
        if let heightStr = tags["height"],
           let height = Double(heightStr) {
            return Float(height)
        }

        // Try building levels × 3.5m per floor
        if let levelsStr = tags["building:levels"],
           let levels = Int(levelsStr) {
            return Float(levels) * 3.5
        }

        // Default: 15m (5-story commercial)
        return 15.0
    }

    /// Calculate centroid of building polygon
    static func centroid(of coordinates: [(x: Float, z: Float)]) -> (x: Float, z: Float) {
        guard !coordinates.isEmpty else { return (0, 0) }

        var sumX: Float = 0
        var sumZ: Float = 0
        for coord in coordinates {
            sumX += coord.x
            sumZ += coord.z
        }
        let count = Float(coordinates.count)
        return (sumX / count, sumZ / count)
    }

    /// Calculate bounding box dimensions
    static func boundingBox(of coordinates: [(x: Float, z: Float)]) -> (width: Float, length: Float) {
        guard !coordinates.isEmpty else { return (0, 0) }

        var minX = Float.greatestFiniteMagnitude
        var maxX = -Float.greatestFiniteMagnitude
        var minZ = Float.greatestFiniteMagnitude
        var maxZ = -Float.greatestFiniteMagnitude

        for coord in coordinates {
            minX = min(minX, coord.x)
            maxX = max(maxX, coord.x)
            minZ = min(minZ, coord.z)
            maxZ = max(maxZ, coord.z)
        }

        return (maxX - minX, maxZ - minZ)
    }
}

// MARK: - Errors

enum SFDataError: Error {
    case invalidURL
    case networkError
    case parsingError
}