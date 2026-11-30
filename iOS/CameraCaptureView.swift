import ImageIO
import SwiftUI
import UIKit
@preconcurrency import AVFoundation

/// 单帧相机采集界面：AVCaptureSession 预览 + 快门，拍一张后把照片数据回传给调用方。
struct CameraCaptureView: UIViewControllerRepresentable {
    let onCapture: (Data) -> Void
    let onCancel: () -> Void
    let onFailure: (String) -> Void

    func makeUIViewController(context: Context) -> CameraViewController {
        let controller = CameraViewController()
        controller.onCapture = onCapture
        controller.onCancel = onCancel
        controller.onFailure = onFailure
        return controller
    }

    func updateUIViewController(_ uiViewController: CameraViewController, context: Context) {}
}

/// 仅供相机会话队列访问的容器；访问纪律由 `sessionQueue` 串行保证。
private final class CameraSessionBox: @unchecked Sendable {
    let session = AVCaptureSession()
    let output = AVCapturePhotoOutput()
}

final class CameraViewController: UIViewController {
    var onCapture: ((Data) -> Void)?
    var onCancel: (() -> Void)?
    var onFailure: ((String) -> Void)?

    private let box = CameraSessionBox()
    private let sessionQueue = DispatchQueue(label: "edu.tongji.wordpick.camera.session")
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var didConfigure = false
    private let shutterButton = UIButton(type: .system)
    private let cancelButton = UIButton(type: .system)

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        setupPreview()
        setupControls()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        startSession()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopSession()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }

    private func setupPreview() {
        let layer = AVCaptureVideoPreviewLayer(session: box.session)
        layer.videoGravity = .resizeAspectFill
        layer.frame = view.bounds
        view.layer.addSublayer(layer)
        previewLayer = layer
    }

    private func setupControls() {
        shutterButton.setImage(UIImage(systemName: "camera.circle.fill"), for: .normal)
        shutterButton.tintColor = .white
        shutterButton.accessibilityIdentifier = "shutterButton"
        shutterButton.addTarget(self, action: #selector(capturePhoto), for: .touchUpInside)
        shutterButton.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(shutterButton)

        cancelButton.setTitle("取消", for: .normal)
        cancelButton.tintColor = .white
        cancelButton.accessibilityIdentifier = "cancelCameraButton"
        cancelButton.addTarget(self, action: #selector(cancelTapped), for: .touchUpInside)
        cancelButton.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cancelButton)

        NSLayoutConstraint.activate([
            shutterButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            shutterButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -28),
            shutterButton.widthAnchor.constraint(equalToConstant: 72),
            shutterButton.heightAnchor.constraint(equalToConstant: 72),
            cancelButton.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 20),
            cancelButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
        ])
    }

    /// 会话配置只做一次；所有 session 操作都投递到串行队列。
    private func configureIfNeeded() {
        guard !didConfigure else { return }
        didConfigure = true
        let box = self.box
        sessionQueue.async {
            box.session.beginConfiguration()
            box.session.sessionPreset = .photo
            guard let device = AVCaptureDevice.default(for: .video),
                  let input = try? AVCaptureDeviceInput(device: device),
                  box.session.canAddInput(input) else {
                box.session.commitConfiguration()
                Task { @MainActor [weak self] in
                    self?.onFailure?("无法访问相机，请改用相册导入")
                }
                return
            }
            box.session.addInput(input)
            if box.session.canAddOutput(box.output) {
                box.session.addOutput(box.output)
            }
            box.session.commitConfiguration()
        }
    }

    private func startSession() {
        configureIfNeeded()
        let box = self.box
        sessionQueue.async {
            if !box.session.isRunning {
                box.session.startRunning()
            }
        }
    }

    private func stopSession() {
        let box = self.box
        sessionQueue.async {
            if box.session.isRunning {
                box.session.stopRunning()
            }
        }
    }

    @objc private func capturePhoto() {
        shutterButton.isEnabled = false
        box.output.capturePhoto(with: AVCapturePhotoSettings(), delegate: self)
    }

    @objc private func cancelTapped() {
        onCancel?()
    }
}

extension CameraViewController: AVCapturePhotoCaptureDelegate {
    nonisolated func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        let data = photo.fileDataRepresentation()
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.shutterButton.isEnabled = true
            if let error {
                self.onFailure?("拍照失败：\(error.localizedDescription)")
                return
            }
            guard let data else {
                self.onFailure?("无法读取照片")
                return
            }
            self.onCapture?(data)
        }
    }
}
