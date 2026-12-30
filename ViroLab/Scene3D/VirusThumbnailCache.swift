import Metal
import SceneKit
import SwiftUI
import UIKit

/// Provides cached 512x512 Cryo-EM 3D thumbnails for all 8 viruses:
/// uses pre-rendered cinema assets for 5 viruses and an offscreen Metal SCNRenderer snapshot for Ebola, Rabies, and HBV.
final class VirusThumbnailCache {
    static let shared = VirusThumbnailCache()

    private let cache = NSCache<NSString, UIImage>()
    private let renderQueue = DispatchQueue(label: "com.rookiei1.virolab.thumbnail-renderer", qos: .userInitiated)
    private let lock = NSLock()
    private var inFlightCompletions: [VirusID: [(UIImage?) -> Void]] = [:]

    private init() {
        cache.countLimit = 16
    }

    /// Returns the asset catalog name if a pre-rendered Cryo-EM image exists for this virus.
    static func preRenderedAssetName(for id: VirusID) -> String? {
        switch id {
        case .influenzaA: return "virus_influenza"
        case .sarsCov2: return "virus_sarscov2"
        case .phageT4: return "virus_phaget4"
        case .hiv1: return "virus_hiv1"
        case .adenovirus: return "virus_adenovirus"
        case .ebola, .rabies, .hbv: return nil
        }
    }

    /// Returns an immediately available cached image (pre-rendered asset or already-rendered SCN snapshot).
    func cachedImage(for id: VirusID) -> UIImage? {
        if let assetName = Self.preRenderedAssetName(for: id), let bundled = UIImage(named: assetName) {
            return bundled
        }
        return cache.object(forKey: id.rawValue as NSString)
    }

    /// Loads or renders offscreen via SCNRenderer (512x512 Cryo-EM snapshot on #070B14 dark void) and caches it.
    func loadThumbnail(for spec: VirusSpec, completion: @escaping (UIImage?) -> Void) {
        if let existing = cachedImage(for: spec.id) {
            completion(existing)
            return
        }

        lock.lock()
        if inFlightCompletions[spec.id] != nil {
            inFlightCompletions[spec.id]?.append(completion)
            lock.unlock()
            return
        }
        inFlightCompletions[spec.id] = [completion]
        lock.unlock()

        renderQueue.async { [weak self] in
            guard let self = self else { return }
            let rendered = Self.renderCryoSnapshot(for: spec)
            if let img = rendered {
                self.cache.setObject(img, forKey: spec.id.rawValue as NSString)
            }

            self.lock.lock()
            let callbacks = self.inFlightCompletions.removeValue(forKey: spec.id) ?? []
            self.lock.unlock()

            DispatchQueue.main.async {
                for cb in callbacks {
                    cb(rendered)
                }
            }
        }
    }

    /// Pre-warms offscreen snapshots for the 3 dynamically rendered Cryo-EM specimens.
    func prewarmProceduralThumbnails() {
        for id in [VirusID.ebola, .rabies, .hbv] {
            let spec = VirusCatalog.spec(for: id)
            loadThumbnail(for: spec) { _ in }
        }
    }

    private static func renderCryoSnapshot(for spec: VirusSpec) -> UIImage? {
        guard let device = MTLCreateSystemDefaultDevice() else {
            return nil
        }

        let cameraDist: Float
        let heroEuler: SCNVector3
        let cutawayHint: Bool
        switch spec.id {
        case .ebola:
            cameraDist = 5.45
            heroEuler = SCNVector3(0.14, -0.42, -0.06)
            cutawayHint = false
        case .rabies:
            cameraDist = 5.15
            heroEuler = SCNVector3(0.24, 0.48, -0.32)
            cutawayHint = false
        case .hbv:
            cameraDist = 4.95
            heroEuler = SCNVector3(0.20, 0.42, 0.10)
            cutawayHint = false
        default:
            cameraDist = 5.3
            heroEuler = SCNVector3(0.16, 0.40, 0.0)
            cutawayHint = false
        }

        let (scene, rig) = VirusSceneBuilder.buildScene(
            for: spec,
            cameraDistance: cameraDist,
            includeBokeh: true,
            autoSpin: false
        )
        scene.background.contents = ProceduralGeometry.uiColor(hex: 0x070B14)
        rig.rootNode.eulerAngles = heroEuler
        if cutawayHint {
            rig.applyCutaway(true)
        }

        // Dramatic thumbnail rim boost so the silhouette pops vividly in Atlas cards
        let heroKicker = SCNNode()
        heroKicker.light = SCNLight()
        heroKicker.light?.type = .omni
        heroKicker.light?.intensity = 900
        heroKicker.light?.color = ProceduralGeometry.uiColor(hex: spec.palette.primaryHex)
        heroKicker.position = SCNVector3(-3.2, 3.6, 2.2)
        scene.rootNode.addChildNode(heroKicker)

        let renderer = SCNRenderer(device: device, options: nil)
        renderer.scene = scene
        renderer.pointOfView = scene.rootNode.childNode(withName: "mainCamera", recursively: true)
        renderer.autoenablesDefaultLighting = false

        let snapshotSize = CGSize(width: 512, height: 512)
        return renderer.snapshot(atTime: 0.0, with: snapshotSize, antialiasingMode: .multisampling4X)
    }
}

/// Reusable Cryo-EM 3D Specimen Thumbnail View supporting both pre-rendered assets and cached SCNRenderer snapshots.
struct VirusCryoThumbnailView: View {
    let spec: VirusSpec
    var contentMode: ContentMode = .fill

    @State private var renderedImage: UIImage?

    var body: some View {
        ZStack {
            // Deep Cryo-EM #070B14 dark void with subtle bioluminescent radial aura
            Color(hex: 0x070B14)

            RadialGradient(
                colors: [
                    spec.palette.primary.opacity(0.26),
                    spec.palette.accent.opacity(0.10),
                    Color(hex: 0x070B14).opacity(0.0)
                ],
                center: .center,
                startRadius: 4,
                endRadius: 110
            )

            if let assetName = VirusThumbnailCache.preRenderedAssetName(for: spec.id) {
                Image(assetName)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else if let image = renderedImage ?? VirusThumbnailCache.shared.cachedImage(for: spec.id) {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
                    .transition(.opacity.animation(.easeOut(duration: 0.25)))
            } else {
                ProgressView()
                    .tint(spec.palette.primary)
                    .scaleEffect(0.8)
            }
        }
        .clipped()
        .task(id: spec.id) {
            guard VirusThumbnailCache.preRenderedAssetName(for: spec.id) == nil else { return }
            if let cached = VirusThumbnailCache.shared.cachedImage(for: spec.id) {
                renderedImage = cached
                return
            }
            VirusThumbnailCache.shared.loadThumbnail(for: spec) { img in
                if let img {
                    withAnimation(.easeOut(duration: 0.25)) {
                        renderedImage = img
                    }
                }
            }
        }
    }
}
