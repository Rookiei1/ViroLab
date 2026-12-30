import SceneKit
import UIKit

/// Tracks interactive metadata for each named sub-assembly in a generated 3D virus model.
final class VirusModelRig {
    struct TrackedNode {
        let node: SCNNode
        let partID: String
        let basePosition: SCNVector3
        let explodeOffset: SCNVector3
        let isOuterShell: Bool
        let defaultOpacity: CGFloat
    }

    let rootNode = SCNNode()
    private(set) var trackedNodes: [TrackedNode] = []
    private(set) var materialsByPart: [String: [SCNMaterial]] = [:]
    private(set) var defaultEmissionByMaterial: [ObjectIdentifier: CGFloat] = [:]

    func register(
        node: SCNNode,
        partID: String,
        explodeOffset: SCNVector3,
        isOuterShell: Bool = false,
        defaultOpacity: CGFloat = 1.0
    ) {
        tagHierarchy(node: node, partID: partID)
        trackedNodes.append(
            TrackedNode(
                node: node,
                partID: partID,
                basePosition: node.position,
                explodeOffset: explodeOffset,
                isOuterShell: isOuterShell,
                defaultOpacity: defaultOpacity
            )
        )
        collectMaterials(from: node, partID: partID)
    }

    private func tagHierarchy(node: SCNNode, partID: String) {
        node.name = "part:\(partID)"
        for child in node.childNodes {
            tagHierarchy(node: child, partID: partID)
        }
    }

    private func collectMaterials(from node: SCNNode, partID: String) {
        if let mats = node.geometry?.materials {
            for mat in mats {
                let key = ObjectIdentifier(mat)
                if defaultEmissionByMaterial[key] == nil {
                    defaultEmissionByMaterial[key] = mat.emission.intensity
                }
                materialsByPart[partID, default: []].append(mat)
            }
        }
        for child in node.childNodes {
            collectMaterials(from: child, partID: partID)
        }
    }

    func applyExplosion(_ factor: Float, animated: Bool = true) {
        let clamped = max(0, min(1, factor))
        SCNTransaction.begin()
        SCNTransaction.animationDuration = animated ? 0.16 : 0.0
        for item in trackedNodes {
            item.node.position = ProceduralGeometry.add(
                item.basePosition,
                ProceduralGeometry.scale(item.explodeOffset, clamped)
            )
        }
        SCNTransaction.commit()
    }

    func applyCutaway(_ enabled: Bool) {
        SCNTransaction.begin()
        SCNTransaction.animationDuration = 0.28
        for item in trackedNodes where item.isOuterShell {
            item.node.opacity = enabled ? 0.22 : item.defaultOpacity
        }
        SCNTransaction.commit()
    }

    func highlight(partID: String?) {
        SCNTransaction.begin()
        SCNTransaction.animationDuration = 0.24
        for (pid, mats) in materialsByPart {
            let isTarget = (partID != nil && pid == partID)
            let isDimmed = (partID != nil && pid != partID)
            for mat in mats {
                let baseEmission = defaultEmissionByMaterial[ObjectIdentifier(mat)] ?? 0.2
                if isTarget {
                    mat.emission.intensity = max(0.95, baseEmission * 3.5)
                } else if isDimmed {
                    mat.emission.intensity = baseEmission * 0.35
                } else {
                    mat.emission.intensity = baseEmission
                }
            }
        }
        SCNTransaction.commit()
    }

    func setLifecycleAnimation(_ active: Bool, virusID: VirusID) {
        rootNode.removeAction(forKey: "lifecycle_root")
        for item in trackedNodes {
            item.node.removeAction(forKey: "lifecycle_part")
        }
        guard active else { return }

        // Subtle bio-oscillation plus morphology-specific animation
        let pulseUp = SCNAction.scale(to: 1.045, duration: 1.1)
        pulseUp.timingMode = .easeInEaseOut
        let pulseDown = SCNAction.scale(to: 0.97, duration: 1.1)
        pulseDown.timingMode = .easeInEaseOut
        rootNode.runAction(.repeatForever(.sequence([pulseUp, pulseDown])), forKey: "lifecycle_root")

        if virusID == .phageT4 {
            // Contractile tail sheath injection stroke!
            for item in trackedNodes where item.partID == "tail_sheath" {
                let compress = SCNAction.scale(to: 0.85, duration: 0.7)
                compress.timingMode = .easeInEaseOut
                let release = SCNAction.scale(to: 1.0, duration: 0.9)
                release.timingMode = .easeInEaseOut
                item.node.runAction(.repeatForever(.sequence([compress, release])), forKey: "lifecycle_part")
            }
            for item in trackedNodes where item.partID == "dna_payload" {
                let inject = SCNAction.moveBy(x: 0, y: -0.45, z: 0, duration: 0.7)
                let reset = SCNAction.moveBy(x: 0, y: 0.45, z: 0, duration: 0.9)
                item.node.runAction(.repeatForever(.sequence([inject, reset])), forKey: "lifecycle_part")
            }
        }
    }

    static func partID(from hitNode: SCNNode) -> String? {
        var current: SCNNode? = hitNode
        while let node = current {
            if let name = node.name, name.hasPrefix("part:") {
                return String(name.dropFirst(5))
            }
            current = node.parent
        }
        return nil
    }
}

/// Constructs distinct, scientifically recognizable 3D SceneKit rigs for all 8 viruses in ViroLab.
enum VirusSceneBuilder {

