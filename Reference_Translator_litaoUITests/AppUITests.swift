import XCTest

final class AppUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-hasCompletedOnboarding", "YES",
                               "-sourceLanguageCode", "en",
                               "-targetLanguageCode", "zh-Hans",
                               "-hasSeenConversationModePicker", "NO",
                               "-AirVoiceTrasnlation.feedbackAppeared", "YES",
                               "-uiTestResetNews", "YES",
                               "-uiTestResetQuota", "YES"] + extra
        app.launch()
        return app
    }

    private func screenshot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func openMenu(_ app: XCUIApplication, _ item: String) {
        goHome(app)
        let menu = app.buttons["打开菜单"]
        XCTAssertTrue(menu.waitForExistence(timeout: 8), "菜单按钮不存在")
        menu.tap()
        let entry = app.buttons["menu.\(item)"]
        XCTAssertTrue(entry.waitForExistence(timeout: 5), "侧边栏条目 \(item) 不存在")
        entry.tap()
    }

    private func goHome(_ app: XCUIApplication) {
        for _ in 0..<4 {
            if app.buttons["关闭菜单"].exists { app.buttons["关闭菜单"].tap() }
            if app.buttons["打开菜单"].waitForExistence(timeout: 1) { return }
            let back = app.buttons["返回"].firstMatch
            if back.exists && back.isHittable { back.tap(); continue }
            let close = app.buttons["关闭"].firstMatch
            if close.exists && close.isHittable { close.tap(); continue }
            let cancel = app.buttons["取消"].firstMatch
            if cancel.exists && cancel.isHittable { cancel.tap(); continue }
            break
        }
    }

    func testHomeTranslationAndHistory() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["翻译软件"].firstMatch.waitForExistence(timeout: 15), "首页未出现")

        let input = app.textFields["home.input"]
        XCTAssertTrue(input.waitForExistence(timeout: 6), "首页输入框不存在")
        input.tap()
        input.typeText("Hello")

        let translate = app.buttons["翻译"].firstMatch
        XCTAssertTrue(translate.waitForExistence(timeout: 4), "翻译按钮不存在")
        translate.tap()

        XCTAssertTrue(app.staticTexts["你好"].firstMatch.waitForExistence(timeout: 12), "未得到离线译文")
        screenshot(app, "01-首页翻译结果")

        openMenu(app, "历史记录")
        XCTAssertTrue(app.staticTexts["历史与收藏"].firstMatch.waitForExistence(timeout: 8), "历史页未打开")
        XCTAssertGreaterThan(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Hello")).count, 0)
        screenshot(app, "02-历史记录")

        openMenu(app, "设置")
        XCTAssertTrue(app.staticTexts["设置"].firstMatch.waitForExistence(timeout: 8), "设置页未打开")
        XCTAssertTrue(app.staticTexts["翻译语言"].firstMatch.exists)
        XCTAssertTrue(app.staticTexts["AI 设置"].firstMatch.exists)
        screenshot(app, "03-设置")
    }

    func testMembershipPaywallIsFullScreenAndClosable() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["翻译软件"].firstMatch.waitForExistence(timeout: 15))
        openMenu(app, "会员中心")
        XCTAssertTrue(app.staticTexts["会员中心"].firstMatch.waitForExistence(timeout: 8))
        let subscribe = app.buttons["查看订阅方案"].firstMatch
        XCTAssertTrue(subscribe.waitForExistence(timeout: 6))
        subscribe.tap()

        XCTAssertTrue(app.staticTexts["开始 3 天免费试用"].firstMatch.waitForExistence(timeout: 8), "订阅页未全屏展示")
        screenshot(app, "04-会员订阅页")

        let close = app.buttons["关闭"].firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 5), "订阅页缺少关闭入口")
        close.tap()
        XCTAssertTrue(subscribe.waitForExistence(timeout: 6), "关闭订阅页后未回到会员中心")
    }

    func testOnboardingHasTwoPagesAndCompletes() {
        let app = XCUIApplication()
        app.launchArguments = ["-hasCompletedOnboarding", "NO",
                               "-sourceLanguageCode", "en",
                               "-targetLanguageCode", "zh-Hans",
                               "-hasSeenConversationModePicker", "NO",
                               "-AirVoiceTrasnlation.feedbackAppeared", "YES"]
        app.launch()
        XCTAssertTrue(app.staticTexts["把世界，说给你听"].firstMatch.waitForExistence(timeout: 15), "引导页未出现")
        screenshot(app, "05-引导页")

        let start = app.buttons["开始体验"].firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 6))
        start.tap()

        XCTAssertTrue(app.staticTexts["欢迎使用翻译软件"].firstMatch.waitForExistence(timeout: 8), "引导流程内的订阅页未出现")
        screenshot(app, "06-引导内订阅页")

        let close = app.buttons["关闭"].firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 6), "订阅页缺少关闭入口")
        close.tap()

        XCTAssertTrue(app.staticTexts["翻译软件"].firstMatch.waitForExistence(timeout: 10), "完成引导后未进入首页")
    }

    func testFeatureScreensRender() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["翻译软件"].firstMatch.waitForExistence(timeout: 15))

        openMenu(app, "AI 对话")
        XCTAssertTrue(app.staticTexts["我能帮你什么？"].firstMatch.waitForExistence(timeout: 8), "聊天空态未出现")
        screenshot(app, "07-AI 对话")

        let chatInput = app.textFields["chat.input"]
        XCTAssertTrue(chatInput.waitForExistence(timeout: 6))
        chatInput.tap()
        chatInput.typeText("你好")
        app.buttons["发送"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "AI 生成内容可能不准确")).firstMatch.waitForExistence(timeout: 12), "聊天回答未生成")
        screenshot(app, "08-AI 对话回答")

        openMenu(app, "相机翻译")
        XCTAssertTrue(app.staticTexts["相机预览"].firstMatch.waitForExistence(timeout: 8) ||
                      app.staticTexts["相机不可用"].firstMatch.waitForExistence(timeout: 8), "相机页未出现")
        screenshot(app, "09-相机页")

        openMenu(app, "AR 实时翻译")
        XCTAssertTrue(app.staticTexts["文本"].firstMatch.waitForExistence(timeout: 8), "AR 页未出现")
        screenshot(app, "10-AR 页")

        openMenu(app, "语音与对话")
        XCTAssertTrue(app.staticTexts["选择对话模式"].firstMatch.waitForExistence(timeout: 8), "对话模式弹层未出现")
        app.staticTexts["手动模式"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["开始一段对话"].firstMatch.waitForExistence(timeout: 8), "对话页未出现")
        screenshot(app, "11-对话翻译")

        openMenu(app, "新闻阅读")
        XCTAssertTrue(app.staticTexts["还没有选择频道"].firstMatch.waitForExistence(timeout: 8), "新闻空态未出现")
        screenshot(app, "12-新闻空态")
        app.buttons["选择频道"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["新闻频道"].firstMatch.waitForExistence(timeout: 8), "频道页未出现")
        let channel = app.buttons["channel.al-jazeera-english"].firstMatch
        XCTAssertTrue(channel.waitForExistence(timeout: 6))
        channel.tap()
        app.buttons["完成"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["博物馆用多语言导览让文物「开口说话」"].firstMatch.waitForExistence(timeout: 10), "新闻列表未加载")
        screenshot(app, "13-新闻列表")
    }
}
