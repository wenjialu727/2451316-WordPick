import AVFoundation
import Foundation

/// 发音实现：`AVSpeechSynthesizer` + 英语语音。
/// 只在 iOS 层出现，Core 与 View 只依赖 `SpeechService` 协议。
final class SpeechSynthesizerService: SpeechService, @unchecked Sendable {
    private let synthesizer = AVSpeechSynthesizer()

    func speak(_ text: String, language: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        let utterance = AVSpeechUtterance(string: trimmed)
        utterance.voice = AVSpeechSynthesisVoice(language: language)
        synthesizer.speak(utterance)
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
    }
}
