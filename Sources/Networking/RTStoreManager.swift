// Architecture: ModelViewUpdate
// Layer: Application
import Foundation
import StoreKit
import OSLog

private let rtStoreLogger = Logger(subsystem: "com.random.applications.unique", category: "store")

struct RTSubscriptionPlan: Identifiable, Sendable {
    let id: String
    let rtTitle: String
    let rtPeriod: String
    let rtPrice: String
    let rtProductID: String
    let rtBadge: String?
    let rtIsDefault: Bool
}

@MainActor
final class RTStoreManager: ObservableObject {
    static let rtWeeklyID = "com.random.applications.unique.week.ridel"
    static let rtYearlyID = "com.random.applications.unique.year.ridel"

    @Published private(set) var rtIsPremium = false
    @Published private(set) var rtProducts: [Product] = []
    @Published private(set) var rtIsLoading = false
    @Published var rtErrorMessage: String?
    @Published var rtPurchaseSucceeded = false

    private var rtListenerTask: Task<Void, Never>?

    init() {
        rtListenerTask = Task { [weak self] in
            for await rtUpdate in Transaction.updates {
                guard let self else { return }
                await self.rtHandle(transactionResult: rtUpdate)
            }
        }
        Task { await rtRefresh() }
    }

    deinit {
        rtListenerTask?.cancel()
    }

    var rtPlans: [RTSubscriptionPlan] {
        let rtFallback: [RTSubscriptionPlan] = [
            RTSubscriptionPlan(
                id: Self.rtWeeklyID,
                rtTitle: "周订阅",
                rtPeriod: "每周",
                rtPrice: rtDisplayPrice(Self.rtWeeklyID) ?? "$7.99",
                rtProductID: Self.rtWeeklyID,
                rtBadge: "灵活订阅",
                rtIsDefault: true
            ),
            RTSubscriptionPlan(
                id: Self.rtYearlyID,
                rtTitle: "年订阅",
                rtPeriod: "每年",
                rtPrice: rtDisplayPrice(Self.rtYearlyID) ?? "$39.99",
                rtProductID: Self.rtYearlyID,
                rtBadge: "最划算",
                rtIsDefault: false
            )
        ]
        return rtFallback
    }

    func rtDisplayPrice(_ rtProductID: String) -> String? {
        rtProducts.first(where: { $0.id == rtProductID })?.displayPrice
    }

    func rtRefresh() async {
        rtIsLoading = true
        defer { rtIsLoading = false }
        do {
            rtProducts = try await Product.products(for: [Self.rtWeeklyID, Self.rtYearlyID])
            rtStoreLogger.info("loaded products: \(self.rtProducts.map(\.id).joined(separator: ","), privacy: .public)")
        } catch {
            rtStoreLogger.error("load products failed: \(String(describing: error), privacy: .public)")
            rtErrorMessage = "订阅信息加载失败，请稍后重试"
        }
        await rtRefreshEntitlement()
    }

    func rtRefreshEntitlement() async {
        var rtEntitled = false
        for await rtResult in Transaction.currentEntitlements {
            if case .verified(let rtTransaction) = rtResult,
               [Self.rtWeeklyID, Self.rtYearlyID].contains(rtTransaction.productID),
               rtTransaction.revocationDate == nil {
                rtEntitled = true
            }
        }
        rtIsPremium = rtEntitled
    }

    func rtPurchase(_ rtPlan: RTSubscriptionPlan) async {
        rtIsLoading = true
        rtErrorMessage = nil
        defer { rtIsLoading = false }
        do {
            let rtProduct: Product
            if let rtCached = rtProducts.first(where: { $0.id == rtPlan.rtProductID }) {
                rtProduct = rtCached
            } else {
                let rtFetched = try await Product.products(for: [rtPlan.rtProductID])
                guard let rtFirst = rtFetched.first else {
                    rtErrorMessage = "该订阅方案暂不可用"
                    return
                }
                rtProduct = rtFirst
            }
            let rtResult = try await rtProduct.purchase()
            rtStoreLogger.info("purchase result: \(String(describing: rtResult), privacy: .public)")
            switch rtResult {
            case .success(let rtVerification):
                if case .verified(let rtTransaction) = rtVerification {
                    rtIsPremium = true
                    await rtTransaction.finish()
                    await rtRefreshEntitlement()
                    rtPurchaseSucceeded = rtIsPremium
                } else {
                    rtErrorMessage = "购买校验失败，请稍后重试"
                }
            case .userCancelled:
                rtStoreLogger.info("purchase cancelled")
            case .pending:
                rtErrorMessage = "购买正在等待确认"
            @unknown default:
                break
            }
        } catch {
            rtStoreLogger.error("purchase failed: \(String(describing: error), privacy: .public)")
            rtErrorMessage = "购买失败：\(error.localizedDescription)"
        }
    }

    func rtRestore() async {
        rtIsLoading = true
        rtErrorMessage = nil
        defer { rtIsLoading = false }
        do {
            try await AppStore.sync()
            await rtRefreshEntitlement()
            if rtIsPremium {
                rtPurchaseSucceeded = true
            } else {
                rtErrorMessage = "未找到可恢复的有效订阅"
            }
        } catch {
            rtErrorMessage = "恢复购买失败：\(error.localizedDescription)"
        }
    }

    private func rtHandle(transactionResult: VerificationResult<Transaction>) async {
        guard case .verified(let rtTransaction) = transactionResult else { return }
        await rtTransaction.finish()
        await rtRefreshEntitlement()
        if rtIsPremium { rtPurchaseSucceeded = true }
    }
}
