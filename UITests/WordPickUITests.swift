import XCTest

/// 应用外壳 UI 测试：三 Tab 齐全、生词本空态、拾词两个入口按钮。
final class WordPickUITests: XCTestCase {

    /// CI 模拟器负载较高，固定短等待容易误报，统一用较长超时。
    private let uiTimeout: TimeInterval = 30

    @MainActor
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launch()
        return app
    }

    // T01 — 三个 Tab 齐全，且启动默认停在「拾词」。
    @MainActor
    func testT01ThreeTabsExist() {
        let app = launch()
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: uiTimeout))

        XCTAssertTrue(tabBar.buttons["拾词"].exists)
        XCTAssertTrue(tabBar.buttons["生词本"].exists)
        XCTAssertTrue(tabBar.buttons["复习"].exists)
        XCTAssertTrue(tabBar.buttons["拾词"].isSelected)
    }

    // T02 — 生词本为空时显示空态。
    @MainActor
    func testT02WordBookEmptyStateVisible() {
        let app = launch()
        let tabBar = app.tabBars.firstMatch
        XCTAssertTrue(tabBar.waitForExistence(timeout: uiTimeout))

        tabBar.buttons["生词本"].tap()
        XCTAssertTrue(app.staticTexts["生词本为空"].waitForExistence(timeout: uiTimeout))
    }

    // T03 — 拾词 Tab 提供「拍照识别」与「相册导入」两个入口。
    @MainActor
    func testT03HomeShowsTwoCaptureEntries() {
        let app = launch()
        XCTAssertTrue(app.buttons["captureButton"].waitForExistence(timeout: uiTimeout))
        XCTAssertTrue(app.buttons["importButton"].exists)
    }

    // T04 — 以 --uitest-seed-image 注入样本图，识别完成后词框 overlay 出现。
    // 两段式：先等结果页摘要（管线跑完），再断言词框（overlay 元素是否暴露），便于区分两类故障。
    @MainActor
    func testT04SeededImageShowsWordBoxes() {
        let bundle = Bundle(for: WordPickUITests.self)
        guard let seedPath = bundle.path(forResource: "page-01", ofType: "png") else {
            XCTFail("sample image page-01.png missing from UITests bundle")
            return
        }

        let app = XCUIApplication()
        app.launchArguments = ["--uitest-seed-image", seedPath]
        app.launch()

        // 第一段：识别完成才会出现摘要。冷模拟器首次加载 Vision/CoreML 可能很慢，给足 120 秒。
        let summary = app.staticTexts["recognitionSummary"]
        guard summary.waitForExistence(timeout: 120) else {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "t04-recognition-timeout"
            attachment.lifetime = .keepAlways
            add(attachment)
            XCTFail("识别未完成。UI 树：\(app.debugDescription)")
            return
        }

        // 第二段：摘要已出现，说明管线跑完；分别诊断「OCR 无词元」与「overlay 元素未暴露」。
        let summaryLabel = summary.label
        let overlayCount = app.staticTexts["overlayWordCount"]
        XCTAssertTrue(overlayCount.waitForExistence(timeout: 5))
        let overlayLabel = overlayCount.label

        if overlayLabel.hasSuffix("0 个") {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "t04-empty-overlay"
            attachment.lifetime = .keepAlways
            add(attachment)
            XCTFail("OCR 未产出词元。summary=\(summaryLabel)")
            return
        }

        let firstBox = app.descendants(matching: .any).matching(identifier: "wordBox_0").firstMatch
        guard firstBox.waitForExistence(timeout: 5) else {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "t04-wordbox-missing"
            attachment.lifetime = .keepAlways
            add(attachment)
            XCTFail("词框元素未暴露。summary=\(summaryLabel)，overlay=\(overlayLabel)")
            return
        }

        let secondBox = app.descendants(matching: .any).matching(identifier: "wordBox_1").firstMatch
        XCTAssertTrue(secondBox.exists)
    }

    // T05 — 标注管线接入后结果页展示「生词 N 个」统计；N 随 OCR 结果与词表命中动态变化，
    // 因此只做格式匹配（非负整数），不断言固定数值或 band 颜色。
    @MainActor
    func testT05SeededImageShowsNewWordSummary() {
        let bundle = Bundle(for: WordPickUITests.self)
        guard let seedPath = bundle.path(forResource: "page-01", ofType: "png") else {
            XCTFail("sample image page-01.png missing from UITests bundle")
            return
        }

        let app = XCUIApplication()
        app.launchArguments = ["--uitest-seed-image", seedPath]
        app.launch()

        // 识别完成才会出现摘要；冷模拟器首次加载 Vision/CoreML 可能很慢，给足 120 秒。
        let recognitionSummary = app.staticTexts["recognitionSummary"]
        guard recognitionSummary.waitForExistence(timeout: 120) else {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "t05-recognition-timeout"
            attachment.lifetime = .keepAlways
            add(attachment)
            XCTFail("识别未完成。UI 树：\(app.debugDescription)")
            return
        }

        let summary = app.staticTexts["newWordSummary"]
        guard summary.waitForExistence(timeout: 10) else {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "t05-new-word-summary-missing"
            attachment.lifetime = .keepAlways
            add(attachment)
            XCTFail("标注统计未出现。UI 树：\(app.debugDescription)")
            return
        }

        let label = summary.label
        let regex = try! NSRegularExpression(pattern: "^生词 (\\d+) 个$")
        let range = NSRange(label.startIndex..., in: label)
        XCTAssertNotNil(regex.firstMatch(in: label, range: range), "newWordSummary label 不符合格式：\(label)")

        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "t05-vocab-marking"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    // T06 — 点词选句 → 「讲解这句」→ 讲解卡片。CI 未配置 key，因此固定走离线降级路径；
    // 不断言难词条数与任何模型文本，只验证卡片与来源标签。
    @MainActor
    func testT06SeededImageExplainsSentenceOffline() {
        let bundle = Bundle(for: WordPickUITests.self)
        guard let seedPath = bundle.path(forResource: "page-01", ofType: "png") else {
            XCTFail("sample image page-01.png missing from UITests bundle")
            return
        }

        let app = XCUIApplication()
        app.launchArguments = ["--uitest-seed-image", seedPath]
        app.launch()

        let summary = app.staticTexts["recognitionSummary"]
        guard summary.waitForExistence(timeout: 120) else {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "t06-recognition-timeout"
            attachment.lifetime = .keepAlways
            add(attachment)
            XCTFail("识别未完成。UI 树：\(app.debugDescription)")
            return
        }

        let firstBox = app.descendants(matching: .any).matching(identifier: "wordBox_0").firstMatch
        guard firstBox.waitForExistence(timeout: 10) else {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "t06-wordbox-missing"
            attachment.lifetime = .keepAlways
            add(attachment)
            XCTFail("词框元素未暴露。UI 树：\(app.debugDescription)")
            return
        }
        firstBox.tap()

        let explainButton = app.buttons["explainButton"]
        guard explainButton.waitForExistence(timeout: 10) else {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "t06-explain-button-missing"
            attachment.lifetime = .keepAlways
            add(attachment)
            XCTFail("选句后未出现讲解按钮。UI 树：\(app.debugDescription)")
            return
        }
        explainButton.tap()

        let card = app.staticTexts["explanationCard"]
        guard card.waitForExistence(timeout: 30) else {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "t06-explanation-card-missing"
            attachment.lifetime = .keepAlways
            add(attachment)
            XCTFail("讲解卡片未出现。UI 树：\(app.debugDescription)")
            return
        }

        let source = app.staticTexts["explanationSource"]
        XCTAssertTrue(source.waitForExistence(timeout: 5))
        XCTAssertEqual(source.label, "离线降级")

        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "t06-ai-tutor"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    // T07 — 生词本列表：预置 3 个词后断言三行与 band 徽标，点发音不阻塞。
    // 不断言音频输出，也不依赖网络。
    @MainActor
    func testT07SeededWordBookListsWords() {
        let app = XCUIApplication()
        app.launchArguments = ["--uitest-seed-wordbook"]
        app.launch()

        let wordBookTab = app.tabBars.buttons["生词本"]
        guard wordBookTab.waitForExistence(timeout: 60) else {
            attachScreenshot(named: "t07-tabbar-missing", of: app)
            XCTFail("Tab 栏未出现。UI 树：\(app.debugDescription)")
            return
        }
        wordBookTab.tap()

        let firstRow = app.staticTexts["wordRow_abandon"]
        guard firstRow.waitForExistence(timeout: 30) else {
            attachScreenshot(named: "t07-wordbook-empty", of: app)
            XCTFail("生词本列表未出现预置词。UI 树：\(app.debugDescription)")
            return
        }

        XCTAssertTrue(app.staticTexts["wordRow_inconsequence"].exists)
        XCTAssertTrue(app.staticTexts["wordRow_nite"].exists)
        XCTAssertTrue(app.staticTexts["bandBadge_abandon"].exists)

        // 点发音只验证流程不阻塞，不断言声音。
        let speakButton = app.buttons["speakButton_abandon"]
        if speakButton.exists {
            speakButton.tap()
        }
        XCTAssertTrue(firstRow.exists)

        attachScreenshot(named: "t07-wordbook", of: app)
    }

    // T08 — 复习流程：开始复习 → 正面 → 翻面 → 自评模糊 → 断言推进到下一张。
    // 不断言调度间隔数值与音频。
    @MainActor
    func testT08ReviewSessionAdvances() {
        let app = XCUIApplication()
        app.launchArguments = ["--uitest-seed-wordbook"]
        app.launch()

        // 先在生词本 Tab 确认预置数据已落库，避免复习页读到空仓库的竞态。
        let wordBookTab = app.tabBars.buttons["生词本"]
        guard wordBookTab.waitForExistence(timeout: 60) else {
            attachScreenshot(named: "t08-tabbar-missing", of: app)
            XCTFail("Tab 栏未出现。UI 树：\(app.debugDescription)")
            return
        }
        wordBookTab.tap()
        guard app.staticTexts["wordRow_abandon"].waitForExistence(timeout: 30) else {
            attachScreenshot(named: "t08-seed-missing", of: app)
            XCTFail("预置词未加载。UI 树：\(app.debugDescription)")
            return
        }

        app.tabBars.buttons["复习"].tap()

        let startButton = app.buttons["startReviewButton"]
        guard startButton.waitForExistence(timeout: 30) else {
            attachScreenshot(named: "t08-start-missing", of: app)
            XCTFail("开始复习按钮未出现。UI 树：\(app.debugDescription)")
            return
        }
        XCTAssertTrue(startButton.isEnabled, "预置词应已到期，开始复习应可用")
        startButton.tap()

        let front = app.staticTexts["reviewCardFront"]
        guard front.waitForExistence(timeout: 20) else {
            attachScreenshot(named: "t08-front-missing", of: app)
            XCTFail("复习卡片正面未出现。UI 树：\(app.debugDescription)")
            return
        }
        let firstLemma = front.label

        let revealButton = app.buttons["revealButton"]
        guard revealButton.waitForExistence(timeout: 10) else {
            attachScreenshot(named: "t08-reveal-missing", of: app)
            XCTFail("翻面按钮未出现。UI 树：\(app.debugDescription)")
            return
        }
        revealButton.tap()

        guard app.staticTexts["reviewCardBack"].waitForExistence(timeout: 10) else {
            attachScreenshot(named: "t08-back-missing", of: app)
            XCTFail("翻面后未显示释义面。UI 树：\(app.debugDescription)")
            return
        }

        let fuzzyButton = app.buttons["rateFuzzyButton"]
        guard fuzzyButton.waitForExistence(timeout: 10) else {
            attachScreenshot(named: "t08-rate-missing", of: app)
            XCTFail("自评按钮未出现。UI 树：\(app.debugDescription)")
            return
        }
        fuzzyButton.tap()

        // 推进判定：正面换成下一个词，或队列结束显示统计。
        let advanced = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == true AND label != %@", firstLemma),
            object: app.staticTexts["reviewCardFront"]
        )
        let summary = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == true"),
            object: app.staticTexts["reviewSummary"]
        )
        let result = XCTWaiter().wait(for: [advanced, summary], timeout: 15, enforceOrder: false)
        XCTAssertEqual(result, .completed, "自评后未推进到下一张卡片。UI 树：\(app.debugDescription)")

        attachScreenshot(named: "t08-review-session", of: app)
    }

    @MainActor
    private func attachScreenshot(named name: String, of app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    // 截图采集：供 CI 导出 ui-screenshots artifact 做人工界面验收。
    @MainActor
    func testCaptureScreenshotsForReview() {
        let app = launch()
        XCTAssertTrue(app.buttons["captureButton"].waitForExistence(timeout: uiTimeout))
        attachScreenshot("01-home", app)

        app.tabBars.buttons["生词本"].tap()
        XCTAssertTrue(app.staticTexts["生词本为空"].waitForExistence(timeout: uiTimeout))
        attachScreenshot("02-wordbook-empty", app)

        app.tabBars.buttons["复习"].tap()
        XCTAssertTrue(app.buttons["startReviewButton"].waitForExistence(timeout: uiTimeout))
        attachScreenshot("03-review", app)
    }

    @MainActor
    private func attachScreenshot(_ name: String, _ app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
