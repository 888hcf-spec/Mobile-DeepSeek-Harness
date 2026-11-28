import SwiftUI

/// 聊天页顶部的小鲸鱼：像素风格，用像素块画鲸鱼，像像素游戏角色。
/// 动作跟着 Agent 的状态实时变：空闲轻轻上下浮动、眨眼；思考左右张望；
/// 说话 / 回复时嘴巴一张一合；执行任务上下跳动、喷水；做完开心地蹦一下；已暂停闭眼慢浮。
/// 鲸鱼下面是名字，再下面是一行状态小字：顶部简洁，不堆灰色大卡片。
/// 样式和颜色跟随设置页的个性化设置（经典 / 圆润 / 气泡、五种颜色）。
public struct WhaleStatusView: View {
    @ObservedObject var agent: AgentLoop
    let speaking: Bool
    let justCompleted: Bool
    @EnvironmentObject private var prefs: DSHPreferences

    public init(agent: AgentLoop, speaking: Bool = false, justCompleted: Bool = false) {
        self.agent = agent
        self.speaking = speaking
        self.justCompleted = justCompleted
    }

    private var whaleState: PixelWhaleState {
        if agent.isPaused { return .paused }
        if justCompleted { return .done }
        if speaking { return .speaking }
        if agent.isRunning {
            // 有具体动作在执行就跳动喷水，否则就是在思考、左右张望。
            return agent.currentActionText.isEmpty ? .thinking : .executing
        }
        return .idle
    }

    var statusText: String {
        switch whaleState {
        case .idle:
            return prefs.t("我可以帮你操作手机", "I can operate your phone for you")
        case .thinking:
            return prefs.t("正在思考…", "Thinking…")
        case .speaking:
            return prefs.t("正在回复…", "Replying…")
        case .executing:
            return agent.currentActionText.isEmpty ? prefs.t("正在执行…", "Working…") : agent.currentActionText
        case .done:
            return prefs.t("完成了！", "Done!")
        case .paused:
            return prefs.t("已暂停，等你继续", "Paused — waiting for you")
        }
    }

    public var body: some View {
        VStack(spacing: AppleToken.spacing4) {
            PixelWhaleView(state: whaleState, style: prefs.whaleStyle, color: prefs.whaleColor)
                .frame(height: 96)
                .padding(.top, AppleToken.spacing4)
            HStack(spacing: AppleToken.spacing8) {
                Text("DSH")
                    .font(AppleToken.titleFont)
                    .foregroundStyle(AppleToken.ink)
                    .appleTitleTracking()
                Text(prefs.displayName)
                    .font(AppleToken.bodyFont)
                    .foregroundStyle(AppleToken.secondaryText)
                Text(statusText)
                    .font(AppleToken.captionFont)
                    .foregroundStyle(AppleToken.secondaryText)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .padding(.horizontal, AppleToken.spacing17)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, AppleToken.spacing8)
        .accessibilityLabel("DSH \(prefs.displayName)：\(statusText)")
    }
}
