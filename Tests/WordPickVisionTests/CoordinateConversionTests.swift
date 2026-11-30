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

    func testAspectFitLetterboxesPortraitImage() {
        // 1000x2000 竖图放进 400x400 显示区：缩放到 200x400，水平居中。
        let fitted = CoordinateConversion.aspectFitRect(
            imageSize: CGSize(width: 1000, height: 2000),
            in: CGSize(width: 400, height: 400)
        )
        XCTAssertEqual(fitted.minX, 100, accuracy: 1e-9)
        XCTAssertEqual(fitted.minY, 0, accuracy: 1e-9)
        XCTAssertEqual(fitted.width, 200, accuracy: 1e-9)
        XCTAssertEqual(fitted.height, 400, accuracy: 1e-9)
    }

    func testAspectFitZeroDisplayReturnsZeroRect() {
        let fitted = CoordinateConversion.aspectFitRect(
            imageSize: CGSize(width: 100, height: 200),
            in: .zero
        )
        XCTAssertEqual(fitted, .zero)
    }

    func testMapNormalizedBoxToFittedArea() {
        // 全图框应映射为 aspect-fit 后的整块显示区域。
        let mapped = CoordinateConversion.mapNormalizedBox(
            CGRect(x: 0, y: 0, width: 1, height: 1),
            imageSize: CGSize(width: 1000, height: 2000),
            displaySize: CGSize(width: 400, height: 400)
        )
        XCTAssertEqual(mapped, CGRect(x: 100, y: 0, width: 200, height: 400))
    }

    func testMapNormalizedBoxScalesOffsetBox() {
        let mapped = CoordinateConversion.mapNormalizedBox(
            CGRect(x: 0.25, y: 0.5, width: 0.5, height: 0.25),
            imageSize: CGSize(width: 1000, height: 2000),
            displaySize: CGSize(width: 400, height: 400)
        )
        XCTAssertEqual(mapped.minX, 150, accuracy: 1e-9)
        XCTAssertEqual(mapped.minY, 200, accuracy: 1e-9)
        XCTAssertEqual(mapped.width, 100, accuracy: 1e-9)
        XCTAssertEqual(mapped.height, 100, accuracy: 1e-9)
    }
}
