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
}
