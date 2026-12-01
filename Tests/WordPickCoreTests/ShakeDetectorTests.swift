import XCTest
@testable import WordPickCore

final class ShakeDetectorTests: XCTestCase {
    func testSubThresholdMotionDoesNotTrigger() {
        var detector = ShakeDetector()
        XCTAssertFalse(detector.consume(acceleration: (x: 0.5, y: 0.5, z: 0.5), at: 0))
        XCTAssertFalse(detector.consume(acceleration: (x: 1.0, y: 0.0, z: 0.0), at: 0.5))
    }

    func testThresholdCrossingTriggersOnce() {
        var detector = ShakeDetector()
        XCTAssertTrue(detector.consume(acceleration: (x: 0.0, y: 0.0, z: 2.1), at: 0))
    }

    func testDebounceSuppressesRepeatsInsideWindow() {
        var detector = ShakeDetector()
        XCTAssertTrue(detector.consume(acceleration: (x: 0.0, y: 0.0, z: 2.5), at: 0))
        XCTAssertFalse(detector.consume(acceleration: (x: 0.0, y: 0.0, z: 2.5), at: 0.5))
        XCTAssertFalse(detector.consume(acceleration: (x: 2.5, y: 0.0, z: 0.0), at: 0.999))
    }

    func testTriggersAgainAfterDebounceWindow() {
        var detector = ShakeDetector()
        XCTAssertTrue(detector.consume(acceleration: (x: 0.0, y: 0.0, z: 2.5), at: 0))
        XCTAssertTrue(detector.consume(acceleration: (x: 0.0, y: 0.0, z: 2.5), at: 1.5))
    }
}
