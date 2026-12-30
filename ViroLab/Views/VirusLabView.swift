import SwiftUI
import UIKit

/// Interactive 3D Dissection & Bio-Microscopy Lab View.
struct VirusLabView: View {
    @EnvironmentObject private var progressStore: ProgressStore
    @EnvironmentObject private var storeManager: StoreManager

    @Binding var selectedVirusID: VirusID
    let onRequestUnlock: () -> Void
    let onLaunchArena: () -> Void

    @State private var explosionFactor: Double = 0.0
    @State private var isCutaway: Bool = false
    @State private var isLifecycleAnimating: Bool = false
    @State private var selectedPartID: String?
    @State private var resetToken: Int = 0
    @State private var showDossierSheet: Bool = false

    // 3D Dissection Blind-Test Quiz State
    @State private var isQuizMode: Bool = false
    @State private var quizIndex: Int = 0
    @State private var quizScore: Int = 0
    @State private var quizFeedbackKey: String?
    @State private var quizFeedbackCorrect: Bool = false

    private var spec: VirusSpec {
        VirusCatalog.spec(for: selectedVirusID)
    }

    private var selectedPart: VirusPartSpec? {
        guard let pid = selectedPartID else { return nil }
        return spec.parts.first { $0.id == pid }
    }

    var body: some View {
        ZStack {
            // Full-bleed 60fps Cryo-EM 3D SceneKit Viewport
            VirusSceneView(
                spec: spec,
                explosionFactor: explosionFactor,
                isCutaway: isCutaway,
                isLifecycleAnimating: isLifecycleAnimating,
                selectedPartID: selectedPartID,
                resetToken: resetToken,
                cameraDistance: 6.2,
                allowsTap: true,
                hapticsEnabled: progressStore.hapticsEnabled,
                onPartTapped: handle3DPartTap
            )
            .ignoresSafeArea(edges: .top)

            VStack(spacing: 0) {
                topBar
                virusSwitcherStrip
                Spacer()
                bottomLabPanel
            }
        }
        .background(Color(hex: 0x070B14))
        .onChange(of: selectedVirusID) { _, _ in
            explosionFactor = 0
            isCutaway = false
            isLifecycleAnimating = false
            selectedPartID = nil
            isQuizMode = false
            quizFeedbackKey = nil
            resetToken += 1
        }
        .sheet(isPresented: $showDossierSheet) {
            VirusDossierSheet(spec: spec)
        }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(L10n.tr(spec.nameKey))
                    .font(.headline.bold())
                    .foregroundStyle(.white)
                Text(spec.scientificName)
                    .font(.caption2.italic())
                    .foregroundStyle(.white.opacity(0.68))
            }

            Spacer()

