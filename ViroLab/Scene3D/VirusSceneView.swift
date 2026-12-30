import SwiftUI
import SceneKit

/// SwiftUI bridge hosting an interactive 60fps SceneKit 3D bio-laboratory viewport.
struct VirusSceneView: UIViewRepresentable {
    let spec: VirusSpec
    let explosionFactor: Double
    let isCutaway: Bool
    let isLifecycleAnimating: Bool
    let selectedPartID: String?
    let resetToken: Int
    let onPartTapped: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onPartTapped: onPartTapped)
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
        scnView.backgroundColor = ProceduralGeometry.uiColor(hex: 0x060B14)
        scnView.preferredFramesPerSecond = 60

        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        scnView.addGestureRecognizer(tap)
        context.coordinator.scnView = scnView

        context.coordinator.loadVirus(spec: spec, in: scnView)
        return scnView
    }

    func updateUIView(_ scnView: SCNView, context: Context) {
        context.coordinator.onPartTapped = onPartTapped

        if context.coordinator.currentVirusID != spec.id {
            context.coordinator.loadVirus(spec: spec, in: scnView)
        }

        if context.coordinator.lastResetToken != resetToken {
            context.coordinator.lastResetToken = resetToken
            context.coordinator.resetCamera(in: scnView)
        }

        context.coordinator.rig?.applyExplosion(Float(explosionFactor), animated: true)
        context.coordinator.rig?.applyCutaway(isCutaway)
        context.coordinator.rig?.highlight(partID: selectedPartID)

        if context.coordinator.lastLifecycleState != isLifecycleAnimating {
            context.coordinator.lastLifecycleState = isLifecycleAnimating
            context.coordinator.rig?.setLifecycleAnimation(isLifecycleAnimating, virusID: spec.id)
        }
    }

    final class Coordinator: NSObject {
        weak var scnView: SCNView?
        var currentVirusID: VirusID?
        var rig: VirusModelRig?
        var lastResetToken: Int = 0
        var lastLifecycleState: Bool = false
        var onPartTapped: (String) -> Void

        init(onPartTapped: @escaping (String) -> Void) {
            self.onPartTapped = onPartTapped
        }

        func loadVirus(spec: VirusSpec, in scnView: SCNView) {
            let (scene, newRig) = VirusSceneBuilder.buildScene(for: spec)
            scnView.scene = scene
            self.rig = newRig
            self.currentVirusID = spec.id
            self.lastLifecycleState = false
        }

        func resetCamera(in scnView: SCNView) {
            guard let pov = scnView.pointOfView else { return }
            SCNTransaction.begin()
            SCNTransaction.animationDuration = 0.45
            pov.position = SCNVector3(0, 0.35, 6.4)
            pov.look(at: SCNVector3(0, 0, 0))
            SCNTransaction.commit()
        }

        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard let scnView = scnView else { return }
            let location = gesture.location(in: scnView)
            let hits = scnView.hitTest(location, options: [
                .searchMode: SCNHitTestSearchMode.closest.rawValue,
                .ignoreHiddenNodes: true
            ])
            if let hit = hits.first, let partID = VirusModelRig.partID(from: hit.node) {
                onPartTapped(partID)
            }
        }
    }
}
