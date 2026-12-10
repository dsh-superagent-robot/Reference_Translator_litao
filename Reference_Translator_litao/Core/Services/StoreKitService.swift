import Foundation
import StoreKit
import UIKit

// MARK: - 订阅方案

struct SubscriptionPlan: Identifiable, Hashable {
    enum Period {
        case week
        case year

        var title: String {
            switch self {
            case .week: return "周"
            case .year: return "年"
            }
        }
    }

    let id: String
    let productID: String
    let title: String
    let subtitle: String
    let period: Period
    let fallbackPrice: String
    let fallbackPriceValue: Decimal
    var badge: String?
    var isRecommended: Bool = false
    var trialDays: Int = 3

    static let weekly = SubscriptionPlan(
        id: "weekly",
        productID: "com.random.applications.unique.week.ridel",
        title: "周会员",
        subtitle: "灵活体验，随时取消",
        period: .week,
        fallbackPrice: "US$7.99",
        fallbackPriceValue: 7.99,
        badge: nil,
        isRecommended: false
    )

    static let yearly = SubscriptionPlan(
        id: "yearly",
        productID: "com.random.applications.unique.year.ridel",
        title: "年会员",
        subtitle: "全年畅享全部高级能力",
        period: .year,
        fallbackPrice: "US$39.99",
        fallbackPriceValue: 39.99,
        badge: "推荐",
        isRecommended: true
    )

    static let all: [SubscriptionPlan] = [.yearly, .weekly]

    static func plan(for productID: String) -> SubscriptionPlan? {
        all.first { $0.productID == productID }
    }

    var pricePerPeriod: String {
        "\(fallbackPrice)/\(period.title)"
    }
}

// MARK: - 商店

@MainActor
final class StoreKitService: ObservableObject {
    static let isProKey = "isProEntitlement"
    static let expiryKey = "subscriptionExpiryDate"

    @Published private(set) var products: [StoreKit.Product] = []
    @Published private(set) var isPro: Bool
    @Published private(set) var expiryDate: Date?
    @Published var isLoadingProducts = false
    @Published var isPurchasing = false
    @Published var alertMessage: String?
    @Published var restoreMessage: String?

    private let defaults = UserDefaults.standard
    private var updatesTask: Task<Void, Never>?

    init() {
        isPro = defaults.bool(forKey: Self.isProKey)
        expiryDate = defaults.object(forKey: Self.expiryKey) as? Date
        updatesTask = Task { [weak self] in
            for await result in Transaction.updates {
                guard let self else { return }
                await self.handle(transactionResult: result)
            }
        }
        Task {
            await loadProducts()
            await refreshEntitlement()
        }
    }

    deinit {
        updatesTask?.cancel()
    }

    var subscriptionProductIDs: Set<String> {
        Set(SubscriptionPlan.all.map(\.productID))
    }

    func product(for plan: SubscriptionPlan) -> StoreKit.Product? {
        products.first { $0.id == plan.productID }
    }

    func displayPrice(for plan: SubscriptionPlan) -> String {
        product(for: plan)?.displayPrice ?? plan.fallbackPrice
    }

    func periodPriceText(for plan: SubscriptionPlan) -> String {
        "\(displayPrice(for: plan))/\(plan.period.title)"
    }

    func loadProducts() async {
        isLoadingProducts = true
        defer { isLoadingProducts = false }
        do {
            let loaded = try await StoreKit.Product.products(for: subscriptionProductIDs)
            products = loaded.sorted { lhs, rhs in
                let order = SubscriptionPlan.all.map(\.productID)
                return (order.firstIndex(of: lhs.id) ?? 99) < (order.firstIndex(of: rhs.id) ?? 99)
            }
        } catch {
            products = []
            print("商品加载失败：\(error.localizedDescription)")
        }
    }

    // MARK: 购买

