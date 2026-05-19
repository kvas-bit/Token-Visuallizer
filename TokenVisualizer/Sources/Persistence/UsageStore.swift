import Foundation
import Observation
import os.log

@MainActor
@Observable
final class UsageStore: Sendable {
    private let logger = Logger(subsystem: "com.tokenvisualizer.persistence", category: "UsageStore")

    var events: [UsageEvent] = []
    var importErrors: [RowError] = []

    private let fileURL: URL

    nonisolated init() {
        let appSupportPath = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let tokenVisualizerPath = appSupportPath.appendingPathComponent("TokenVisualizer", isDirectory: true)
        self.fileURL = tokenVisualizerPath.appendingPathComponent("events.json")

        Task { @MainActor in
            try? FileManager.default.createDirectory(at: tokenVisualizerPath, withIntermediateDirectories: true)
            self.load()
        }
    }

    func load() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            logger.debug("UsageStore: no events file found, starting empty")
            return
        }

        do {
            let data = try Data(contentsOf: fileURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            events = try decoder.decode([UsageEvent].self, from: data)
            logger.info("UsageStore: loaded \(self.events.count) events from disk")
        } catch {
            logger.error("UsageStore: failed to load events: \(error.localizedDescription)")
        }
    }

    func save() {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(events)
            try data.write(to: fileURL, options: .atomic)
            logger.debug("UsageStore: saved \(self.events.count) events to disk")
        } catch {
            logger.error("UsageStore: failed to save events: \(error.localizedDescription)")
        }
    }

    func importEvents(_ newEvents: [UsageEvent], errors: [RowError]) {
        let existingRecordIDs = Set(events.map { $0.sourceRecordID })

        let dedupedNewEvents = newEvents.filter { !existingRecordIDs.contains($0.sourceRecordID) }

        events.append(contentsOf: dedupedNewEvents)
        events.sort { $0.timestamp < $1.timestamp }

        importErrors = errors

        save()
        logger.info("UsageStore: imported \(dedupedNewEvents.count) new events, \(errors.count) errors")
    }

    func clearAll() {
        events = []
        importErrors = []
        save()
        logger.info("UsageStore: cleared all events")
    }

    func addSampleData() {
        guard let sampleURL = Bundle.main.url(forResource: "sample-token-usage", withExtension: "json") else {
            logger.warning("UsageStore: sample data file not found in bundle")
            return
        }

        do {
            let data = try Data(contentsOf: sampleURL)
            let parseResult = JSONUsageParser().parse(data: data, source: "sample-token-usage.json")
            importEvents(parseResult.events, errors: parseResult.errors)
            logger.info("UsageStore: added \(parseResult.events.count) sample events")
        } catch {
            logger.error("UsageStore: failed to load sample data: \(error.localizedDescription)")
        }
    }
}
