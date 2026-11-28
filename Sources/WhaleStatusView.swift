import SwiftUI

/// 聊天页顶部的小鲸鱼：DeepSeek 原图标的鲸鱼造型、DSH 液态玻璃风格。
/// 任务运行时上下浮动、眨眼、呼吸（喷水），停下来就静止。
/// 鲸鱼下面是名字 DSH，再下面是一行状态小字：顶部简洁，不堆灰色大卡片。
/// 圆盘本身是液态玻璃（见 LiquidGlassCircleModifier），不是纯灰圆盘。
public struct WhaleStatusView: View {
    @ObservedObject var agent: AgentLoop
    public init(agent: AgentLoop) { self.agent = agent }
    var statusText: String {
        if agent.isRunning {
            agent.isPaused ? "已暂停，等你继续" : (agent.currentActionText.isEmpty ? "正在执行……" : agent.currentActionText)
        } else {
            "我可以帮你操作手机"
        }
    }
    public var body: some View {
        TimelineView(.animation) { timeline in
            let date = timeline.date
            let seconds = date.timeIntervalSinceReferenceDate
            let isRunning = agent.isRunning && !agent.isPaused
            let bob = isRunning ? CGFloat(sin(seconds * 1.2)) * 2.5 : 0
            let breathe = isRunning ? 1.0 + CGFloat(sin(seconds * 1.2)) * 0.015 : 1.0
            let isBlinking = isRunning && (seconds.truncatingRemainder(dividingBy: 4) < 0.12)
            let spoutOpacity = isRunning ? (0.25 + 0.75 * (0.5 + 0.5 * sin(seconds * 2.0))) : 0
            VStack(spacing: AppleToken.spacing4) {
                ZStack {
                    Color.clear
                        .frame(width: 84, height: 84)
                        .liquidGlassCircle()
                    WhaleBody(isBlinking: isBlinking, spoutOpacity: spoutOpacity)
                        .offset(y: bob)
                        .scaleEffect(breathe)
                }
                Text("DSH")
                    .font(AppleToken.headlineFont)
                    .foregroundStyle(AppleToken.ink)
                    .appleTitleTracking()
                Text(statusText)
                    .font(AppleToken.captionFont)
                    .foregroundStyle(AppleToken.secondaryText)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .padding(.horizontal, AppleToken.spacing17)
            }
            .accessibilityLabel("DSH 鲸鱼：\(statusText)")
        }
    }
}

/// 鲸鱼本体：只用系统形状画，Action Blue 身体、白色肚子、墨色眼睛，不引入图片文件。
private struct WhaleBody: View {
    let isBlinking: Bool
    let spoutOpacity: Double
    var body: some View {
        ZStack {
            // 喷水：运行时有，跟着浮动呼吸。
            HStack(spacing: 4) {
                Capsule().frame(width: 3, height: 8)
                Capsule().frame(width: 3, height: 11)
                Capsule().frame(width: 3, height: 8)
            }
            .foregroundStyle(.white.opacity(0.9))
            .offset(y: -26)
            .opacity(spoutOpacity)
            // 尾巴。
            Capsule()
                .frame(width: 10, height: 22)
                .foregroundColor(AppleToken.actionBlue)
                .rotationEffect(Angle(degrees: 35))
                .offset(x: -30, y: -6)
            Capsule()
                .frame(width: 10, height: 22)
                .foregroundColor(AppleToken.actionBlue)
                .rotationEffect(Angle(degrees: -35))
                .offset(x: -30, y: 6)
            // 身体。
            Capsule()
                .frame(width: 58, height: 34)
                .foregroundColor(AppleToken.actionBlue)
                .rotationEffect(Angle(degrees: -6))
            // 肚子。
            Ellipse()
                .frame(width: 34, height: 14)
                .foregroundColor(.white.opacity(0.9))
                .offset(x: 4, y: 9)
                .rotationEffect(Angle(degrees: -6))
            // 眼睛：眨眼时压扁，停下来睁开不动。
            Circle()
                .frame(width: 5, height: 5)
                .foregroundColor(AppleToken.ink)
                .offset(x: 16, y: -6)
                .scaleEffect(x: 1, y: isBlinking ? 0.15 : 1)
        }
        .frame(width: 72, height: 48)
    }
}
