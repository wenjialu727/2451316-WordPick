import Foundation

/// 讲解服务密钥解析：只从运行时配置读取，仓库与测试不含真实 key。
/// 优先级：`--tutor-api-key` 启动参数 → `WORDPICK_DEEPSEEK_API_KEY` 环境变量 → `UserDefaults.deepseekAPIKey`。
public struct TutorConfiguration: Equatable, Sendable {
    public static let launchArgumentFlag = "--tutor-api-key"
    public static let environmentKey = "WORDPICK_DEEPSEEK_API_KEY"
    public static let defaultsKey = "deepseekAPIKey"

    public let apiKey: String

    public init(apiKey: String) {
        self.apiKey = apiKey
    }

    /// 全缺或全为空白时返回 nil；调用方据此直接走离线路径，不发起网络请求。
    public static func resolve(
        arguments: [String] = ProcessInfo.processInfo.arguments,
        environment: [String: String] = ProcessInfo.processInfo.environment,
        defaults: UserDefaults = .standard
    ) -> TutorConfiguration? {
        let candidates: [String?] = [
            launchArgumentValue(in: arguments),
            environment[environmentKey],
            defaults.string(forKey: defaultsKey),
        ]
        for candidate in candidates {
            if let key = normalizedKey(candidate) {
                return TutorConfiguration(apiKey: key)
            }
        }
        return nil
    }

    private static func launchArgumentValue(in arguments: [String]) -> String? {
        guard let flagIndex = arguments.firstIndex(of: launchArgumentFlag),
              flagIndex + 1 < arguments.count else { return nil }
        return arguments[flagIndex + 1]
    }

    private static func normalizedKey(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else { return nil }
        return trimmed
    }
}
