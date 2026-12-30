import SwiftUI

struct ArenaLaunchTarget: Identifiable {
    let id = UUID()
    let spec: VirusSpec
    let mode: GameMode
}

/// Interactive Mission Hub letting players launch Virus Invasion or Immune Defense for any unlocked virus.
struct ArenaHubView: View {
    @EnvironmentObject private var progressStore: ProgressStore
    @EnvironmentObject private var storeManager: StoreManager

    @Binding var selectedVirusID: VirusID
    let onRequestUnlock: () -> Void

    @State private var activeLaunch: ArenaLaunchTarget?

    private var spec: VirusSpec {
        VirusCatalog.spec(for: selectedVirusID)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    virusSelectorStrip
                    missionBriefCard
                    modeCard(mode: .invasion)
                    modeCard(mode: .defense)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(Color(hex: 0x060B14).ignoresSafeArea())
            .navigationTitle(L10n.tr("tab.arena"))
            .fullScreenCover(item: $activeLaunch) { target in
                MicroArenaView(spec: target.spec, mode: target.mode) { stars, score in
                    progressStore.recordMissionResult(
                        virusID: target.spec.id,
                        mode: target.mode,
                        stars: stars,
                        score: score
                    )
                }
            }
        }
    }

    private var virusSelectorStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(VirusCatalog.all) { item in
                    let unlocked = storeManager.isVirusUnlocked(item)
                    let active = item.id == selectedVirusID
                    Button {
                        if unlocked {
                            selectedVirusID = item.id
                        } else {
                            onRequestUnlock()
                        }
                    } label: {
                        HStack(spacing: 8) {
                            VirusGlyphBadge(spec: item)
                                .frame(width: 28, height: 28)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(L10n.tr(item.nameKey))
                                    .font(.caption.bold())
                                    .foregroundStyle(active ? .black : .white)
                                Text(unlocked ? "\(progressStore.record(for: item.id).totalStars)/6 ★" : L10n.tr("pro.badge"))
                                    .font(.caption2)
                                    .foregroundStyle(active ? .black.opacity(0.75) : Color(hex: 0xFFD166))
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            active ? item.palette.primary : Color(hex: 0x0C1524),
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(active ? Color.clear : Color.white.opacity(0.12), lineWidth: 1)
                        )
                    }
                }
            }
        }
    }

    private var missionBriefCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VirusGlyphBadge(spec: spec)
                    .frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr(spec.nameKey))
                        .font(.headline.bold())
                        .foregroundStyle(.white)
                    Text(L10n.tr("game.target_host") + ": " + L10n.tr(spec.mission.hostCellKey))
                        .font(.caption)
                        .foregroundStyle(spec.palette.primary)
                }
                Spacer()
            }

            Divider().overlay(.white.opacity(0.1))

            HStack(spacing: 12) {
                Label(L10n.tr(spec.mission.receptorKey), systemImage: "key.horizontal.fill")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.85))
                Spacer()
                Label(L10n.tr(spec.mission.drugCounterKey), systemImage: "pills.fill")
                    .font(.caption2)
                    .foregroundStyle(Color(hex: 0x06D6A0))
            }
        }
        .padding(16)
        .background(Color(hex: 0x0C1524), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(spec.palette.primary.opacity(0.32), lineWidth: 1)
        )
    }

    private func modeCard(mode: GameMode) -> some View {
        let record = progressStore.record(for: spec.id)
        let stars = mode == .invasion ? record.invasionBestStars : record.defenseBestStars
        let tint: Color = mode == .invasion ? spec.palette.primary : Color(hex: 0x06D6A0)

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: mode == .invasion ? "scope" : "shield.checkered")
                    .font(.title2)
                    .foregroundStyle(tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tr(mode.titleKey))
                        .font(.headline.bold())
                        .foregroundStyle(.white)
                    Text(L10n.tr(mode.subtitleKey))
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.75))
                }
                Spacer()
            }

            HStack {
                HStack(spacing: 4) {
                    ForEach(1...3, id: \.self) { idx in
                        Image(systemName: idx <= stars ? "star.fill" : "star")
                            .font(.subheadline)
                            .foregroundStyle(idx <= stars ? Color(hex: 0xFFD166) : .white.opacity(0.25))
                    }
                }
                Spacer()
                Button {
                    if storeManager.isVirusUnlocked(spec) {
                        activeLaunch = ArenaLaunchTarget(spec: spec, mode: mode)
                    } else {
                        onRequestUnlock()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "play.fill")
                        Text(L10n.tr("game.launch"))
                            .font(.subheadline.bold())
                    }
                    .foregroundStyle(.black)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(tint, in: Capsule())
                }
            }
        }
        .padding(18)
        .background(
            LinearGradient(
                colors: [Color(hex: 0x101E34), Color(hex: 0x0A1220)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 22, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(tint.opacity(0.35), lineWidth: 1.2)
        )
    }
}
