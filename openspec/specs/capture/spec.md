# capture Specification

## Purpose
Defines how WordPick acquires a page image — a single camera frame or a photo-library selection — normalizes its orientation, degrades gracefully when the camera is unavailable, and offers a deterministic seeded path for UI tests.

## Requirements

### Requirement: Two capture entry points

拾词 SHALL 提供两种采集入口：通过 `AVCaptureSession` 拍照单帧，以及通过 `PhotosPicker` 从相册选图。

#### Scenario: Camera entry captures a single frame

- **WHEN** 用户点击「拍照识别」并授予相机权限
- **THEN** 应用显示实时取景，并在触发快门时只捕获一帧静止画面

#### Scenario: Library entry uses the photo picker

- **WHEN** 用户点击「相册导入」
- **THEN** 系统相册选择器被呈现，选中的图片进入识别流程

### Requirement: Captured images normalize to an upright CGImage

应用 SHALL 把每次采集结果归一为方向为 `.up` 的 `CGImage`，使下游管线无需再关心 EXIF 方向。

#### Scenario: Rotated source becomes upright

- **WHEN** 采集结果带有非 `.up` 的方向信息
- **THEN** 产出的 `CGImage` 方向为 `.up`，且像素宽高与源图一致

### Requirement: Camera unavailability degrades gracefully

当相机不可用（模拟器或权限被拒绝）时，应用 SHALL 显示可理解的降级提示，并 SHALL 允许用户改走相册入口继续。

#### Scenario: Simulator or denied permission falls back to the library

- **WHEN** 相机不可用或权限被拒绝
- **THEN** 界面显示可读的说明，且相册入口仍然可用

### Requirement: Deterministic debug seed injection

应用 SHALL 支持进程启动参数 `--uitest-seed-image <resourceName>`：从 UITests bundle 资源载入指定样本图并直接进入识别流程，作为 UI 测试与演示的确定性入口。

#### Scenario: Seed argument bypasses capture UI

- **WHEN** 以 `--uitest-seed-image <resourceName>` 启动且该资源存在
- **THEN** 应用载入该图片并直接进入识别流程，不呈现相机或相册选择器

#### Scenario: Unknown seed resource surfaces an error

- **WHEN** 启动参数指定的资源不存在
- **THEN** 应用显示错误状态，且不进入识别流程
