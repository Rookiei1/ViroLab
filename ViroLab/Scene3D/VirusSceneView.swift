import SceneKit
import SwiftUI
import UIKit

/// SwiftUI bridge hosting an interactive 60fps Cryo-EM SceneKit 3D bio-laboratory viewport.
struct VirusSceneView: UIViewRepresentable {
    let spec: VirusSpec
    let explosionFactor: Double
    let isCutaway: Bool
    let isLifecycleAnimating: Bool
    let selectedPartID: String?
    let resetToken: Int
    var cameraDistance: Float = 6.2
    var allowsTap: Bool = true
    var hapticsEnabled: Bool = true
    let onPartTapped: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(
            cameraDistance: cameraDistance,
            allowsTap: allowsTap,
            hapticsEnabled: hapticsEnabled,
            onPartTapped: onPartTapped
        )
    }

    func makeUIView(context: Context) -> SCNView {
        let scnView = SCNView()
        scnView.allowsCameraControl = true
        scnView.defaultCameraController.interactionMode = .orbitTurntable
        scnView.defaultCameraController.inertiaEnabled = true
        scnView.defaultCameraController.minimumVerticalAngle = -80
        scnView.defaultCameraController.maximumVerticalAngle = 80
        scnView.autoenablesDefaultLighting = false
        scnView.antialiasingMode = .multisampling4X
        scnView.isJitteringEnabled = true
        scnView.backgroundColor = ProceduralGeometry.uiColor(hex: 0x070B14)
        scnView.preferredFramesPerSecond = 60

        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        tap.cancelsTouchesInView = false
        scnView.addGestureRecognizer(tap)
        context.coordinator.scnView = scnView

        context.coordinator.loadVirus(spec: spec, in: scnView)
        return scnView
    }

    func updateUIView(_ scnView: SCNView, context: Context) {
        let coordinator = context.coordinator
        coordinator.onPartTapped = onPartTapped
        coordinator.allowsTap = allowsTap
        coordinator.hapticsEnabled = hapticsEnabled
        coordinator.cameraDistance = cameraDistance

        if coordinator.currentVirusID != spec.id {
            coordinator.loadVirus(spec: spec, in: scnView)
        }

        if coordinator.lastResetToken != resetToken {
            coordinator.lastResetToken = resetToken
            coordinator.resetCamera(in: scnView)
        }

        // Explosion factor + subtle step haptics when crossing thresholds
        let newExplode = Float(explosionFactor)
        if abs(newExplode - coordinator.lastExplosionFactor) > 0.001 {
            let oldBucket = Int(coordinator.lastExplosionFactor * 4.0)
            let newBucket = Int(newExplode * 4.0)
            if oldBucket != newBucket && coordinator.hapticsEnabled {
                UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.65)
            }
            coordinator.lastExplosionFactor = newExplode
            coordinator.rig?.applyExplosion(newExplode, animated: true)
        }

        if coordinator.lastCutawayState != isCutaway {
            coordinator.lastCutawayState = isCutaway
            coordinator.rig?.applyCutaway(isCutaway)
            if coordinator.hapticsEnabled {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred(intensity: 0.8)
            }
        }

        coordinator.rig?.highlight(partID: selectedPartID)

        if coordinator.lastLifecycleState != isLifecycleAnimating {
            coordinator.lastLifecycleState = isLifecycleAnimating
            coordinator.rig?.setLifecycleAnimation(isLifecycleAnimating, virusID: spec.id)
        }
    }

    final class Coordinator: NSObject {
        weak var scnView: SCNView?
        var currentVirusID: VirusID?
        var rig: VirusModelRig?
        var cameraDistance: Float
        var allowsTap: Bool
        var hapticsEnabled: Bool
        var lastResetToken: Int = 0
        var lastLifecycleState: Bool = false
        var lastCutawayState: Bool = false
        var lastExplosionFactor: Float = 0.0
        var onPartTapped: (String) -> Void

        init(
            cameraDistance: Float,
            allowsTap: Bool,
            hapticsEnabled: Bool,
            onPartTapped: @escaping (String) -> Void
        ) {
            self.cameraDistance = cameraDistance
            self.allowsTap = allowsTap
            self.hapticsEnabled = hapticsEnabled
            self.onPartTapped = onPartTapped
        }

        func loadVirus(spec: VirusSpec, in scnView: SCNView) {
            let (scene, newRig) = VirusSceneBuilder.buildScene(
                for: spec,
                cameraDistance: cameraDistance,
                includeBokeh: true,
                autoSpin: true
            )
            scnView.scene = scene
            self.rig = newRig
            self.currentVirusID = spec.id
            self.lastLifecycleState = false
            self.lastCutawayState = false
            self.lastExplosionFactor = 0.0
        }

        func resetCamera(in scnView: SCNView) {
            guard let pov = scnView.pointOfView else { return }
            SCNTransaction.begin()
            SCNTransaction.animationDuration = 0.45
            pov.position = SCNVector3(0, 0.32, cameraDistance)
            pov.look(at: SCNVector3(0, 0, 0))
            SCNTransaction.commit()
        }

        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard allowsTap, let scnView = scnView else { return }
            let location = gesture.location(in: scnView)
            let hits = scnView.hitTest(location, options: [
                .searchMode: SCNHitTestSearchMode.closest.rawValue,
                .ignoreHiddenNodes: true
            ])
            if let hit = hits.first, let partID = VirusModelRig.partID(from: hit.node) {
                if hapticsEnabled {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                }
                onPartTapped(partID)
            }
        }
    }
}
