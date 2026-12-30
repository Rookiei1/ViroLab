import Foundation
import CoreGraphics
import SwiftUI

struct MicroParticle: Identifiable {
    let id = UUID()
    var position: CGPoint
    var velocity: CGVector
    var life: Double
    var maxLife: Double
    var radius: CGFloat
    var colorHex: UInt32
}

struct ArenaEntity: Identifiable {
    enum Kind {
        case antibodyPatrol
        case nucleotide
        case receptorSlot
        case invadingVirus
        case antibodyBolt
    }

    let id = UUID()
    var kind: Kind
    var position: CGPoint
    var velocity: CGVector
    var radius: CGFloat
    var hp: Int = 1
    var phase: Double = 0
}

enum ArenaRunState: Equatable {
    case ready
    case playing
    case victory(stars: Int, score: Int)
    case defeat(score: Int)
}

/// Pure simulation engine powering both "Virus Invasion" and "Immune Defense" playable modes.
/// Coordinates are normalized to a 0...1 x 0...1 arena space so gameplay is identical across all iPhone screen sizes.
@MainActor
final class MicroGameEngine: ObservableObject {
    @Published var runState: ArenaRunState = .ready
    @Published var score: Int = 0
    @Published var combo: Int = 0
    @Published var integrity: Double = 100 // Player integrity (Invasion) or Host Cell Health (Defense)
    @Published var energy: Double = 35     // 0...100 for special ability
    @Published var progressCount: Int = 0  // Dockings completed (Invasion) or Viruses neutralized (Defense)
    @Published var targetCount: Int = 5
    @Published var currentWave: Int = 1
    @Published var totalWaves: Int = 3
    @Published var timeRemaining: Double = 45
    @Published var activeFactKey: String?
    @Published var mutationShieldTimer: Double = 0
    @Published var antiviralFreezeTimer: Double = 0

    // Normalized 0...1 arena entities
    @Published var playerPosition: CGPoint = CGPoint(x: 0.5, y: 0.22)
    @Published var entities: [ArenaEntity] = []
    @Published var particles: [MicroParticle] = []

    let spec: VirusSpec
    let mode: GameMode

    private var spawnAccumulator: Double = 0
    private var elapsed: Double = 0
    private var invulnerableTimer: Double = 0
    private var factIndex: Int = 0
    private var factBannerTimer: Double = 0

    init(spec: VirusSpec, mode: GameMode) {
        self.spec = spec
        self.mode = mode
        reset()
    }

    func reset() {
        runState = .ready
        score = 0
        combo = 0
        integrity = 100
        energy = 40
        progressCount = 0
        currentWave = 1
        totalWaves = spec.mission.defenseWaves
        targetCount = mode == .invasion ? 5 : (spec.mission.defenseWaves * 8)
        timeRemaining = mode == .invasion ? 50 : 60
        playerPosition = CGPoint(x: 0.5, y: 0.22)
        entities = []
        particles = []
        spawnAccumulator = 0
        elapsed = 0
        invulnerableTimer = 0
        mutationShieldTimer = 0
        antiviralFreezeTimer = 0
        factIndex = 0
        factBannerTimer = 0
        activeFactKey = spec.mission.battleFactKeys.first
    }

    func start() {
        reset()
        runState = .playing
        if mode == .invasion {
            seedInvasionArena()
        } else {
            seedDefenseWave(1)
        }
    }

    func movePlayer(to normalizedPoint: CGPoint) {
        guard runState == .playing, mode == .invasion else { return }
        playerPosition = CGPoint(
            x: max(0.08, min(0.92, normalizedPoint.x)),
            y: max(0.10, min(0.90, normalizedPoint.y))
        )
    }

