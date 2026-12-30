import SwiftUI

struct PaywallSheetView: View {
    @EnvironmentObject private var storeManager: StoreManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    Image(systemName: "atom")
                        .font(.system(size: 56))
                        .foregroundStyle(Color(hex: 0x26D8F0))
                        .padding(.top, 12)

                    VStack(spacing: 6) {
                        Text(L10n.tr("paywall.title"))
                            .font(.title2.bold())
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                        Text(L10n.tr("paywall.subtitle"))
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.76))
                            .multilineTextAlignment(.center)
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        featureRow(icon: "cube.transparent.fill", text: L10n.tr("paywall.feat.models"))
                        featureRow(icon: "gamecontroller.fill", text: L10n.tr("paywall.feat.missions"))
                        featureRow(icon: "wifi.slash", text: L10n.tr("paywall.feat.offline"))
                        featureRow(icon: "checkmark.seal.fill", text: L10n.tr("paywall.feat.onetime"))
                    }
                    .padding(18)
                    .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 18))

                    if let msg = storeManager.statusMessage {
                        Text(msg)
                            .font(.caption)
                            .foregroundStyle(Color(hex: 0xFFD166))
                            .multilineTextAlignment(.center)
                    }

                    Button {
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
                        .padding(.vertical, 15)
                        .background(Color(hex: 0x26D8F0), in: RoundedRectangle(cornerRadius: 16))
                    }
                    .disabled(storeManager.isLoading || storeManager.isProUnlocked)

                    Button {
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
            .background(Color(hex: 0x060B14).ignoresSafeArea())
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
            .background(Color(hex: 0x060B14))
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
