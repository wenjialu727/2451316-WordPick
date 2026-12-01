import XCTest
@testable import WordPickCore

/// 记录型发音实现：只验证调用，不断言音频输出。
private final class RecordingSpeechService: SpeechService, @unchecked Sendable {
    private(set) var spoken: [(text: String, language: String)] = []
    private(set) var stopCount = 0

    func speak(_ text: String, language: String) {
        spoken.append((text, language))
    }

    func stop() {
        stopCount += 1
    }
}

final class SpeechServiceTests: XCTestCase {
    func testSpeakRecordsTextAndDefaultLanguage() {
        let service = RecordingSpeechService()
        service.speak("abandon")
        service.speak("inconsequence", language: "en-GB")

        XCTAssertEqual(service.spoken.count, 2)
        XCTAssertEqual(service.spoken[0].text, "abandon")
        XCTAssertEqual(service.spoken[0].language, SpeechServiceDefaults.language)
        XCTAssertEqual(service.spoken[1].language, "en-GB")
    }

    func testStopIsRecorded() {
        let service = RecordingSpeechService()
        service.speak("abandon")
        service.stop()

        XCTAssertEqual(service.stopCount, 1)
    }
}