    static func buildScene(for spec: VirusSpec) -> (SCNScene, VirusModelRig) {
        let scene = SCNScene()
        scene.background.contents = ProceduralGeometry.uiColor(hex: 0x060B14)

        // Camera
        let cameraNode = SCNNode()
        cameraNode.name = "mainCamera"
        let camera = SCNCamera()
        camera.fieldOfView = 42
        camera.zNear = 0.1
        camera.zFar = 100
        camera.wantsHDR = true
        camera.bloomIntensity = 0.45
        camera.bloomThreshold = 0.75
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 0.35, 6.4)
        cameraNode.look(at: SCNVector3(0, 0, 0))
        scene.rootNode.addChildNode(cameraNode)

        // Three-point bio-microscopy lighting
        addLights(to: scene, accentHex: spec.palette.primaryHex)

        // Subtle floating depth particles
        addAmbientMicroDust(to: scene, accentHex: spec.palette.primaryHex)

        // Build specific virus rig
        let rig: VirusModelRig
        switch spec.id {
        case .influenzaA: rig = buildInfluenzaA(spec)
        case .sarsCov2: rig = buildSarsCov2(spec)
        case .phageT4: rig = buildPhageT4(spec)
        case .hiv1: rig = buildHIV1(spec)
        case .adenovirus: rig = buildAdenovirus(spec)
        case .ebola: rig = buildEbola(spec)
        case .rabies: rig = buildRabies(spec)
        case .hbv: rig = buildHBV(spec)
        }

        // Gentle idle auto-rotation
        let spin = SCNAction.rotateBy(x: 0, y: CGFloat.pi * 2, z: 0, duration: 28)
        rig.rootNode.runAction(.repeatForever(spin), forKey: "idleSpin")
        scene.rootNode.addChildNode(rig.rootNode)

