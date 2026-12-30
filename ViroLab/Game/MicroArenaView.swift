import Foundation
import SwiftUI
import UIKit

/// Interactive 60fps Canvas gameplay view for both Virus Invasion & Immune Defense modes.
struct MicroArenaView: View {
    let spec: VirusSpec
    let mode: GameMode
    let onComplete: (Int, Int) -> Void

    @StateObject private var engine: MicroGameEngine
    @Environment(\.dismiss) private var dismiss
    @State private var lastTickDate: Date = .now

    init(spec: VirusSpec, mode: GameMode, onComplete: @escaping (Int, Int) -> Void) {
        self.spec = spec
        self.mode = mode
        self.onComplete = onComplete
        _engine = StateObject(wrappedValue: MicroGameEngine(spec: spec, mode: mode))
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: 0x050912), Color(hex: 0x0B1528), Color(hex: 0x070B14)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 12) {
                topHUD
                factBanner
                arenaCanvas
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .stroke(
                                LinearGradient(
                                    colors: [spec.palette.primary.opacity(0.55), spec.palette.core.opacity(0.22)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.5
                            )
                    )
                    .shadow(color: spec.palette.primary.opacity(0.16), radius: 14)
                    .padding(.horizontal, 14)

                bottomControls
            }
            .padding(.top, 8)
            .padding(.bottom, 12)

            if case .ready = engine.runState {
                briefingOverlay
            } else if case let .victory(stars, finalScore) = engine.runState {
                resultOverlay(isVictory: true, stars: stars, score: finalScore)
            } else if case let .defeat(finalScore) = engine.runState {
                resultOverlay(isVictory: false, stars: 0, score: finalScore)
            }
        }
        .onChange(of: engine.runState) { _, newValue in
            if case let .victory(stars, finalScore) = newValue {
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                onComplete(stars, finalScore)
            } else if case .defeat = newValue {
                UINotificationFeedbackGenerator().notificationOccurred(.error)
            }
        }
        .onChange(of: engine.progressCount) { oldVal, newVal in
            if newVal > oldVal {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            }
        }
        .onChange(of: engine.integrity) { oldVal, newVal in
            if newVal < oldVal {
                UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.9)
            }
        }
    }

    private var topHUD: some View {
        HStack(spacing: 12) {
            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(.white.opacity(0.12), in: Circle())
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(L10n.tr(spec.nameKey))
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)
                Text(L10n.tr(mode.titleKey))
                    .font(.caption2)
                    .foregroundStyle(spec.palette.primary)
            }

            Spacer()

            // Health / Integrity meter
            VStack(alignment: .trailing, spacing: 4) {
                HStack(spacing: 4) {
                    Image(systemName: mode == .invasion ? "shield.lefthalf.filled" : "heart.fill")
                        .font(.caption2)
                        .foregroundStyle(engine.integrity > 40 ? Color(hex: 0x06D6A0) : Color(hex: 0xFF4D6D))
                    Text("\(Int(engine.integrity))%")
                        .font(.caption.monospacedDigit().bold())
                        .foregroundStyle(.white)
                }
                ProgressView(value: engine.integrity, total: 100)
                    .tint(engine.integrity > 40 ? Color(hex: 0x06D6A0) : Color(hex: 0xFF4D6D))
                    .frame(width: 78)
            }

            // Score & Progress
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(engine.score)")
                    .font(.headline.monospacedDigit().bold())
                    .foregroundStyle(Color(hex: 0xFFD166))
                Text("\(engine.progressCount)/\(engine.targetCount)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.white.opacity(0.75))
            }
        }
        .padding(.horizontal, 16)
    }

    private var factBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "waveform.path.ecg")
                .foregroundStyle(spec.palette.primary)
                .font(.caption)
            Text(engine.activeFactKey.map { L10n.tr($0) } ?? "")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.9))
                .lineLimit(2)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(spec.palette.primary.opacity(0.22), lineWidth: 1)
        )
        .padding(.horizontal, 14)
    }

    private var arenaCanvas: some View {
        GeometryReader { proxy in
            let size = proxy.size
            TimelineView(.animation) { timeline in
                Canvas { context, canvasSize in
                    drawBioBackground(context: &context, size: canvasSize)
                    drawHostMembrane(context: &context, size: canvasSize)
                    drawEntities(context: &context, size: canvasSize)
                    if mode == .invasion {
                        drawPlayerVirus(context: &context, size: canvasSize)
                    }
                    drawParticles(context: &context, size: canvasSize)
                }
                .onChange(of: timeline.date) { _, now in
                    let dt = now.timeIntervalSince(lastTickDate)
                    lastTickDate = now
                    engine.step(dt: dt)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let nx = value.location.x / max(1, size.width)
                        let ny = value.location.y / max(1, size.height)
                        if mode == .invasion {
                            engine.movePlayer(to: CGPoint(x: nx, y: ny))
                        } else {
                            if engine.tapArena(at: CGPoint(x: nx, y: ny)) {
                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            }
                        }
                    }
            )
        }
    }

    private var bottomControls: some View {
        let ready = engine.energy >= 50 && engine.runState == .playing
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(L10n.tr(mode == .invasion ? "game.ability.mutation" : "game.ability.antiviral"))
                        .font(.caption.bold())
                        .foregroundStyle(.white)
                    Spacer()
                    Text("\(Int(engine.energy))%")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(spec.palette.core)
                }
                ProgressView(value: engine.energy, total: 100)
                    .tint(spec.palette.core)
            }

            Button {
                if engine.triggerSpecialAbility() {
                    UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: mode == .invasion ? "sparkles" : "cross.vial.fill")
                    Text(L10n.tr(mode == .invasion ? "game.ability.trigger_shield" : "game.ability.trigger_pulse"))
                        .font(.subheadline.bold())
                }
                .foregroundStyle(ready ? Color.black : Color.white.opacity(0.4))
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(
                    ready ? spec.palette.primary : Color.white.opacity(0.1),
                    in: Capsule()
                )
                .shadow(color: ready ? spec.palette.primary.opacity(0.55) : .clear, radius: 10)
            }
            .disabled(!ready)
        }
        .padding(.horizontal, 16)
    }

    private var briefingOverlay: some View {
        VStack(spacing: 18) {
            VirusCryoThumbnailView(spec: spec, contentMode: .fill)
                .frame(width: 84, height: 84)
                .clipShape(Circle())
                .overlay(Circle().stroke(spec.palette.primary, lineWidth: 2))
                .shadow(color: spec.palette.primary.opacity(0.55), radius: 14)

            Text(L10n.tr(mode.titleKey))
                .font(.title2.bold())
                .foregroundStyle(.white)

            Text(L10n.tr(mode == .invasion ? "game.brief.invasion" : "game.brief.defense"))
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundStyle(.white.opacity(0.82))

            VStack(alignment: .leading, spacing: 8) {
                Label(L10n.tr("game.target_host") + ": " + L10n.tr(spec.mission.hostCellKey), systemImage: "circle.hexagongrid")
                Label(L10n.tr("game.receptor") + ": " + L10n.tr(spec.mission.receptorKey), systemImage: "key.horizontal")
                Label(L10n.tr("game.countermeasure") + ": " + L10n.tr(spec.mission.drugCounterKey), systemImage: "pills.fill")
            }
            .font(.caption)
            .foregroundStyle(.white.opacity(0.9))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))

            Button {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                lastTickDate = .now
                engine.start()
            } label: {
                Text(L10n.tr("game.start"))
                    .font(.headline)
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(spec.palette.primary, in: RoundedRectangle(cornerRadius: 16))
                    .shadow(color: spec.palette.primary.opacity(0.45), radius: 10)
            }
        }
        .padding(24)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(spec.palette.primary.opacity(0.32), lineWidth: 1.2)
        )
        .padding(24)
    }

    private func resultOverlay(isVictory: Bool, stars: Int, score: Int) -> some View {
        VStack(spacing: 16) {
            Image(systemName: isVictory ? "trophy.fill" : "exclamationmark.triangle.fill")
                .font(.system(size: 46))
                .foregroundStyle(isVictory ? Color(hex: 0xFFD166) : Color(hex: 0xFF4D6D))
                .shadow(color: (isVictory ? Color(hex: 0xFFD166) : Color(hex: 0xFF4D6D)).opacity(0.55), radius: 12)

            Text(L10n.tr(isVictory ? "game.victory" : "game.defeat"))
                .font(.title2.bold())
                .foregroundStyle(.white)

            if isVictory {
                HStack(spacing: 8) {
                    ForEach(1...3, id: \.self) { i in
                        Image(systemName: i <= stars ? "star.fill" : "star")
                            .font(.title)
                            .foregroundStyle(i <= stars ? Color(hex: 0xFFD166) : .white.opacity(0.25))
                    }
                }
            }

            Text(L10n.tr("game.score_label", score))
                .font(.headline.monospacedDigit())
                .foregroundStyle(spec.palette.primary)

            if let fact = engine.activeFactKey {
                Text(L10n.tr(fact))
                    .font(.caption)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(12)
                    .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
            }

            HStack(spacing: 12) {
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    dismiss()
                } label: {
                    Text(L10n.tr("common.done"))
                        .font(.subheadline.bold())
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 14))
                }

                Button {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    lastTickDate = .now
                    engine.start()
                } label: {
                    Text(L10n.tr("game.replay"))
                        .font(.subheadline.bold())
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(spec.palette.primary, in: RoundedRectangle(cornerRadius: 14))
                }
            }
        }
        .padding(24)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(spec.palette.primary.opacity(0.32), lineWidth: 1.2)
        )
        .padding(24)
    }

    // MARK: - Canvas Cryo-EM Bio-Rendering

    private func drawBioBackground(context: inout GraphicsContext, size: CGSize) {
        let center = CGPoint(x: size.width * 0.5, y: size.height * 0.45)
        let maxR = max(size.width, size.height) * 0.72
        let bgGrad = Gradient(colors: [
            spec.palette.primary.opacity(engine.antiviralFreezeTimer > 0 ? 0.22 : 0.10),
            Color(hex: 0x070B14).opacity(0.0)
        ])
        context.fill(
            Path(CGRect(origin: .zero, size: size)),
            with: .radialGradient(bgGrad, center: center, startRadius: 8, endRadius: maxR)
        )

        // Subtle Cryo-EM reticle rings & crosshairs
        for r in [0.22, 0.42, 0.62] as [CGFloat] {
            let rad = min(size.width, size.height) * r
            let rect = CGRect(x: center.x - rad, y: center.y - rad, width: rad * 2, height: rad * 2)
            context.stroke(Path(ellipseIn: rect), with: .color(.white.opacity(0.045)), lineWidth: 1)
        }
    }

    private func drawHostMembrane(context: inout GraphicsContext, size: CGSize) {
        if mode == .invasion {
            var path = Path()
            let yBase = size.height * 0.87
            path.move(to: CGPoint(x: 0, y: yBase + 16))
            path.addQuadCurve(to: CGPoint(x: size.width, y: yBase + 16), control: CGPoint(x: size.width * 0.5, y: yBase - 18))
            path.addLine(to: CGPoint(x: size.width, y: size.height))
            path.addLine(to: CGPoint(x: 0, y: size.height))
            path.closeSubpath()
            context.fill(path, with: .color(Color(hex: 0x06D6A0).opacity(0.20)))
            context.stroke(path, with: .color(Color(hex: 0x06D6A0).opacity(0.32)), lineWidth: 8)
            context.stroke(path, with: .color(Color(hex: 0x72EFDD).opacity(0.85)), lineWidth: 2)
        } else {
            let center = CGPoint(x: size.width * 0.5, y: size.height * 0.84)
            let rad = min(size.width, size.height) * 0.105
            let halo = CGRect(x: center.x - rad * 1.45, y: center.y - rad * 1.45, width: rad * 2.9, height: rad * 2.9)
            context.fill(Path(ellipseIn: halo), with: .color(Color(hex: 0x06D6A0).opacity(0.12)))
            let outer = CGRect(x: center.x - rad, y: center.y - rad, width: rad * 2, height: rad * 2)
            context.fill(Path(ellipseIn: outer), with: .color(Color(hex: 0x06D6A0).opacity(0.26)))
            context.stroke(Path(ellipseIn: outer), with: .color(Color(hex: 0x72EFDD)), lineWidth: 2.5)
            let inner = outer.insetBy(dx: rad * 0.45, dy: rad * 0.45)
            context.fill(Path(ellipseIn: inner), with: .color(Color(hex: 0x72EFDD).opacity(0.65)))
        }
    }

    private func drawEntities(context: inout GraphicsContext, size: CGSize) {
        let minDim = min(size.width, size.height)
        for entity in engine.entities {
            let pt = CGPoint(x: entity.position.x * size.width, y: entity.position.y * size.height)
            let rad = entity.radius * minDim

            switch entity.kind {
            case .receptorSlot:
                let halo = CGRect(x: pt.x - rad * 1.35, y: pt.y - rad * 0.95, width: rad * 2.7, height: rad * 1.9)
                context.fill(Path(roundedRect: halo, cornerRadius: 16), with: .color(Color(hex: 0x06D6A0).opacity(0.16)))
                let rect = CGRect(x: pt.x - rad, y: pt.y - rad * 0.7, width: rad * 2, height: rad * 1.4)
                context.fill(Path(roundedRect: rect, cornerRadius: 12), with: .color(Color(hex: 0x06D6A0).opacity(0.38)))
                context.stroke(Path(roundedRect: rect, cornerRadius: 12), with: .color(Color(hex: 0x72EFDD)), lineWidth: 2.5)

            case .antibodyPatrol:
                var yPath = Path()
                yPath.move(to: CGPoint(x: pt.x, y: pt.y + rad * 0.8))
                yPath.addLine(to: CGPoint(x: pt.x, y: pt.y))
                yPath.addLine(to: CGPoint(x: pt.x - rad * 0.75, y: pt.y - rad * 0.7))
                yPath.move(to: CGPoint(x: pt.x, y: pt.y))
                yPath.addLine(to: CGPoint(x: pt.x + rad * 0.75, y: pt.y - rad * 0.7))
                context.stroke(yPath, with: .color(Color(hex: 0xFF4D6D).opacity(0.30)), style: StrokeStyle(lineWidth: 9.0, lineCap: .round))
                context.stroke(yPath, with: .color(Color(hex: 0xFF4D6D)), style: StrokeStyle(lineWidth: 4.2, lineCap: .round))

            case .nucleotide:
                let halo = CGRect(x: pt.x - rad * 1.7, y: pt.y - rad * 1.7, width: rad * 3.4, height: rad * 3.4)
                context.fill(Path(ellipseIn: halo), with: .color(spec.palette.core.opacity(0.24)))
                let rect = CGRect(x: pt.x - rad, y: pt.y - rad, width: rad * 2, height: rad * 2)
                context.fill(Path(ellipseIn: rect), with: .color(spec.palette.core))

            case .invadingVirus:
                drawMiniVirusSprite(context: &context, center: pt, radius: rad, color: spec.palette.primary, secondary: spec.palette.secondary, armored: entity.hp > 1)

            case .antibodyBolt:
                let halo = CGRect(x: pt.x - rad * 1.8, y: pt.y - rad * 1.8, width: rad * 3.6, height: rad * 3.6)
                context.fill(Path(ellipseIn: halo), with: .color(Color(hex: 0x72EFDD).opacity(0.28)))
                let rect = CGRect(x: pt.x - rad, y: pt.y - rad, width: rad * 2, height: rad * 2)
                context.fill(Path(ellipseIn: rect), with: .color(Color(hex: 0xB8FFF5)))
            }
        }
    }

    private func drawPlayerVirus(context: inout GraphicsContext, size: CGSize) {
        let pt = CGPoint(x: engine.playerPosition.x * size.width, y: engine.playerPosition.y * size.height)
        let rad = min(size.width, size.height) * 0.048
        if engine.mutationShieldTimer > 0 {
            let outerHalo = CGRect(x: pt.x - rad * 1.9, y: pt.y - rad * 1.9, width: rad * 3.8, height: rad * 3.8)
            context.fill(Path(ellipseIn: outerHalo), with: .color(spec.palette.core.opacity(0.16)))
            let ring = CGRect(x: pt.x - rad * 1.6, y: pt.y - rad * 1.6, width: rad * 3.2, height: rad * 3.2)
            context.stroke(Path(ellipseIn: ring), with: .color(spec.palette.core), lineWidth: 3)
        }
        drawMiniVirusSprite(context: &context, center: pt, radius: rad, color: spec.palette.primary, secondary: spec.palette.secondary, armored: false)
    }

    private func drawMiniVirusSprite(context: inout GraphicsContext, center: CGPoint, radius: CGFloat, color: Color, secondary: Color, armored: Bool) {
        // Bioluminescent Cryo-EM outer halo
        let glowRect = CGRect(x: center.x - radius * 1.75, y: center.y - radius * 1.75, width: radius * 3.5, height: radius * 3.5)
        context.fill(Path(ellipseIn: glowRect), with: .color(color.opacity(0.18)))

        let spikeCount = 8
        for i in 0..<spikeCount {
            let a = Double(i) * (Double.pi * 2 / Double(spikeCount))
            let end = CGPoint(
                x: center.x + CGFloat(Foundation.cos(a)) * radius * 1.38,
                y: center.y + CGFloat(Foundation.sin(a)) * radius * 1.38
            )
            var p = Path()
            p.move(to: center)
            p.addLine(to: end)
            context.stroke(p, with: .color(secondary), lineWidth: 2.2)
            let tip = CGRect(x: end.x - 3, y: end.y - 3, width: 6, height: 6)
            context.fill(Path(ellipseIn: tip), with: .color(secondary))
        }
        let body = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        context.fill(Path(ellipseIn: body), with: .color(color.opacity(0.88)))
        context.stroke(Path(ellipseIn: body), with: .color(armored ? Color.white : color), lineWidth: armored ? 3 : 1.5)
    }

    private func drawParticles(context: inout GraphicsContext, size: CGSize) {
        for p in engine.particles {
            let pt = CGPoint(x: p.position.x * size.width, y: p.position.y * size.height)
            let alpha = max(0, p.life / p.maxLife)
            let glow = CGRect(x: pt.x - p.radius * 1.8, y: pt.y - p.radius * 1.8, width: p.radius * 3.6, height: p.radius * 3.6)
            context.fill(Path(ellipseIn: glow), with: .color(Color(hex: p.colorHex, opacity: alpha * 0.28)))
            let rect = CGRect(x: pt.x - p.radius, y: pt.y - p.radius, width: p.radius * 2, height: p.radius * 2)
            context.fill(Path(ellipseIn: rect), with: .color(Color(hex: p.colorHex, opacity: alpha)))
        }
    }
}