    /// Defense mode tap/swipe to fire antibodies at viruses near the touched normalized coordinate.
    @discardableResult
    func tapArena(at normalizedPoint: CGPoint) -> Bool {
        guard runState == .playing, mode == .defense else { return false }

        // Find closest invading virus within generous tap radius
        var bestIdx: Int?
        var bestDist: CGFloat = 0.14
        for idx in entities.indices where entities[idx].kind == .invadingVirus {
            let d = hypot(entities[idx].position.x - normalizedPoint.x, entities[idx].position.y - normalizedPoint.y)
            if d < bestDist {
                bestDist = d
                bestIdx = idx
            }
        }

        // Launch visual bolt from host cell toward tap point
        let origin = CGPoint(x: 0.5, y: 0.84)
        let target = bestIdx.map { entities[$0].position } ?? normalizedPoint
        let dx = target.x - origin.x
        let dy = target.y - origin.y
        let len = max(0.001, hypot(dx, dy))
        entities.append(
            ArenaEntity(
                kind: .antibodyBolt,
                position: origin,
                velocity: CGVector(dx: (dx / len) * 1.4, dy: (dy / len) * 1.4),
                radius: 0.018
            )
        )

        if let idx = bestIdx {
            entities[idx].hp -= 1
            if entities[idx].hp <= 0 {
                let hitPos = entities[idx].position
                entities.remove(at: idx)
                registerDefenseKill(at: hitPos)
            } else {
                spawnBurst(at: entities[idx].position, colorHex: 0xFFFFFF, count: 5)
            }
            return true
        }
        return false
    }

    /// Triggers special ability when energy >= 50.
    @discardableResult
    func triggerSpecialAbility() -> Bool {
        guard runState == .playing, energy >= 50 else { return false }
        energy = max(0, energy - 50)
        triggerNextFact()

        if mode == .invasion {
            // Antigenic Drift / Mutation Shield: 3.5s immunity + clears nearby antibodies
            mutationShieldTimer = 3.5
            spawnBurst(at: playerPosition, colorHex: spec.palette.coreHex, count: 18)
        } else {
            // Antiviral / Vaccine Memory Pulse: clears up to 6 active viruses and freezes remaining for 3s
            antiviralFreezeTimer = 3.0
            var cleared = 0
            entities.removeAll { entity in
                if entity.kind == .invadingVirus && cleared < 6 {
                    cleared += 1
                    spawnBurst(at: entity.position, colorHex: 0x26D8F0, count: 8)
                    progressCount += 1
                    score += 80
                    return true
                }
                return false
            }
            integrity = min(100, integrity + 10)
            checkDefenseProgression()
        }
        return true
    }

    func step(dt rawDT: Double) {
        guard runState == .playing else { return }
        let dt = min(0.05, max(0.001, rawDT))
        elapsed += dt
        timeRemaining = max(0, timeRemaining - dt)

        if invulnerableTimer > 0 { invulnerableTimer = max(0, invulnerableTimer - dt) }
        if mutationShieldTimer > 0 { mutationShieldTimer = max(0, mutationShieldTimer - dt) }
        if antiviralFreezeTimer > 0 { antiviralFreezeTimer = max(0, antiviralFreezeTimer - dt) }
        if factBannerTimer > 0 { factBannerTimer = max(0, factBannerTimer - dt) }

        updateParticles(dt: dt)

        if mode == .invasion {
            stepInvasion(dt: dt)
        } else {
            stepDefense(dt: dt)
        }
    }

    // MARK: - Invasion Mode Simulation

    private func seedInvasionArena() {
        entities.removeAll()
        // Receptor docking slot at bottom membrane
        entities.append(
            ArenaEntity(
                kind: .receptorSlot,
                position: CGPoint(x: 0.5, y: 0.87),
                velocity: CGVector(dx: 0.16 * spec.mission.invasionSpeed, dy: 0),
                radius: 0.065
            )
        )
        // Patrol neutralizing antibodies
        let count = 3 + spec.mission.difficulty
        for i in 0..<count {
            let y = 0.36 + CGFloat(i) * (0.38 / CGFloat(max(1, count - 1)))
            let dir: CGFloat = (i % 2 == 0) ? 1 : -1
            let speed = (0.16 + Double(i % 3) * 0.06) * spec.mission.invasionSpeed
            entities.append(
                ArenaEntity(
                    kind: .antibodyPatrol,
                    position: CGPoint(x: CGFloat((i * 23 + 17) % 76 + 12) / 100.0, y: y),
                    velocity: CGVector(dx: dir * speed, dy: 0),
                    radius: 0.044,
                    phase: Double(i) * 1.1
                )
            )
        }
        // Collectible nucleotides
        for i in 0..<3 {
            entities.append(
                ArenaEntity(
                    kind: .nucleotide,
                    position: CGPoint(x: 0.22 + CGFloat(i) * 0.28, y: 0.45 + CGFloat(i % 2) * 0.16),
                    velocity: CGVector(dx: 0, dy: 0),
                    radius: 0.028,
                    phase: Double(i)
                )
            )
        }
    }

