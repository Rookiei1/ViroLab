import Foundation
import StoreKit

/// StoreKit 2 manager handling the single one-time non-consumable purchase unlocking all 8 viruses.
@MainActor
final class StoreManager: ObservableObject {
    static let proProductID = "com.rookiei1.virolab.pro"

    @Published private(set) var isProUnlocked: Bool = false
    @Published private(set) var proProduct: Product?
    @Published private(set) var isLoading: Bool = false
    @Published var statusMessage: String?

    private var updatesTask: Task<Void, Never>?

    init() {
        updatesTask = listenForTransactions()
        Task {
            await loadProducts()
            await refreshEntitlements()
        }
    }

    deinit {
        updatesTask?.cancel()
    }

    func isVirusUnlocked(_ spec: VirusSpec) -> Bool {
        spec.isFree || isProUnlocked
    }

    func loadProducts() async {
        do {
            let products = try await Product.products(for: [Self.proProductID])
            self.proProduct = products.first
        } catch {
            // Gracefully fall back to localized placeholder price if offline or sandbox not configured
            self.proProduct = nil
        }
    }

    func purchasePro() async {
        isLoading = true
        statusMessage = nil
        defer { isLoading = false }

        if proProduct == nil {
            await loadProducts()
        }
        guard let product = proProduct else {
            statusMessage = L10n.tr("paywall.store_unavailable")
            return
        }

        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                let transaction = try checkVerified(verification)
                await transaction.finish()
                await refreshEntitlements()
                statusMessage = L10n.tr("paywall.purchase_success")
            case .userCancelled:
                break
            case .pending:
                statusMessage = L10n.tr("paywall.purchase_pending")
            @unknown default:
                break
            }
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func restorePurchases() async {
        isLoading = true
        statusMessage = nil
        defer { isLoading = false }

        do {
            try await AppStore.sync()
            await refreshEntitlements()
            statusMessage = isProUnlocked
                ? L10n.tr("paywall.restore_success")
                : L10n.tr("paywall.restore_empty")
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func refreshEntitlements() async {
        var unlocked = false
        for await result in Transaction.currentEntitlements {
            if let transaction = try? checkVerified(result),
               transaction.productID == Self.proProductID,
               transaction.revocationDate == nil {
                unlocked = true
            }
        }
        self.isProUnlocked = unlocked
    }

    private func listenForTransactions() -> Task<Void, Never> {
        Task.detached { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let transaction) = result {
                    await transaction.finish()
                    await self?.refreshEntitlements()
                }
            }
        }
    }

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified:
            throw StoreError.failedVerification
        case .verified(let safe):
            return safe
        }
    }

    enum StoreError: LocalizedError {
        case failedVerification
        var errorDescription: String? {
            L10n.tr("paywall.verification_failed")
        }
    }
}
