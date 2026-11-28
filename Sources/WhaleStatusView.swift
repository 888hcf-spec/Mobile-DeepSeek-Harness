import SwiftUI

/// 聊天页顶部的小鲸鱼：DeepSeek 原图标的鲸鱼造型、DSH 液态玻璃风格。
/// 任务运行时上下浮动、眨眼、呼吸（喷水），停下来就静止。
/// 鲸鱼下面一行小灰字实时显示 Agent 当前状态，直接取 AgentLoop 每一步的
/// currentActionText（如“正在思考… / 正在点击‘发送’ / 正在输入‘你好’ / 正在回复…”）。
/// 与顶端悬浮状态栏不冲突：鲸鱼在聊天页顶部，悬浮栏只在操控时弹在手机顶端。
public struct WhaleStatusView: View {
    @ObservedObject var agent: AgentLoop

    public init(agent: AgentLoop) {
        self.agent = agent
    }

    /// 当前状态文案：跟着 Agent 每一步实时更新。
    private var statusText: String {
        if agent.isPaused {
            return "已暂停，等你继续…"
        }
        if agent.isRunning {
            if !agent.currentActionText.isEmpty {
                return agent.currentActionText
            }
            if !agent.currentStepText.isEmpty {
                return agent.currentStepText
            }
            return "正在思考…"
        }
        return "准备好了，说一个任务吧"
    }

    public var body: some View {
        TimelineView(.animation) { timeline in
            let now = timeline.date.timeIntervalSinceReferenceDate
            // 只在运行时动：上下浮动 + 呼吸；停下来 bob / breathe 归零，鲸鱼静止。
            let bob: CGFloat = agent.isRunning ? CGFloat(sin(now * 2.0)) * 4 : 0
            let breathe: CGFloat = agent.isRunning ? 1.0 + CGFloat(sin(now * 2.0)) * 0.02 : 1.0
            // 每约 3.6 秒眨一次眼，停下来时眼睛睁开不动。
            let isBlinking = agent.isRunning && now.truncatingRemainder(dividingBy: 3.6) < 0.14
            let spoutOpacity: Double = agent.isRunning ? 0.35 + 0.45 * abs(sin(now * 2.0)) : 0.0
            VStack(spacing: AppleToken.spacing8) {
                ZStack {
                    Color.clear
                        .frame(width: 84, height: 84)
                        .liquidGlassCircle()
                    WhaleBody(isBlinking: isBlinking, spoutOpacity: spoutOpacity)
                        .offset(y: bob)
                        .scaleEffect(breathe)
                }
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
            // 喷水：运行时才有，跟着浮动呼吸。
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