    /// 返回是否购买成功。失败时通过 alertMessage 暴露用户可读原因。
    @discardableResult
    func purchase(_ plan: SubscriptionPlan) async -> Bool {
        guard !isPurchasing else { return false }
        isPurchasing = true
        defer { isPurchasing = false }
        AnalyticsService.shared.log("PayWall_Subscribe_Tap", ["plan": plan.id])

        guard let product = product(for: plan) else {
            alertMessage = "暂时无法连接 App Store，请稍后再试。"
            return false
        }

        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                let transaction = try checkVerified(verification)
                await transaction.finish()
                await refreshEntitlement()
                AnalyticsService.shared.log("PayWall_Subscribed", ["plan": plan.id])
                Haptics.success()
                return isPro
            case .pending:
                alertMessage = "购买正在等待处理，请在 App Store 中完成。"
                return false
            case .userCancelled:
                return false
            @unknown default:
                alertMessage = "购买未完成，请稍后再试。"
                return false
            }
        } catch {
            alertMessage = "购买失败：\(friendly(error))"
            return false
        }
    }

    func restorePurchases() async {
        isPurchasing = true
        alertMessage = nil
        restoreMessage = nil
        defer { isPurchasing = false }
        do {
            try await AppStore.sync()
            await refreshEntitlement()
            restoreMessage = isPro ? "已恢复会员权益。" : "没有找到可恢复的订阅。"
            AnalyticsService.shared.log("Settings_Restore_Purchase", ["success": isPro])
        } catch {
            restoreMessage = "恢复购买失败：\(friendly(error))"
        }
    }

    func refreshEntitlement() async {
        var active = false
        var latestExpiry: Date?
        for await result in Transaction.currentEntitlements {
            guard let transaction = try? checkVerified(result) else { continue }
            guard subscriptionProductIDs.contains(transaction.productID) else { continue }
            if transaction.revocationDate != nil { continue }
            if let expiry = transaction.expirationDate, expiry <= Date() { continue }
            active = true
            if let expiry = transaction.expirationDate {
                if latestExpiry == nil || expiry > latestExpiry! { latestExpiry = expiry }
            }
        }
        apply(entitlement: active, expiry: latestExpiry)
    }

    private func handle(transactionResult: VerificationResult<Transaction>) async {
        guard let transaction = try? checkVerified(transactionResult) else { return }
        await transaction.finish()
        await refreshEntitlement()
    }

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .verified(let safe): return safe
        case .unverified: throw StoreError.failedVerification
        }
    }

    private func apply(entitlement: Bool, expiry: Date?) {
        isPro = entitlement
        expiryDate = expiry
        defaults.set(entitlement, forKey: Self.isProKey)
        if let expiry {
            defaults.set(expiry, forKey: Self.expiryKey)
        } else if !entitlement {
            defaults.removeObject(forKey: Self.expiryKey)
        }
    }

    // MARK: 演示环境

    /// 仅模拟器：App Store 未配置商品时提供本地演示解锁，不产生真实扣费。
    @discardableResult
    func enableSimulatorDemoUnlock() -> Bool {
        #if targetEnvironment(simulator)
        let expiry = Calendar.current.date(byAdding: .day, value: 3, to: Date())
        apply(entitlement: true, expiry: expiry)
        AnalyticsService.shared.log("PayWall_Subscribed", ["plan": "simulator-demo"])
        Haptics.success()
        return true
        #else
        return false
        #endif
    }

    var isSimulator: Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        return false
        #endif
    }

    func manageSubscriptions() {
        guard let url = URL(string: "https://apps.apple.com/account/subscriptions") else { return }
        UIApplication.shared.open(url)
    }

    private func friendly(_ error: Error) -> String {
        if let storeError = error as? StoreError {
            switch storeError {
            case .failedVerification: return "交易校验失败，请稍后再试。"
            }
        }
        return error.localizedDescription
    }

    enum StoreError: Error {
        case failedVerification
    }
}
