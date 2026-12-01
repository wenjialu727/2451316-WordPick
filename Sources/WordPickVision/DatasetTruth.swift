import Foundation

/// 数据集真值约定。
///
/// `unknown` 表示「该行 / 该词未人工核对」，评测时必须跳过：
/// 既不计入分母，也不参与匹配，避免真实照片的未标注部分污染既有合成页的指标口径。
public enum DatasetTruth {
    /// 未核对标注的占位文本。
    public static let unverifiedMarker = "unknown"

    /// 与评测侧一致的归一化：去首尾空白、转小写、去首尾标点。
    public static func normalize(_ text: String) -> String {
        let punctuation = CharacterSet(charactersIn: ".,;:!?\"'()[]{}“”‘’—–-")
        return text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .trimmingCharacters(in: punctuation)
    }

    /// 该真值文本是否已人工核对；`unknown`（含大小写与标点变体）视为未核对。
    public static func isVerified(_ text: String) -> Bool {
        normalize(text) != unverifiedMarker
    }
}