            labIconButton(icon: "doc.text.magnifyingglass", active: false) {
                triggerHaptic(.light)
                showDossierSheet = true
            }
            labIconButton(icon: "eye.trianglebadge.exclamationmark", active: isCutaway) {
                isCutaway.toggle()
            }
            labIconButton(icon: isLifecycleAnimating ? "pause.fill" : "play.fill", active: isLifecycleAnimating) {
                isLifecycleAnimating.toggle()
                triggerHaptic(.light)
            }
            labIconButton(icon: "arrow.counterclockwise", active: false) {
                triggerHaptic(.light)
                withAnimation {
                    explosionFactor = 0
                    isCutaway = false
                    selectedPartID = nil
                }
                resetToken += 1
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 8)
        .background(
            LinearGradient(
                colors: [Color(hex: 0x070B14).opacity(0.92), Color(hex: 0x070B14).opacity(0.0)],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }

    private func labIconButton(icon: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.subheadline.bold())
                .foregroundStyle(active ? .black : .white)
                .frame(width: 36, height: 36)
                .background(active ? spec.palette.primary : Color.white.opacity(0.14), in: Circle())
        }
    }

    private var virusSwitcherStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(VirusCatalog.all) { item in
                    let unlocked = storeManager.isVirusUnlocked(item)
                    let active = item.id == selectedVirusID
                    Button {
                        triggerHaptic(.light)
                        if unlocked {
                            selectedVirusID = item.id
                        } else {
                            onRequestUnlock()
                        }
                    } label: {
                        HStack(spacing: 5) {
                            if !unlocked {
                                Image(systemName: "lock.fill")
                                    .font(.system(size: 10))
                            }
                            Text(L10n.tr(item.nameKey))
                                .font(.caption2.bold())
                        }
                        .foregroundStyle(active ? .black : .white.opacity(unlocked ? 0.88 : 0.5))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(
                            active ? item.palette.primary : Color(hex: 0x0C1524).opacity(0.82),
                            in: Capsule()
                        )
                        .overlay(
                            Capsule().stroke(active ? Color.clear : Color.white.opacity(0.14), lineWidth: 1)
                        )
                    }
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private var bottomLabPanel: some View {
        VStack(spacing: 12) {
            if isQuizMode {
                dissectionQuizCard
            } else if let part = selectedPart {
                partDetailCard(part)
            } else {
                partQuickChipStrip
            }

            // Explosion slider + Quick Mode Actions
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: "cube")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.65))
                    Text(L10n.tr("lab.explode"))
                        .font(.caption.bold())
                        .foregroundStyle(.white.opacity(0.85))
                    Slider(value: $explosionFactor, in: 0...1)
                        .tint(spec.palette.primary)
                    Image(systemName: "sparkles.rectangle.stack")
                        .font(.caption)
                        .foregroundStyle(spec.palette.primary)
                }

                HStack(spacing: 10) {
                    Button {
                        triggerHaptic(.medium)
                        toggleQuizMode()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: isQuizMode ? "xmark.circle.fill" : "scope")
                            Text(L10n.tr(isQuizMode ? "lab.quiz.exit" : "lab.quiz.start"))
                                .font(.caption.bold())
                        }
                        .foregroundStyle(isQuizMode ? .white : .black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            isQuizMode ? Color.white.opacity(0.16) : Color(hex: 0xFFD166),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                    }

                    Button {
                        triggerHaptic(.medium)
                        onLaunchArena()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "gamecontroller.fill")
                            Text(L10n.tr("lab.play_mission"))
                                .font(.caption.bold())
                        }
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(spec.palette.primary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
            }
            .padding(14)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Color.white.opacity(0.12), lineWidth: 1)
            )
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 12)
    }

    private var partQuickChipStrip: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(L10n.tr("lab.tap_hint"))
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.75))
                Spacer()
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(spec.parts) { part in
                        let discovered = progressStore.record(for: spec.id).discoveredPartIDs.contains(part.id)
                        Button {
                            triggerHaptic(.medium)
                            handle3DPartTap(part.id)
                        } label: {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(part.color)
                                    .frame(width: 8, height: 8)
                                Text(L10n.tr(part.nameKey))
                                    .font(.caption.bold())
                                    .foregroundStyle(.white)
                                if discovered {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.caption2)
                                        .foregroundStyle(Color(hex: 0x06D6A0))
                                }
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 7)
                            .background(Color(hex: 0x0D1829).opacity(0.9), in: Capsule())
                            .overlay(Capsule().stroke(part.color.opacity(0.45), lineWidth: 1))
                        }
                    }
                }
            }
        }
    }

    private func partDetailCard(_ part: VirusPartSpec) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Circle()
                    .fill(part.color)
                    .frame(width: 10, height: 10)
                Text(L10n.tr(part.nameKey))
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)
                Spacer()
                Button {
                    selectedPartID = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.white.opacity(0.55))
                }
            }

            Text(L10n.tr(part.analogyKey))
                .font(.caption.bold())
                .foregroundStyle(part.color)

            Text(L10n.tr(part.functionKey))
                .font(.caption)
                .foregroundStyle(.white.opacity(0.88))

            HStack(spacing: 6) {
                Image(systemName: "cross.case.fill")
                    .font(.caption2)
                    .foregroundStyle(Color(hex: 0x06D6A0))
                Text(L10n.tr(part.targetDrugKey))
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.76))
            }
            .padding(.top, 2)
        }
        .padding(14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(part.color.opacity(0.55), lineWidth: 1.2)
        )
    }

    private var dissectionQuizCard: some View {
        let questions = spec.dissectionChallenges
        let current = questions[min(quizIndex, max(0, questions.count - 1))]

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(L10n.tr("lab.quiz.header", quizIndex + 1, questions.count))
                    .font(.caption.bold())
                    .foregroundStyle(Color(hex: 0xFFD166))
                Spacer()
                Text(L10n.tr("lab.quiz.score", quizScore))
                    .font(.caption.monospacedDigit().bold())
                    .foregroundStyle(.white)
            }

            Text(L10n.tr(current.promptKey))
                .font(.subheadline.bold())
                .foregroundStyle(.white)

            if let feedbackKey = quizFeedbackKey {
                Text(L10n.tr(feedbackKey))
                    .font(.caption)
                    .foregroundStyle(quizFeedbackCorrect ? Color(hex: 0x06D6A0) : Color(hex: 0xFF4D6D))
            } else {
                Text(L10n.tr(current.hintKey))
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.68))
            }
        }
        .padding(14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color(hex: 0xFFD166).opacity(0.6), lineWidth: 1.3)
        )
    }

    private func toggleQuizMode() {
        isQuizMode.toggle()
        quizIndex = 0
        quizScore = 0
        quizFeedbackKey = nil
        selectedPartID = nil
        if isQuizMode {
            isCutaway = true
            explosionFactor = 0.35
        }
    }

    private func handle3DPartTap(_ partID: String) {
        selectedPartID = partID
        progressStore.markPartDiscovered(virusID: spec.id, partID: partID)

        guard isQuizMode else { return }
        let questions = spec.dissectionChallenges
        guard quizIndex < questions.count else { return }
        let q = questions[quizIndex]

        if partID == q.targetPartID {
            quizScore += 1
            quizFeedbackCorrect = true
            quizFeedbackKey = q.explainKey
            if progressStore.hapticsEnabled {
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
            progressStore.recordDissectionQuiz(virusID: spec.id, score: quizScore)

            let nextIndex = quizIndex + 1
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                if nextIndex < questions.count {
                    quizIndex = nextIndex
                    quizFeedbackKey = nil
                    selectedPartID = nil
                } else {
                    isQuizMode = false
                    quizFeedbackKey = nil
                }
            }
        } else {
            quizFeedbackCorrect = false
            quizFeedbackKey = "lab.quiz.wrong"
            if progressStore.hapticsEnabled {
                UINotificationFeedbackGenerator().notificationOccurred(.warning)
            }
        }
    }

    private func triggerHaptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        guard progressStore.hapticsEnabled else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }
}

