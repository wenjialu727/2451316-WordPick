import Foundation

/// 发音服务契约；Core 不引入任何音频框架，具体实现在 iOS 层。
public protocol SpeechService: Sendable {
    func speak(_ text: String, language: String)
    func stop()
}

extension SpeechService {
    /// 默认按英语朗读。
    public func speak(_ text: String) {
        speak(text, language: SpeechServiceDefaults.language)
    }
}

/// 朗读默认语言标识。
public enum SpeechServiceDefaults {
    public static let language = "en-US"
}
