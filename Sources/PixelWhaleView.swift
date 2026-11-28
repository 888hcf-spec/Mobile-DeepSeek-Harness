import SwiftUI

// MARK: - 像素小鲸鱼：图片版（v3）
// 用 App/Assets.xcassets/Whale.imageset 里的生成图（v3：嘴在左边、眼睛左下方，
// 对称小微笑），不再用代码画像素网格。样式 / 颜色偏好保留在接口上，
// 但不再给图片重新着色——图片本身就是最终造型。
// 圆形头像：图片裁成圆形（参考 Muse 的圆形头像），不拉伸
// （.aspectRatio fit + .interpolation(.none) 保持像素锐利）；不要白色长方形底。

public enum PixelWhaleState {
    case idle
    case thinking
    case speaking
    case executing
    case done
    case paused
}

public struct PixelWhaleView: View {
    public let state: PixelWhaleState
    public let style: WhaleStyle
    public let color: Color

    @State private var bob = false

    public init(state: PixelWhaleState = .idle, style: WhaleStyle = .classic, color: Color = AppleToken.actionBlue) {
        self.state = state
        self.style = style
        self.color = color
    }

    public var body: some View {
        Image("Whale")
            .resizable()
            .interpolation(.none)
            .aspectRatio(contentMode: .fit)
            .frame(maxWidth: 220, maxHeight: 220)
            .clipShape(Circle())
            .overlay(Circle().stroke(AppleToken.hairline, lineWidth: 0.5))
            .offset(y: bob ? -3 : 3)
            .animation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true), value: bob)
            .onAppear { bob = true }
            .accessibilityLabel(Text("像素小鲸鱼"))
    }
}
