import Foundation
import AppKit
import SceneKit

/// Converts between San Francisco geographic coordinates and scene coordinates.
/// 1 scene unit = 50 meters at SF latitude.
/// SF Peninsula spans: lat 37.70-37.82, lon -122.52 to -122.36
struct SFCoordinateConverter {

    // MARK: - SF Peninsula Bounds

    /// Southernmost latitude (south tip of peninsula)
    static let minLat: Double = 37.70
    /// Northernmost latitude
    static let maxLat: Double = 37.82
    /// Westernmost longitude (ocean side)
    static let minLon: Double = -122.52
    /// Easternmost longitude (bay side)
    static let maxLon: Double = -122.35

    /// Center point of SF Peninsula for coordinate conversion
    static let centerLat: Double = 37.77
    static let centerLon: Double = -122.42

    /// Meters per scene unit (1 unit = 50 meters)
    static let metersPerUnit: Double = 50.0

    /// Meters per degree at SF latitude
    /// 1 degree lat ≈ 110,540 meters
    static let metersPerDegreeLat: Double = 110540.0
    /// 1 degree lon ≈ 111,320 * cos(lat) at center lat
    static let metersPerDegreeLon: Double = 111320.0 * cos(centerLat * .pi / 180.0)

    // MARK: - Scene Bounds (computed)

    /// Full width of SF Peninsula in scene units (east-west)
    static var sceneWidth: Double {
        (maxLon - minLon) * metersPerDegreeLon / metersPerUnit
    }

    /// Full height of SF Peninsula in scene units (north-south)
    static var sceneHeight: Double {
        (maxLat - minLat) * metersPerDegreeLat / metersPerUnit
    }

    // MARK: - Coordinate Conversion

    /// Convert lat/lon to scene coordinates (x, z)
    /// x = east-west (positive = east), z = north-south (positive = north)
    static func latLonToScene(lat: Double, lon: Double) -> (x: Float, z: Float) {
        let x = Float((lon - centerLon) * metersPerDegreeLon / metersPerUnit)
        let z = Float((lat - centerLat) * metersPerDegreeLat / metersPerUnit)
        return (x, z)
    }

    /// Convert scene coordinates to lat/lon
    static func sceneToLatLon(x: Float, z: Float) -> (lat: Double, lon: Double) {
        let lon = Double(x) * metersPerUnit / metersPerDegreeLon + centerLon
        let lat = Double(z) * metersPerUnit / metersPerDegreeLat + centerLat
        return (lat, lon)
    }

    // MARK: - SF Landmarks (Real Coordinates)

    /// OpenAI (Pioneer Building) — 660 Mission St, SF
    static let openAILat: Double = 37.7879
    static let openAILon: Double = -122.4074

    /// Anthropic — 425 Market St, SF
    static let anthropicLat: Double = 37.7903
    static let anthropicLon: Double = -122.3985

    /// Google — 345 Spear St, SF
    static let googleLat: Double = 37.7897
    static let googleLon: Double = -122.3896

    /// Cursor — 540 Howard St, SF
    static let cursorLat: Double = 37.7874
    static let cursorLon: Double = -122.3960

    /// Claude Code / Anthropic secondary — 140 New Montgomery, SF
    static let claudeCodeLat: Double = 37.7867
    static let claudeCodeLon: Double = -122.4012

    /// Codex — 548 Market St, SF
    static let codexLat: Double = 37.7894
    static let codexLon: Double = -122.4003

    /// Gemini/Google — 345 Spear St (same as Google, represents Gemini)
    static let geminiLat: Double = 37.7897
    static let geminiLon: Double = -122.3896

    /// Returns landmark position in scene coordinates
    static func landmarkPosition(_ name: String) -> (x: Float, z: Float)? {
        let lat: Double
        let lon: Double
        switch name.lowercased() {
        case "openai":
            lat = openAILat; lon = openAILon
        case "anthropic":
            lat = anthropicLat; lon = anthropicLon
        case "google":
            lat = googleLat; lon = googleLon
        case "cursor":
            lat = cursorLat; lon = cursorLon
        case "claude code", "claudecode":
            lat = claudeCodeLat; lon = claudeCodeLon
        case "codex":
            lat = codexLat; lon = codexLon
        case "gemini":
            lat = geminiLat; lon = geminiLon
        default:
            return nil
        }
        return latLonToScene(lat: lat, lon: lon)
    }

    // MARK: - Peninsula Ground Texture

