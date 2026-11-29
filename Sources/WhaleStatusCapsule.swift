// WhaleStatusCapsule.swift — v0.1.7
//
// 对话开始后收在聊天页最上方的小鲸鱼状态胶囊：
// 圆形头像在上、下面挂一个小液态玻璃胶囊。
// 停下来时胶囊里显示小鲸鱼的名字；小鲸鱼回复、思考、点击、做事时，
// 胶囊里实时显示 Agent 的当前动作（正在思考… / 正在点击“发送” / 正在输入… / 做完了）。
// 状态直接取 AgentLoop 的实时状态（isRunning / isPaused / currentActionText / currentStepText），不自己编。
// 没有对话时返回一个 Spacer，占住顶栏中间的位置，顶栏布局不变。
// init 的后三个 Bool 不带标签，依次是：hasMessages（对话是否已开始）、speaking（是否正在语音回复）、justCompleted（是否刚做完一件事）。
import SwiftUI

public struct WhaleStatusCapsule: View {
    @ObservedObject var agent: AgentLoop
    var hasMessages: Bool
    var speaking: Bool
    var justCompleted: Bool
    @EnvironmentObject private var prefs: DSHPreferences

    public init(agent: AgentLoop, _ hasMessages: Bool, _ speaking: Bool, _ justCompleted: Bool) {
        self.agent = agent
        self.hasMessages = hasMessages
        self.speaking = speaking
        self.justCompleted = justCompleted
    }

    private var capsuleText: String {
        if agent.isPaused { return prefs.t("已暂停，等你继续", "Paused — waiting for you") }
        if justCompleted { return prefs.t("做完了！", "Done!") }
        if speaking { return prefs.t("正在回复…", "Replying…") }
        if agent.isRunning {
            if !agent.currentActionText.isEmpty { return agent.currentActionText }
            if !agent.currentStepText.isEmpty { return agent.currentStepText }
            return prefs.t("正在思考…", "Thinking…")
        }
        return prefs.displayName
    }

    public var body: some View {
        if !hasMessages {
            Spacer()
        } else {
            VStack(spacing: 2) {
                PixelWhaleView()
                    .frame(width: 40, height: 40)
                Text(capsuleText)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AppleToken.ink)
                    .lineLimit(1)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .glassEffect(.regular, in: Capsule())
            }
            .animation(.spring(response: 0.35, dampingFraction: 0.85), value: capsuleText)
        }
    }
}
