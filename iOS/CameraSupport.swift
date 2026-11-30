import AVFoundation

/// 相机可用性与权限的前置检查；模拟器没有相机，需要降级到相册或样本图。
enum CameraSupport {
    static var isSimulator: Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        return false
        #endif
    }

    static var hasCameraDevice: Bool {
        AVCaptureDevice.default(for: .video) != nil
    }

    static var authorizationStatus: AVAuthorizationStatus {
        AVCaptureDevice.authorizationStatus(for: .video)
    }

    static func requestAccess() async -> Bool {
        await AVCaptureDevice.requestAccess(for: .video)
    }
}
