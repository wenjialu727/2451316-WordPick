import SwiftUI

/// 矫正图 + 词框 overlay：把相对图像的归一化词框按 aspect-fit 映射到显示坐标，
/// 并按 band 色板着色（basic 中性灰 1pt 描边无填充；非 basic 2.5pt 同色描边 + 0.16 不透明填充）。
/// 保留 `wordBox_N` identifier 与原词 label；父容器不加 accessibility identifier（C2 教训）。
struct WordOverlayView: View {
    let image: CGImage
    let tokens: [MarkedWordToken]

    var body: some View {
        GeometryReader { geometry in
            let imageSize = CGSize(width: image.width, height: image.height)
            ZStack(alignment: .topLeading) {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .scaledToFit()
                    .frame(width: geometry.size.width, height: geometry.size.height)

                ForEach(Array(tokens.enumerated()), id: \.offset) { index, token in
                    let rect = CoordinateConversion.mapNormalizedBox(
                        token.boundingBox,
                        imageSize: imageSize,
                        displaySize: geometry.size
                    )
                    let style = self.style(for: token.band)
                    Rectangle()
                        .fill(style.fillColor.opacity(style.fillOpacity))
                        .overlay {
                            Rectangle()
                                .stroke(style.strokeColor, lineWidth: style.lineWidth)
                        }
                        .frame(width: max(rect.width, 1), height: max(rect.height, 1))
                        .offset(x: rect.minX, y: rect.minY)
                        .accessibilityElement()
                        .accessibilityIdentifier("wordBox_\(index)")
                        .accessibilityLabel(token.text)
                }
            }
        }
    }

    // MARK: - Band 色板

    private struct Style {
        let strokeColor: Color
        let lineWidth: CGFloat
        let fillColor: Color
        let fillOpacity: Double
    }

    private func style(for band: WordBand) -> Style {
        switch band {
        case .basic:
            return Style(strokeColor: .secondary, lineWidth: 1, fillColor: .clear, fillOpacity: 0)
        case .cet4:
            return Style(strokeColor: .blue, lineWidth: 2.5, fillColor: .blue, fillOpacity: 0.16)
        case .cet6:
            return Style(strokeColor: .green, lineWidth: 2.5, fillColor: .green, fillOpacity: 0.16)
        case .ielts:
            return Style(strokeColor: .orange, lineWidth: 2.5, fillColor: .orange, fillOpacity: 0.16)
        case .c2:
            return Style(strokeColor: .purple, lineWidth: 2.5, fillColor: .purple, fillOpacity: 0.16)
        case .unknown:
            return Style(strokeColor: .red, lineWidth: 2.5, fillColor: .red, fillOpacity: 0.16)
        }
    }
}
