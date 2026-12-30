import Foundation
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
            item.node.opacity = enabled ? 0.19 : item.defaultOpacity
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
                    mat.emission.intensity = max(0.95, baseEmission * 3.4)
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

        let pulseUp = SCNAction.scale(to: 1.045, duration: 1.1)
        pulseUp.timingMode = .easeInEaseOut
        let pulseDown = SCNAction.scale(to: 0.97, duration: 1.1)
        pulseDown.timingMode = .easeInEaseOut
        rootNode.runAction(.repeatForever(.sequence([pulseUp, pulseDown])), forKey: "lifecycle_root")

        if virusID == .phageT4 {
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

/// Constructs high-detail Cryo-EM 3D SceneKit rigs for all 8 viruses in ViroLab.
enum VirusSceneBuilder {

    static func buildScene(
        for spec: VirusSpec,
        cameraDistance: Float = 6.2,
        includeBokeh: Bool = true,
        autoSpin: Bool = true
    ) -> (SCNScene, VirusModelRig) {
        let scene = SCNScene()
        scene.background.contents = ProceduralGeometry.uiColor(hex: 0x070B14)

        // Procedural dark-studio environment reflections for Cryo-EM PBR surfaces
        scene.lightingEnvironment.contents = ProceduralGeometry.studioEnvironmentMap
        scene.lightingEnvironment.intensity = 1.15

        // Cinematic HDR Camera with Cryo-EM Bloom
        let cameraNode = SCNNode()
        cameraNode.name = "mainCamera"
        let camera = SCNCamera()
        camera.fieldOfView = 40
        camera.zNear = 0.1
        camera.zFar = 100
        camera.wantsHDR = true
        camera.bloomIntensity = 0.55
        camera.bloomThreshold = 0.72
        camera.bloomBlurRadius = 8.0
        camera.exposureOffset = 0.08
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 0.32, cameraDistance)
        cameraNode.look(at: SCNVector3(0, 0, 0))
        scene.rootNode.addChildNode(cameraNode)

        // Crisp 3-point Cryo-EM studio + dual bioluminescent rim lighting
        addLights(to: scene, palette: spec.palette)

        // Floating microscopic bokeh depth particles
        if includeBokeh {
            addAmbientMicroBokeh(to: scene, palette: spec.palette)
        }

        // Build specific high-detail virus rig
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

        if autoSpin {
            let spin = SCNAction.rotateBy(x: 0, y: CGFloat.pi * 2, z: 0, duration: 26)
            rig.rootNode.runAction(.repeatForever(spin), forKey: "idleSpin")
        }
        scene.rootNode.addChildNode(rig.rootNode)

        return (scene, rig)
    }

    private static func addLights(to scene: SCNScene, palette: VirusColorPalette) {
        // Key studio spotlight from upper front-right
        let keyLight = SCNNode()
        keyLight.light = SCNLight()
        keyLight.light?.type = .omni
        keyLight.light?.intensity = 1350
        keyLight.light?.color = UIColor(red: 0.96, green: 0.98, blue: 1.0, alpha: 1.0)
        keyLight.position = SCNVector3(4.2, 5.2, 5.8)
        scene.rootNode.addChildNode(keyLight)

        // Primary colored Cryo-EM rim kicker (back-left)
        let rimLight = SCNNode()
        rimLight.light = SCNLight()
        rimLight.light?.type = .omni
        rimLight.light?.intensity = 1200
        rimLight.light?.color = ProceduralGeometry.uiColor(hex: palette.primaryHex)
        rimLight.position = SCNVector3(-5.2, 2.4, -4.4)
        scene.rootNode.addChildNode(rimLight)

        // Secondary accent rim kicker (back-right low)
        let accentRim = SCNNode()
        accentRim.light = SCNLight()
        accentRim.light?.type = .omni
        accentRim.light?.intensity = 780
        accentRim.light?.color = ProceduralGeometry.uiColor(hex: palette.secondaryHex)
        accentRim.position = SCNVector3(4.6, -2.6, -4.2)
        scene.rootNode.addChildNode(accentRim)

        // Soft cool under-fill so shadows retain microscopic structure detail
        let fillLight = SCNNode()
        fillLight.light = SCNLight()
        fillLight.light?.type = .omni
        fillLight.light?.intensity = 420
        fillLight.light?.color = UIColor(red: 0.48, green: 0.68, blue: 0.96, alpha: 1.0)
        fillLight.position = SCNVector3(-3.0, -4.8, 3.8)
        scene.rootNode.addChildNode(fillLight)

        // Subtle deep dark-void ambient
        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = 220
        ambient.light?.color = UIColor(red: 0.10, green: 0.16, blue: 0.28, alpha: 1.0)
        scene.rootNode.addChildNode(ambient)
    }

    private static func addAmbientMicroBokeh(to scene: SCNScene, palette: VirusColorPalette) {
        // Near-depth crisp micro-spores + far-depth soft bokeh orbs
        let nearGroup = SCNNode()
        let farGroup = SCNNode()

        let primaryOrbMat = ProceduralGeometry.bioMaterial(
            hex: palette.primaryHex,
            opacity: 0.24,
            roughness: 0.9,
            metalness: 0.0,
            emissionIntensity: 1.15
        )
        let secondaryOrbMat = ProceduralGeometry.bioMaterial(
            hex: palette.coreHex,
            opacity: 0.16,
            roughness: 0.9,
            metalness: 0.0,
            emissionIntensity: 0.95
        )

        let smallOrb = SCNSphere(radius: 0.024)
        smallOrb.segmentCount = 8
        smallOrb.materials = [primaryOrbMat]

        let medBokeh = SCNSphere(radius: 0.068)
        medBokeh.segmentCount = 10
        medBokeh.materials = [secondaryOrbMat]

        let nearPts = ProceduralGeometry.fibonacciSpherePoints(count: 28)
        for (idx, p) in nearPts.enumerated() {
            let r: Float = 3.8 + Float(idx % 5) * 0.48
            let node = SCNNode(geometry: smallOrb)
            node.position = ProceduralGeometry.scale(p, r)
            let floatUp = SCNAction.moveBy(x: 0, y: 0.16, z: 0, duration: 3.4 + Double(idx % 4) * 0.6)
            floatUp.timingMode = .easeInEaseOut
            node.runAction(.repeatForever(.sequence([floatUp, floatUp.reversed()])))
            nearGroup.addChildNode(node)
        }

        let farPts = ProceduralGeometry.fibonacciSpherePoints(count: 18)
        for (idx, p) in farPts.enumerated() {
            let r: Float = 6.8 + Float(idx % 4) * 0.95
            let node = SCNNode(geometry: medBokeh)
            node.position = ProceduralGeometry.scale(p, r)
            farGroup.addChildNode(node)
        }

        nearGroup.runAction(.repeatForever(.rotateBy(x: 0.28, y: -CGFloat.pi * 2, z: 0.14, duration: 72)))
        farGroup.runAction(.repeatForever(.rotateBy(x: -0.16, y: CGFloat.pi * 2, z: 0.1, duration: 110)))

        scene.rootNode.addChildNode(nearGroup)
        scene.rootNode.addChildNode(farGroup)
    }

    // MARK: - 1. Influenza A (Bumpy Lipid Sphere + 3-Lobed HA & 4-Lobed Mushroom NA + 8 Twisted RNP Helices)

    private static func buildInfluenzaA(_ spec: VirusSpec) -> VirusModelRig {
        let rig = VirusModelRig()
        let envRadius: Float = 1.24

        // Cellular-bumped lipid bilayer envelope with cyan Cryo-EM Fresnel rim
        let envMat = ProceduralGeometry.bioMaterial(
            hex: 0x16426B,
            opacity: 0.86,
            roughness: 0.45,
            metalness: 0.1,
            emissionIntensity: 0.16,
            doubleSided: true,
            organicTexture: .cellular,
            normalIntensity: 0.85,
            uvScale: 3.2,
            fresnelHex: 0x26D8F0,
            fresnelIntensity: 0.85,
            fresnelPower: 2.5
        )
        let envGeom = SCNSphere(radius: CGFloat(envRadius))
        envGeom.segmentCount = 48
        envGeom.materials = [envMat]
        let envNode = SCNNode(geometry: envGeom)
        rig.rootNode.addChildNode(envNode)
        rig.register(node: envNode, partID: "lipid_envelope", explodeOffset: SCNVector3(0, 0, -0.78), isOuterShell: true, defaultOpacity: 0.86)

        // Distinct HA (tall 3-lobed cyan trimer) vs NA (wider 4-lobed amber-gold mushroom tetramer)
        let haMat = ProceduralGeometry.bioMaterial(
            hex: 0x1EC8E8,
            roughness: 0.30,
            metalness: 0.12,
            emissionIntensity: 0.34,
            organicTexture: .protein,
            normalIntensity: 0.55,
            uvScale: 1.8,
            fresnelHex: 0x7CF4FF,
            fresnelIntensity: 0.95,
            fresnelPower: 2.3
        )
        let naMat = ProceduralGeometry.bioMaterial(
            hex: 0xFF9F1C,
            roughness: 0.28,
            metalness: 0.16,
            emissionIntensity: 0.44,
            organicTexture: .protein,
            normalIntensity: 0.55,
            uvScale: 1.8,
            fresnelHex: 0xFFE169,
            fresnelIntensity: 1.05,
            fresnelPower: 2.2
        )

        let haStalkGeom = SCNCone(topRadius: 0.044, bottomRadius: 0.026, height: 0.34)
        haStalkGeom.radialSegmentCount = 12
        haStalkGeom.materials = [haMat]

        let haLobeGeom = SCNCapsule(capRadius: 0.056, height: 0.16)
        haLobeGeom.radialSegmentCount = 12
        haLobeGeom.materials = [haMat]

        let naStalkGeom = SCNCylinder(radius: 0.026, height: 0.40)
        naStalkGeom.radialSegmentCount = 10
        naStalkGeom.materials = [naMat]

        let naLobeGeom = SCNSphere(radius: 0.068)
        naLobeGeom.segmentCount = 14
        naLobeGeom.materials = [naMat]

        let naCapGeom = SCNBox(width: 0.16, height: 0.065, length: 0.16, chamferRadius: 0.028)
        naCapGeom.materials = [naMat]

        let directions = ProceduralGeometry.fibonacciSpherePoints(count: 52)
        for (idx, dir) in directions.enumerated() {
            let isNA = (idx % 4 == 0)
            let spike = SCNNode()

            if isNA {
                // Tall slender stalk + 4-lobed wide tetrameric mushroom head
                let stalkNode = SCNNode(geometry: naStalkGeom)
                stalkNode.position = SCNVector3(0, 0.20, 0)
                spike.addChildNode(stalkNode)

                let capNode = SCNNode(geometry: naCapGeom)
                capNode.position = SCNVector3(0, 0.42, 0)
                spike.addChildNode(capNode)

                for k in 0..<4 {
                    let a = Float(k) * (Float.pi * 0.5) + Float.pi * 0.25
                    let lobe = SCNNode(geometry: naLobeGeom)
                    lobe.position = SCNVector3(cosf(a) * 0.066, 0.43, sinf(a) * 0.066)
                    lobe.scale = SCNVector3(1.0, 0.72, 1.0)
                    spike.addChildNode(lobe)
                }

                spike.position = ProceduralGeometry.scale(dir, envRadius - 0.03)
                spike.orientation = ProceduralGeometry.quaternion(fromYAxisTo: dir)
                rig.rootNode.addChildNode(spike)
                rig.register(node: spike, partID: "na_spike", explodeOffset: ProceduralGeometry.scale(dir, 1.12))
            } else {
                // Tall 3-lobed Hemagglutinin trimer
                let stalkNode = SCNNode(geometry: haStalkGeom)
                stalkNode.position = SCNVector3(0, 0.17, 0)
                spike.addChildNode(stalkNode)

                for k in 0..<3 {
                    let a = Float(k) * (2.0 * Float.pi / 3.0)
                    let lobe = SCNNode(geometry: haLobeGeom)
                    lobe.position = SCNVector3(cosf(a) * 0.048, 0.35, sinf(a) * 0.048)
                    lobe.eulerAngles = SCNVector3(sinf(a) * 0.26, 0, -cosf(a) * 0.26)
                    spike.addChildNode(lobe)
                }

                spike.position = ProceduralGeometry.scale(dir, envRadius - 0.03)
                spike.orientation = ProceduralGeometry.quaternion(fromYAxisTo: dir)
                rig.rootNode.addChildNode(spike)
                rig.register(node: spike, partID: "ha_spike", explodeOffset: ProceduralGeometry.scale(dir, 0.88))
            }
        }

        // 8 Glowing Twisted RNP Double-Helices in canonical 7+1 arrangement inside core
        let rnaMat = ProceduralGeometry.bioMaterial(
            hex: 0x72EFDD,
            roughness: 0.18,
            metalness: 0.1,
            emissionIntensity: 0.78,
            fresnelHex: 0xB8FFF5,
            fresnelIntensity: 0.9,
            fresnelPower: 2.0
        )
        let polyCapMat = ProceduralGeometry.bioMaterial(hex: 0xFFD166, roughness: 0.2, emissionIntensity: 0.85)
        let capBead = SCNSphere(radius: 0.055)
        capBead.segmentCount = 10
        capBead.materials = [polyCapMat]

        for seg in 0..<8 {
            let rnpGroup = SCNNode()
            let ringR: Float = seg == 0 ? 0.0 : 0.45
            let angle = seg == 0 ? 0.0 : Float(seg - 1) * (2.0 * Float.pi / 7.0)
            let segHeight: Float = 0.76 + Float(seg % 3) * 0.16

            let strandA = ProceduralGeometry.makeHelixNode(
                turns: 4.0,
                radius: 0.064,
                height: segHeight,
                tubeRadius: 0.022,
                segments: 28,
                material: rnaMat,
                partTag: "part:rna_segments"
            )
            let strandB = ProceduralGeometry.makeHelixNode(
                turns: 4.0,
                radius: 0.064,
                height: segHeight,
                tubeRadius: 0.018,
                segments: 28,
                material: rnaMat,
                partTag: "part:rna_segments"
            )
            strandB.eulerAngles = SCNVector3(0, Float.pi, 0)
            rnpGroup.addChildNode(strandA)
            rnpGroup.addChildNode(strandB)

            // Polymerase complex cap at top of each RNA segment
            let pCap = SCNNode(geometry: capBead)
            pCap.position = SCNVector3(0, segHeight * 0.52, 0)
            rnpGroup.addChildNode(pCap)

            rnpGroup.position = SCNVector3(cosf(angle) * ringR, 0, sinf(angle) * ringR)
            rig.rootNode.addChildNode(rnpGroup)
            let outDir = seg == 0 ? SCNVector3(0, 0.92, 0) : SCNVector3(cosf(angle) * 0.98, 0.14, sinf(angle) * 0.98)
            rig.register(node: rnpGroup, partID: "rna_segments", explodeOffset: outDir)
        }

        return rig
    }

    // MARK: - 2. SARS-CoV-2 (3-Lobed Mushroom Crown Trimers + Dense M/E Studs + Coiled Nucleocapsid)

    private static func buildSarsCov2(_ spec: VirusSpec) -> VirusModelRig {
        let rig = VirusModelRig()
        let envRadius: Float = 1.22

        // Bumpy cellular lipid sphere with rose-coral Cryo-EM Fresnel rim
        let envMat = ProceduralGeometry.bioMaterial(
            hex: 0x22334D,
            opacity: 0.90,
            roughness: 0.48,
            metalness: 0.10,
            emissionIntensity: 0.14,
            doubleSided: true,
            organicTexture: .cellular,
            normalIntensity: 0.92,
            uvScale: 3.4,
            fresnelHex: 0xFF5D7E,
            fresnelIntensity: 0.82,
            fresnelPower: 2.6
        )
        let envGeom = SCNSphere(radius: CGFloat(envRadius))
        envGeom.segmentCount = 48
        envGeom.materials = [envMat]
        let envNode = SCNNode(geometry: envGeom)
        rig.rootNode.addChildNode(envNode)
        rig.register(node: envNode, partID: "lipid_envelope", explodeOffset: SCNVector3(0, 0, -0.72), isOuterShell: true, defaultOpacity: 0.90)

        // Authentic 3-lobed mushroom-head S-Protein Trimers
        let sStalkMat = ProceduralGeometry.bioMaterial(
            hex: 0xC92A4C,
            roughness: 0.34,
            metalness: 0.10,
            emissionIntensity: 0.32,
            organicTexture: .protein,
            normalIntensity: 0.45,
            uvScale: 1.5,
            fresnelHex: 0xFF758F,
            fresnelIntensity: 0.75,
            fresnelPower: 2.5
        )
        let sCrownMat = ProceduralGeometry.bioMaterial(
            hex: 0xFF3E62,
            roughness: 0.25,
            metalness: 0.14,
            emissionIntensity: 0.52,
            organicTexture: .protein,
            normalIntensity: 0.65,
            uvScale: 2.0,
            fresnelHex: 0xFFA3B5,
            fresnelIntensity: 1.15,
            fresnelPower: 2.2
        )

        let stalkGeom = SCNCone(topRadius: 0.044, bottomRadius: 0.025, height: 0.34)
        stalkGeom.radialSegmentCount = 12
        stalkGeom.materials = [sStalkMat]

        let collarGeom = SCNTorus(ringRadius: 0.056, pipeRadius: 0.018)
        collarGeom.materials = [sStalkMat]

        let lobeGeom = SCNSphere(radius: 0.086)
        lobeGeom.segmentCount = 16
        lobeGeom.materials = [sCrownMat]

        let sDirs = ProceduralGeometry.fibonacciSpherePoints(count: 34)
        for dir in sDirs {
            let spike = SCNNode()

            // Base collar embedded in lipid bilayer
            let collarNode = SCNNode(geometry: collarGeom)
            collarNode.position = SCNVector3(0, 0.02, 0)
            spike.addChildNode(collarNode)

            // Slender tapered stalk
            let stalkNode = SCNNode(geometry: stalkGeom)
            stalkNode.position = SCNVector3(0, 0.17, 0)
            spike.addChildNode(stalkNode)

            // 3 plump clustered lobes forming the iconic mushroom crown trimer head
            for k in 0..<3 {
                let a = Float(k) * (2.0 * Float.pi / 3.0)
                let lobeNode = SCNNode(geometry: lobeGeom)
                lobeNode.position = SCNVector3(cosf(a) * 0.072, 0.37, sinf(a) * 0.072)
                lobeNode.scale = SCNVector3(1.06, 0.86, 1.06)
                spike.addChildNode(lobeNode)
            }

            spike.position = ProceduralGeometry.scale(dir, envRadius - 0.03)
            spike.orientation = ProceduralGeometry.quaternion(fromYAxisTo: dir)
            rig.rootNode.addChildNode(spike)
            rig.register(node: spike, partID: "s_protein", explodeOffset: ProceduralGeometry.scale(dir, 0.98))
        }

        // Dense M & E small transmembrane protein studs covering lipid shell between S trimers
        let mMat = ProceduralGeometry.bioMaterial(
            hex: 0xFF8FA3,
            roughness: 0.32,
            emissionIntensity: 0.42,
            fresnelHex: 0xFFD1DC,
            fresnelIntensity: 0.75,
            fresnelPower: 2.4
        )
        let eMat = ProceduralGeometry.bioMaterial(
            hex: 0xFFD166,
            roughness: 0.28,
            emissionIntensity: 0.55,
            fresnelHex: 0xFFF2B2,
            fresnelIntensity: 0.85,
            fresnelPower: 2.4
        )
        let mStudGeom = SCNCapsule(capRadius: 0.044, height: 0.12)
        mStudGeom.radialSegmentCount = 10
        mStudGeom.materials = [mMat]

        let eStudGeom = SCNCapsule(capRadius: 0.034, height: 0.16)
        eStudGeom.radialSegmentCount = 10
        eStudGeom.materials = [eMat]

        let meDirs = ProceduralGeometry.fibonacciSpherePoints(count: 64)
        for (i, dir) in meDirs.enumerated() where i % 2 == 1 {
            let isE = (i % 7 == 1)
            let node = SCNNode(geometry: isE ? eStudGeom : mStudGeom)
            node.position = ProceduralGeometry.scale(dir, envRadius + 0.015)
            node.orientation = ProceduralGeometry.quaternion(fromYAxisTo: dir)
            rig.rootNode.addChildNode(node)
            rig.register(node: node, partID: "m_e_protein", explodeOffset: ProceduralGeometry.scale(dir, 0.58))
        }

        // Rich coiled inner nucleocapsid: smooth golden ssRNA coil studded with N-protein beads
        let rnaMat = ProceduralGeometry.bioMaterial(
            hex: 0xFFD166,
            roughness: 0.20,
            emissionIntensity: 0.78,
            fresnelHex: 0xFFF3B0,
            fresnelIntensity: 0.9,
            fresnelPower: 2.1
        )
        let nBeadMat = ProceduralGeometry.bioMaterial(
            hex: 0xFF9F1C,
            roughness: 0.25,
            emissionIntensity: 0.65,
            fresnelHex: 0xFFE08A,
            fresnelIntensity: 0.8
        )
        let coreGroup = SCNNode()
        let outerCoil = ProceduralGeometry.makeHelixNode(
            turns: 5.5,
            radius: 0.56,
            height: 1.24,
            tubeRadius: 0.038,
            segments: 72,
            material: rnaMat,
            partTag: "part:n_rna_core"
        )
        let innerCoil = ProceduralGeometry.makeHelixNode(
            turns: 4.5,
            radius: 0.28,
            height: 0.98,
            tubeRadius: 0.028,
            segments: 56,
            material: rnaMat,
            partTag: "part:n_rna_core"
        )
        coreGroup.addChildNode(outerCoil)
        coreGroup.addChildNode(innerCoil)

        let beadGeom = SCNSphere(radius: 0.064)
        beadGeom.segmentCount = 10
        beadGeom.materials = [nBeadMat]
        for b in 0..<24 {
            let t = Float(b) / 23.0
            let angle = t * 5.5 * 2.0 * Float.pi
            let bn = SCNNode(geometry: beadGeom)
            bn.position = SCNVector3(cosf(angle) * 0.56, (t - 0.5) * 1.24, sinf(angle) * 0.56)
            coreGroup.addChildNode(bn)
        }

        rig.rootNode.addChildNode(coreGroup)
        rig.register(node: coreGroup, partID: "n_rna_core", explodeOffset: SCNVector3(0, 0.88, 0.55))

        return rig
    }

    // MARK: - 3. Bacteriophage T4 (Faceted Translucent Head + Coiled DNA + Whiskers + Helical Sheath + Pins + 6 Spider Legs)

    private static func buildPhageT4(_ spec: VirusSpec) -> VirusModelRig {
        let rig = VirusModelRig()

        // Faceted glowing translucent prolate icosahedral head
        let headMat = ProceduralGeometry.bioMaterial(
            hex: 0x06D6A0,
            opacity: 0.72,
            roughness: 0.20,
            metalness: 0.28,
            emissionIntensity: 0.34,
            doubleSided: true,
            organicTexture: .protein,
            normalIntensity: 0.45,
            uvScale: 2.0,
            fresnelHex: 0x72FFDA,
            fresnelIntensity: 1.25,
            fresnelPower: 2.2
        )
        let headGeom = ProceduralGeometry.makeIcosahedron(radius: 0.74, yStretch: 1.34, material: headMat)
        let headNode = SCNNode(geometry: headGeom)
        headNode.position = SCNVector3(0, 1.18, 0)
        rig.rootNode.addChildNode(headNode)
        rig.register(node: headNode, partID: "icosa_head", explodeOffset: SCNVector3(0, 0.88, 0), isOuterShell: true, defaultOpacity: 0.72)

        // Clearly visible glowing coiled dsDNA spool inside head
        let dnaMat = ProceduralGeometry.bioMaterial(
            hex: 0xB5FF4D,
            roughness: 0.16,
            emissionIntensity: 0.95,
            fresnelHex: 0xEAFFB8,
            fresnelIntensity: 0.95,
            fresnelPower: 2.0
        )
        let dnaGroup = SCNNode()
        let outerDna = ProceduralGeometry.makeHelixNode(
            turns: 6.5,
            radius: 0.36,
            height: 1.12,
            tubeRadius: 0.032,
            segments: 72,
            material: dnaMat,
            partTag: "part:dna_payload"
        )
        let innerDna = ProceduralGeometry.makeHelixNode(
            turns: 5.0,
            radius: 0.17,
            height: 0.92,
            tubeRadius: 0.024,
            segments: 52,
            material: dnaMat,
            partTag: "part:dna_payload"
        )
        dnaGroup.addChildNode(outerDna)
        dnaGroup.addChildNode(innerDna)
        dnaGroup.position = SCNVector3(0, 1.18, 0)
        rig.rootNode.addChildNode(dnaGroup)
        rig.register(node: dnaGroup, partID: "dna_payload", explodeOffset: SCNVector3(0.95, 0.88, 0.32))

        // Ribbed Collar + 6 Whiskers + High-Detail Helical Contractile Tail Sheath + Hexagonal Baseplate & Tail Pins
        let sheathMat = ProceduralGeometry.bioMaterial(
            hex: 0x118AB2,
            roughness: 0.26,
            metalness: 0.36,
            emissionIntensity: 0.36,
            organicTexture: .protein,
            normalIntensity: 0.5,
            uvScale: 2.0,
            fresnelHex: 0x5CE1FF,
            fresnelIntensity: 1.0,
            fresnelPower: 2.4
        )
        let pinMat = ProceduralGeometry.bioMaterial(
            hex: 0x72EFDD,
            roughness: 0.18,
            metalness: 0.4,
            emissionIntensity: 0.72
        )

        let sheathContainer = SCNNode()
        sheathContainer.position = SCNVector3(0, -0.35, 0)

        // Ribbed collar ring + neck connector
        let collar = SCNTorus(ringRadius: 0.25, pipeRadius: 0.052)
        collar.ringSegmentCount = 24
        collar.materials = [sheathMat]
        let collarNode = SCNNode(geometry: collar)
        collarNode.position = SCNVector3(0, 0.63, 0)
        sheathContainer.addChildNode(collarNode)

        // 6 delicate fibritin collar whiskers
        for w in 0..<6 {
            let a = Float(w) * (2.0 * Float.pi / 6.0) + Float.pi / 6.0
            let p0 = SCNVector3(cosf(a) * 0.25, 0.63, sinf(a) * 0.25)
            let p1 = SCNVector3(cosf(a) * 0.62, 0.50, sinf(a) * 0.62)
            let whisker = ProceduralGeometry.makeSegmentCylinder(from: p0, to: p1, radius: 0.012, material: pinMat)
            sheathContainer.addChildNode(whisker)
        }

        // Dark hollow inner injection needle core
        let coreTube = SCNCylinder(radius: 0.088, height: 1.40)
        coreTube.materials = [ProceduralGeometry.bioMaterial(hex: 0x073B4C, roughness: 0.36, metalness: 0.4, emissionIntensity: 0.25)]
        sheathContainer.addChildNode(SCNNode(geometry: coreTube))

        // 12 crisp stacked helical contractile sheath rings with subunit ridges
        let ringGeom = SCNTorus(ringRadius: 0.205, pipeRadius: 0.040)
        ringGeom.ringSegmentCount = 24
        ringGeom.materials = [sheathMat]

        let beadSubunit = SCNSphere(radius: 0.046)
        beadSubunit.segmentCount = 10
        beadSubunit.materials = [sheathMat]

        for ringIdx in 0..<12 {
            let y = 0.50 - Float(ringIdx) * 0.102
            let rNode = SCNNode(geometry: ringGeom)
            rNode.position = SCNVector3(0, y, 0)
            sheathContainer.addChildNode(rNode)

            // 6 helical-staggered protein ridges per ring
            let twist = Float(ringIdx) * 0.28
            for s in 0..<6 {
                let a = Float(s) * (Float.pi / 3.0) + twist
                let sub = SCNNode(geometry: beadSubunit)
                sub.position = SCNVector3(cosf(a) * 0.225, y, sinf(a) * 0.225)
                sheathContainer.addChildNode(sub)
            }
        }

        // Hexagonal Baseplate + 6 downward tail pins + central lysozyme spike
        let basePlate = SCNCylinder(radius: 0.36, height: 0.13)
        basePlate.radialSegmentCount = 6
        basePlate.materials = [sheathMat]
        let baseNode = SCNNode(geometry: basePlate)
        baseNode.position = SCNVector3(0, -0.70, 0)
        sheathContainer.addChildNode(baseNode)

        let spikeCone = SCNCone(topRadius: 0.04, bottomRadius: 0.004, height: 0.22)
        spikeCone.materials = [pinMat]
        let centerSpike = SCNNode(geometry: spikeCone)
        centerSpike.position = SCNVector3(0, -0.84, 0)
        sheathContainer.addChildNode(centerSpike)

        let pinGeom = SCNCone(topRadius: 0.028, bottomRadius: 0.004, height: 0.18)
        pinGeom.materials = [pinMat]
        for p in 0..<6 {
            let a = Float(p) * (2.0 * Float.pi / 6.0)
            let pin = SCNNode(geometry: pinGeom)
            pin.position = SCNVector3(cosf(a) * 0.29, -0.82, sinf(a) * 0.29)
            sheathContainer.addChildNode(pin)
        }

        rig.rootNode.addChildNode(sheathContainer)
        rig.register(node: sheathContainer, partID: "tail_sheath", explodeOffset: SCNVector3(0, -0.25, 0))

        // 6 Authentic Multi-Jointed Spider Tail Fibers (upper femur + glowing knee joint + lower tibia + foot tip)
        let fiberMat = ProceduralGeometry.bioMaterial(
            hex: 0x4CC9F0,
            roughness: 0.20,
            metalness: 0.34,
            emissionIntensity: 0.62,
            fresnelHex: 0xB8F2FF,
            fresnelIntensity: 1.05,
            fresnelPower: 2.2
        )
        let jointGeom = SCNSphere(radius: 0.056)
        jointGeom.segmentCount = 12
        jointGeom.materials = [pinMat]

        let footGeom = SCNSphere(radius: 0.036)
        footGeom.segmentCount = 10
        footGeom.materials = [pinMat]

        for i in 0..<6 {
            let angle = Float(i) * (2.0 * Float.pi / 6.0)
            let fiberGroup = SCNNode()
            let anchor = SCNVector3(cosf(angle) * 0.32, -1.04, sinf(angle) * 0.32)
            let knee = SCNVector3(cosf(angle) * 0.96, -0.62, sinf(angle) * 0.96)
            let foot = SCNVector3(cosf(angle) * 1.32, -1.74, sinf(angle) * 1.32)

            let upperLeg = ProceduralGeometry.makeSegmentCylinder(from: anchor, to: knee, radius: 0.032, material: fiberMat)
            let lowerLeg = ProceduralGeometry.makeSegmentCylinder(from: knee, to: foot, radius: 0.024, material: fiberMat)

            let jointNode = SCNNode(geometry: jointGeom)
            jointNode.position = knee

            let footNode = SCNNode(geometry: footGeom)
            footNode.position = foot

            fiberGroup.addChildNode(upperLeg)
            fiberGroup.addChildNode(lowerLeg)
            fiberGroup.addChildNode(jointNode)
            fiberGroup.addChildNode(footNode)

            rig.rootNode.addChildNode(fiberGroup)
            rig.register(
                node: fiberGroup,
                partID: "tail_fibers",
                explodeOffset: SCNVector3(cosf(angle) * 0.78, -0.56, sinf(angle) * 0.78)
            )
        }

        return rig
    }

    // MARK: - 4. HIV-1 (Translucent Violet Envelope + Trimeric gp120 Knobs + Faceted Conical Capsid + Twin RNA & RT)

    private static func buildHIV1(_ spec: VirusSpec) -> VirusModelRig {
        let rig = VirusModelRig()
        let envRadius: Float = 1.28

        let envMat = ProceduralGeometry.bioMaterial(
            hex: 0x3D1E6D,
            opacity: 0.74,
            roughness: 0.42,
            metalness: 0.12,
            emissionIntensity: 0.20,
            doubleSided: true,
            organicTexture: .cellular,
            normalIntensity: 0.85,
            uvScale: 3.2,
            fresnelHex: 0xC77DFF,
            fresnelIntensity: 1.05,
            fresnelPower: 2.4
        )
        let envGeom = SCNSphere(radius: CGFloat(envRadius))
        envGeom.segmentCount = 48
        envGeom.materials = [envMat]
        let envNode = SCNNode(geometry: envGeom)
        rig.rootNode.addChildNode(envNode)
        rig.register(node: envNode, partID: "lipid_envelope", explodeOffset: SCNVector3(0, 0, -0.88), isOuterShell: true, defaultOpacity: 0.74)

        // Sparse gp41/gp120 trimeric mushroom knobs (~20)
        let gpStalkMat = ProceduralGeometry.bioMaterial(hex: 0xB5179E, roughness: 0.30, emissionIntensity: 0.40)
        let gpKnobMat = ProceduralGeometry.bioMaterial(
            hex: 0xF15BB5,
            roughness: 0.24,
            metalness: 0.12,
            emissionIntensity: 0.56,
            organicTexture: .protein,
            normalIntensity: 0.55,
            uvScale: 1.8,
            fresnelHex: 0xFF9CE3,
            fresnelIntensity: 1.15,
            fresnelPower: 2.2
        )

        let stalkGeom = SCNCone(topRadius: 0.044, bottomRadius: 0.028, height: 0.26)
        stalkGeom.materials = [gpStalkMat]
        let capGeom = SCNSphere(radius: 0.088)
        capGeom.segmentCount = 14
        capGeom.materials = [gpKnobMat]

        for dir in ProceduralGeometry.fibonacciSpherePoints(count: 20) {
            let spike = SCNNode()
            let stalkNode = SCNNode(geometry: stalkGeom)
            stalkNode.position = SCNVector3(0, 0.13, 0)
            spike.addChildNode(stalkNode)

            for k in 0..<3 {
                let a = Float(k) * (2.0 * Float.pi / 3.0)
                let cNode = SCNNode(geometry: capGeom)
                cNode.position = SCNVector3(cosf(a) * 0.072, 0.29, sinf(a) * 0.072)
                cNode.scale = SCNVector3(1.05, 0.82, 1.05)
                spike.addChildNode(cNode)
            }
            spike.position = ProceduralGeometry.scale(dir, envRadius - 0.03)
            spike.orientation = ProceduralGeometry.quaternion(fromYAxisTo: dir)
            rig.rootNode.addChildNode(spike)
            rig.register(node: spike, partID: "gp120_spike", explodeOffset: ProceduralGeometry.scale(dir, 0.98))
        }

        // Authentic faceted fullerene-like conical p24 capsid core
        let capsidMat = ProceduralGeometry.bioMaterial(
            hex: 0x9B5DE5,
            opacity: 0.68,
            roughness: 0.26,
            metalness: 0.24,
            emissionIntensity: 0.42,
            doubleSided: true,
            organicTexture: .protein,
            normalIntensity: 0.72,
            uvScale: 3.0,
            fresnelHex: 0xE0AAFF,
            fresnelIntensity: 1.1,
            fresnelPower: 2.3
        )
        let capsidGroup = SCNNode()
        let cone = SCNCone(topRadius: 0.22, bottomRadius: 0.56, height: 1.38)
        cone.radialSegmentCount = 10 // Crisp fullerene facets
        cone.materials = [capsidMat]
        capsidGroup.addChildNode(SCNNode(geometry: cone))

        // Rounded fullerene end caps
        let topCap = SCNSphere(radius: 0.22)
        topCap.segmentCount = 12
        topCap.materials = [capsidMat]
        let topCapNode = SCNNode(geometry: topCap)
        topCapNode.position = SCNVector3(0, 0.67, 0)
        topCapNode.scale = SCNVector3(1, 0.55, 1)
        capsidGroup.addChildNode(topCapNode)

        let botCap = SCNSphere(radius: 0.55)
        botCap.segmentCount = 14
        botCap.materials = [capsidMat]
        let botCapNode = SCNNode(geometry: botCap)
        botCapNode.position = SCNVector3(0, -0.66, 0)
        botCapNode.scale = SCNVector3(1, 0.42, 1)
        capsidGroup.addChildNode(botCapNode)

        capsidGroup.eulerAngles = SCNVector3(0.08, 0, 0.24)
        rig.rootNode.addChildNode(capsidGroup)
        rig.register(node: capsidGroup, partID: "conical_capsid", explodeOffset: SCNVector3(-0.48, 0.30, 0.36), isOuterShell: false, defaultOpacity: 0.68)

        // Glowing twin golden ssRNA strands & cyan Reverse Transcriptase enzyme spheres
        let rnaMat = ProceduralGeometry.bioMaterial(
            hex: 0xFEE440,
            roughness: 0.18,
            emissionIntensity: 0.88,
            fresnelHex: 0xFFF7AD,
            fresnelIntensity: 0.85
        )
        let rtEnzymeMat = ProceduralGeometry.bioMaterial(
            hex: 0x00F5D4,
            roughness: 0.18,
            metalness: 0.15,
            emissionIntensity: 0.92,
            fresnelHex: 0xA8FFF4,
            fresnelIntensity: 1.0
        )
        let coreGroup = SCNNode()
        for offset in [-0.14, 0.14] as [Float] {
            let strand = ProceduralGeometry.makeHelixNode(
                turns: 4.0,
                radius: 0.082,
                height: 0.98,
                tubeRadius: 0.024,
                segments: 36,
                material: rnaMat,
                partTag: "part:rt_rna_core"
            )
            strand.position = SCNVector3(offset, -0.06, 0)
            coreGroup.addChildNode(strand)
        }
        let enzymeGeom = SCNSphere(radius: 0.105)
        enzymeGeom.segmentCount = 14
        enzymeGeom.materials = [rtEnzymeMat]
        let enzymeOffsets: [SCNVector3] = [
            SCNVector3(-0.04, -0.34, 0.12),
            SCNVector3(0.06, 0.14, -0.08),
            SCNVector3(0.02, -0.10, 0.16)
        ]
        for pos in enzymeOffsets {
            let eNode = SCNNode(geometry: enzymeGeom)
            eNode.position = pos
            coreGroup.addChildNode(eNode)
        }
        coreGroup.eulerAngles = SCNVector3(0.08, 0, 0.24)
        rig.rootNode.addChildNode(coreGroup)
        rig.register(node: coreGroup, partID: "rt_rna_core", explodeOffset: SCNVector3(0.78, 0.36, 0.65))

        return rig
    }

    // MARK: - 5. Adenovirus (Bumpy Capsomere-Studded Icosahedron + 12 Pentons + 12 Slender Fibers with Glowing Knobs)

    private static func buildAdenovirus(_ spec: VirusSpec) -> VirusModelRig {
        let rig = VirusModelRig()
        let radius: Float = 1.24

        // Core icosahedral shell + dense spherical hexon capsomeres across all 20 faces & edges
        let hexonMat = ProceduralGeometry.bioMaterial(
            hex: 0x3A56E8,
            opacity: 0.88,
            roughness: 0.26,
            metalness: 0.32,
            emissionIntensity: 0.26,
            doubleSided: true,
            organicTexture: .protein,
            normalIntensity: 0.65,
            uvScale: 2.2,
            fresnelHex: 0x70D6FF,
            fresnelIntensity: 1.05,
            fresnelPower: 2.4
        )
        let capsomereMat = ProceduralGeometry.bioMaterial(
            hex: 0x4869F6,
            roughness: 0.24,
            metalness: 0.30,
            emissionIntensity: 0.34,
            organicTexture: .protein,
            normalIntensity: 0.45,
            uvScale: 1.5,
            fresnelHex: 0x80E5FF,
            fresnelIntensity: 0.95,
            fresnelPower: 2.3
        )

        let shellGroup = SCNNode()
        let baseShell = SCNNode(geometry: ProceduralGeometry.makeIcosahedron(radius: radius * 0.95, material: hexonMat))
        shellGroup.addChildNode(baseShell)

        let capsomereGeom = SCNSphere(radius: 0.145)
        capsomereGeom.segmentCount = 12
        capsomereGeom.materials = [capsomereMat]

        for sample in ProceduralGeometry.icosahedronCapsomerePoints(radius: radius, gridSteps: 3) {
            let cap = SCNNode(geometry: capsomereGeom)
            cap.position = sample.position
            cap.scale = SCNVector3(1.0, 0.84, 1.0)
            cap.orientation = ProceduralGeometry.quaternion(fromYAxisTo: sample.normal)
            shellGroup.addChildNode(cap)
        }

        rig.rootNode.addChildNode(shellGroup)
        rig.register(node: shellGroup, partID: "hexon_shell", explodeOffset: SCNVector3(0, 0, -0.52), isOuterShell: true, defaultOpacity: 0.88)

        // 12 Crisp Penton Vertex Bases + Slender Fiber Shafts with Glowing Terminal Knobs
        let pentonMat = ProceduralGeometry.bioMaterial(
            hex: 0x7209B7,
            roughness: 0.22,
            metalness: 0.34,
            emissionIntensity: 0.56,
            fresnelHex: 0xD782FF,
            fresnelIntensity: 1.05,
            fresnelPower: 2.2
        )
        let fiberShaftMat = ProceduralGeometry.bioMaterial(
            hex: 0x4CC9F0,
            roughness: 0.18,
            metalness: 0.42,
            emissionIntensity: 0.68
        )
        let knobMat = ProceduralGeometry.bioMaterial(
            hex: 0x72EFDD,
            roughness: 0.15,
            metalness: 0.25,
            emissionIntensity: 0.92,
            fresnelHex: 0xD8FFF9,
            fresnelIntensity: 1.25,
            fresnelPower: 2.0
        )

        let pentonGeom = SCNCylinder(radius: 0.165, height: 0.18)
        pentonGeom.radialSegmentCount = 5
        pentonGeom.materials = [pentonMat]

        let shaftGeom = SCNCylinder(radius: 0.022, height: 0.68)
        shaftGeom.radialSegmentCount = 10
        shaftGeom.materials = [fiberShaftMat]

        let knobLobeGeom = SCNSphere(radius: 0.072)
        knobLobeGeom.segmentCount = 12
        knobLobeGeom.materials = [knobMat]

        for v in ProceduralGeometry.icosahedronVertices() {
            let pNode = SCNNode(geometry: pentonGeom)
            pNode.position = ProceduralGeometry.scale(v, radius + 0.01)
            pNode.orientation = ProceduralGeometry.quaternion(fromYAxisTo: v)
            rig.rootNode.addChildNode(pNode)
            rig.register(node: pNode, partID: "penton_base", explodeOffset: ProceduralGeometry.scale(v, 0.54))

            let fiberGroup = SCNNode()
            let shaftNode = SCNNode(geometry: shaftGeom)
            shaftNode.position = SCNVector3(0, 0.35, 0)
            fiberGroup.addChildNode(shaftNode)

            // Trimeric glowing terminal receptor-binding knob
            for k in 0..<3 {
                let a = Float(k) * (2.0 * Float.pi / 3.0)
                let lobe = SCNNode(geometry: knobLobeGeom)
                lobe.position = SCNVector3(cosf(a) * 0.044, 0.71, sinf(a) * 0.044)
                fiberGroup.addChildNode(lobe)
            }

            fiberGroup.position = ProceduralGeometry.scale(v, radius + 0.06)
            fiberGroup.orientation = ProceduralGeometry.quaternion(fromYAxisTo: v)
            rig.rootNode.addChildNode(fiberGroup)
            rig.register(node: fiberGroup, partID: "fiber_antenna", explodeOffset: ProceduralGeometry.scale(v, 1.08))
        }

        // Condensed linear dsDNA glowing supercoil inside core
        let dnaMat = ProceduralGeometry.bioMaterial(
            hex: 0xF72585,
            roughness: 0.18,
            emissionIntensity: 0.88,
            fresnelHex: 0xFF99C8,
            fresnelIntensity: 0.95
        )
        let dnaCore = ProceduralGeometry.makeHelixNode(
            turns: 5.0,
            radius: 0.44,
            height: 0.98,
            tubeRadius: 0.040,
            segments: 56,
            material: dnaMat,
            partTag: "part:dsdna_core"
        )
        rig.rootNode.addChildNode(dnaCore)
        rig.register(node: dnaCore, partID: "dsdna_core", explodeOffset: SCNVector3(0, 0.95, 0.70))

        return rig
    }

    // MARK: - 6. Ebola Virus (Smooth Curved Shepherd's-Crook Filament + GP Trimers + VP40 Sleeve + Helical Nucleocapsid)

    private static func buildEbola(_ spec: VirusSpec) -> VirusModelRig {
        let rig = VirusModelRig()

        // Classic graceful 3D Shepherd's Crook control curve
        let controlPoints: [SCNVector3] = [
            SCNVector3(-0.46, -1.62, -0.06),
            SCNVector3(-0.34, -0.96, 0.08),
            SCNVector3(-0.44, -0.22, -0.05),
            SCNVector3(-0.38, 0.56, 0.06),
            SCNVector3(-0.18, 1.24, 0.12),
            SCNVector3(0.36, 1.50, 0.05),
            SCNVector3(0.92, 1.18, -0.08),
            SCNVector3(0.98, 0.58, -0.14),
            SCNVector3(0.62, 0.24, -0.04)
        ]
        let spine = ProceduralGeometry.catmullRomSpline(controlPoints: controlPoints, samplesPerSegment: 9)
        let frames = ProceduralGeometry.computeParallelTransportFrames(points: spine)

        // Seamless smooth curved outer tubular membrane with rounded end-caps + organic bump + Fresnel glow
        let envMat = ProceduralGeometry.bioMaterial(
            hex: 0xE85D04,
            opacity: 0.76,
            roughness: 0.42,
            metalness: 0.08,
            emissionIntensity: 0.26,
            doubleSided: true,
            organicTexture: .cellular,
            normalIntensity: 0.88,
            uvScale: 2.8,
            fresnelHex: 0xFFBA08,
            fresnelIntensity: 1.15,
            fresnelPower: 2.4
        )
        let envGeom = ProceduralGeometry.makeSmoothTubeGeometry(
            points: spine,
            radius: 0.30,
            radialSegments: 22,
            capEnds: true,
            material: envMat
        )
        let envNode = SCNNode(geometry: envGeom)
        rig.rootNode.addChildNode(envNode)
        rig.register(node: envNode, partID: "filament_envelope", explodeOffset: SCNVector3(-0.50, 0.0, -0.45), isOuterShell: true, defaultOpacity: 0.76)

        // Inner VP40 matrix smooth cylindrical sleeve
        let vp40Mat = ProceduralGeometry.bioMaterial(
            hex: 0xD90429,
            opacity: 0.72,
            roughness: 0.32,
            metalness: 0.14,
            emissionIntensity: 0.38,
            doubleSided: true,
            organicTexture: .protein,
            normalIntensity: 0.55,
            uvScale: 2.2,
            fresnelHex: 0xFF6B6B,
            fresnelIntensity: 0.85,
            fresnelPower: 2.5
        )
        let vp40Geom = ProceduralGeometry.makeSmoothTubeGeometry(
            points: spine,
            radius: 0.195,
            radialSegments: 16,
            capEnds: true,
            material: vp40Mat
        )
        let vp40Node = SCNNode(geometry: vp40Geom)
        rig.rootNode.addChildNode(vp40Node)
        rig.register(node: vp40Node, partID: "vp40_matrix", explodeOffset: SCNVector3(0.45, 0.0, 0.22), defaultOpacity: 0.72)

        // Glowing helical nucleocapsid smoothly spiraling inside the entire curved crook
        let rnaMat = ProceduralGeometry.bioMaterial(
            hex: 0xFF006E,
            roughness: 0.18,
            emissionIntensity: 0.92,
            fresnelHex: 0xFF85B8,
            fresnelIntensity: 1.0,
            fresnelPower: 2.0
        )
        var helixPoints: [SCNVector3] = []
        helixPoints.reserveCapacity(spine.count)
        let helixRadius: Float = 0.088
        for i in 0..<spine.count {
            let phase = Float(i) * 0.68
            let f = frames[i]
            let offset = ProceduralGeometry.add(
                ProceduralGeometry.scale(f.normal, cosf(phase) * helixRadius),
                ProceduralGeometry.scale(f.binormal, sinf(phase) * helixRadius)
            )
            helixPoints.append(ProceduralGeometry.add(spine[i], offset))
        }
        let rnaGeom = ProceduralGeometry.makeSmoothTubeGeometry(
            points: helixPoints,
            radius: 0.044,
            radialSegments: 10,
            capEnds: true,
            material: rnaMat
        )
        let rnaNode = SCNNode(geometry: rnaGeom)
        rig.rootNode.addChildNode(rnaNode)
        rig.register(node: rnaNode, partID: "helical_nucleocapsid", explodeOffset: SCNVector3(0.88, 0.25, 0.56))

        // Trimeric golden GP glycoprotein spikes studded perpendicular to the curved filament
        let gpMat = ProceduralGeometry.bioMaterial(
            hex: 0xFFBE0B,
            roughness: 0.24,
            metalness: 0.14,
            emissionIntensity: 0.64,
            organicTexture: .protein,
            normalIntensity: 0.45,
            uvScale: 1.5,
            fresnelHex: 0xFFF3B0,
            fresnelIntensity: 1.05,
            fresnelPower: 2.2
        )
        let gpStalkGeom = SCNCylinder(radius: 0.018, height: 0.12)
        gpStalkGeom.radialSegmentCount = 8
        gpStalkGeom.materials = [gpMat]
        let gpHeadGeom = SCNSphere(radius: 0.044)
        gpHeadGeom.segmentCount = 10
        gpHeadGeom.materials = [gpMat]

        for i in stride(from: 2, to: spine.count - 2, by: 3) {
            let p = spine[i]
            let f = frames[i]
            let twist = Float(i) * 0.45
            for k in 0..<5 {
                let a = Float(k) * (2.0 * Float.pi / 5.0) + twist
                let outDir = ProceduralGeometry.normalize(
                    ProceduralGeometry.add(
                        ProceduralGeometry.scale(f.normal, cosf(a)),
                        ProceduralGeometry.scale(f.binormal, sinf(a))
                    )
                )
                let spike = SCNNode()
                let stalk = SCNNode(geometry: gpStalkGeom)
                stalk.position = SCNVector3(0, 0.06, 0)
                spike.addChildNode(stalk)

                let head = SCNNode(geometry: gpHeadGeom)
                head.position = SCNVector3(0, 0.135, 0)
                head.scale = SCNVector3(1.25, 0.78, 1.25)
                spike.addChildNode(head)

                spike.position = ProceduralGeometry.add(p, ProceduralGeometry.scale(outDir, 0.29))
                spike.orientation = ProceduralGeometry.quaternion(fromYAxisTo: outDir)
                rig.rootNode.addChildNode(spike)
                rig.register(node: spike, partID: "gp_trimers", explodeOffset: ProceduralGeometry.scale(outDir, 0.72))
            }
        }

        return rig
    }

    // MARK: - 7. Rabies Virus (Seamless Cryo-EM Bullet Virion + Dense Magenta-Rose G Spikes + Inner RNP Spring Coil)

    private static func buildRabies(_ spec: VirusSpec) -> VirusModelRig {
        let rig = VirusModelRig()
        let bulletRadius: Float = 0.76
        let cylHeight: Float = 1.68

        // Single-mesh seamless bullet envelope (hemispherical dome + cylindrical body + crisp flat base)
        let envMat = ProceduralGeometry.bioMaterial(
            hex: 0x2B4C7E,
            opacity: 0.80,
            roughness: 0.40,
            metalness: 0.14,
            emissionIntensity: 0.20,
            doubleSided: true,
            organicTexture: .cellular,
            normalIntensity: 0.88,
            uvScale: 3.0,
            fresnelHex: 0xFF4D79,
            fresnelIntensity: 1.05,
            fresnelPower: 2.5
        )
        let bulletGeom = ProceduralGeometry.makeBulletGeometry(
            radius: bulletRadius,
            cylinderHeight: cylHeight,
            radialSegments: 40,
            domeRings: 16,
            material: envMat
        )
        let bulletNode = SCNNode(geometry: bulletGeom)
        bulletNode.position = SCNVector3(0, -0.22, 0)
        rig.rootNode.addChildNode(bulletNode)
        rig.register(node: bulletNode, partID: "bullet_envelope", explodeOffset: SCNVector3(-0.62, 0, -0.44), isOuterShell: true, defaultOpacity: 0.80)

        // Densely studded magenta-rose G Glycoprotein trimeric spikes along sides and dome
        let gMat = ProceduralGeometry.bioMaterial(
            hex: 0xE63963,
            roughness: 0.24,
            metalness: 0.12,
            emissionIntensity: 0.56,
            organicTexture: .protein,
            normalIntensity: 0.5,
            uvScale: 1.6,
            fresnelHex: 0xFF99B8,
            fresnelIntensity: 1.15,
            fresnelPower: 2.2
        )
        let gStalkGeom = SCNCone(topRadius: 0.032, bottomRadius: 0.020, height: 0.18)
        gStalkGeom.radialSegmentCount = 10
        gStalkGeom.materials = [gMat]
        let gHeadGeom = SCNSphere(radius: 0.056)
        gHeadGeom.segmentCount = 12
        gHeadGeom.materials = [gMat]

        func makeGSpikeNode() -> SCNNode {
            let sp = SCNNode()
            let st = SCNNode(geometry: gStalkGeom)
            st.position = SCNVector3(0, 0.09, 0)
            sp.addChildNode(st)
            for k in 0..<3 {
                let a = Float(k) * (2.0 * Float.pi / 3.0)
                let lobe = SCNNode(geometry: gHeadGeom)
                lobe.position = SCNVector3(cosf(a) * 0.036, 0.20, sinf(a) * 0.036)
                lobe.scale = SCNVector3(1.0, 0.82, 1.0)
                sp.addChildNode(lobe)
            }
            return sp
        }

        // Cylindrical barrel spiral rows
        let rows = 6
        let cols = 10
        for row in 0..<rows {
            let y = -0.94 + Float(row) * 0.30
            for col in 0..<cols {
                let a = Float(col) * (2.0 * Float.pi / Float(cols)) + Float(row) * 0.32
                let normal = SCNVector3(cosf(a), 0, sinf(a))
                let sNode = makeGSpikeNode()
                sNode.position = SCNVector3(cosf(a) * (bulletRadius - 0.01), y, sinf(a) * (bulletRadius - 0.01))
                sNode.orientation = ProceduralGeometry.quaternion(fromYAxisTo: normal)
                rig.rootNode.addChildNode(sNode)
                rig.register(node: sNode, partID: "g_glycoprotein", explodeOffset: ProceduralGeometry.scale(normal, 0.88))
            }
        }

        // Hemispherical nose dome spikes
        let domeCenter = SCNVector3(0, -0.22 + cylHeight * 0.5, 0)
        for dir in ProceduralGeometry.fibonacciSpherePoints(count: 26) where dir.y > 0.14 {
            let sNode = makeGSpikeNode()
            sNode.position = ProceduralGeometry.add(domeCenter, ProceduralGeometry.scale(dir, bulletRadius - 0.01))
            sNode.orientation = ProceduralGeometry.quaternion(fromYAxisTo: dir)
            rig.rootNode.addChildNode(sNode)
            rig.register(node: sNode, partID: "g_glycoprotein", explodeOffset: ProceduralGeometry.scale(dir, 0.88))
        }

        // Translucent icy-cyan inner M Matrix bullet liner
        let mMat = ProceduralGeometry.bioMaterial(
            hex: 0xA8DADC,
            opacity: 0.42,
            roughness: 0.28,
            metalness: 0.2,
            emissionIntensity: 0.32,
            doubleSided: true,
            fresnelHex: 0xE0FBFC,
            fresnelIntensity: 0.9,
            fresnelPower: 2.3
        )
        let mBulletGeom = ProceduralGeometry.makeBulletGeometry(
            radius: 0.58,
            cylinderHeight: 1.54,
            radialSegments: 28,
            domeRings: 10,
            material: mMat
        )
        let mNode = SCNNode(geometry: mBulletGeom)
        mNode.position = SCNVector3(0, -0.20, 0)
        rig.rootNode.addChildNode(mNode)
        rig.register(node: mNode, partID: "m_matrix_layer", explodeOffset: SCNVector3(0.48, 0, 0.24), defaultOpacity: 0.42)

        // Tight Spring-like Glowing RNP Helical Coil inside
        let rnpMat = ProceduralGeometry.bioMaterial(
            hex: 0xFFD166,
            roughness: 0.18,
            emissionIntensity: 0.86,
            fresnelHex: 0xFFF3B0,
            fresnelIntensity: 0.95,
            fresnelPower: 2.0
        )
        let rnpCoil = ProceduralGeometry.makeHelixNode(
            turns: 9.0,
            radius: 0.37,
            height: 1.82,
            tubeRadius: 0.048,
            segments: 96,
            material: rnpMat,
            partTag: "part:rnp_coil"
        )
        rnpCoil.position = SCNVector3(0, -0.04, 0)
        rig.rootNode.addChildNode(rnpCoil)
        rig.register(node: rnpCoil, partID: "rnp_coil", explodeOffset: SCNVector3(0.95, 0.30, 0.56))

        return rig
    }

    // MARK: - 8. Hepatitis B Virus (Amber Translucent Dane Shell + HBsAg Clusters + Icosahedral Core + Partial dsDNA Ring)

    private static func buildHBV(_ spec: VirusSpec) -> VirusModelRig {
        let rig = VirusModelRig()
        let envRadius: Float = 1.30

        // Glowing amber-teal translucent Dane surface shell with warm golden Fresnel rim
        let envMat = ProceduralGeometry.bioMaterial(
            hex: 0x244B5A,
            opacity: 0.68,
            roughness: 0.38,
            metalness: 0.12,
            emissionIntensity: 0.22,
            doubleSided: true,
            organicTexture: .cellular,
            normalIntensity: 0.85,
            uvScale: 3.0,
            fresnelHex: 0xFFB703,
            fresnelIntensity: 1.20,
            fresnelPower: 2.3
        )
        let envGeom = SCNSphere(radius: CGFloat(envRadius))
        envGeom.segmentCount = 48
        envGeom.materials = [envMat]
        let envNode = SCNNode(geometry: envGeom)
        rig.rootNode.addChildNode(envNode)
        rig.register(node: envNode, partID: "dane_envelope", explodeOffset: SCNVector3(0, 0, -0.88), isOuterShell: true, defaultOpacity: 0.68)

        // Dense glowing amber HBsAg surface antigen knobs
        let hbsMat = ProceduralGeometry.bioMaterial(
            hex: 0xF4A261,
            roughness: 0.25,
            metalness: 0.16,
            emissionIntensity: 0.56,
            organicTexture: .protein,
            normalIntensity: 0.5,
            uvScale: 1.6,
            fresnelHex: 0xFFE3B3,
            fresnelIntensity: 1.10,
            fresnelPower: 2.2
        )
        let studBaseGeom = SCNCylinder(radius: 0.042, height: 0.16)
        studBaseGeom.radialSegmentCount = 10
        studBaseGeom.materials = [hbsMat]
        let studCapGeom = SCNSphere(radius: 0.072)
        studCapGeom.segmentCount = 12
        studCapGeom.materials = [hbsMat]

        for dir in ProceduralGeometry.fibonacciSpherePoints(count: 46) {
            let stud = SCNNode()
            let base = SCNNode(geometry: studBaseGeom)
            base.position = SCNVector3(0, 0.08, 0)
            stud.addChildNode(base)
            let cap = SCNNode(geometry: studCapGeom)
            cap.position = SCNVector3(0, 0.17, 0)
            cap.scale = SCNVector3(1.1, 0.78, 1.1)
            stud.addChildNode(cap)

            stud.position = ProceduralGeometry.scale(dir, envRadius - 0.02)
            stud.orientation = ProceduralGeometry.quaternion(fromYAxisTo: dir)
            rig.rootNode.addChildNode(stud)
            rig.register(node: stud, partID: "hbsag_surface", explodeOffset: ProceduralGeometry.scale(dir, 0.96))
        }

        // Crisp inner faceted icosahedral HBcAg capsid core + surface spikes
        let coreMat = ProceduralGeometry.bioMaterial(
            hex: 0xE76F51,
            opacity: 0.74,
            roughness: 0.24,
            metalness: 0.24,
            emissionIntensity: 0.44,
            doubleSided: true,
            organicTexture: .protein,
            normalIntensity: 0.65,
            uvScale: 2.4,
            fresnelHex: 0xFFB4A2,
            fresnelIntensity: 1.10,
            fresnelPower: 2.2
        )
        let coreGroup = SCNNode()
        let coreNode = SCNNode(geometry: ProceduralGeometry.makeIcosahedron(radius: 0.84, material: coreMat))
        coreGroup.addChildNode(coreNode)

        let dimerBump = SCNSphere(radius: 0.068)
        dimerBump.segmentCount = 10
        dimerBump.materials = [coreMat]
        for sample in ProceduralGeometry.icosahedronCapsomerePoints(radius: 0.84, gridSteps: 2) {
            let d = SCNNode(geometry: dimerBump)
            d.position = sample.position
            coreGroup.addChildNode(d)
        }
        rig.rootNode.addChildNode(coreGroup)
        rig.register(node: coreGroup, partID: "hbcag_core", explodeOffset: SCNVector3(-0.52, 0.26, 0.36), defaultOpacity: 0.74)

        // Glowing partial double-stranded circular rcDNA ring + base-pair rungs + golden viral Polymerase
        let dnaMat = ProceduralGeometry.bioMaterial(
            hex: 0x2EC4B6,
            roughness: 0.16,
            emissionIntensity: 0.92,
            fresnelHex: 0xA8FFF7,
            fresnelIntensity: 1.05,
            fresnelPower: 2.0
        )
        let polyMat = ProceduralGeometry.bioMaterial(
            hex: 0xFFD166,
            roughness: 0.18,
            metalness: 0.20,
            emissionIntensity: 0.95,
            fresnelHex: 0xFFF7C2,
            fresnelIntensity: 1.15
        )
        let dnaGroup = SCNNode()

        let fullRing = ProceduralGeometry.makeArcRingNode(
            radius: 0.46,
            startAngle: 0,
            endAngle: Float.pi * 2.0,
            tubeRadius: 0.036,
            segments: 44,
            material: dnaMat,
            partTag: "part:rcdna_ring"
        )
        let partialRing = ProceduralGeometry.makeArcRingNode(
            radius: 0.34,
            startAngle: 0.18,
            endAngle: Float.pi * 1.48,
            tubeRadius: 0.030,
            segments: 32,
            material: dnaMat,
            partTag: "part:rcdna_ring"
        )
        dnaGroup.addChildNode(fullRing)
        dnaGroup.addChildNode(partialRing)

        // Base-pair cross rungs bridging the double-stranded region
        for r in 0..<10 {
            let a = 0.28 + Float(r) * (Float.pi * 1.15 / 9.0)
            let pOut = SCNVector3(cosf(a) * 0.45, 0, sinf(a) * 0.45)
            let pIn = SCNVector3(cosf(a) * 0.35, 0, sinf(a) * 0.35)
            let rung = ProceduralGeometry.makeSegmentCylinder(from: pIn, to: pOut, radius: 0.012, material: dnaMat)
            dnaGroup.addChildNode(rung)
        }

        let poly = SCNNode(geometry: SCNSphere(radius: 0.115))
        poly.geometry?.materials = [polyMat]
        poly.position = SCNVector3(0.46, 0, 0)
        dnaGroup.addChildNode(poly)

        dnaGroup.eulerAngles = SCNVector3(0.68, 0.32, 0)
        rig.rootNode.addChildNode(dnaGroup)
        rig.register(node: dnaGroup, partID: "rcdna_ring", explodeOffset: SCNVector3(0.82, 0.46, 0.72))

        return rig
    }
}
