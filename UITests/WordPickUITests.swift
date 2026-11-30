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
