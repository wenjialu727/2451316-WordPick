import CoreGraphics
import CoreImage
import Foundation
import Vision

/// 透视矫正结果。`cropped == false` 表示检测失败、输出为原图直通。
public struct CropResult: Sendable {
    public let image: CGImage
    public let cropped: Bool

    public init(image: CGImage, cropped: Bool) {
        self.image = image
        self.cropped = cropped
    }
}

/// 文档检测 + 透视矫正管线，`CGImage` 进 `CGImage` 出，iOS / macOS 通用。
public enum DocumentCropper {

    /// 检测页面四边形并做透视矫正；检测失败或无有效四边形时原图直通。
    public static func rectify(_ image: CGImage) -> CropResult {
        guard let quad = detectQuadrilateral(in: image),
              let corrected = perspectiveCorrect(image, quad: quad) else {
            return CropResult(image: image, cropped: false)
        }
        return CropResult(image: corrected, cropped: true)
    }

    /// Vision 文档分割（iOS 17 / macOS 14+）。
    static func detectQuadrilateral(in image: CGImage) -> VNRectangleObservation? {
        let request = VNDetectDocumentSegmentationRequest()
        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return nil
        }
        return request.results?.first
    }

    /// Core Image 透视矫正；四边形顶点为归一化坐标（原点左下），乘以像素尺寸即为 CI 坐标。
    static func perspectiveCorrect(_ image: CGImage, quad: VNRectangleObservation) -> CGImage? {
        let width = CGFloat(image.width)
        let height = CGFloat(image.height)

        guard let filter = CIFilter(name: "CIPerspectiveCorrection") else { return nil }
        filter.setValue(CIImage(cgImage: image), forKey: kCIInputImageKey)
        filter.setValue(CIVector(cgPoint: CGPoint(x: quad.topLeft.x * width, y: quad.topLeft.y * height)), forKey: "inputTopLeft")
        filter.setValue(CIVector(cgPoint: CGPoint(x: quad.topRight.x * width, y: quad.topRight.y * height)), forKey: "inputTopRight")
        filter.setValue(CIVector(cgPoint: CGPoint(x: quad.bottomLeft.x * width, y: quad.bottomLeft.y * height)), forKey: "inputBottomLeft")
        filter.setValue(CIVector(cgPoint: CGPoint(x: quad.bottomRight.x * width, y: quad.bottomRight.y * height)), forKey: "inputBottomRight")

        guard let output = filter.outputImage else { return nil }
        let context = CIContext(options: [.useSoftwareRenderer: false])
        return context.createCGImage(output, from: output.extent)
    }
}
