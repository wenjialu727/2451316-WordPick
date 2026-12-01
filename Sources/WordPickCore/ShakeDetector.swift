import Foundation

/// 摇一摇判定：合加速度模长阈值 + 去抖窗口。纯状态机，不引用 CoreMotion。
public struct ShakeDetector: Sendable {
    public struct Configuration: Equatable, Sendable {
        /// 触发阈值（单位 g 的合向量模长）。
        public let threshold: Double
        /// 触发后的静默窗口（秒）。
        public let debounce: TimeInterval

        public init(threshold: Double = 2.0, debounce: TimeInterval = 1.0) {
            self.threshold = threshold
            self.debounce = debounce
        }
    }

    public let configuration: Configuration
    private var lastTriggeredAt: TimeInterval?

    public init(configuration: Configuration = Configuration()) {
        self.configuration = configuration
    }

    /// 喂入一次采样，返回本次是否触发。
    public mutating func consume(
        acceleration: (x: Double, y: Double, z: Double),
        at time: TimeInterval
    ) -> Bool {
        let magnitude = (acceleration.x * acceleration.x
            + acceleration.y * acceleration.y
            + acceleration.z * acceleration.z).squareRoot()
        guard magnitude >= configuration.threshold else { return false }

        if let last = lastTriggeredAt, time - last < configuration.debounce {
            return false
        }
        lastTriggeredAt = time
        return true
    }
}
