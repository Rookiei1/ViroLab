import Foundation
import Combine

@MainActor
final class ProgressStore: ObservableObject {
    @Published private(set) var records: [VirusID: VirusProgressRecord] = [:]
    @Published var hapticsEnabled: Bool = true {
        didSet { UserDefaults.standard.set(hapticsEnabled, forKey: hapticsKey) }
    }

    private let storageKey = "com.rookiei1.virolab.progress.v1"
    private let hapticsKey = "com.rookiei1.virolab.haptics.v1"

    init() {
        if UserDefaults.standard.object(forKey: hapticsKey) != nil {
            hapticsEnabled = UserDefaults.standard.bool(forKey: hapticsKey)
        }
        load()
    }

    func record(for id: VirusID) -> VirusProgressRecord {
        records[id] ?? VirusProgressRecord()
    }

    func markPartDiscovered(virusID: VirusID, partID: String) {
        var rec = record(for: virusID)
        if rec.discoveredPartIDs.insert(partID).inserted {
            records[virusID] = rec
            save()
        }
    }

    func recordDissectionQuiz(virusID: VirusID, score: Int) {
        var rec = record(for: virusID)
        if score > rec.dissectionBestScore {
            rec.dissectionBestScore = score
            records[virusID] = rec
            save()
        }
    }

    func recordMissionResult(virusID: VirusID, mode: GameMode, stars: Int, score: Int) {
        var rec = record(for: virusID)
        switch mode {
        case .invasion:
            rec.invasionBestStars = max(rec.invasionBestStars, stars)
        case .defense:
            rec.defenseBestStars = max(rec.defenseBestStars, stars)
        }
        rec.highestScore = max(rec.highestScore, score)
        records[virusID] = rec
        save()
    }

    var totalStarsEarned: Int {
        records.values.reduce(0) { $0 + $1.totalStars }
    }

    var maxPossibleStars: Int {
        VirusCatalog.all.count * 6
    }

    var totalPartsDiscovered: Int {
        records.values.reduce(0) { $0 + $1.discoveredPartIDs.count }
    }

    var totalCatalogParts: Int {
        VirusCatalog.all.reduce(0) { $0 + $1.parts.count }
    }

    func resetAllProgress() {
        records.removeAll()
        UserDefaults.standard.removeObject(forKey: storageKey)
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([String: VirusProgressRecord].self, from: data) else {
            return
        }
        var mapped: [VirusID: VirusProgressRecord] = [:]
        for (k, v) in decoded {
            if let vid = VirusID(rawValue: k) {
                mapped[vid] = v
            }
        }
        records = mapped
    }

    private func save() {
        var stringKeyed: [String: VirusProgressRecord] = [:]
        for (k, v) in records {
            stringKeyed[k.rawValue] = v
        }
        if let data = try? JSONEncoder().encode(stringKeyed) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }
}
