import SwiftUI

enum MainTab: Hashable {
    case atlas
    case lab
    case arena
}

struct MainTabView: View {
    @EnvironmentObject private var storeManager: StoreManager
    @State private var selectedTab: MainTab = .atlas
    @State private var activeVirusID: VirusID = .sarsCov2
    @State private var showPaywall: Bool = false
    @State private var showSettings: Bool = false

    var body: some View {
        TabView(selection: $selectedTab) {
            AtlasView(
                selectedVirusID: $activeVirusID,
                onOpenLab: { spec in
                    if storeManager.isVirusUnlocked(spec) {
                        activeVirusID = spec.id
                        selectedTab = .lab
                    } else {
                        showPaywall = true
                    }
                },
                onOpenSettings: { showSettings = true },
                onOpenPaywall: { showPaywall = true }
            )
            .tabItem {
                Label(L10n.tr("tab.atlas"), systemImage: "square.grid.2x2.fill")
            }
            .tag(MainTab.atlas)

            VirusLabView(
                selectedVirusID: $activeVirusID,
                onRequestUnlock: { showPaywall = true },
                onLaunchArena: {
                    selectedTab = .arena
                }
            )
            .tabItem {
                Label(L10n.tr("tab.lab"), systemImage: "cube.transparent.fill")
            }
            .tag(MainTab.lab)

            ArenaHubView(
                selectedVirusID: $activeVirusID,
                onRequestUnlock: { showPaywall = true }
            )
            .tabItem {
                Label(L10n.tr("tab.arena"), systemImage: "gamecontroller.fill")
            }
            .tag(MainTab.arena)
        }
        .tint(Color(hex: 0x26D8F0))
        .onAppear {
            VirusThumbnailCache.shared.prewarmProceduralThumbnails()
        }
        .sheet(isPresented: $showPaywall) {
            PaywallSheetView()
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheetView(onOpenPaywall: {
                showSettings = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    showPaywall = true
                }
            })
        }
    }
}
