import CoreGraphics

/// 坐标换算纯函数：不依赖 Vision / UIKit，可脱离 UI 与识别请求单独单测。
public enum CoordinateConversion {

    /// Vision 归一化框（原点左下、y 向上）→ 左上原点归一化框（y 向下）。
    public static func visionToTopLeftNormalized(_ rect: CGRect) -> CGRect {
        CGRect(
            x: rect.minX,
            y: 1 - rect.maxY,
            width: rect.width,
            height: rect.height
        )
    }

    /// 归一化框 → 像素框，结果四舍五入到整像素；宽高非正时返回 `.zero`。
    public static func normalizedToPixel(_ rect: CGRect, imageWidth: Int, imageHeight: Int) -> CGRect {
        guard imageWidth > 0, imageHeight > 0 else { return .zero }
        let width = CGFloat(imageWidth)
        let height = CGFloat(imageHeight)
        return CGRect(
            x: (rect.minX * width).rounded(),
            y: (rect.minY * height).rounded(),
            width: (rect.width * width).rounded(),
            height: (rect.height * height).rounded()
        )
    }

    /// aspect-fit：图像按比例缩放并居中后，在显示区域内实际占据的矩形。
    public static func aspectFitRect(imageSize: CGSize, in displaySize: CGSize) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0,
              displaySize.width > 0, displaySize.height > 0 else { return .zero }
        let scale = min(displaySize.width / imageSize.width, displaySize.height / imageSize.height)
        let fittedSize = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
        return CGRect(
            x: (displaySize.width - fittedSize.width) / 2,
            y: (displaySize.height - fittedSize.height) / 2,
            width: fittedSize.width,
            height: fittedSize.height
        )
    }

    /// 把相对图像的归一化框映射到显示区域坐标（用于词框 overlay）。
    public static func mapNormalizedBox(
        _ box: CGRect,
        imageSize: CGSize,
        displaySize: CGSize
    ) -> CGRect {
        let fitted = aspectFitRect(imageSize: imageSize, in: displaySize)
        guard fitted.width > 0, fitted.height > 0 else { return .zero }
        return CGRect(
            x: fitted.minX + box.minX * fitted.width,
            y: fitted.minY + box.minY * fitted.height,
            width: box.width * fitted.width,
            height: box.height * fitted.height
        )
    }
}
