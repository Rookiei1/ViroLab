import Foundation
import SwiftUI

struct AtlasView: View {
    @EnvironmentObject private var progressStore: ProgressStore
    @EnvironmentObject private var storeManager: StoreManager

    @Binding var selectedVirusID: VirusID
    let onOpenLab: (VirusSpec) -> Void
    let onOpenSettings: () -> Void
    let onOpenPaywall: () -> Void

    @State private var selectedFilter: VirusMorphology = .all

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
                VStack(spacing: 18) {
                    heroBanner
                    filterBar
                    virusGrid
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(Color(hex: 0x060B14).ignoresSafeArea())
            .navigationTitle(L10n.tr("app.name"))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: onOpenSettings) {
                        Image(systemName: "gearshape.fill")
                            .foregroundStyle(.white.opacity(0.85))
                    }
                }
            }
        }
    }

    private var heroBanner: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.tr("atlas.hero.eyebrow"))
                        .font(.caption.bold())
                        .foregroundStyle(Color(hex: 0x26D8F0))
                        .textCase(.uppercase)
                    Text(L10n.tr("atlas.hero.title"))
                        .font(.title3.bold())
                        .foregroundStyle(.white)
                }
                Spacer()
                if !storeManager.isProUnlocked {
                    Button(action: onOpenPaywall) {
                        HStack(spacing: 4) {
                            Image(systemName: "crown.fill")
                                .font(.caption2)
                            Text(L10n.tr("pro.badge"))
                                .font(.caption.bold())
                        }
                        .foregroundStyle(.black)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color(hex: 0xFFD166), in: Capsule())
                    }
                }
            }

            HStack(spacing: 16) {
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
        .padding(18)
        .background(
            LinearGradient(
                colors: [Color(hex: 0x0F2038), Color(hex: 0x091323)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 22, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Color(hex: 0x26D8F0).opacity(0.28), lineWidth: 1)
        )
    }

    private func statPill(icon: String, value: String, label: String, tint: Color) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .foregroundStyle(tint)
                .font(.subheadline)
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
        .padding(.vertical, 9)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(VirusMorphology.allCases) { item in
                    let active = selectedFilter == item
                    Button {
                        withAnimation(.snappy) { selectedFilter = item }
                    } label: {
                        Text(L10n.tr(item.titleKey))
                            .font(.caption.bold())
                            .foregroundStyle(active ? .black : .white.opacity(0.8))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(
                                active ? Color(hex: 0x26D8F0) : Color.white.opacity(0.08),
                                in: Capsule()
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
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VirusGlyphBadge(spec: spec)
                    .frame(width: 48, height: 48)
                Spacer()
                if unlocked {
                    HStack(spacing: 2) {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .foregroundStyle(Color(hex: 0xFFD166))
                        Text("\(record.totalStars)/6")
                            .font(.caption2.monospacedDigit().bold())
                            .foregroundStyle(.white.opacity(0.85))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.white.opacity(0.08), in: Capsule())
                } else {
                    Image(systemName: "lock.fill")
                        .font(.caption)
                        .foregroundStyle(Color(hex: 0xFFD166))
                        .padding(7)
                        .background(Color(hex: 0xFFD166).opacity(0.16), in: Circle())
                }
            }

            VStack(alignment: .leading, spacing: 3) {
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

                Text("\(record.discoveredPartIDs.count)/\(spec.parts.count)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(hex: 0x0C1524))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(
                    unlocked ? spec.palette.primary.opacity(0.32) : Color.white.opacity(0.1),
                    lineWidth: 1.2
                )
        )
        .opacity(unlocked ? 1.0 : 0.82)
    }
}

/// Custom Canvas mini bio-emblem matching each virus's real morphology.
struct VirusGlyphBadge: View {
    let spec: VirusSpec

    var body: some View {
        ZStack {
            Circle()
                .fill(spec.palette.primary.opacity(0.15))
            Canvas { ctx, size in
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                let r = min(size.width, size.height) * 0.27

                switch spec.id {
                case .phageT4:
                    // Lander silhouette
                    var head = Path()
                    head.move(to: CGPoint(x: c.x, y: c.y - r * 1.4))
                    head.addLine(to: CGPoint(x: c.x + r * 0.75, y: c.y - r * 0.7))
                    head.addLine(to: CGPoint(x: c.x + r * 0.55, y: c.y))
                    head.addLine(to: CGPoint(x: c.x - r * 0.55, y: c.y))
                    head.addLine(to: CGPoint(x: c.x - r * 0.75, y: c.y - r * 0.7))
                    head.closeSubpath()
                    ctx.fill(head, with: .color(spec.palette.primary))

                    var tail = Path()
                    tail.move(to: CGPoint(x: c.x, y: c.y))
                    tail.addLine(to: CGPoint(x: c.x, y: c.y + r * 0.9))
                    tail.move(to: CGPoint(x: c.x, y: c.y + r * 0.75))
                    tail.addLine(to: CGPoint(x: c.x - r * 1.1, y: c.y + r * 1.35))
                    tail.move(to: CGPoint(x: c.x, y: c.y + r * 0.75))
                    tail.addLine(to: CGPoint(x: c.x + r * 1.1, y: c.y + r * 1.35))
                    ctx.stroke(tail, with: .color(spec.palette.secondary), lineWidth: 2.2)

                case .ebola:
                    // Shepherd's crook curve
                    var crook = Path()
                    crook.move(to: CGPoint(x: c.x - r * 0.4, y: c.y + r * 1.25))
                    crook.addLine(to: CGPoint(x: c.x - r * 0.4, y: c.y - r * 0.45))
                    crook.addArc(center: CGPoint(x: c.x + r * 0.25, y: c.y - r * 0.45), radius: r * 0.65, startAngle: .degrees(180), endAngle: .degrees(20), clockwise: false)
                    ctx.stroke(crook, with: .color(spec.palette.primary), style: StrokeStyle(lineWidth: 5.5, lineCap: .round))
                    ctx.stroke(crook, with: .color(spec.palette.core), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))

                case .rabies:
                    // Bullet outline
                    let rect = CGRect(x: c.x - r * 0.75, y: c.y - r * 1.15, width: r * 1.5, height: r * 2.2)
                    ctx.fill(Path(roundedRect: rect, cornerRadii: .init(topLeading: r, bottomLeading: 3, bottomTrailing: 3, topTrailing: r)), with: .color(spec.palette.primary))
                    let coil = CGRect(x: c.x - r * 0.35, y: c.y - r * 0.6, width: r * 0.7, height: r * 1.3)
                    ctx.stroke(Path(roundedRect: coil, cornerRadius: 4), with: .color(spec.palette.core), lineWidth: 2)

                case .adenovirus:
                    // Hexagon + 6 vertex fibers
                    var poly = Path()
                    for i in 0..<6 {
                        let a = Double(i) * Double.pi / 3.0 - Double.pi / 2.0
                        let ca = CGFloat(Foundation.cos(a))
                        let sa = CGFloat(Foundation.sin(a))
                        let vx = c.x + ca * r
                        let vy = c.y + sa * r
                        if i == 0 { poly.move(to: CGPoint(x: vx, y: vy)) } else { poly.addLine(to: CGPoint(x: vx, y: vy)) }
                        var ant = Path()
                        ant.move(to: CGPoint(x: vx, y: vy))
                        ant.addLine(to: CGPoint(x: c.x + ca * r * 1.55, y: c.y + sa * r * 1.55))
                        ctx.stroke(ant, with: .color(spec.palette.secondary), lineWidth: 1.8)
                    }
                    poly.closeSubpath()
                    ctx.fill(poly, with: .color(spec.palette.primary))

                default:
                    // Enveloped spiked sphere (Influenza, SARS-CoV-2, HIV, HBV)
                    for i in 0..<8 {
                        let a = Double(i) * Double.pi / 4.0
                        var sp = Path()
                        sp.move(to: c)
                        let end = CGPoint(
                            x: c.x + CGFloat(Foundation.cos(a)) * r * 1.45,
                            y: c.y + CGFloat(Foundation.sin(a)) * r * 1.45
                        )
                        sp.addLine(to: end)
                        ctx.stroke(sp, with: .color(i % 2 == 0 ? spec.palette.primary : spec.palette.secondary), lineWidth: 2)
                        ctx.fill(Path(ellipseIn: CGRect(x: end.x - 2.6, y: end.y - 2.6, width: 5.2, height: 5.2)), with: .color(i % 2 == 0 ? spec.palette.primary : spec.palette.secondary))
                    }
                    let body = CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)
                    ctx.fill(Path(ellipseIn: body), with: .color(spec.palette.accent))
                    ctx.stroke(Path(ellipseIn: body), with: .color(spec.palette.primary), lineWidth: 2)
                    let core = body.insetBy(dx: r * 0.45, dy: r * 0.45)
                    ctx.fill(Path(ellipseIn: core), with: .color(spec.palette.core))
                }
            }
        }
    }
}
