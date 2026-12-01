# document-crop Specification

## Purpose
Defines the page-rectification stage: detect the document quadrilateral with Vision, correct perspective with Core Image, and pass the original image through unchanged when detection fails.

## Requirements

### Requirement: Document page detection

管线 SHALL 使用 Vision 文档分割（`VNDetectDocumentSegmentationRequest`，iOS 17 / macOS 14+）检测页面四边形。

#### Scenario: A photographed page yields a quadrilateral

- **WHEN** 一张包含可辨认页面的图片在受支持的平台上被处理
- **THEN** 至多返回一个页面四边形，其四个顶点以归一化坐标表示

#### Scenario: No page in the image

- **WHEN** 图片中不存在可识别的文档页面
- **THEN** 检测返回空结果，且不抛出未处理错误

### Requirement: Perspective correction

管线 SHALL 使用 Core Image 的 `CIPerspectiveCorrection` 按检测到的四边形做透视矫正，输出矫正后的 `CGImage`。

#### Scenario: Corrected image has the page extent

- **WHEN** 对有效四边形执行透视矫正
- **THEN** 输出为一张非空 `CGImage`，其宽高等于四边形在源图像素坐标系下的包围盒尺寸（四舍五入）

### Requirement: Original image passes through on failure

检测失败或没有有效四边形时，管线 SHALL 让原图直通，并在结果中把 `cropped` 标记为 `false`。

#### Scenario: Detection failure returns original pixels

- **WHEN** 检测未得到有效四边形
- **THEN** 返回的图像与原图相同，且结果的 `cropped` 为 `false`

#### Scenario: Successful crop marks the result

- **WHEN** 检测到有效四边形并完成矫正
- **THEN** 结果的 `cropped` 为 `true`

### Requirement: Cross-platform CGImage pipeline

管线 SHALL 在 iOS 与 macOS 上均可用，输入 `CGImage`，输出 `CGImage` 与 `cropped` 标记。

#### Scenario: Pipeline compiles on both platforms

- **WHEN** WordPickVision 分别以 iOS 17 与 macOS 14 为目标编译
- **THEN** 矫正入口在两个平台上都能编译并执行
