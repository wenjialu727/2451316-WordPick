import CoreGraphics
import Foundation
import UIKit

/// 采集结果归一：把照片数据按 EXIF 方向摆正，统一产出方向为 `.up` 的 `CGImage`。
enum ImageNormalizer {

    /// 解码照片数据并摆正；方向已是 `.up` 时直接复用底层 `CGImage`。
    static func uprightCGImage(from data: Data) -> CGImage? {
        guard let image = UIImage(data: data) else { return nil }
        if image.imageOrientation == .up, let cgImage = image.cgImage {
            return cgImage
        }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = image.scale
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        let redrawn = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
        return redrawn.cgImage
    }
}