    private func stepInvasion(dt: Double) {
        var dockedThisTick = false

        for idx in entities.indices {
            entities[idx].phase += dt * 3.0
            switch entities[idx].kind {
            case .receptorSlot:
                entities[idx].position.x += entities[idx].velocity.dx * dt
                if entities[idx].position.x < 0.16 || entities[idx].position.x > 0.84 {
                    entities[idx].velocity.dx *= -1
                }
                let d = hypot(entities[idx].position.x - playerPosition.x, entities[idx].position.y - playerPosition.y)
                if d < (entities[idx].radius + 0.045) {
                    dockedThisTick = true
                }

            case .antibodyPatrol:
                entities[idx].position.x += entities[idx].velocity.dx * dt
                entities[idx].position.y += CGFloat(Foundation.sin(entities[idx].phase) * 0.04 * dt)
                if entities[idx].position.x < 0.08 || entities[idx].position.x > 0.92 {
                    entities[idx].velocity.dx *= -1
                }
                if invulnerableTimer <= 0 && mutationShieldTimer <= 0 {
                    let d = hypot(entities[idx].position.x - playerPosition.x, entities[idx].position.y - playerPosition.y)
                    if d < (entities[idx].radius + 0.036) {
                        integrity = max(0, integrity - 22)
                        combo = 0
                        invulnerableTimer = 1.1
                        spawnBurst(at: playerPosition, colorHex: 0xFF4D6D, count: 14)
                    }
                }

            case .nucleotide:
                let d = hypot(entities[idx].position.x - playerPosition.x, entities[idx].position.y - playerPosition.y)
                if d < 0.06 {
                    score += 50
                    energy = min(100, energy + 25)
                    spawnBurst(at: entities[idx].position, colorHex: spec.palette.coreHex, count: 10)
                    entities[idx].position = CGPoint(
                        x: CGFloat.random(in: 0.14...0.86),
                        y: CGFloat.random(in: 0.28...0.74)
                    )
                }

            default:
                break
            }
        }

        if dockedThisTick {
            progressCount += 1
            combo += 1
            score += 200 + combo * 40
            energy = min(100, energy + 20)
            spawnBurst(at: playerPosition, colorHex: spec.palette.primaryHex, count: 22)
            triggerNextFact()
            // Reset virus to top to start next replication cycle
            playerPosition = CGPoint(x: CGFloat.random(in: 0.25...0.75), y: 0.16)
            invulnerableTimer = 0.8

            if progressCount >= targetCount {
                let stars = computeStars(integrity: integrity)
                runState = .victory(stars: stars, score: score + Int(timeRemaining * 10))
                return
            }
        }

        if integrity <= 0 || timeRemaining <= 0 {
            runState = .defeat(score: score)
        }
    }

    // MARK: - Immune Defense Mode Simulation

    private func seedDefenseWave(_ wave: Int) {
        currentWave = wave
        spawnAccumulator = 0.15
    }

