import XCTest
@testable import WordPickVision

/// 坐标换算纯函数：Vision → 左上原点、归一化 → 像素。
final class CoordinateConversionTests: XCTestCase {

    func testVisionToTopLeftFlipsY() {
        let vision = CGRect(x: 0.1, y: 0.2, width: 0.3, height: 0.4)
        let flipped = CoordinateConversion.visionToTopLeftNormalized(vision)

        XCTAssertEqual(flipped.minX, 0.1, accuracy: 1e-9)
        XCTAssertEqual(flipped.minY, 0.4, accuracy: 1e-9)
        XCTAssertEqual(flipped.width, 0.3, accuracy: 1e-9)
        XCTAssertEqual(flipped.height, 0.4, accuracy: 1e-9)
    }

    func testVisionToTopLeftAtTopOfPage() {
        // Vision 坐标下贴顶（y 接近 1）的框，翻转后应贴顶（y 接近 0）。
        let vision = CGRect(x: 0.0, y: 0.95, width: 1.0, height: 0.05)
        let flipped = CoordinateConversion.visionToTopLeftNormalized(vision)
        XCTAssertEqual(flipped.minY, 0.0, accuracy: 1e-9)
    }

    func testNormalizedToPixelRoundsToIntegers() {
        let normalized = CGRect(x: 0.1, y: 0.2, width: 0.3, height: 0.4)
        let pixel = CoordinateConversion.normalizedToPixel(
            normalized,
            imageWidth: 1000,
            imageHeight: 2000
        )

        XCTAssertEqual(pixel.minX, 100, accuracy: 1e-9)
        XCTAssertEqual(pixel.minY, 400, accuracy: 1e-9)
        XCTAssertEqual(pixel.width, 300, accuracy: 1e-9)
        XCTAssertEqual(pixel.height, 800, accuracy: 1e-9)
    }

    func testFullImageMapsToFullPixelRect() {
        let pixel = CoordinateConversion.normalizedToPixel(
            CGRect(x: 0, y: 0, width: 1, height: 1),
            imageWidth: 640,
            imageHeight: 480
        )
        XCTAssertEqual(pixel, CGRect(x: 0, y: 0, width: 640, height: 480))
    }

    func testZeroSizedImageReturnsZeroRect() {
        let pixel = CoordinateConversion.normalizedToPixel(
            CGRect(x: 0.1, y: 0.1, width: 0.2, height: 0.2),
            imageWidth: 0,
            imageHeight: 0
        )
        XCTAssertEqual(pixel, .zero)
    }
}
