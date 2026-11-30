import SwiftUI

/// 矫正图 + 词框 overlay：把相对图像的归一化词框按 aspect-fit 映射到显示坐标。
struct WordOverlayView: View {
    let image: CGImage
    let tokens: [WordToken]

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
                    Rectangle()
                        .stroke(Color.accentColor, lineWidth: 1.5)
                        .frame(width: max(rect.width, 1), height: max(rect.height, 1))
                        .offset(x: rect.minX, y: rect.minY)
                        .accessibilityElement()
                        .accessibilityIdentifier("wordBox_\(index)")
                        .accessibilityLabel(token.text)
                }
            }
        }
    }
}
