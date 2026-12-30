import SwiftUI
import UIKit

struct PaywallSheetView: View {
    @EnvironmentObject private var storeManager: StoreManager
    @Environment(\.dismiss) private var dismiss

    private var lockedSpecimens: [VirusSpec] {
        VirusCatalog.all.filter { !$0.isFree }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Header emblem & value proposition
                    VStack(spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: "crown.fill")
                                .font(.caption.bold())
                            Text(L10n.tr("pro.badge"))
                                .font(.caption.bold())
                        }
                        .foregroundStyle(.black)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            LinearGradient(
                                colors: [Color(hex: 0xFFE169), Color(hex: 0xFFBE0B)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            in: Capsule()
                        )
                        .padding(.top, 6)

                        Text(L10n.tr("paywall.title"))
                            .font(.title2.bold())
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)

                        Text(L10n.tr("paywall.subtitle"))
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.76))
                            .multilineTextAlignment(.center)
                    }

                    // Lush Cryo-EM 3D Specimen Gallery showcasing all 5 locked viruses
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 6) {
                            Image(systemName: "sparkles")
                                .font(.caption)
                                .foregroundStyle(Color(hex: 0x26D8F0))
                            Text(L10n.tr("paywall.showcase.title"))
                                .font(.caption.bold())
                                .foregroundStyle(.white.opacity(0.88))
                            Spacer()
                        }

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(lockedSpecimens) { spec in
                                    VStack(alignment: .leading, spacing: 0) {
                                        VirusCryoThumbnailView(spec: spec, contentMode: .fill)
                                            .frame(width: 118, height: 108)
                                            .clipped()
                                            .overlay(
                                                LinearGradient(
                                                    colors: [.clear, Color(hex: 0x0B1322)],
                                                    startPoint: .center,
                                                    endPoint: .bottom
                                                )
                                            )

                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(L10n.tr(spec.nameKey))
                                                .font(.caption.bold())
                                                .foregroundStyle(.white)
                                                .lineLimit(1)
                                            Text(spec.genomeLabel)
                                                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                                                .foregroundStyle(spec.palette.primary)
                                                .lineLimit(1)
                                        }
                                        .padding(.horizontal, 9)
                                        .padding(.top, 5)
                                        .padding(.bottom, 9)
                                    }
                                    .frame(width: 118)
                                    .background(Color(hex: 0x0B1322))
                                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .stroke(spec.palette.primary.opacity(0.50), lineWidth: 1.1)
                                    )
                                    .shadow(color: spec.palette.primary.opacity(0.22), radius: 8, y: 4)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }

                    // Feature breakdown
                    VStack(alignment: .leading, spacing: 12) {
                        featureRow(icon: "cube.transparent.fill", text: L10n.tr("paywall.feat.models"))
                        featureRow(icon: "gamecontroller.fill", text: L10n.tr("paywall.feat.missions"))
                        featureRow(icon: "wifi.slash", text: L10n.tr("paywall.feat.offline"))
                        featureRow(icon: "checkmark.seal.fill", text: L10n.tr("paywall.feat.onetime"))
                    }
                    .padding(18)
                    .background(Color(hex: 0x0C1526), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke(Color(hex: 0x26D8F0).opacity(0.24), lineWidth: 1)
                    )

                    if let msg = storeManager.statusMessage {
                        Text(msg)
                            .font(.caption)
                            .foregroundStyle(Color(hex: 0xFFD166))
                            .multilineTextAlignment(.center)
                    }

                    Button {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        Task { await storeManager.purchasePro() }
                    } label: {
                        HStack {
                            if storeManager.isLoading {
                                ProgressView().tint(.black)
                            } else {
                                let price = storeManager.proProduct?.displayPrice ?? "$4.99"
                                Text(L10n.tr("paywall.buy_cta", price))
                                    .font(.headline.bold())
                            }
                        }
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            LinearGradient(
                                colors: [Color(hex: 0x48E5FF), Color(hex: 0x26D8F0)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                        )
                        .shadow(color: Color(hex: 0x26D8F0).opacity(0.45), radius: 14, y: 5)
                    }
                    .disabled(storeManager.isLoading || storeManager.isProUnlocked)

                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        Task { await storeManager.restorePurchases() }
                    } label: {
                        Text(L10n.tr("paywall.restore"))
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.75))
                    }
                    .disabled(storeManager.isLoading)
                }
                .padding(20)
            }
            .background(Color(hex: 0x070B14).ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("common.done")) { dismiss() }
                }
            }
        }
    }

    private func featureRow(icon: String, text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(Color(hex: 0x06D6A0))
                .frame(width: 22)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.92))
        }
    }
}

struct SettingsSheetView: View {
    @EnvironmentObject private var progressStore: ProgressStore
    @EnvironmentObject private var storeManager: StoreManager
    @Environment(\.dismiss) private var dismiss

    let onOpenPaywall: () -> Void
    @State private var confirmReset: Bool = false

    var body: some View {
        NavigationStack {
            List {
                Section(L10n.tr("settings.section.pro")) {
                    if storeManager.isProUnlocked {
                        Label(L10n.tr("settings.pro_active"), systemImage: "checkmark.seal.fill")
                            .foregroundStyle(Color(hex: 0x06D6A0))
                    } else {
                        Button(action: onOpenPaywall) {
                            Label(L10n.tr("settings.unlock_all"), systemImage: "crown.fill")
                                .foregroundStyle(Color(hex: 0xFFD166))
                        }
                    }
                    Button {
                        Task { await storeManager.restorePurchases() }
                    } label: {
                        Label(L10n.tr("paywall.restore"), systemImage: "arrow.clockwise")
                    }
                }

                Section(L10n.tr("settings.section.lab")) {
                    Toggle(L10n.tr("settings.haptics"), isOn: $progressStore.hapticsEnabled)
                    Button(role: .destructive) {
                        confirmReset = true
                    } label: {
                        Label(L10n.tr("settings.reset_progress"), systemImage: "trash")
                    }
                }

                Section(L10n.tr("settings.section.about")) {
                    if let supportURL = URL(string: "https://kuris.cloud/virolab/") {
                        Link(destination: supportURL) {
                            Label(L10n.tr("settings.support_page"), systemImage: "safari")
                        }
                    }
                    if let privacyURL = URL(string: "https://kuris.cloud/virolab/privacy.html") {
                        Link(destination: privacyURL) {
                            Label(L10n.tr("settings.privacy_policy"), systemImage: "hand.raised.fill")
                        }
                    }
                    LabeledContent(L10n.tr("settings.contact"), value: "support@kuris.cloud")
                    LabeledContent(L10n.tr("settings.version"), value: "1.0.0")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color(hex: 0x070B14))
            .navigationTitle(L10n.tr("settings.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(L10n.tr("common.done")) { dismiss() }
                }
            }
            .alert(L10n.tr("settings.reset_confirm_title"), isPresented: $confirmReset) {
                Button(L10n.tr("common.cancel"), role: .cancel) {}
                Button(L10n.tr("settings.reset_confirm_action"), role: .destructive) {
                    progressStore.resetAllProgress()
                }
            } message: {
                Text(L10n.tr("settings.reset_confirm_msg"))
            }
        }
    }
}