        return (scene, rig)
    }

    private static func addLights(to scene: SCNScene, accentHex: UInt32) {
        let keyLight = SCNNode()
        keyLight.light = SCNLight()
        keyLight.light?.type = .omni
        keyLight.light?.intensity = 1250
        keyLight.light?.color = UIColor(white: 0.96, alpha: 1)
        keyLight.position = SCNVector3(4.5, 5.5, 6.0)
        scene.rootNode.addChildNode(keyLight)

        let rimLight = SCNNode()
        rimLight.light = SCNLight()
        rimLight.light?.type = .omni
        rimLight.light?.intensity = 950
        rimLight.light?.color = ProceduralGeometry.uiColor(hex: accentHex)
        rimLight.position = SCNVector3(-5.0, 2.0, -4.5)
        scene.rootNode.addChildNode(rimLight)

        let fillLight = SCNNode()
        fillLight.light = SCNLight()
        fillLight.light?.type = .omni
        fillLight.light?.intensity = 420
        fillLight.light?.color = UIColor(red: 0.55, green: 0.72, blue: 0.95, alpha: 1)
        fillLight.position = SCNVector3(-2.5, -4.5, 4.0)
        scene.rootNode.addChildNode(fillLight)

        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = 300
        ambient.light?.color = UIColor(red: 0.14, green: 0.22, blue: 0.34, alpha: 1)
        scene.rootNode.addChildNode(ambient)
    }

    private static func addAmbientMicroDust(to scene: SCNScene, accentHex: UInt32) {
        let dustRoot = SCNNode()
        let mat = ProceduralGeometry.bioMaterial(hex: accentHex, opacity: 0.28, roughness: 0.9, emissionIntensity: 0.7)
        let dotGeom = SCNSphere(radius: 0.028)
        dotGeom.segmentCount = 8
        dotGeom.materials = [mat]

        let points = ProceduralGeometry.fibonacciSpherePoints(count: 26)
        for (idx, p) in points.enumerated() {
            let r: Float = 4.2 + Float(idx % 5) * 0.55
            let node = SCNNode(geometry: dotGeom)
            node.position = ProceduralGeometry.scale(p, r)
            dustRoot.addChildNode(node)
        }
        let drift = SCNAction.rotateBy(x: 0.4, y: -CGFloat.pi * 2, z: 0.2, duration: 65)
        dustRoot.runAction(.repeatForever(drift))
        scene.rootNode.addChildNode(dustRoot)
    }

    // MARK: - 1. Influenza A (Enveloped Sphere + HA/NA Spikes + 8 Segmented RNA Coils)

    private static func buildInfluenzaA(_ spec: VirusSpec) -> VirusModelRig {
        let rig = VirusModelRig()
        let envRadius: Float = 1.25

        // Outer lipid bilayer envelope
        let envMat = ProceduralGeometry.bioMaterial(hex: 0x1E6091, opacity: 0.88, roughness: 0.42, metalness: 0.08, emissionIntensity: 0.18, doubleSided: true)
        let envGeom = SCNSphere(radius: CGFloat(envRadius))
        envGeom.segmentCount = 36
        envGeom.materials = [envMat]
        let envNode = SCNNode(geometry: envGeom)
        rig.rootNode.addChildNode(envNode)
        rig.register(node: envNode, partID: "lipid_envelope", explodeOffset: SCNVector3(0, 0, -0.75), isOuterShell: true, defaultOpacity: 0.88)

        // HA (Hemagglutinin - trimeric rounded club) and NA (Neuraminidase - square-headed mushroom)
        let haMat = ProceduralGeometry.bioMaterial(hex: 0x26D8F0, roughness: 0.28, emissionIntensity: 0.42)
        let naMat = ProceduralGeometry.bioMaterial(hex: 0xFF9F1C, roughness: 0.25, emissionIntensity: 0.5)
        let directions = ProceduralGeometry.fibonacciSpherePoints(count: 46)

        for (idx, dir) in directions.enumerated() {
            let isNA = (idx % 3 == 0)
            let spike = SCNNode()
            let stalk = SCNCylinder(radius: isNA ? 0.032 : 0.038, height: isNA ? 0.36 : 0.32)
            stalk.radialSegmentCount = 10
            stalk.materials = [isNA ? naMat : haMat]
            let stalkNode = SCNNode(geometry: stalk)
            stalkNode.position = SCNVector3(0, isNA ? 0.18 : 0.16, 0)
            spike.addChildNode(stalkNode)

            if isNA {
                // Boxy tetramer mushroom head
                let head = SCNBox(width: 0.17, height: 0.09, length: 0.17, chamferRadius: 0.025)
                head.materials = [naMat]
                let headNode = SCNNode(geometry: head)
                headNode.position = SCNVector3(0, 0.38, 0)
                spike.addChildNode(headNode)
            } else {
                // Trimeric 3-lobe head
                for lobe in 0..<3 {
                    let a = Float(lobe) * (2.0 * Float.pi / 3.0)
                    let sphere = SCNSphere(radius: 0.068)
                    sphere.segmentCount = 12
                    sphere.materials = [haMat]
                    let lobeNode = SCNNode(geometry: sphere)
                    lobeNode.position = SCNVector3(cos(a) * 0.048, 0.34, sin(a) * 0.048)
                    spike.addChildNode(lobeNode)
                }
            }

            spike.position = ProceduralGeometry.scale(dir, envRadius - 0.02)
            spike.orientation = ProceduralGeometry.quaternion(fromYAxisTo: dir)
            rig.rootNode.addChildNode(spike)
            rig.register(
                node: spike,
                partID: isNA ? "na_spike" : "ha_spike",
                explodeOffset: ProceduralGeometry.scale(dir, isNA ? 1.1 : 0.85)
            )
        }

        // 8 Segmented RNA Ribonucleoprotein (RNP) rods arranged inside core
        let rnaMat = ProceduralGeometry.bioMaterial(hex: 0x72EFDD, roughness: 0.2, emissionIntensity: 0.65)
        for seg in 0..<8 {
            let angle = Float(seg) * (2.0 * Float.pi / 8.0)
            let ringR: Float = seg == 0 ? 0.0 : 0.44
            let segHeight: Float = 0.78 + Float(seg % 3) * 0.14
            let helix = ProceduralGeometry.makeHelixNode(
                turns: 3.5,
                radius: 0.065,
                height: segHeight,
                tubeRadius: 0.024,
                segments: 24,
                material: rnaMat,
                partTag: "part:rna_segments"
            )
            let basePos = SCNVector3(cos(angle) * ringR, 0, sin(angle) * ringR)
            helix.position = basePos
            rig.rootNode.addChildNode(helix)
            let outDir = seg == 0 ? SCNVector3(0, 0.9, 0) : SCNVector3(cos(angle) * 0.95, 0.15, sin(angle) * 0.95)
            rig.register(node: helix, partID: "rna_segments", explodeOffset: outDir)
        }

        return rig
    }

    // MARK: - 2. SARS-CoV-2 (Crown Trimeric S-Protein + M/E Membrane + Helical RNA)

    private static func buildSarsCov2(_ spec: VirusSpec) -> VirusModelRig {
        let rig = VirusModelRig()
        let envRadius: Float = 1.22

        let envMat = ProceduralGeometry.bioMaterial(hex: 0x2B4162, opacity: 0.9, roughness: 0.48, metalness: 0.1, emissionIntensity: 0.14, doubleSided: true)
        let envGeom = SCNSphere(radius: CGFloat(envRadius))
        envGeom.segmentCount = 36
        envGeom.materials = [envMat]
        let envNode = SCNNode(geometry: envGeom)
        rig.rootNode.addChildNode(envNode)
        rig.register(node: envNode, partID: "lipid_envelope", explodeOffset: SCNVector3(0, 0, -0.7), isOuterShell: true, defaultOpacity: 0.9)

        // Iconic Crown Spike (S) Trimers
        let sMat = ProceduralGeometry.bioMaterial(hex: 0xFF4D6D, roughness: 0.25, emissionIntensity: 0.5)
        let sDirs = ProceduralGeometry.fibonacciSpherePoints(count: 30)
        for dir in sDirs {
            let spike = SCNNode()
            let stalk = SCNCylinder(radius: 0.032, height: 0.34)
            stalk.radialSegmentCount = 10
            stalk.materials = [sMat]
            let stalkNode = SCNNode(geometry: stalk)
            stalkNode.position = SCNVector3(0, 0.17, 0)
            spike.addChildNode(stalkNode)

            // Wide crown bulb made of 3 tilted petals
            for k in 0..<3 {
                let a = Float(k) * (2.0 * Float.pi / 3.0)
                let petal = SCNCapsule(capRadius: 0.068, height: 0.19)
                petal.materials = [sMat]
                let pNode = SCNNode(geometry: petal)
                pNode.position = SCNVector3(cos(a) * 0.065, 0.38, sin(a) * 0.065)
                pNode.eulerAngles = SCNVector3(sin(a) * 0.45, 0, -cos(a) * 0.45)
                spike.addChildNode(pNode)
            }

            spike.position = ProceduralGeometry.scale(dir, envRadius - 0.02)
            spike.orientation = ProceduralGeometry.quaternion(fromYAxisTo: dir)
            rig.rootNode.addChildNode(spike)
            rig.register(node: spike, partID: "s_protein", explodeOffset: ProceduralGeometry.scale(dir, 0.95))
        }

        // M & E small membrane proteins embedded on surface
        let meMat = ProceduralGeometry.bioMaterial(hex: 0xFF8FA3, roughness: 0.3, emissionIntensity: 0.38)
        let meDirs = ProceduralGeometry.fibonacciSpherePoints(count: 22)
        for (i, dir) in meDirs.enumerated() where i % 2 == 0 {
            let bump = SCNCapsule(capRadius: 0.048, height: 0.14)
            bump.materials = [meMat]
            let node = SCNNode(geometry: bump)
            node.position = ProceduralGeometry.scale(dir, envRadius + 0.02)
            node.orientation = ProceduralGeometry.quaternion(fromYAxisTo: dir)
            rig.rootNode.addChildNode(node)
            rig.register(node: node, partID: "m_e_protein", explodeOffset: ProceduralGeometry.scale(dir, 0.55))
        }

        // Coiled positive-sense ssRNA + Nucleocapsid beads inside
        let rnaMat = ProceduralGeometry.bioMaterial(hex: 0xFFD166, roughness: 0.22, emissionIntensity: 0.65)
        let coil = ProceduralGeometry.makeHelixNode(
            turns: 5.0,
            radius: 0.52,
            height: 1.15,
            tubeRadius: 0.042,
            segments: 60,
            material: rnaMat,
            partTag: "part:n_rna_core"
        )
        rig.rootNode.addChildNode(coil)
        rig.register(node: coil, partID: "n_rna_core", explodeOffset: SCNVector3(0, 0.85, 0.55))

        return rig
    }

    // MARK: - 3. Bacteriophage T4 (Elongated Icosahedral Head + Contractile Sheath + 6 Spider Legs)

    private static func buildPhageT4(_ spec: VirusSpec) -> VirusModelRig {
        let rig = VirusModelRig()

        // Elongated Icosahedral Head
        let headMat = ProceduralGeometry.bioMaterial(hex: 0x06D6A0, opacity: 0.82, roughness: 0.22, metalness: 0.25, emissionIntensity: 0.3, doubleSided: true)
        let headGeom = ProceduralGeometry.makeIcosahedron(radius: 0.72, yStretch: 1.32, material: headMat)
        let headNode = SCNNode(geometry: headGeom)
        headNode.position = SCNVector3(0, 1.15, 0)
        rig.rootNode.addChildNode(headNode)
        rig.register(node: headNode, partID: "icosa_head", explodeOffset: SCNVector3(0, 0.85, 0), isOuterShell: true, defaultOpacity: 0.82)

        // Tightly coiled dsDNA payload inside head
        let dnaMat = ProceduralGeometry.bioMaterial(hex: 0xB5FF4D, roughness: 0.2, emissionIntensity: 0.8)
        let dnaNode = ProceduralGeometry.makeHelixNode(
            turns: 5.5,
            radius: 0.32,
            height: 1.05,
            tubeRadius: 0.032,
            segments: 48,
            material: dnaMat,
            partTag: "part:dna_payload"
        )
        dnaNode.position = SCNVector3(0, 1.15, 0)
        rig.rootNode.addChildNode(dnaNode)
        rig.register(node: dnaNode, partID: "dna_payload", explodeOffset: SCNVector3(0.95, 0.85, 0.3))

        // Collar + Stacked Contractile Tail Sheath + Inner Injection Tube
        let sheathMat = ProceduralGeometry.bioMaterial(hex: 0x118AB2, roughness: 0.28, metalness: 0.35, emissionIntensity: 0.32)
        let sheathContainer = SCNNode()
        sheathContainer.position = SCNVector3(0, -0.35, 0)

        let collar = SCNTorus(ringRadius: 0.24, pipeRadius: 0.055)
        collar.materials = [sheathMat]
        let collarNode = SCNNode(geometry: collar)
        collarNode.position = SCNVector3(0, 0.62, 0)
        sheathContainer.addChildNode(collarNode)

        let coreTube = SCNCylinder(radius: 0.09, height: 1.35)
        coreTube.materials = [ProceduralGeometry.bioMaterial(hex: 0x073B4C, roughness: 0.4, emissionIntensity: 0.2)]
        sheathContainer.addChildNode(SCNNode(geometry: coreTube))

        for ringIdx in 0..<8 {
            let y = 0.45 - Float(ringIdx) * 0.145
            let ring = SCNTorus(ringRadius: 0.21, pipeRadius: 0.048)
            ring.materials = [sheathMat]
            let rNode = SCNNode(geometry: ring)
            rNode.position = SCNVector3(0, y, 0)
            sheathContainer.addChildNode(rNode)
        }

        // Hexagonal Baseplate
        let basePlate = SCNCylinder(radius: 0.34, height: 0.12)
        basePlate.radialSegmentCount = 6
        basePlate.materials = [sheathMat]
        let baseNode = SCNNode(geometry: basePlate)
        baseNode.position = SCNVector3(0, -0.68, 0)
        sheathContainer.addChildNode(baseNode)

        rig.rootNode.addChildNode(sheathContainer)
        rig.register(node: sheathContainer, partID: "tail_sheath", explodeOffset: SCNVector3(0, -0.25, 0))

        // 6 Articulated Spider-like Tail Fibers
        let fiberMat = ProceduralGeometry.bioMaterial(hex: 0x4CC9F0, roughness: 0.22, metalness: 0.3, emissionIntensity: 0.55)
        for i in 0..<6 {
            let angle = Float(i) * (2.0 * Float.pi / 6.0)
            let fiberGroup = SCNNode()
            let anchor = SCNVector3(cos(angle) * 0.30, -1.03, sin(angle) * 0.30)
            let knee = SCNVector3(cos(angle) * 0.95, -0.65, sin(angle) * 0.95)
            let foot = SCNVector3(cos(angle) * 1.28, -1.72, sin(angle) * 1.28)

            let upperLeg = ProceduralGeometry.makeSegmentCylinder(from: anchor, to: knee, radius: 0.03, material: fiberMat)
            let lowerLeg = ProceduralGeometry.makeSegmentCylinder(from: knee, to: foot, radius: 0.024, material: fiberMat)
            let joint = SCNSphere(radius: 0.048)
            joint.materials = [fiberMat]
            let jointNode = SCNNode(geometry: joint)
            jointNode.position = knee

            fiberGroup.addChildNode(upperLeg)
            fiberGroup.addChildNode(lowerLeg)
            fiberGroup.addChildNode(jointNode)

            rig.rootNode.addChildNode(fiberGroup)
            rig.register(
                node: fiberGroup,
                partID: "tail_fibers",
                explodeOffset: SCNVector3(cos(angle) * 0.75, -0.55, sin(angle) * 0.75)
            )
        }

        return rig
    }

    // MARK: - 4. HIV-1 (Sparse gp120 Spikes + Iconic Conical p24 Capsid + Dual RNA + RT)

    private static func buildHIV1(_ spec: VirusSpec) -> VirusModelRig {
        let rig = VirusModelRig()
        let envRadius: Float = 1.28

        let envMat = ProceduralGeometry.bioMaterial(hex: 0x482673, opacity: 0.8, roughness: 0.4, emissionIntensity: 0.22, doubleSided: true)
        let envNode = SCNNode(geometry: SCNSphere(radius: CGFloat(envRadius)))
        envNode.geometry?.materials = [envMat]
        rig.rootNode.addChildNode(envNode)
        rig.register(node: envNode, partID: "lipid_envelope", explodeOffset: SCNVector3(0, 0, -0.85), isOuterShell: true, defaultOpacity: 0.8)

        // Sparse gp120/gp41 spikes (~18, scientifically sparser than influenza/COVID)
        let gpMat = ProceduralGeometry.bioMaterial(hex: 0xF15BB5, roughness: 0.24, emissionIntensity: 0.55)
        for dir in ProceduralGeometry.fibonacciSpherePoints(count: 18) {
            let spike = SCNNode()
            let stalk = SCNCylinder(radius: 0.036, height: 0.26)
            stalk.materials = [gpMat]
            let stalkNode = SCNNode(geometry: stalk)
            stalkNode.position = SCNVector3(0, 0.13, 0)
            spike.addChildNode(stalkNode)

            for k in 0..<3 {
                let a = Float(k) * (2.0 * Float.pi / 3.0)
                let cap = SCNSphere(radius: 0.082)
                cap.segmentCount = 12
                cap.materials = [gpMat]
                let cNode = SCNNode(geometry: cap)
                cNode.position = SCNVector3(cos(a) * 0.068, 0.28, sin(a) * 0.068)
                spike.addChildNode(cNode)
            }
            spike.position = ProceduralGeometry.scale(dir, envRadius - 0.02)
            spike.orientation = ProceduralGeometry.quaternion(fromYAxisTo: dir)
            rig.rootNode.addChildNode(spike)
            rig.register(node: spike, partID: "gp120_spike", explodeOffset: ProceduralGeometry.scale(dir, 0.95))
        }

        // Iconic Conical p24 Capsid (truncated cone)
        let capsidMat = ProceduralGeometry.bioMaterial(hex: 0x9B5DE5, opacity: 0.72, roughness: 0.25, metalness: 0.2, emissionIntensity: 0.35, doubleSided: true)
        let cone = SCNCone(topRadius: 0.24, bottomRadius: 0.54, height: 1.38)
        cone.radialSegmentCount = 18
        cone.materials = [capsidMat]
        let coneNode = SCNNode(geometry: cone)
        coneNode.eulerAngles = SCNVector3(0, 0, 0.24)
        rig.rootNode.addChildNode(coneNode)
        rig.register(node: coneNode, partID: "conical_capsid", explodeOffset: SCNVector3(-0.45, 0.3, 0.35), isOuterShell: false, defaultOpacity: 0.72)

        // Two copies of ssRNA + Reverse Transcriptase enzyme spheres
        let rtMat = ProceduralGeometry.bioMaterial(hex: 0xFEE440, roughness: 0.2, emissionIntensity: 0.75)
        let coreGroup = SCNNode()
        for offset in [-0.12, 0.12] as [Float] {
            let strand = ProceduralGeometry.makeHelixNode(
                turns: 3.5,
                radius: 0.075,
                height: 0.92,
                tubeRadius: 0.022,
                segments: 28,
                material: rtMat,
                partTag: "part:rt_rna_core"
            )
            strand.position = SCNVector3(offset, -0.04, 0)
            coreGroup.addChildNode(strand)
        }
        for y in [-0.28, 0.18] as [Float] {
            let enzyme = SCNSphere(radius: 0.11)
            enzyme.materials = [ProceduralGeometry.bioMaterial(hex: 0x00F5D4, roughness: 0.2, emissionIntensity: 0.8)]
            let eNode = SCNNode(geometry: enzyme)
            eNode.position = SCNVector3(0, y, 0.08)
            coreGroup.addChildNode(eNode)
        }
        coreGroup.eulerAngles = SCNVector3(0, 0, 0.24)
        rig.rootNode.addChildNode(coreGroup)
        rig.register(node: coreGroup, partID: "rt_rna_core", explodeOffset: SCNVector3(0.75, 0.35, 0.65))

        return rig
    }

    // MARK: - 5. Adenovirus (Naked Icosahedron + 12 Vertex Pentons + 12 Antenna Fibers)

    private static func buildAdenovirus(_ spec: VirusSpec) -> VirusModelRig {
        let rig = VirusModelRig()
        let radius: Float = 1.28

        // Naked icosahedral hexon capsid
        let hexonMat = ProceduralGeometry.bioMaterial(hex: 0x4361EE, opacity: 0.9, roughness: 0.24, metalness: 0.38, emissionIntensity: 0.26, doubleSided: true)
        let shellGeom = ProceduralGeometry.makeIcosahedron(radius: radius, material: hexonMat)
        let shellNode = SCNNode(geometry: shellGeom)
        rig.rootNode.addChildNode(shellNode)
        rig.register(node: shellNode, partID: "hexon_shell", explodeOffset: SCNVector3(0, 0, -0.5), isOuterShell: true, defaultOpacity: 0.9)

        // 12 Vertices: Penton base + Fiber antenna with knob
        let pentonMat = ProceduralGeometry.bioMaterial(hex: 0x7209B7, roughness: 0.25, metalness: 0.3, emissionIntensity: 0.48)
        let fiberMat = ProceduralGeometry.bioMaterial(hex: 0x4CC9F0, roughness: 0.18, metalness: 0.4, emissionIntensity: 0.68)

        for v in ProceduralGeometry.icosahedronVertices() {
            // Penton vertex cap
            let penton = SCNCylinder(radius: 0.14, height: 0.16)
            penton.radialSegmentCount = 5
            penton.materials = [pentonMat]
            let pNode = SCNNode(geometry: penton)
            pNode.position = ProceduralGeometry.scale(v, radius)
            pNode.orientation = ProceduralGeometry.quaternion(fromYAxisTo: v)
            rig.rootNode.addChildNode(pNode)
            rig.register(node: pNode, partID: "penton_base", explodeOffset: ProceduralGeometry.scale(v, 0.5))

            // Antenna fiber + receptor-binding knob
            let fiberGroup = SCNNode()
            let shaft = SCNCylinder(radius: 0.025, height: 0.65)
            shaft.materials = [fiberMat]
            let shaftNode = SCNNode(geometry: shaft)
            shaftNode.position = SCNVector3(0, 0.34, 0)
            fiberGroup.addChildNode(shaftNode)

            let knob = SCNSphere(radius: 0.095)
            knob.segmentCount = 14
            knob.materials = [fiberMat]
            let knobNode = SCNNode(geometry: knob)
            knobNode.position = SCNVector3(0, 0.68, 0)
            fiberGroup.addChildNode(knobNode)

            fiberGroup.position = ProceduralGeometry.scale(v, radius + 0.04)
            fiberGroup.orientation = ProceduralGeometry.quaternion(fromYAxisTo: v)
            rig.rootNode.addChildNode(fiberGroup)
            rig.register(node: fiberGroup, partID: "fiber_antenna", explodeOffset: ProceduralGeometry.scale(v, 1.05))
        }

        // Linear dsDNA condensed core
        let dnaMat = ProceduralGeometry.bioMaterial(hex: 0xF72585, roughness: 0.2, emissionIntensity: 0.72)
        let dnaCore = ProceduralGeometry.makeHelixNode(
            turns: 4.5,
            radius: 0.42,
            height: 0.95,
            tubeRadius: 0.04,
            segments: 46,
            material: dnaMat,
            partTag: "part:dsdna_core"
        )
        rig.rootNode.addChildNode(dnaCore)
        rig.register(node: dnaCore, partID: "dsdna_core", explodeOffset: SCNVector3(0, 0.95, 0.7))

        return rig
    }

    // MARK: - 6. Ebola Virus (Shepherd's Crook Filamentous Envelope + GP Trimers + Helical Core)

    private static func buildEbola(_ spec: VirusSpec) -> VirusModelRig {
        let rig = VirusModelRig()

        // Generate a Shepherd's Crook centerline path in XY plane
        var spinePoints: [SCNVector3] = []
        // Straight stem going up from y = -1.6 to y = 0.75
        for i in 0...14 {
            let t = Float(i) / 14.0
            let y = -1.6 + t * 2.35
            let x = sin(t * Float.pi) * 0.16 - 0.35
            spinePoints.append(SCNVector3(x, y, cos(t * Float.pi * 1.5) * 0.1))
        }
        // Hook curve looping over the top to the right
        let hookCenter = SCNVector3(0.32, 0.75, 0)
        let hookR: Float = 0.67
        for i in 1...14 {
            let t = Float(i) / 14.0
            let angle = Float.pi - t * (Float.pi * 1.25)
            let x = hookCenter.x + cos(angle) * hookR
            let y = hookCenter.y + sin(angle) * hookR
            let z = sin(t * Float.pi) * 0.18
            spinePoints.append(SCNVector3(x, y, z))
        }

        let envMat = ProceduralGeometry.bioMaterial(hex: 0xFB5607, opacity: 0.78, roughness: 0.38, emissionIntensity: 0.28, doubleSided: true)
        let vp40Mat = ProceduralGeometry.bioMaterial(hex: 0xD90429, opacity: 0.85, roughness: 0.3, emissionIntensity: 0.38)
        let gpMat = ProceduralGeometry.bioMaterial(hex: 0xFFBE0B, roughness: 0.22, emissionIntensity: 0.62)
        let rnaMat = ProceduralGeometry.bioMaterial(hex: 0xFF006E, roughness: 0.2, emissionIntensity: 0.8)

        let envGroup = SCNNode()
        let matrixGroup = SCNNode()
        let rnaGroup = SCNNode()

        for i in 0..<(spinePoints.count - 1) {
            let a = spinePoints[i]
            let b = spinePoints[i + 1]

            // Outer filamentous envelope segment
            let segEnv = ProceduralGeometry.makeSegmentCylinder(from: a, to: b, radius: 0.28, material: envMat)
            envGroup.addChildNode(segEnv)
            let jointEnv = SCNNode(geometry: SCNSphere(radius: 0.28))
            jointEnv.geometry?.materials = [envMat]
            jointEnv.position = b
            envGroup.addChildNode(jointEnv)

            // Inner VP40 matrix cylinder
            let segMat = ProceduralGeometry.makeSegmentCylinder(from: a, to: b, radius: 0.18, material: vp40Mat)
            matrixGroup.addChildNode(segMat)

            // Helical RNA bead spiraling around spine
            let mid = SCNVector3((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, (a.z + b.z) * 0.5)
            let bead = SCNNode(geometry: SCNSphere(radius: 0.08))
            bead.geometry?.materials = [rnaMat]
            let spiralA = Float(i) * 1.15
            bead.position = SCNVector3(mid.x + cos(spiralA) * 0.06, mid.y, mid.z + sin(spiralA) * 0.06)
            rnaGroup.addChildNode(bead)

            // GP glycoprotein spikes ringing the filament
            if i % 2 == 0 {
                for k in 0..<4 {
                    let ringA = Float(k) * (Float.pi * 0.5) + Float(i) * 0.4
                    let normal = ProceduralGeometry.normalize(SCNVector3(cos(ringA), 0.15, sin(ringA)))
                    let gp = SCNCapsule(capRadius: 0.042, height: 0.15)
                    gp.materials = [gpMat]
                    let gpNode = SCNNode(geometry: gp)
                    gpNode.position = ProceduralGeometry.add(mid, ProceduralGeometry.scale(normal, 0.30))
                    gpNode.orientation = ProceduralGeometry.quaternion(fromYAxisTo: normal)
                    rig.rootNode.addChildNode(gpNode)
                    rig.register(node: gpNode, partID: "gp_trimers", explodeOffset: ProceduralGeometry.scale(normal, 0.7))
                }
            }
        }

        rig.rootNode.addChildNode(envGroup)
        rig.register(node: envGroup, partID: "filament_envelope", explodeOffset: SCNVector3(-0.45, 0, -0.4), isOuterShell: true, defaultOpacity: 0.78)

        rig.rootNode.addChildNode(matrixGroup)
        rig.register(node: matrixGroup, partID: "vp40_matrix", explodeOffset: SCNVector3(0.45, 0, 0.2))

        rig.rootNode.addChildNode(rnaGroup)
        rig.register(node: rnaGroup, partID: "helical_nucleocapsid", explodeOffset: SCNVector3(0.85, 0.25, 0.55))

        return rig
    }

    // MARK: - 7. Rabies Virus (Bullet-Shaped Envelope + G Glycoproteins + Tight RNP Coil)

    private static func buildRabies(_ spec: VirusSpec) -> VirusModelRig {
        let rig = VirusModelRig()

        // Bullet-shaped envelope: Cylinder + top hemisphere + flat bottom
        let envMat = ProceduralGeometry.bioMaterial(hex: 0x457B9D, opacity: 0.84, roughness: 0.38, emissionIntensity: 0.2, doubleSided: true)
        let bulletGroup = SCNNode()
        let body = SCNCylinder(radius: 0.76, height: 1.8)
        body.radialSegmentCount = 28
        body.materials = [envMat]
        let bodyNode = SCNNode(geometry: body)
        bodyNode.position = SCNVector3(0, -0.2, 0)
        bulletGroup.addChildNode(bodyNode)

        let dome = SCNSphere(radius: 0.76)
        dome.segmentCount = 28
        dome.materials = [envMat]
        let domeNode = SCNNode(geometry: dome)
        domeNode.position = SCNVector3(0, 0.7, 0)
        bulletGroup.addChildNode(domeNode)

        rig.rootNode.addChildNode(bulletGroup)
        rig.register(node: bulletGroup, partID: "bullet_envelope", explodeOffset: SCNVector3(-0.6, 0, -0.4), isOuterShell: true, defaultOpacity: 0.84)

        // G Glycoprotein trimeric spikes along bullet sides and nose dome
        let gMat = ProceduralGeometry.bioMaterial(hex: 0xE63946, roughness: 0.25, emissionIntensity: 0.55)
        for row in 0..<5 {
            let y = -0.92 + Float(row) * 0.42
            for col in 0..<8 {
                let a = Float(col) * (2.0 * Float.pi / 8.0) + Float(row) * 0.35
                let normal = SCNVector3(cos(a), 0, sin(a))
                let spike = SCNCapsule(capRadius: 0.045, height: 0.24)
                spike.materials = [gMat]
                let sNode = SCNNode(geometry: spike)
                sNode.position = SCNVector3(cos(a) * 0.83, y, sin(a) * 0.83)
                sNode.orientation = ProceduralGeometry.quaternion(fromYAxisTo: normal)
                rig.rootNode.addChildNode(sNode)
                rig.register(node: sNode, partID: "g_glycoprotein", explodeOffset: ProceduralGeometry.scale(normal, 0.85))
            }
        }
        // Nose dome spikes
        for dir in ProceduralGeometry.fibonacciSpherePoints(count: 14) where dir.y > 0.15 {
            let spike = SCNCapsule(capRadius: 0.042, height: 0.22)
            spike.materials = [gMat]
            let sNode = SCNNode(geometry: spike)
            sNode.position = ProceduralGeometry.add(SCNVector3(0, 0.7, 0), ProceduralGeometry.scale(dir, 0.82))
            sNode.orientation = ProceduralGeometry.quaternion(fromYAxisTo: dir)
            rig.rootNode.addChildNode(sNode)
            rig.register(node: sNode, partID: "g_glycoprotein", explodeOffset: ProceduralGeometry.scale(dir, 0.85))
        }

        // Inner M Matrix cylinder
        let mMat = ProceduralGeometry.bioMaterial(hex: 0xA8DADC, opacity: 0.55, roughness: 0.3, emissionIntensity: 0.28, doubleSided: true)
        let mShell = SCNCylinder(radius: 0.58, height: 1.85)
        mShell.materials = [mMat]
        let mNode = SCNNode(geometry: mShell)
        mNode.position = SCNVector3(0, -0.05, 0)
        rig.rootNode.addChildNode(mNode)
        rig.register(node: mNode, partID: "m_matrix_layer", explodeOffset: SCNVector3(0.45, 0, 0.2))

        // Tight Spring-like RNP Helical Coil inside
        let rnpMat = ProceduralGeometry.bioMaterial(hex: 0xFFD166, roughness: 0.2, emissionIntensity: 0.72)
        let rnpCoil = ProceduralGeometry.makeHelixNode(
            turns: 8.0,
            radius: 0.36,
            height: 1.75,
            tubeRadius: 0.046,
            segments: 72,
            material: rnpMat,
            partTag: "part:rnp_coil"
        )
        rnpCoil.position = SCNVector3(0, -0.02, 0)
        rig.rootNode.addChildNode(rnpCoil)
        rig.register(node: rnpCoil, partID: "rnp_coil", explodeOffset: SCNVector3(0.95, 0.3, 0.55))

        return rig
    }

    // MARK: - 8. Hepatitis B Virus (Dane Particle Double-Shell + Icosahedral Core + Partial dsDNA Ring)

    private static func buildHBV(_ spec: VirusSpec) -> VirusModelRig {
        let rig = VirusModelRig()
        let envRadius: Float = 1.3

        // Outer Dane envelope
        let envMat = ProceduralGeometry.bioMaterial(hex: 0x264653, opacity: 0.78, roughness: 0.38, emissionIntensity: 0.2, doubleSided: true)
        let envNode = SCNNode(geometry: SCNSphere(radius: CGFloat(envRadius)))
        envNode.geometry?.materials = [envMat]
        rig.rootNode.addChildNode(envNode)
        rig.register(node: envNode, partID: "dane_envelope", explodeOffset: SCNVector3(0, 0, -0.85), isOuterShell: true, defaultOpacity: 0.78)

        // Dense HBsAg Surface Antigen studs
        let hbsMat = ProceduralGeometry.bioMaterial(hex: 0xF4A261, roughness: 0.25, emissionIntensity: 0.5)
        for dir in ProceduralGeometry.fibonacciSpherePoints(count: 42) {
            let stud = SCNCapsule(capRadius: 0.068, height: 0.24)
            stud.materials = [hbsMat]
            let sNode = SCNNode(geometry: stud)
            sNode.position = ProceduralGeometry.scale(dir, envRadius + 0.05)
            sNode.orientation = ProceduralGeometry.quaternion(fromYAxisTo: dir)
            rig.rootNode.addChildNode(sNode)
            rig.register(node: sNode, partID: "hbsag_surface", explodeOffset: ProceduralGeometry.scale(dir, 0.95))
        }

        // Inner HBcAg Icosahedral Core Shell
        let coreMat = ProceduralGeometry.bioMaterial(hex: 0xE76F51, opacity: 0.74, roughness: 0.25, metalness: 0.22, emissionIntensity: 0.35, doubleSided: true)
        let coreGeom = ProceduralGeometry.makeIcosahedron(radius: 0.82, material: coreMat)
        let coreNode = SCNNode(geometry: coreGeom)
        rig.rootNode.addChildNode(coreNode)
        rig.register(node: coreNode, partID: "hbcag_core", explodeOffset: SCNVector3(-0.5, 0.25, 0.35), defaultOpacity: 0.74)

        // Signature Partial Double-Stranded Circular DNA (rcDNA): full outer ring + 65% inner arc + polymerase bead
        let dnaMat = ProceduralGeometry.bioMaterial(hex: 0x2A9D8F, roughness: 0.18, emissionIntensity: 0.8)
        let polyMat = ProceduralGeometry.bioMaterial(hex: 0xE9C46A, roughness: 0.2, emissionIntensity: 0.85)
        let dnaGroup = SCNNode()

        let fullRing = ProceduralGeometry.makeArcRingNode(
            radius: 0.44,
            startAngle: 0,
            endAngle: Float.pi * 2.0,
            tubeRadius: 0.036,
            segments: 36,
            material: dnaMat,
            partTag: "part:rcdna_ring"
        )
        let partialRing = ProceduralGeometry.makeArcRingNode(
            radius: 0.34,
            startAngle: 0.2,
            endAngle: Float.pi * 1.45,
            tubeRadius: 0.03,
            segments: 26,
            material: dnaMat,
            partTag: "part:rcdna_ring"
        )
        let poly = SCNNode(geometry: SCNSphere(radius: 0.105))
        poly.geometry?.materials = [polyMat]
        poly.position = SCNVector3(0.44, 0, 0)

        dnaGroup.addChildNode(fullRing)
        dnaGroup.addChildNode(partialRing)
        dnaGroup.addChildNode(poly)
        dnaGroup.eulerAngles = SCNVector3(0.65, 0.3, 0)

        rig.rootNode.addChildNode(dnaGroup)
        rig.register(node: dnaGroup, partID: "rcdna_ring", explodeOffset: SCNVector3(0.8, 0.45, 0.7))

        return rig
    }
}
