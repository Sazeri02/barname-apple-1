import Foundation
import Observation
import StoreKit
import WidgetKit

@MainActor @Observable
final class Purchases {
    static let yearlyID = "staycount.pro.yearly"
    static let lifetimeID = "staycount.pro.lifetime"

    var products: [Product] = []
    var isPro = Shared.isPro
    var showPaywall = false
    var isTrialEligible = true

    @ObservationIgnored private var updates: Task<Void, Never>?

    init() {
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case let .verified(t) = result { await t.finish() }
                await self?.refresh()
            }
        }
        Task {
            await loadProducts()
            await refresh()
        }
    }

    var yearly: Product? { products.first { $0.id == Self.yearlyID } }
    var lifetime: Product? { products.first { $0.id == Self.lifetimeID } }

    func loadProducts() async {
        products = (try? await Product.products(for: [Self.yearlyID, Self.lifetimeID])) ?? []
        if let sub = yearly?.subscription {
            isTrialEligible = await sub.isEligibleForIntroOffer
        }
    }

    func refresh() async {
        #if DEBUG
        if DemoData.isActive { isPro = true; return }
        #endif
        var pro = false
        for await result in Transaction.currentEntitlements {
            if case let .verified(t) = result, t.revocationDate == nil { pro = true }
        }
        if pro != isPro {
            isPro = pro
            Shared.isPro = pro
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    /// Returns true when the purchase unlocked Pro.
    func buy(_ product: Product) async throws -> Bool {
        guard case let .success(verification) = try await product.purchase(),
              case let .verified(t) = verification else { return false }
        await t.finish()
        await refresh()
        return isPro
    }

    func restore() async {
        try? await AppStore.sync()
        await refresh()
    }

    /// Runs `action` for Pro users, otherwise shows the paywall.
    func gate(_ action: () -> Void) {
        if isPro { action() } else { showPaywall = true }
    }
}
