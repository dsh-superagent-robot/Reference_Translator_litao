import XCTest
import StoreKitTest

final class RTUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @discardableResult
    private func rtLaunch(rtSkipOnboarding: Bool = true, rtReset: Bool = true) -> XCUIApplication {
        let rtApp = XCUIApplication()
        if rtSkipOnboarding {
            rtApp.launchEnvironment["RT_UI_TEST"] = "1"
        }
        if rtReset {
            rtApp.launchEnvironment["RT_UI_TEST_RESET"] = "1"
        }
        rtApp.launch()
        return rtApp
    }

    func testHomeRendersAndFeatureRoutes() {
        let rtApp = rtLaunch()
        XCTAssertTrue(rtApp.staticTexts["翻译软件"].firstMatch.waitForExistence(timeout: 15))
        XCTAssertTrue(rtApp.buttons["home.text"].exists)
        XCTAssertTrue(rtApp.buttons["home.camera"].exists)
        XCTAssertTrue(rtApp.buttons["home.chat"].exists)
        XCTAssertTrue(rtApp.buttons["home.conversation"].exists)

        rtApp.buttons["home.text"].tap()
        XCTAssertTrue(rtApp.navigationBars["文本翻译"].waitForExistence(timeout: 8))
        XCTAssertTrue(rtApp.buttons["translate.submit"].exists)
        XCTAssertTrue(rtApp.navigationBars.buttons.element(boundBy: 0).exists)
        rtApp.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(rtApp.buttons["home.text"].waitForExistence(timeout: 8))

        rtApp.buttons["home.chat"].tap()
        XCTAssertTrue(rtApp.staticTexts["有什么可以帮您的？"].waitForExistence(timeout: 8))
        rtApp.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(rtApp.buttons["home.text"].waitForExistence(timeout: 8))

        rtApp.buttons["home.conversation"].tap()
        XCTAssertTrue(rtApp.navigationBars["对话翻译"].waitForExistence(timeout: 8))
    }

    func testARShowsCapabilityStateOnSimulator() {
        let rtApp = rtLaunch()
        XCTAssertTrue(rtApp.buttons["home.ar"].waitForExistence(timeout: 15))
        rtApp.buttons["home.ar"].tap()
        XCTAssertTrue(rtApp.staticTexts["当前设备不支持 AR 相机"].waitForExistence(timeout: 8))
        XCTAssertTrue(rtApp.buttons["返回拍照"].isHittable)
        rtApp.buttons["返回拍照"].tap()
        XCTAssertTrue(rtApp.buttons["home.ar"].waitForExistence(timeout: 8))
    }

    func testTextTranslationAgainstLiveService() {
        let rtApp = rtLaunch()
        XCTAssertTrue(rtApp.buttons["home.text"].waitForExistence(timeout: 15))
        rtApp.buttons["home.text"].tap()
        let rtInput = rtApp.textViews["translate.input"]
        XCTAssertTrue(rtInput.waitForExistence(timeout: 8))
        rtInput.tap()
        rtInput.typeText("Hello, how are you?")
        rtApp.buttons["translate.submit"].tap()
        let rtResult = rtApp.staticTexts["translate.result"]
        XCTAssertTrue(rtResult.waitForExistence(timeout: 45), "在线翻译结果未返回")
        XCTAssertFalse(rtResult.label.isEmpty)
        print("RT_TRANSLATION_RESULT=\(rtResult.label)")
    }

    func testSettingsAndPaywallSingleScreen() {
        let rtApp = rtLaunch()
        XCTAssertTrue(rtApp.buttons["home.settings"].waitForExistence(timeout: 15))
        rtApp.buttons["home.settings"].tap()
        XCTAssertTrue(rtApp.navigationBars["设置"].waitForExistence(timeout: 8))
        rtApp.buttons["settings.membership"].tap()
        XCTAssertTrue(rtApp.staticTexts["解锁全部翻译能力"].waitForExistence(timeout: 8))
        let rtCTA = rtApp.buttons["paywall.cta"]
        let rtRestore = rtApp.buttons["paywall.restore"]
        let rtClose = rtApp.buttons["paywall.close"]
        XCTAssertTrue(rtCTA.isHittable)
        XCTAssertTrue(rtRestore.isHittable)
        XCTAssertTrue(rtClose.isHittable)
        let rtWindow = rtApp.windows.firstMatch.frame
        XCTAssertLessThanOrEqual(rtCTA.frame.maxY, rtWindow.maxY - 4)
        XCTAssertGreaterThanOrEqual(rtClose.frame.minY, rtWindow.minY + 20)
        rtClose.tap()
        XCTAssertTrue(rtApp.navigationBars["设置"].waitForExistence(timeout: 8))
        XCTAssertTrue(rtApp.buttons["settings.membership"].exists)
    }

    func testHistoryEmptyStateAndFavoritesSwitch() {
        let rtApp = rtLaunch()
        XCTAssertTrue(rtApp.buttons["home.history"].waitForExistence(timeout: 15))
        rtApp.buttons["home.history"].tap()
        XCTAssertTrue(rtApp.navigationBars["历史"].waitForExistence(timeout: 8))
        XCTAssertTrue(rtApp.staticTexts["创建第一条翻译后会出现在这里"].waitForExistence(timeout: 8))
        rtApp.buttons["收藏"].firstMatch.tap()
        XCTAssertTrue(rtApp.staticTexts["收藏的翻译会出现在这里"].waitForExistence(timeout: 8))
    }

    func testOnboardingThreePagesAndPaywall() {
        let rtApp = rtLaunch(rtSkipOnboarding: false)
        XCTAssertTrue(rtApp.buttons["onboarding.continue"].waitForExistence(timeout: 15))
        XCTAssertTrue(rtApp.staticTexts["一句话，翻遍世界"].exists)
        rtApp.buttons["onboarding.continue"].tap()
        XCTAssertTrue(rtApp.staticTexts["拍下来，说出来"].waitForExistence(timeout: 8))
        rtApp.buttons["onboarding.continue"].tap()
        XCTAssertTrue(rtApp.staticTexts["解锁全部翻译能力"].waitForExistence(timeout: 8))
        XCTAssertTrue(rtApp.buttons["paywall.cta"].isHittable)
        rtApp.buttons["paywall.close"].tap()
        XCTAssertTrue(rtApp.staticTexts["翻译软件"].firstMatch.waitForExistence(timeout: 10))
    }

    func testChatStreamsAssistantReply() {
        let rtApp = rtLaunch()
        XCTAssertTrue(rtApp.buttons["home.chat"].waitForExistence(timeout: 15))
        rtApp.buttons["home.chat"].tap()
        let rtInput = rtApp.textFields["chat.input"]
        XCTAssertTrue(rtInput.waitForExistence(timeout: 8))
        rtInput.tap()
        rtInput.typeText("用一句话解释什么是翻译")
        rtApp.buttons["chat.send"].tap()
        let rtAssistant = rtApp.staticTexts["chat.assistant"].firstMatch
        XCTAssertTrue(rtAssistant.waitForExistence(timeout: 60))
        print("RT_CHAT_ASSISTANT=\(rtAssistant.label)")
        XCTAssertFalse(rtAssistant.label.isEmpty)
    }

    func testDeepLinkRoutesAndUnsupportedLink() throws {
        let rtApp = rtLaunch()
        XCTAssertTrue(rtApp.buttons["home.text"].waitForExistence(timeout: 15))
        if #available(iOS 16.4, *) {
            rtApp.open(URL(string: "translatelitao://translate")!)
            XCTAssertTrue(rtApp.navigationBars["文本翻译"].waitForExistence(timeout: 8))
            rtApp.open(URL(string: "translatelitao://favorites")!)
            XCTAssertTrue(rtApp.navigationBars["收藏"].waitForExistence(timeout: 8))
            rtApp.open(URL(string: "translatelitao://not-supported")!)
            XCTAssertTrue(rtApp.staticTexts["该链接暂不支持"].waitForExistence(timeout: 6))
        } else {
            throw XCTSkip("openURL requires iOS 16.4")
        }
    }

    @MainActor
    func testPremiumModelGateCloseDoesNotContinue() throws {
        let rtSession = try SKTestSession(configurationFileNamed: "Products")
        rtSession.resetToDefaultState()
        rtSession.clearTransactions()
        let rtApp = XCUIApplication()
        rtApp.launchEnvironment["RT_UI_TEST"] = "1"
        rtApp.launchEnvironment["RT_UI_TEST_RESET"] = "1"
        rtApp.launchArguments += ["-RTVerifyRoute", "models"]
        rtApp.launch()
        XCTAssertTrue(rtApp.navigationBars["翻译模型"].waitForExistence(timeout: 15))
        let rtModel = rtApp.buttons["model.rtDeepSeek"]
        XCTAssertTrue(rtModel.waitForExistence(timeout: 8))
        rtModel.tap()
        XCTAssertTrue(rtApp.staticTexts["解锁全部翻译能力"].waitForExistence(timeout: 8))
        rtApp.buttons["paywall.close"].tap()
        XCTAssertTrue(rtApp.navigationBars["翻译模型"].waitForExistence(timeout: 8))
        XCTAssertEqual(rtApp.buttons["model.rtVolcano"].value as? String, "已选择")
        XCTAssertEqual(rtApp.buttons["model.rtDeepSeek"].value as? String, "未选择")
    }

    func testChatImageQuestionUploadsAndAnswers() {
        let rtApp = XCUIApplication()
        rtApp.launchEnvironment["RT_UI_TEST"] = "1"
        rtApp.launchEnvironment["RT_UI_TEST_RESET"] = "1"
        rtApp.launchArguments += ["-RTVerifyRoute", "chat", "-RTVerifyChatImage", "-RTVerifyChatImageSend"]
        rtApp.launch()
        let rtAssistant = rtApp.staticTexts["chat.assistant"].firstMatch
        XCTAssertTrue(rtAssistant.waitForExistence(timeout: 90))
        XCTAssertFalse(rtAssistant.label.isEmpty)
        XCTAssertTrue(rtAssistant.label.contains("图") || rtAssistant.label.contains("翻译") || rtAssistant.label.contains("蓝色"))
        print("RT_CHAT_IMAGE_ANSWER=\(rtAssistant.label)")
    }

    func testAppIconSwitchAndRestore() throws {
        let rtApp = rtLaunch()
        rtApp.buttons["home.settings"].tap()
        XCTAssertTrue(rtApp.navigationBars["设置"].waitForExistence(timeout: 8))
        rtApp.swipeUp()
        let rtRow = rtApp.buttons["settings.appicon"]
        XCTAssertTrue(rtRow.waitForExistence(timeout: 8))
        rtRow.tap()
        XCTAssertTrue(rtApp.buttons["icon.blue"].waitForExistence(timeout: 8))
        rtApp.buttons["icon.blue"].tap()
        if rtApp.alerts.firstMatch.waitForExistence(timeout: 6) {
            rtApp.alerts.firstMatch.buttons.element(boundBy: 0).tap()
        }
        rtApp.swipeUp()
        rtApp.buttons["settings.appicon"].tap()
        XCTAssertTrue(rtApp.buttons["icon.blue"].waitForExistence(timeout: 8))
        XCTAssertEqual(rtApp.buttons["icon.blue"].value as? String, "已选择")
        rtApp.buttons["icon.default"].tap()
        if rtApp.alerts.firstMatch.waitForExistence(timeout: 6) {
            rtApp.alerts.firstMatch.buttons.element(boundBy: 0).tap()
        }
    }

    func testVoiceButtonStartStopDoesNotCrash() {
        let rtApp = rtLaunch()
        rtApp.buttons["home.text"].tap()
        XCTAssertTrue(rtApp.buttons["translate.mic"].waitForExistence(timeout: 8))
        let rtMonitor = addUIInterruptionMonitor(withDescription: "语音权限") { rtAlert in
            for rtLabel in ["好", "允许", "OK", "Allow"] {
                let rtButton = rtAlert.buttons[rtLabel]
                if rtButton.exists {
                    rtButton.tap()
                    return true
                }
            }
            return false
        }
        rtApp.buttons["translate.mic"].tap()
        rtApp.tap()
        sleep(4)
        XCTAssertEqual(rtApp.state, .runningForeground, "点击语音按钮后应用不应崩溃")
        if rtApp.buttons["translate.mic"].waitForExistence(timeout: 3) {
            rtApp.buttons["translate.mic"].tap()
            sleep(1)
        }
        XCTAssertEqual(rtApp.state, .runningForeground)
        removeUIInterruptionMonitor(rtMonitor)
    }
}