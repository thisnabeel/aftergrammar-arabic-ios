import Combine
import Foundation
import PostHog
import StoreKit

@MainActor
final class SubscriptionStore: ObservableObject {
    @Published private(set) var isSubscribed: Bool = false
    @Published private(set) var products: [Product] = []
    @Published private(set) var isLoadingProducts: Bool = false
    @Published var purchaseError: String?
    @Published var isPurchasing: Bool = false

    private var transactionListenerTask: Task<Void, Never>?

    init() {
        // StoreKit transaction streams often break Preview JIT launch (`FailedToLaunchAppError` / launchd 163).
        guard !XcodeHostEnvironment.isSwiftUIPreviewHost else { return }
        transactionListenerTask = Task { [weak self] in
            for await update in Transaction.updates {
                await self?.process(transactionUpdate: update)
            }
        }
        Task { await refreshEntitlement() }
    }

    deinit {
        transactionListenerTask?.cancel()
    }

    private func process(transactionUpdate: VerificationResult<Transaction>) async {
        guard case .verified(let transaction) = transactionUpdate else { return }
        await transaction.finish()
        await refreshEntitlement()
    }

    func refreshEntitlement() async {
        var active = false
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            guard SubscriptionProductIDs.all.contains(transaction.productID) else { continue }
            if transaction.revocationDate == nil {
                active = true
                break
            }
        }
        isSubscribed = active
    }

    func loadProducts() async {
        isLoadingProducts = true
        purchaseError = nil
        defer { isLoadingProducts = false }
        do {
            products = try await Product.products(for: SubscriptionProductIDs.all)
        } catch {
            purchaseError = error.localizedDescription
            products = []
        }
    }

    func purchasePrimarySubscription() async {
        guard let product = products.first else {
            purchaseError = "No subscription is available yet. Try again later."
            return
        }
        await purchase(product)
    }

    func purchase(_ product: Product) async {
        isPurchasing = true
        purchaseError = nil
        defer { isPurchasing = false }

        // PostHog: Track purchase initiation
        PostHogSDK.shared.capture("subscription_purchase_started", properties: [
            "product_id": product.id,
            "product_display_name": product.displayName,
            "product_price": product.price.description,
        ])

        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                switch verification {
                case .verified(let transaction):
                    // PostHog: Track successful purchase
                    PostHogSDK.shared.capture("subscription_purchased", properties: [
                        "product_id": product.id,
                        "transaction_id": transaction.id.description,
                    ])
                    await transaction.finish()
                    await refreshEntitlement()
                case .unverified(_, let error):
                    purchaseError = error.localizedDescription
                    // PostHog: Track verification failure
                    PostHogSDK.shared.capture("subscription_purchase_failed", properties: [
                        "product_id": product.id,
                        "error": error.localizedDescription,
                        "reason": "unverified",
                    ])
                }
            case .userCancelled:
                // PostHog: Track cancellation
                PostHogSDK.shared.capture("subscription_purchase_cancelled", properties: [
                    "product_id": product.id,
                ])
            case .pending:
                break
            @unknown default:
                break
            }
        } catch {
            purchaseError = error.localizedDescription
            // PostHog: Track purchase error
            PostHogSDK.shared.capture("subscription_purchase_failed", properties: [
                "product_id": product.id,
                "error": error.localizedDescription,
                "reason": "exception",
            ])
        }
    }

    func restorePurchases() async {
        purchaseError = nil
        do {
            try await AppStore.sync()
            await refreshEntitlement()
            // PostHog: Track successful restore
            PostHogSDK.shared.capture("subscription_restored", properties: [
                "is_subscribed": isSubscribed,
            ])
        } catch {
            purchaseError = error.localizedDescription
        }
    }
}
