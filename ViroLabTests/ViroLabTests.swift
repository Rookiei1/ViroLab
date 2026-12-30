import XCTest
import SceneKit
@testable import ViroLab

final class ViroLabTests: XCTestCase {

    func testCatalogHasEightDistinctViruses() {
        let all = VirusCatalog.all
        XCTAssertEqual(all.count, 8)
        let uniqueIDs = Set(all.map(\.id))
        XCTAssertEqual(uniqueIDs.count, 8)

        let freeCount = all.filter(\.isFree).count
        let proCount = all.filter { !$0.isFree }.count
        XCTAssertEqual(freeCount, 3)
        XCTAssertEqual(proCount, 5)
    }

    func testAllEight3DScenesBuildWithRegisteredParts() {
        for spec in VirusCatalog.all {
            let (scene, rig) = VirusSceneBuilder.buildScene(for: spec)
            XCTAssertNotNil(scene.rootNode.childNode(withName: "mainCamera", recursively: true))
            XCTAssertGreaterThan(rig.trackedNodes.count, 0, "Expected 3D tracked nodes for \(spec.id)")

            let registeredPartIDs = Set(rig.trackedNodes.map(\.partID))
            for part in spec.parts {
                XCTAssertTrue(
                    registeredPartIDs.contains(part.id),
                    "3D scene for \(spec.id.rawValue) missing part '\(part.id)'"
                )
            }

            // Exercise interactive rig operations
            rig.applyExplosion(0.75, animated: false)
            rig.applyCutaway(true)
            rig.highlight(partID: spec.parts.first?.id)
            rig.setLifecycleAnimation(true, virusID: spec.id)
            rig.setLifecycleAnimation(false, virusID: spec.id)
        }
    }

    func testDissectionQuizTargetsValidParts() {
        for spec in VirusCatalog.all {
            let partIDs = Set(spec.parts.map(\.id))
            XCTAssertEqual(spec.dissectionChallenges.count, 3)
            for q in spec.dissectionChallenges {
                XCTAssertTrue(partIDs.contains(q.targetPartID), "Invalid quiz target \(q.targetPartID) in \(spec.id)")
            }
        }
    }

    @MainActor
    func testInvasionEngineGameplayFlow() {
        let engine = MicroGameEngine(spec: VirusCatalog.influenzaA, mode: .invasion)
        XCTAssertEqual(engine.runState, .ready)
        engine.start()
        XCTAssertEqual(engine.runState, .playing)
        XCTAssertFalse(engine.entities.isEmpty)

        // Move player to receptor and step simulation
        if let receptor = engine.entities.first(where: { $0.kind == .receptorSlot }) {
            engine.movePlayer(to: receptor.position)
            engine.step(dt: 0.016)
            XCTAssertGreaterThanOrEqual(engine.progressCount, 1)
            XCTAssertGreaterThan(engine.score, 0)
        } else {
            XCTFail("Expected receptor slot in invasion arena")
        }
    }

    @MainActor
    func testDefenseEngineTapAndAntiviralPulse() {
        let engine = MicroGameEngine(spec: VirusCatalog.sarsCov2, mode: .defense)
        engine.start()
        // Advance time so viruses spawn
        for _ in 0..<40 {
            engine.step(dt: 0.03)
        }
        if let virus = engine.entities.first(where: { $0.kind == .invadingVirus }) {
            let hit = engine.tapArena(at: virus.position)
            XCTAssertTrue(hit)
            XCTAssertGreaterThan(engine.score, 0)
        }
        engine.energy = 80
        XCTAssertTrue(engine.triggerSpecialAbility())
        XCTAssertGreaterThan(engine.antiviralFreezeTimer, 0)
    }

    @MainActor
    func testProgressStorePersistenceAndReset() {
        let store = ProgressStore()
        store.resetAllProgress()
        store.markPartDiscovered(virusID: .phageT4, partID: "tail_sheath")
        store.recordMissionResult(virusID: .phageT4, mode: .invasion, stars: 3, score: 1500)
        XCTAssertEqual(store.record(for: .phageT4).discoveredPartIDs.contains("tail_sheath"), true)
        XCTAssertEqual(store.record(for: .phageT4).invasionBestStars, 3)
        store.resetAllProgress()
        XCTAssertEqual(store.totalStarsEarned, 0)
    }
}
