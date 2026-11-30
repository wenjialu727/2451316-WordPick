import Foundation

/// 词级 OCR 管线的占位入口（矩形检测 / 透视矫正 / 词级识别 / 词框回贴）。
/// TODO(C2): 复用 CardVision 管线思路实现阅读页词级识别，本批仅保留编译入口。
public enum WordPickVision {
    /// 本批固定为 true，表示管线尚未实现。
    public static let isPlaceholder = true

    /// 供评测算子与日志使用的占位版本标识。
    public static let pipelineVersion = "0.1.0-skeleton"
}
