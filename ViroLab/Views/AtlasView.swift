import Foundation
import SwiftUI
import UIKit

struct AtlasView: View {
    @EnvironmentObject private var progressStore: ProgressStore
    @EnvironmentObject private var storeManager: StoreManager

    @Binding var selectedVirusID: VirusID
    let onOpenLab: (VirusSpec) -> Void
    let onOpenSettings: () -> Void
    let onOpenPaywall: () -> Void

    @State private var selectedFilter: VirusMorphology = .all

    private var featuredSpec: VirusSpec {
        let candidate = VirusCatalog.spec(for: selectedVirusID)
        return storeManager.isVirusUnlocked(candidate) ? candidate : VirusCatalog.sarsCov2
    }

    private var filteredViruses: [VirusSpec] {
        switch selectedFilter {
        case .all:
            return VirusCatalog.all
        default:
            return VirusCatalog.all.filter { $0.morphology == selectedFilter }
        }
    }

    private let columns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    liveHeroShowcase
                    progressStrip
                    filterBar
                    virusGrid
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 28)
            }
            .background(Color(hex: 0x070B14).ignoresSafeArea())
            .navigationTitle(L10n.tr("app.name"))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: onOpenSettings) {
                        Image(systemName: "gearshape.fill")
                            .foregroundStyle(.white.opacity(0.88))
                    }
                }
            }
        }
    }

    /// Interactive live 360° rotating Cryo-EM 3D Hero Virus Showcase right at the top of Home.
    private var liveHeroShowcase: some View {
        let hero = featuredSpec

        return ZStack {
            // Live interactive 60fps 3D SceneKit viewport users can immediately spin with a finger
            VirusSceneView(
                spec: hero,
                explosionFactor: 0.0,
                isCutaway: false,
                isLifecycleAnimating: false,
                selectedPartID: nil,
                resetToken: 0,
                cameraDistance: 5.5,
                allowsTap: false,
                hapticsEnabled: progressStore.hapticsEnabled,
                onPartTapped: { _ in }
            )
            .frame(height: 290)

            // Top & bottom non-blocking Cryo-EM editorial chrome
            VStack(spacing: 0) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 5) {
                            Circle()
                                .fill(hero.palette.primary)
                                .frame(width: 6, height: 6)
                                .shadow(color: hero.palette.primary, radius: 4)
                            Text(L10n.tr("atlas.hero.eyebrow"))
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(hero.palette.primary)
                                .textCase(.uppercase)
                        }
                        Text(hero.scientificName)
                            .font(.caption2.italic())
                            .foregroundStyle(.white.opacity(0.72))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                    Spacer()

                    if !storeManager.isProUnlocked {
                        Button {
                            if progressStore.hapticsEnabled {
                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            }
                            onOpenPaywall()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "crown.fill")
                                    .font(.caption2)
                                Text(L10n.tr("pro.badge"))
                                    .font(.caption2.bold())
                            }
                            .foregroundStyle(.black)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                LinearGradient(
                                    colors: [Color(hex: 0xFFE169), Color(hex: 0xFFBE0B)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                in: Capsule()
                            )
                            .shadow(color: Color(hex: 0xFFD166).opacity(0.4), radius: 8)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 14)

                Spacer()

                // Bottom frosted gradient overlay with quick virus title + Inspect CTA pill
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .bottom, spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.tr(hero.nameKey))
                                .font(.title3.bold())
                                .foregroundStyle(.white)
                            Text(L10n.tr(hero.taglineKey))
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.76))
                                .lineLimit(1)
                        }
                        Spacer(minLength: 8)

                        // Quick drag indicator pill
                        HStack(spacing: 4) {
                            Image(systemName: "rotate.3d")
                                .font(.system(size: 10, weight: .bold))
                            Text(L10n.tr("atlas.hero.drag_hint"))
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .foregroundStyle(.white.opacity(0.78))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(.white.opacity(0.10), in: Capsule())
                    }

                    HStack(spacing: 10) {
                        // Quick specimen selector dots for free specimens
                        HStack(spacing: 6) {
                            ForEach([VirusID.sarsCov2, .influenzaA, .phageT4], id: \.self) { vid in
                                let s = VirusCatalog.spec(for: vid)
                                let isCurrent = hero.id == vid
                                Button {
                                    if progressStore.hapticsEnabled {
                                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                    }
                                    withAnimation(.snappy) {
                                        selectedVirusID = vid
                                    }
                                } label: {
                                    Capsule()
                                        .fill(isCurrent ? s.palette.primary : Color.white.opacity(0.28))
                                        .frame(width: isCurrent ? 22 : 8, height: 8)
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        Spacer()

                        Button {
                            if progressStore.hapticsEnabled {
                                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            }
                            onOpenLab(hero)
                        } label: {
                            HStack(spacing: 6) {
                                Text(L10n.tr("atlas.hero.inspect_cta"))
                                    .font(.caption.bold())
                                Image(systemName: "arrow.right")
                                    .font(.caption.bold())
                            }
                            .foregroundStyle(.black)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(hero.palette.primary, in: Capsule())
                            .shadow(color: hero.palette.primary.opacity(0.5), radius: 10, y: 3)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 26)
                .padding(.bottom, 14)
                .background(
                    LinearGradient(
                        colors: [
                            Color(hex: 0x070B14).opacity(0.0),
                            Color(hex: 0x070B14).opacity(0.84),
                            Color(hex: 0x070B14).opacity(0.96)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            }
        }
        .frame(height: 290)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [hero.palette.primary.opacity(0.58), Color.white.opacity(0.10)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.3
                )
        )
        .shadow(color: hero.palette.primary.opacity(0.18), radius: 18, y: 8)
    }

    private var progressStrip: some View {
        HStack(spacing: 12) {
            statPill(
                icon: "atom",
                value: "\(progressStore.totalPartsDiscovered)/\(progressStore.totalCatalogParts)",
                label: L10n.tr("atlas.stat.parts"),
                tint: Color(hex: 0x26D8F0)
            )
            statPill(
                icon: "star.fill",
                value: "\(progressStore.totalStarsEarned)/\(progressStore.maxPossibleStars)",
                label: L10n.tr("atlas.stat.stars"),
                tint: Color(hex: 0xFFD166)
            )
        }
    }

    private func statPill(icon: String, value: String, label: String, tint: Color) -> some View {
        HStack(spacing: 9) {
            Image(systemName: icon)
                .foregroundStyle(tint)
                .font(.subheadline)
                .frame(width: 28, height: 28)
                .background(tint.opacity(0.14), in: Circle())
            VStack(alignment: .leading, spacing: 1) {
                Text(value)
                    .font(.subheadline.monospacedDigit().bold())
                    .foregroundStyle(.white)
                Text(label)
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.65))
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color(hex: 0x0C1424), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(tint.opacity(0.20), lineWidth: 1)
        )
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(VirusMorphology.allCases) { item in
                    let active = selectedFilter == item
                    Button {
                        if progressStore.hapticsEnabled {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        }
                        withAnimation(.snappy) { selectedFilter = item }
                    } label: {
                        Text(L10n.tr(item.titleKey))
                            .font(.caption.bold())
                            .foregroundStyle(active ? .black : .white.opacity(0.82))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(
                                active ? Color(hex: 0x26D8F0) : Color(hex: 0x0D1626),
                                in: Capsule()
                            )
                            .overlay(
                                Capsule().stroke(active ? Color.clear : Color.white.opacity(0.12), lineWidth: 1)
                            )
                    }
                }
            }
        }
    }

    private var virusGrid: some View {
        LazyVGrid(columns: columns, spacing: 14) {
            ForEach(filteredViruses) { spec in
                let unlocked = storeManager.isVirusUnlocked(spec)
                let record = progressStore.record(for: spec.id)

                Button {
                    if progressStore.hapticsEnabled {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    }
                    onOpenLab(spec)
                } label: {
                    VirusAtlasCard(spec: spec, unlocked: unlocked, record: record)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct VirusAtlasCard: View {
    let spec: VirusSpec
    let unlocked: Bool
    let record: VirusProgressRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Full-bleed Cryo-EM 3D Specimen Thumbnail Frame on #070B14 dark void
            ZStack {
                VirusCryoThumbnailView(spec: spec, contentMode: .fill)
                    .frame(height: 132)
                    .frame(maxWidth: .infinity)
                    .clipped()

                // Subtle bottom blend into card body
                LinearGradient(
                    colors: [
                        Color.clear,
                        Color(hex: 0x0B1322).opacity(0.25),
                        Color(hex: 0x0B1322)
                    ],
                    startPoint: .center,
                    endPoint: .bottom
                )

                // Top-right badge (Stars if unlocked, glowing Pro lock if locked)
                VStack {
                    HStack {
                        Spacer()
                        if unlocked {
                            HStack(spacing: 3) {
                                Image(systemName: "star.fill")
                                    .font(.system(size: 9))
                                    .foregroundStyle(Color(hex: 0xFFD166))
                                Text("\(record.totalStars)/6")
                                    .font(.system(size: 10, weight: .bold).monospacedDigit())
                                    .foregroundStyle(.white)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(.black.opacity(0.55), in: Capsule())
                            .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 0.8))
                        } else {
                            HStack(spacing: 3) {
                                Image(systemName: "lock.fill")
                                    .font(.system(size: 9, weight: .bold))
                                Text("PRO")
                                    .font(.system(size: 9, weight: .heavy))
                            }
                            .foregroundStyle(Color(hex: 0xFFD166))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.black.opacity(0.62), in: Capsule())
                            .overlay(Capsule().stroke(Color(hex: 0xFFD166).opacity(0.5), lineWidth: 0.9))
                        }
                    }
                    Spacer()
                }
                .padding(10)
            }
            .frame(height: 132)

            // Crisp Specimen Typography & Metadata
            VStack(alignment: .leading, spacing: 7) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr(spec.nameKey))
                        .font(.subheadline.bold())
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(L10n.tr(spec.taglineKey))
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.68))
                        .lineLimit(2)
                        .frame(height: 28, alignment: .topLeading)
                }

                HStack(spacing: 6) {
                    Text(spec.genomeLabel)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(spec.palette.primary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(spec.palette.primary.opacity(0.14), in: Capsule())

                    Spacer(minLength: 0)

                    HStack(spacing: 3) {
                        Image(systemName: "atom")
                            .font(.system(size: 9))
                            .foregroundStyle(spec.palette.primary.opacity(0.85))
                        Text("\(record.discoveredPartIDs.count)/\(spec.parts.count)")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.white.opacity(0.70))
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
        .background(Color(hex: 0x0B1322))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [
                            unlocked ? spec.palette.primary.opacity(0.50) : Color(hex: 0xFFD166).opacity(0.28),
                            Color.white.opacity(0.08)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.15
                )
        )
        .shadow(color: spec.palette.primary.opacity(unlocked ? 0.14 : 0.06), radius: 10, y: 4)
        .opacity(unlocked ? 1.0 : 0.90)
    }
}

/// Cryo-EM 3D Circular Specimen Emblem used across Arena Hub, Dossier Sheet, and compact strips.
struct VirusGlyphBadge: View {
    let spec: VirusSpec

    var body: some View {
        VirusCryoThumbnailView(spec: spec, contentMode: .fill)
            .clipShape(Circle())
            .overlay(
                Circle()
                    .stroke(spec.palette.primary.opacity(0.65), lineWidth: 1.5)
            )
            .shadow(color: spec.palette.primary.opacity(0.35), radius: 4)
    }
}
