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

        // 推进判定：三词队列评一次后，正面必然换成下一个词。
        let advanced = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == true AND label != %@", firstLemma),
            object: app.staticTexts["reviewCardFront"]
        )
        let result = XCTWaiter().wait(for: [advanced], timeout: 15)
        XCTAssertEqual(result, .completed, "自评后未推进到下一张卡片。UI 树：\(app.debugDescription)")

        attachScreenshot(named: "t08-review-session", of: app)
    }

    // T09 — 端到端演示闭环：识别 → 选句 → 讲解（离线）→ 加入生词本 → 生词本可见 → 复习一轮。
    // 只用 `--uitest-seed-image`，不叠加 `--uitest-seed-wordbook`，生词本从空开始以保证断言无歧义。
    // 只断言 identifier 的先后出现，不断言 OCR 精确文本、难词数量、模型文本与调度数值。
    @MainActor
    func testT09EndToEndDemoWalkthrough() {
        let bundle = Bundle(for: WordPickUITests.self)
        guard let seedPath = bundle.path(forResource: "page-01", ofType: "png") else {
            XCTFail("sample image page-01.png missing from UITests bundle")
            return
        }

        let app = XCUIApplication()
        app.launchArguments = ["--uitest-seed-image", seedPath]
        app.launch()

        // 1. 识别完成
        let summary = app.staticTexts["recognitionSummary"]
        guard summary.waitForExistence(timeout: 120) else {
            fail("t09-recognition-timeout", "识别未完成", app)
            return
        }

        // 2. 选句 → 讲解（离线降级）
        let explainButton = app.buttons["explainButton"]
        guard selectSentenceAndWaitForExplainButton(app: app, explainButton: explainButton) else {
            fail("t09-explain-button-missing", "选句后未出现讲解按钮", app)
            return
        }
        explainButton.tap()

        let card = app.staticTexts["explanationCard"]
        guard card.waitForExistence(timeout: 30) else {
            fail("t09-explanation-card-missing", "讲解卡片未出现", app)
            return
        }
        let source = app.staticTexts["explanationSource"]
        XCTAssertTrue(source.waitForExistence(timeout: 5))
        XCTAssertEqual(source.label, "离线降级")

        // 3. 加入生词本：换几句直到有生词被写入（首句可能全是基础词）
        let addButton = app.buttons["addToWordBookButton"]
        guard addButton.waitForExistence(timeout: 10) else {
            fail("t09-add-button-missing", "加入生词本按钮未出现", app)
            return
        }
        var addedCount = 0
        for index in 0..<6 where addedCount == 0 {
            if index > 0 {
                // 换一句：回到顶部后点下一个词框
                scrollToTop(app: app)
                let box = app.descendants(matching: .any).matching(identifier: "wordBox_\(index)").firstMatch
                guard box.waitForExistence(timeout: 5), box.isHittable else { continue }
                box.tap()
                guard explainButton.waitForExistence(timeout: 5), explainButton.isHittable else { continue }
                explainButton.tap()
                guard card.waitForExistence(timeout: 30) else { continue }
            }
            scrollToHittable(addButton, in: app)
            guard addButton.isHittable else { continue }
            addButton.tap()
            let notice = app.staticTexts["addedCountNotice"]
            if notice.waitForExistence(timeout: 10) {
                addedCount = max(addedCount, Self.addedCount(from: notice.label))
            }
        }
        XCTAssertGreaterThan(addedCount, 0, "没有生词被加入，无法继续闭环断言。UI 树：\(app.debugDescription)")

        // 4. 生词本可见新词
        let wordBookTab = app.tabBars.buttons["生词本"]
        guard wordBookTab.waitForExistence(timeout: 20) else {
            fail("t09-tabbar-missing", "Tab 栏未出现", app)
            return
        }
        wordBookTab.tap()

        let anyRow = app.staticTexts
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "wordRow_"))
            .firstMatch
        guard anyRow.waitForExistence(timeout: 30) else {
            fail("t09-wordbook-empty", "生词本未出现新词", app)
            return
        }
        XCTAssertFalse(app.staticTexts["wordBookEmptyState"].exists, "加入后不应仍显示空态")

        // 5. 复习一轮
        app.tabBars.buttons["复习"].tap()

        let startButton = app.buttons["startReviewButton"]
        guard startButton.waitForExistence(timeout: 20) else {
            fail("t09-start-review-missing", "开始复习按钮未出现", app)
            return
        }
        XCTAssertTrue(startButton.isEnabled, "新加入的词应立即到期")
        startButton.tap()

        let front = app.staticTexts["reviewCardFront"]
        guard front.waitForExistence(timeout: 20) else {
            fail("t09-review-front-missing", "复习卡片正面未出现", app)
            return
        }
        let firstLemma = front.label

        let revealButton = app.buttons["revealButton"]
        guard revealButton.waitForExistence(timeout: 10) else {
            fail("t09-reveal-missing", "翻面按钮未出现", app)
            return
        }
        revealButton.tap()

        guard app.staticTexts["reviewCardBack"].waitForExistence(timeout: 10) else {
            fail("t09-review-back-missing", "翻面后未显示释义面", app)
            return
        }

        let knownButton = app.buttons["rateKnownButton"]
        guard knownButton.waitForExistence(timeout: 10) else {
            fail("t09-rate-missing", "自评按钮未出现", app)
            return
        }
        knownButton.tap()

        // 推进或结束：多词时换下一张正面，单词时直接出统计；任一发生即成功。
        let advanced = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == true AND label != %@", firstLemma),
            object: app.staticTexts["reviewCardFront"]
        )
        let summaryExpectation = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == true"),
            object: app.staticTexts["reviewSummary"]
        )
        let summaryResult = XCTWaiter().wait(for: [summaryExpectation], timeout: 6)
        let advancedResult = summaryResult == .completed
            ? .completed
            : XCTWaiter().wait(for: [advanced], timeout: 9)
        XCTAssertTrue(
            summaryResult == .completed || advancedResult == .completed,
            "自评后未推进到下一张卡片。UI 树：\(app.debugDescription)"
        )

        attachScreenshot(named: "t09-full-demo", of: app)
    }

    // MARK: - T10 专用录屏（CamCard 风格：单用例 + UI_RECORDING 守卫，跳过常规套件）

    /// CI UI_RECORDING=1 时才执行；本地直接 XCTSkip，避免重复跑一遍全流程。
    /// 起点 + 7 步，每步 attach 命名截图 + sleep(2)，视频约 1-2 分钟，适合观众观看。
    @MainActor
    func testT10FullJourneyForRecording() throws {
        guard ProcessInfo.processInfo.environment["UI_RECORDING"] == "1" else {
            throw XCTSkip("recorded only in the dedicated CI step")
        }
        let bundle = Bundle(for: WordPickUITests.self)
        guard let seedPath = bundle.path(forResource: "page-01", ofType: "png") else {
            XCTFail("sample image page-01.png missing from UITests bundle")
            return
        }
        let app = XCUIApplication()
        app.launchArguments = ["--uitest-seed-image", seedPath]
        app.launch()

        // step-00-launch：录制起点（模拟器上识别管线需数十秒，先给观众一个明确起点）
        attachScreenshot("step-00-launch", app); sleep(2)

        // 识别期只靠截图做地标：XCUIScreen 截图不查询 UI 树，不会触发
        // "Timed out while evaluating UI query"；每 10 秒一张，等管线跑完再进断言。
        for index in 1...5 {
            sleep(10)
            attachScreenshot("step-00-recognizing-\(index)", app)
        }

        // step-01-recognized：种子图识别完成
        let summary = app.staticTexts["recognitionSummary"]
        guard summary.waitForExistence(timeout: 90) else {
            fail("t10-01-recognized", "识别汇总未出现", app)
            return
        }
        attachScreenshot("step-01-recognized", app); sleep(2)

        // step-02-explained：选句 → 讲解卡片（离线降级）
        let explainButton = app.buttons["explainButton"]
        guard selectSentenceAndWaitForExplainButton(app: app, explainButton: explainButton) else {
            fail("t10-02-select-failed", "选句后讲解按钮未出现", app)
            return
        }
        explainButton.tap()
        let card = app.staticTexts["explanationCard"]
        guard card.waitForExistence(timeout: 20) else {
            fail("t10-02-card-missing", "讲解卡片未出现", app)
            return
        }
        attachScreenshot("step-02-explained", app); sleep(2)

        dismissKeyboard(app)

        // step-03-added：加入生词本；首句可能全是基础词，换句重试直到解析到 N > 0
        let addButton = app.buttons["addToWordBookButton"]
        var addedCount = 0
        for index in 0..<6 where addedCount == 0 {
            if index > 0 {
                scrollToTop(app: app)
                let box = app.descendants(matching: .any)
                    .matching(identifier: "wordBox_\(index)")
                    .firstMatch
                guard box.waitForExistence(timeout: 5), box.isHittable else { continue }
                box.tap()
                guard explainButton.waitForExistence(timeout: 8), explainButton.isHittable else { continue }
                explainButton.tap()
                guard card.waitForExistence(timeout: 20) else { continue }
                dismissKeyboard(app)
            }
            guard addButton.waitForExistence(timeout: 10) else { continue }
            scrollToHittable(addButton, in: app)
            guard addButton.isHittable else { continue }
            addButton.tap()
            let notice = app.staticTexts.matching(NSPredicate(format: "identifier == %@", "addedCountNotice")).firstMatch
            if notice.waitForExistence(timeout: 10) {
                addedCount = max(addedCount, Self.addedCount(from: notice.label))
            }
        }
        guard addedCount > 0 else {
            fail("t10-03-add-missing", "6 次换句尝试后仍未加入任何生词", app)
            return
        }
        attachScreenshot("step-03-added", app); sleep(2)

        // step-04-wordbook：切 Tab，等新词行
        let wordBookTab = app.tabBars.buttons["生词本"]
        guard wordBookTab.waitForExistence(timeout: 20), wordBookTab.isHittable else {
            fail("t10-04-tab-missing", "生词本 Tab 不可点", app)
            return
        }
        wordBookTab.tap()
        let anyRow = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH %@", "wordRow_")).firstMatch
        guard anyRow.waitForExistence(timeout: 30) else {
            fail("t10-04-row-missing", "生词本行未出现", app)
            return
        }
        guard !app.staticTexts["wordBookEmptyState"].exists else {
            fail("t10-04-empty-state", "加入后仍显示生词本空态", app)
            return
        }
        attachScreenshot("step-04-wordbook", app); sleep(2)

        // step-05-review-front：切复习 Tab → 开始复习 → 出正面卡片
        let reviewTab = app.tabBars.buttons["复习"]
        guard reviewTab.waitForExistence(timeout: 20), reviewTab.isHittable else {
            fail("t10-05-tab-missing", "复习 Tab 不可点", app)
            return
        }
        reviewTab.tap()
        let startButton = app.buttons["startReviewButton"]
        guard startButton.waitForExistence(timeout: 20) else {
            fail("t10-05-start-missing", "开始复习按钮未出现", app)
            return
        }
        let enabledExpectation = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "isEnabled == true"),
            object: startButton
        )
        guard XCTWaiter().wait(for: [enabledExpectation], timeout: 10) == .completed else {
            fail("t10-05-start-disabled", "开始复习按钮不可用", app)
            return
        }
        startButton.tap()
        let front = app.staticTexts["reviewCardFront"]
        guard front.waitForExistence(timeout: 20) else {
            fail("t10-05-front-missing", "复习正面卡片未出现", app)
            return
        }
        let firstLemma = front.label
        attachScreenshot("step-05-review-front", app); sleep(2)

        // step-06-review-back：翻面
        let revealButton = app.buttons["revealButton"]
        guard revealButton.waitForExistence(timeout: 10) else {
            fail("t10-06-reveal-missing", "翻面按钮未出现", app)
            return
        }
        revealButton.tap()
        guard app.staticTexts["reviewCardBack"].waitForExistence(timeout: 10) else {
            fail("t10-06-back-missing", "翻面后释义面未出现", app)
            return
        }
        attachScreenshot("step-06-review-back", app); sleep(2)

        // step-07-rated：自评；任一完成（下一词正面变化 或 汇总）即成功
        let knownButton = app.buttons["rateKnownButton"]
        guard knownButton.waitForExistence(timeout: 10) else {
            fail("t10-07-rate-missing", "自评按钮未出现", app)
            return
        }
        knownButton.tap()

        let advanced = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == true AND label != %@", firstLemma),
            object: app.staticTexts["reviewCardFront"]
        )
        let summaryExpectation = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == true"),
            object: app.staticTexts["reviewSummary"]
        )
        let summaryResult = XCTWaiter().wait(for: [summaryExpectation], timeout: 6)
        let advancedResult = summaryResult == .completed
            ? .completed
            : XCTWaiter().wait(for: [advanced], timeout: 9)
        guard summaryResult == .completed || advancedResult == .completed else {
            fail("t10-07-not-progressed", "自评后既未换卡也未结束", app)
            return
        }
        attachScreenshot("step-07-rated", app); sleep(2)
    }

    // MARK: - T09 辅助

    /// 依次尝试前几个词框，直到 `explainButton` 出现（选句成功）。
    @MainActor
    private func selectSentenceAndWaitForExplainButton(
        app: XCUIApplication,
        explainButton: XCUIElement
    ) -> Bool {
        for index in 0..<5 {
            let box = app.descendants(matching: .any)
                .matching(identifier: "wordBox_\(index)")
                .firstMatch
            guard box.waitForExistence(timeout: 10), box.isHittable else { continue }
            box.tap()
            if explainButton.waitForExistence(timeout: 5) {
                return true
            }
        }
        return explainButton.waitForExistence(timeout: 5)
    }

    /// 向上滚动直到元素可点击，最多 4 次。
    @MainActor
    private func scrollToHittable(_ element: XCUIElement, in app: XCUIApplication, maxSwipes: Int = 4) {
        var attempts = 0
        while !element.isHittable, attempts < maxSwipes {
            app.swipeUp()
            attempts += 1
        }
    }

    @MainActor
    private func scrollToTop(app: XCUIApplication, maxSwipes: Int = 4) {
        var attempts = 0
        while attempts < maxSwipes {
            app.swipeDown()
            attempts += 1
        }
    }

    /// 从「已加入 N 个生词…」里取出 N；解析失败返回 0。
    static func addedCount(from label: String) -> Int {
        guard let range = label.range(of: #"已加入 (\d+) 个生词"#, options: .regularExpression) else {
            return 0
        }
        let digits = label[range].filter(\.isNumber)
        return Int(digits) ?? 0
    }

    @MainActor
    private func fail(_ screenshotName: String, _ message: String, _ app: XCUIApplication) {
        attachScreenshot(named: screenshotName, of: app)
        XCTFail("\(message)。UI 树：\(app.debugDescription)")
    }

    @MainActor
    private func attachScreenshot(named name: String, of app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// 键盘存在时尝试收起（先点 navigationBar，再试 Return 键）；永不断言键盘消失。
    @MainActor
    private func dismissKeyboard(_ app: XCUIApplication) {
        let keyboard = app.keyboards.firstMatch
        guard keyboard.exists else { return }
        let nav = app.navigationBars.firstMatch
        if nav.exists { nav.tap() }
        let ret = app.buttons["Return"]
        if ret.waitForExistence(timeout: 1), ret.isHittable { ret.tap() }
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