    private func stepDefense(dt: Double) {
        spawnAccumulator -= dt
        let speedScale = antiviralFreezeTimer > 0 ? 0.32 : (1.0 + Double(currentWave - 1) * 0.16)
        let activeViruses = entities.filter { $0.kind == .invadingVirus }.count

        if spawnAccumulator <= 0 && activeViruses < (4 + currentWave) && (progressCount + activeViruses) < targetCount {
            let spawnX = CGFloat.random(in: 0.12...0.88)
            let targetX: CGFloat = 0.5
            let targetY: CGFloat = 0.84
            let dx = targetX - spawnX
            let dy = targetY - 0.08
            let len = max(0.001, hypot(dx, dy))
            let baseSpeed = (0.14 + Double(spec.mission.difficulty) * 0.025) * spec.mission.invasionSpeed

            entities.append(
                ArenaEntity(
                    kind: .invadingVirus,
                    position: CGPoint(x: spawnX, y: 0.08),
                    velocity: CGVector(dx: (dx / len) * baseSpeed, dy: (dy / len) * baseSpeed),
                    radius: 0.044,
                    hp: (currentWave >= 3 && Int.random(in: 0...3) == 0) ? 2 : 1,
                    phase: Double.random(in: 0...6.28)
                )
            )
            spawnAccumulator = max(0.45, 1.25 - Double(currentWave) * 0.18)
        }

        var removeIndices: [Int] = []
        for idx in entities.indices {
            entities[idx].phase += dt * 4.0
            switch entities[idx].kind {
            case .invadingVirus:
                entities[idx].position.x += entities[idx].velocity.dx * dt * speedScale
                entities[idx].position.y += entities[idx].velocity.dy * dt * speedScale
                // Slight horizontal sway
                entities[idx].position.x += CGFloat(Foundation.sin(entities[idx].phase) * 0.025 * dt)

                let distToCell = hypot(entities[idx].position.x - 0.5, entities[idx].position.y - 0.84)
                if distToCell < 0.105 {
                    removeIndices.append(idx)
                    integrity = max(0, integrity - 16)
                    combo = 0
                    spawnBurst(at: entities[idx].position, colorHex: 0xFF4D6D, count: 16)
                }

            case .antibodyBolt:
                entities[idx].position.x += entities[idx].velocity.dx * dt
                entities[idx].position.y += entities[idx].velocity.dy * dt
                if entities[idx].position.y < 0 || entities[idx].position.y > 1 || entities[idx].position.x < 0 || entities[idx].position.x > 1 {
                    removeIndices.append(idx)
                }

            default:
                break
            }
        }

        for idx in removeIndices.sorted(by: >) {
            entities.remove(at: idx)
        }

        if integrity <= 0 {
            runState = .defeat(score: score)
            return
        }

        checkDefenseProgression()
    }

    private func registerDefenseKill(at position: CGPoint) {
        progressCount += 1
        combo += 1
        score += 90 + min(combo * 15, 150)
        energy = min(100, energy + 14)
        spawnBurst(at: position, colorHex: spec.palette.primaryHex, count: 14)
        if progressCount % 6 == 0 {
            triggerNextFact()
        }
        checkDefenseProgression()
    }

    private func checkDefenseProgression() {
        let waveSize = max(1, targetCount / max(1, totalWaves))
        let computedWave = min(totalWaves, (progressCount / waveSize) + 1)
        if computedWave > currentWave {
            currentWave = computedWave
            triggerNextFact()
        }
        if progressCount >= targetCount {
            let stars = computeStars(integrity: integrity)
            runState = .victory(stars: stars, score: score + Int(integrity * 5))
        }
    }

    // MARK: - Helpers

    private func triggerNextFact() {
        guard !spec.mission.battleFactKeys.isEmpty else { return }
        activeFactKey = spec.mission.battleFactKeys[factIndex % spec.mission.battleFactKeys.count]
        factIndex += 1
        factBannerTimer = 4.5
    }

    private func spawnBurst(at position: CGPoint, colorHex: UInt32, count: Int) {
        for _ in 0..<count {
            let angle = Double.random(in: 0...(Double.pi * 2))
            let speed = Double.random(in: 0.08...0.36)
            particles.append(
                MicroParticle(
                    position: position,
                    velocity: CGVector(dx: Foundation.cos(angle) * speed, dy: Foundation.sin(angle) * speed),
                    life: 0.48,
                    maxLife: 0.48,
                    radius: CGFloat.random(in: 2.5...6.0),
                    colorHex: colorHex
                )
            )
        }
    }

    private func updateParticles(dt: Double) {
        for idx in particles.indices {
            particles[idx].life -= dt
            particles[idx].position.x += particles[idx].velocity.dx * dt
            particles[idx].position.y += particles[idx].velocity.dy * dt
        }
        particles.removeAll { $0.life <= 0 }
    }

    func computeStars(integrity: Double) -> Int {
        if integrity >= 80 { return 3 }
        if integrity >= 45 { return 2 }
        return 1
    }
}
