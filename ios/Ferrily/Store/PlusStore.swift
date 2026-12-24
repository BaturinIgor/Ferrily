import Foundation
import Observation
import StoreKit

/// Loads the Plus products and keeps track of whether the user has Plus. StoreKit 2, no server.
@MainActor
@Observable
final class PlusStore {
    static let shared = PlusStore()

    private(set) var products: [Product] = []
    private(set) var isPlus = Demo.isPlus
    private(set) var loadFailed = false
    /// Whether this Apple ID can still get the free week. Both subscriptions share one group.
    private(set) var trialEligible = false
    /// True when the last purchase ended in an error, not when the user backed out.
    private(set) var lastPurchaseFailed = false
    private var updates: Task<Void, Never>?

    init() {
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let transaction) = result { await transaction.finish() }
                await self?.refresh()
            }
        }
    }

    func product(for plan: Plus.Plan) -> Product? { products.first { $0.id == plan.productID } }

    func load() async {
        // What is already bought is known without the network.
        await refresh()
        do {
            products = try await Product.products(for: Plus.productIDs)
            loadFailed = products.isEmpty
            if let subscription = products.compactMap(\.subscription).first {
                trialEligible = await subscription.isEligibleForIntroOffer
            }
        } catch {
            loadFailed = true
        }
        await refresh()
    }

    func refresh() async {
        if Demo.isOn { return }
        var active = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result, Plus.productIDs.contains(transaction.productID),
               transaction.revocationDate == nil {
                active = true
            }
        }
        isPlus = active
    }

    /// Returns true when the purchase went through.
    func buy(_ product: Product) async -> Bool {
        lastPurchaseFailed = false
        do {
            guard case .success(let verification) = try await product.purchase(),
                  case .verified(let transaction) = verification else { return false }
            await transaction.finish()
            await refresh()
            return isPlus
        } catch {
            lastPurchaseFailed = true
            return false
        }
    }

    func restore() async {
        try? await AppStore.sync()
        await refresh()
    }
}
