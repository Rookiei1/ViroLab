import SwiftUI

@main
struct ViroLabApp: App {
    @StateObject private var progressStore = ProgressStore()
    @StateObject private var storeManager = StoreManager()

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environmentObject(progressStore)
                .environmentObject(storeManager)
                .preferredColorScheme(.dark)
        }
    }
}