private struct VirusDossierSheet: View {
    let spec: VirusSpec
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 14) {
                        VirusCryoThumbnailView(spec: spec, contentMode: .fill)
                            .frame(width: 74, height: 74)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .stroke(spec.palette.primary.opacity(0.65), lineWidth: 1.5)
                            )
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L10n.tr(spec.nameKey))
                                .font(.title3.bold())
                            Text(spec.scientificName)
                                .font(.caption.italic())
                                .foregroundStyle(.secondary)
                        }
                    }

                    HStack(spacing: 10) {
                        metricBox(title: L10n.tr("dossier.size"), value: spec.sizeLabel)
                        metricBox(title: L10n.tr("dossier.genome"), value: spec.genomeLabel)
                        metricBox(title: "R₀", value: spec.r0Label)
                    }

                    infoBlock(title: L10n.tr("dossier.overview"), body: L10n.tr(spec.summaryKey), icon: "waveform.path.ecg")
                    infoBlock(title: L10n.tr("dossier.transmission"), body: L10n.tr(spec.transmissionKey), icon: "wind")
                    infoBlock(title: L10n.tr("dossier.prevention"), body: L10n.tr(spec.preventionKey), icon: "shield.lefthalf.filled")
                }
                .padding(20)
            }
            .background(Color(hex: 0x070B14).ignoresSafeArea())
            .navigationTitle(L10n.tr("dossier.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("common.done")) { dismiss() }
                }
            }
        }
    }

    private func metricBox(title: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.caption.bold())
                .foregroundStyle(spec.palette.primary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
    }

    private func infoBlock(title: String, body: String, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: icon)
                .font(.subheadline.bold())
                .foregroundStyle(spec.palette.primary)
            Text(body)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.88))
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
    }
}
