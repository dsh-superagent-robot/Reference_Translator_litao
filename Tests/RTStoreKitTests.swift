import XCTest
import StoreKit
import StoreKitTest
@testable import Reference_Translator_litao

final class RTStoreKitTests: XCTestCase {
    @MainActor
    func testStoreKitPurchaseAndContinuationRunsOnce() async throws {
        let rtSession = try SKTestSession(configurationFileNamed: "Products")
        rtSession.resetToDefaultState()
        rtSession.clearTransactions()
        rtSession.disableDialogs = true
        let rtDefaults = UserDefaults(suiteName: "RTStoreKitTests-\(UUID().uuidString)")!
        let rtEnvironment = RTAppEnvironment(
            rtFeature: RTFeature(rtRepository: RTFileStorage(rtURL: FileManager.default.temporaryDirectory.appendingPathComponent("rt-storekit-\(UUID().uuidString).json"))),
            rtPreferences: RTPreferencesStore(rtDefaults: rtDefaults)
        )
        var rtActionCount = 0
        rtEnvironment.rtRequestPremium { rtActionCount += 1 }
        XCTAssertNotNil(rtEnvironment.rtFullScreen)
        let rtTransaction = try await rtSession.buyProduct(identifier: RTStoreManager.rtWeeklyID)
        XCTAssertEqual(rtTransaction.productID, RTStoreManager.rtWeeklyID)
        for _ in 0..<20 {
            await rtEnvironment.rtStore.rtRefreshEntitlement()
            if rtEnvironment.rtStore.rtIsPremium { break }
            try await Task.sleep(nanoseconds: 200_000_000)
        }
        XCTAssertTrue(rtEnvironment.rtStore.rtIsPremium)
        rtEnvironment.rtUnlockSucceeded()
        try await Task.sleep(nanoseconds: 1_200_000_000)
        XCTAssertEqual(rtActionCount, 1)
        rtEnvironment.rtUnlockSucceeded()
        try await Task.sleep(nanoseconds: 500_000_000)
        XCTAssertEqual(rtActionCount, 1)
        rtSession.clearTransactions()
    }

    @MainActor
    func testStoreKitClosePaywallDoesNotContinue() async throws {
        let rtSession = try SKTestSession(configurationFileNamed: "Products")
        rtSession.resetToDefaultState()
        rtSession.clearTransactions()
        let rtEnvironment = RTAppEnvironment(
            rtFeature: RTFeature(rtRepository: RTFileStorage(rtURL: FileManager.default.temporaryDirectory.appendingPathComponent("rt-storekit-\(UUID().uuidString).json"))),
            rtPreferences: RTPreferencesStore(rtDefaults: UserDefaults(suiteName: "RTStoreKitTests-\(UUID().uuidString)")!)
        )
        var rtActionCount = 0
        rtEnvironment.rtRequestPremium { rtActionCount += 1 }
        rtEnvironment.rtClosePaywall()
        try await Task.sleep(nanoseconds: 600_000_000)
        XCTAssertEqual(rtActionCount, 0)
    }

    @MainActor
    func testStoreKitTransactionFailureDoesNotUnlock() async throws {
        let rtSession = try SKTestSession(configurationFileNamed: "Products")
        rtSession.resetToDefaultState()
        rtSession.clearTransactions()
        rtSession.disableDialogs = true
        try await rtSession.setSimulatedError(SKTestFailures.Purchase.generic(.unknown), forAPI: .purchase)
        let rtProducts = try await Product.products(for: [RTStoreManager.rtWeeklyID])
        guard let rtProduct = rtProducts.first else {
            XCTFail("未加载到订阅商品")
            return
        }
        do {
            _ = try await rtProduct.purchase()
            XCTFail("模拟失败交易不应成功")
        } catch {
            // 预期失败。
        }
        try await rtSession.setSimulatedError(nil, forAPI: .purchase)
        let rtDefaults = UserDefaults(suiteName: "RTStoreKitTests-\(UUID().uuidString)")!
        let rtEnvironment = RTAppEnvironment(
            rtFeature: RTFeature(rtRepository: RTFileStorage(rtURL: FileManager.default.temporaryDirectory.appendingPathComponent("rt-storekit-\(UUID().uuidString).json"))),
            rtPreferences: RTPreferencesStore(rtDefaults: rtDefaults)
        )
        await rtEnvironment.rtStore.rtRefreshEntitlement()
        XCTAssertFalse(rtEnvironment.rtStore.rtIsPremium)
        var rtActionCount = 0
        rtEnvironment.rtRequestPremium { rtActionCount += 1 }
        rtEnvironment.rtUnlockSucceeded()
        try await Task.sleep(nanoseconds: 600_000_000)
        XCTAssertEqual(rtActionCount, 0)
        rtSession.clearTransactions()
    }

    @MainActor
    func testEntitlementRestoredFromStoreKitAfterRelaunch() async throws {
        let rtSession = try SKTestSession(configurationFileNamed: "Products")
        rtSession.resetToDefaultState()
        rtSession.clearTransactions()
        rtSession.disableDialogs = true
        _ = try await rtSession.buyProduct(identifier: RTStoreManager.rtYearlyID)
        let rtEnvironment = RTAppEnvironment(
            rtFeature: RTFeature(rtRepository: RTFileStorage(rtURL: FileManager.default.temporaryDirectory.appendingPathComponent("rt-storekit-\(UUID().uuidString).json"))),
            rtPreferences: RTPreferencesStore(rtDefaults: UserDefaults(suiteName: "RTStoreKitTests-\(UUID().uuidString)")!)
        )
        for _ in 0..<20 {
            await rtEnvironment.rtStore.rtRefreshEntitlement()
            if rtEnvironment.rtStore.rtIsPremium { break }
            try await Task.sleep(nanoseconds: 200_000_000)
        }
        XCTAssertTrue(rtEnvironment.rtStore.rtIsPremium)
        rtSession.clearTransactions()
    }
}
