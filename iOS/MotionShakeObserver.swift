import Combine
import CoreMotion
import Foundation

/// 摇一摇适配层：只负责采样与把样本喂给 Core 的 `ShakeDetector`。
/// 判定逻辑不在本文件，`CMMotionManager` 也只出现在这里。
final class MotionShakeObserver: ObservableObject, @unchecked Sendable {
    /// 加速度计是否可用；模拟器与 CI 环境为 false，界面据此隐藏摇动提示。
    @Published private(set) var isAvailable: Bool

    /// 触发回调，保证在主线程执行。
    var onShake: (@MainActor () -> Void)?

    private let manager = CMMotionManager()
    private let queue: OperationQueue = {
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 1
        queue.name = "wordpick.motion"
        return queue
    }()
    /// 只在 `queue` 上访问。
    private var detector = ShakeDetector()
    private var isRunning = false

    init() {
        isAvailable = manager.isAccelerometerAvailable
    }

    var isShakeHintVisible: Bool { isAvailable }

    func start() {
        guard manager.isAccelerometerAvailable, !isRunning else { return }
        isRunning = true
        manager.accelerometerUpdateInterval = 1.0 / 50.0
        manager.startAccelerometerUpdates(to: queue) { [weak self] data, _ in
            guard let self, let data else { return }
            let acceleration = data.acceleration
            let triggered = self.detector.consume(
                acceleration: (x: acceleration.x, y: acceleration.y, z: acceleration.z),
                at: ProcessInfo.processInfo.systemUptime
            )
            guard triggered else { return }
            Task { @MainActor in
                self.onShake?()
            }
        }
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        manager.stopAccelerometerUpdates()
    }
}