    /// Creates a textured ground plane that looks like the SF Peninsula from above
    /// Uses a top-down street grid with the peninsula's actual shape
    static func createSFPeninsulaGroundTexture() -> NSImage {
        let width: CGFloat = 1024
        let height: CGFloat = 1024
        let img = NSImage(size: CGSize(width: width, height: height))
        img.lockFocus()
        guard let ctx = NSGraphicsContext.current?.cgContext else {
            img.unlockFocus()
            return img
        }

        // SF Bay water — light blue-gray
        ctx.setFillColor(NSColor(red: 0.15, green: 0.25, blue: 0.35, alpha: 1.0).cgColor)
        ctx.fill(CGRect(origin: .zero, size: CGSize(width: width, height: height)))

        // SF Peninsula land — tan/beige urban
        ctx.setFillColor(NSColor(red: 0.52, green: 0.48, blue: 0.44, alpha: 1.0).cgColor)

        // Draw peninsula shape (rough polygon approximating SF coastline)
        let peninsulaPath = CGMutablePath()
        // Start at southwest tip (Fort Point area)
        peninsulaPath.move(to: CGPoint(x: width * 0.25, y: height * 0.15))
        // Go north along ocean (Lands End)
        peninsulaPath.addLine(to: CGPoint(x: width * 0.20, y: height * 0.55))
        // Northwest corner (Marina)
        peninsulaPath.addLine(to: CGPoint(x: width * 0.35, y: height * 0.70))
        // Northeast (Embarcadero)
        peninsulaPath.addLine(to: CGPoint(x: width * 0.70, y: height * 0.65))
        // East tip (Financial District)
        peninsulaPath.addLine(to: CGPoint(x: width * 0.80, y: height * 0.55))
        // Southeast (South Beach)
        peninsulaPath.addLine(to: CGPoint(x: width * 0.75, y: height * 0.35))
        // South (Mission Bay)
        peninsulaPath.addLine(to: CGPoint(x: width * 0.60, y: height * 0.20))
        // Back to southwest tip
        peninsulaPath.closeSubpath()

        ctx.addPath(peninsulaPath)
        ctx.fillPath()

        // Major streets
        ctx.setStrokeColor(NSColor(white: 0.4, alpha: 0.8).cgColor)
        ctx.setLineWidth(2.0)

        // Market Street (diagonal northwest-southeast)
        ctx.move(to: CGPoint(x: width * 0.30, y: height * 0.70))
        ctx.addLine(to: CGPoint(x: width * 0.65, y: height * 0.40))
        ctx.strokePath()

        // Geary Boulevard
        ctx.move(to: CGPoint(x: width * 0.25, y: height * 0.60))
        ctx.addLine(to: CGPoint(x: width * 0.75, y: height * 0.58))
        ctx.strokePath()

        // California Street
        ctx.move(to: CGPoint(x: width * 0.28, y: height * 0.65))
        ctx.addLine(to: CGPoint(x: width * 0.78, y: height * 0.62))
        ctx.strokePath()

        // Mission Street
        ctx.move(to: CGPoint(x: width * 0.45, y: height * 0.70))
        ctx.addLine(to: CGPoint(x: width * 0.48, y: height * 0.15))
        ctx.strokePath()

        // Valencia Street (slightly offset from Mission)
        ctx.move(to: CGPoint(x: width * 0.43, y: height * 0.70))
        ctx.addLine(to: CGPoint(x: width * 0.46, y: height * 0.15))
        ctx.strokePath()

        // Howard Street
        ctx.move(to: CGPoint(x: width * 0.50, y: height * 0.68))
        ctx.addLine(to: CGPoint(x: width * 0.55, y: height * 0.18))
        ctx.strokePath()

        // Folsom Street
        ctx.move(to: CGPoint(x: width * 0.52, y: height * 0.65))
        ctx.addLine(to: CGPoint(x: width * 0.57, y: height * 0.20))
        ctx.strokePath()

        // Bryant Street
        ctx.move(to: CGPoint(x: width * 0.54, y: height * 0.63))
        ctx.addLine(to: CGPoint(x: width * 0.59, y: height * 0.22))
        ctx.strokePath()

        // Brannan Street
        ctx.move(to: CGPoint(x: width * 0.56, y: height * 0.60))
        ctx.addLine(to: CGPoint(x: width * 0.61, y: height * 0.25))
        ctx.strokePath()

        // King Street / 3rd Street corridor
        ctx.move(to: CGPoint(x: width * 0.65, y: height * 0.30))
        ctx.addLine(to: CGPoint(x: width * 0.80, y: height * 0.55))
        ctx.strokePath()

        // Embarcadero (waterfront)
        ctx.setStrokeColor(NSColor(white: 0.6, alpha: 0.9).cgColor)
        ctx.move(to: CGPoint(x: width * 0.80, y: height * 0.60))
        ctx.addLine(to: CGPoint(x: width * 0.80, y: height * 0.30))
        ctx.strokePath()

        // Broadway (northern boundary)
        ctx.move(to: CGPoint(x: width * 0.25, y: height * 0.68))
        ctx.addLine(to: CGPoint(x: width * 0.55, y: height * 0.66))
        ctx.strokePath()

        // Lombard Street
        ctx.move(to: CGPoint(x: width * 0.22, y: height * 0.62))
        ctx.addLine(to: CGPoint(x: width * 0.50, y: height * 0.60))
        ctx.strokePath()

        // Grid pattern for smaller streets
        ctx.setStrokeColor(NSColor(white: 0.5, alpha: 0.3).cgColor)
        ctx.setLineWidth(0.5)

        // North-south grid
        for x in stride(from: width * 0.30, to: width * 0.80, by: 30) {
            ctx.move(to: CGPoint(x: x, y: height * 0.15))
            ctx.addLine(to: CGPoint(x: x, y: height * 0.72))
        }
        ctx.strokePath()

        // East-west grid
        for y in stride(from: height * 0.20, to: height * 0.70, by: 25) {
            ctx.move(to: CGPoint(x: width * 0.20, y: y))
            ctx.addLine(to: CGPoint(x: width * 0.85, y: y))
        }
        ctx.strokePath()

        // Water edge highlight
        ctx.setStrokeColor(NSColor(red: 0.1, green: 0.2, blue: 0.3, alpha: 0.5).cgColor)
        ctx.setLineWidth(3.0)
        ctx.addPath(peninsulaPath)
        ctx.strokePath()

        // Bay shadow / depth
        ctx.setFillColor(NSColor(white: 0.0, alpha: 0.1).cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: width * 0.25, height: height))

        img.unlockFocus()
        return img
    }
}