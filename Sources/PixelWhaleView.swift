import SwiftUI

// MARK: - 像素小鲸鱼：图片版（v3）
// 用 App/Assets.xcassets/Whale.imageset 里的生成图（v3：嘴在左边、眼睛左下方，
// 对称小微笑），不再用代码画像素网格。
// v0.1.7：图片本身是固定造型、不重新着色，但样式 / 颜色偏好必须一眼可见，
// 所以用底盘、光晕、描边来体现选择：
//  - 颜色：底盘、光晕、描边都用所选颜色（星空紫就是紫色底盘 + 紫色光晕 + 紫色描边）；
//  - 样式：经典 = 圆形底盘；圆润 = 大圆角方底盘；气泡 = 气泡框 + 漂浮小气泡。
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
        ZStack {
            // 颜色底盘 + 光晕：选什么颜色，底盘和光晕就是什么颜色，立刻可见。
            if style == .classic {
                Circle()
                    .fill(color.opacity(0.30))
                    .frame(width: 232, height: 232)
                    .shadow(color: color.opacity(0.55), radius: 22, x: 0, y: 6)
            } else if style == .round {
                RoundedRectangle(cornerRadius: 56, style: .continuous)
                    .fill(color.opacity(0.30))
                    .frame(width: 232, height: 232)
                    .shadow(color: color.opacity(0.55), radius: 22, x: 0, y: 6)
            } else {
                // 气泡：气泡框底盘 + 右下小尾巴 + 漂浮小气泡。
                RoundedRectangle(cornerRadius: 84, style: .continuous)
                    .fill(color.opacity(0.30))
                    .frame(width: 232, height: 232)
                    .shadow(color: color.opacity(0.55), radius: 22, x: 0, y: 6)
                Circle()
                    .fill(color.opacity(0.30))
                    .frame(width: 44, height: 44)
                    .offset(x: 92, y: 96)
                Circle()
                    .fill(color.opacity(0.55))
                    .frame(width: 18, height: 18)
                    .offset(x: -108, y: -98)
                Circle()
                    .fill(color.opacity(0.40))
                    .frame(width: 10, height: 10)
                    .offset(x: -86, y: -118)
                Circle()
                    .fill(color.opacity(0.40))
                    .frame(width: 12, height: 12)
                    .offset(x: 106, y: -88)
            }
            Image("Whale")
                .resizable()
                .interpolation(.none)
                .aspectRatio(contentMode: .fit)
                .frame(maxWidth: 220, maxHeight: 220)
                .clipShape(Circle())
                .overlay(Circle().stroke(color.opacity(0.85), lineWidth: 2))
                .overlay(Circle().stroke(AppleToken.hairline, lineWidth: 0.5))
                .offset(y: bob ? -3 : 3)
                .animation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true), value: bob)
                .onAppear { bob = true }
                .accessibilityLabel(Text("像素小鲸鱼"))
        }
        // 样式 / 颜色一变，预览立刻用 spring 过渡到新外观。
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: color)
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: style)
    }
}
