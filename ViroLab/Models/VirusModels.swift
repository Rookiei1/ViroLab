import SwiftUI

enum VirusID: String, CaseIterable, Identifiable, Codable, Hashable {
    case influenzaA = "influenza_a"
    case sarsCov2 = "sars_cov_2"
    case phageT4 = "phage_t4"
    case hiv1 = "hiv_1"
    case adenovirus = "adenovirus"
    case ebola = "ebola"
    case rabies = "rabies"
    case hbv = "hbv"

    var id: String { rawValue }
}

enum VirusMorphology: String, CaseIterable, Identifiable, Codable {
    case all
    case envelopedSphere
    case nakedIcosahedral
    case complexFilamentous

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .all: return "filter.all"
        case .envelopedSphere: return "filter.enveloped"
        case .nakedIcosahedral: return "filter.icosahedral"
        case .complexFilamentous: return "filter.complex"
        }
    }
}

enum VirusPartRole: String, Codable, Hashable {
    case surfacePrimary
    case surfaceSecondary
    case envelope
    case capsid
    case genome
    case apparatus
}

struct VirusColorPalette: Codable, Hashable {
    let primaryHex: UInt32
    let secondaryHex: UInt32
    let accentHex: UInt32
    let coreHex: UInt32

    var primary: Color { Color(hex: primaryHex) }
    var secondary: Color { Color(hex: secondaryHex) }
    var accent: Color { Color(hex: accentHex) }
    var core: Color { Color(hex: coreHex) }
}

struct VirusPartSpec: Identifiable, Hashable {
    let id: String
    let role: VirusPartRole
    let colorHex: UInt32
    let nameKey: String
    let analogyKey: String
    let functionKey: String
    let targetDrugKey: String

    var color: Color { Color(hex: colorHex) }
}

struct VirusQuizQuestion: Identifiable, Hashable {
    let id: String
    let promptKey: String
    let targetPartID: String
    let hintKey: String
    let explainKey: String
}

struct VirusMissionSpec: Hashable {
    let hostCellKey: String
    let receptorKey: String
    let drugCounterKey: String
    let invasionSpeed: Double
    let defenseWaves: Int
    let difficulty: Int
    let battleFactKeys: [String]
}

struct VirusSpec: Identifiable, Hashable {
    let id: VirusID
    let isFree: Bool
    let morphology: VirusMorphology
    let palette: VirusColorPalette
    let sizeLabel: String
    let genomeLabel: String
    let r0Label: String
    let enveloped: Bool
    let nameKey: String
    let scientificName: String
    let taglineKey: String
    let summaryKey: String
    let transmissionKey: String
    let preventionKey: String
    let parts: [VirusPartSpec]
    let mission: VirusMissionSpec
    let dissectionChallenges: [VirusQuizQuestion]
}

enum GameMode: String, CaseIterable, Identifiable, Codable {
    case invasion
    case defense

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .invasion: return "game.mode.invasion"
        case .defense: return "game.mode.defense"
        }
    }

    var subtitleKey: String {
        switch self {
        case .invasion: return "game.mode.invasion.desc"
        case .defense: return "game.mode.defense.desc"
        }
    }
}

struct VirusProgressRecord: Codable, Hashable {
    var discoveredPartIDs: Set<String> = []
    var dissectionBestScore: Int = 0
    var invasionBestStars: Int = 0
    var defenseBestStars: Int = 0
    var highestScore: Int = 0

    var totalStars: Int {
        min(3, invasionBestStars) + min(3, defenseBestStars)
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}
