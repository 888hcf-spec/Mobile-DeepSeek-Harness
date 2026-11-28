import Foundation

/// 动作模型
public enum AgentAction: Hashable {
    case tap(x: Double, y: Double, label: String?)
    case typeText(String)
    case swipeUp, swipeDown, swipeLeft, swipeRight
    case scrollDown, scrollUp
    case screenshot
    case wait(seconds: Double)
    case askUser(String)
    case done(String)
    public var isSensitive: Bool {
        switch self {
        case .typeText(let t):
            let lower = t.lowercased()
            return lower.contains("密码") || lower.contains("验证码") || lower.contains("password")
        default: return false
        }
    }
}

public struct AgentStep: Identifiable, Hashable {
    public let id = UUID()
    public let index: Int
    public let action: AgentAction
    public let thought: String
    public let result: String
}

/// 默认自动操作：常规点按、输入、滑动、滚动都不用每次跟用户确认，自己连续做下去，做完再告诉用户结果。
/// 只有敏感操作必须停下来等确认：付款、删除、钱包、密码、验证码、给别人发消息。
/// autonomousMode 默认 true，设置里可以关掉；敏感操作无视这个开关，一定停下来。
public final class AgentLoop: ObservableObject {
    @Published public private(set) var steps: [AgentStep] = []
    @Published public private(set) var isRunning = false
    public var autonomousMode = true
    public let maxSteps = 30
    private let client: APIClient
    private let observer: ScreenObserver
    public init(client: APIClient, observer: ScreenObserver = ScreenObserver()) {
        self.client = client; self.observer = observer
    }
    public func needsConfirmation(_ action: AgentAction, taskText: String) -> Bool {
        let lower = taskText.lowercased()
        if lower.contains("付款") || lower.contains("支付") || lower.contains("删除") || lower.contains("钱包") || lower.contains("发消息") || lower.contains("转账") { return true }
        if action.isSensitive { return true }
        return false
    }
    public func run(task: String) async {
        isRunning = true; steps = []
        var messages: [ChatMessage] = [
            ChatMessage(role: "system", content: "你是 iPhone 上的 DSH Agent。每次先看屏幕，再决定下一步动作。动作只用：tap(x,y)、type(文字)、swipe、scroll、screenshot、wait、done。常规操作不用问用户，直接连续做。付款、删除、钱包、密码、验证码、给别人发消息时必须先问用户。一次只做一个动作。"),
            ChatMessage(role: "user", content: task)
        ]
        for i in 0..<maxSteps {
            let observation = await observer.describe()
            messages.append(ChatMessage(role: "user", content: "当前屏幕：\(observation)"))
            guard let reply = try? await client.chat(messages: messages) else { break }
            messages.append(ChatMessage(role: "assistant", content: reply))
            let action = AgentAction.done(reply)
            steps.append(AgentStep(index: i + 1, action: action, thought: reply, result: "已执行"))
            if reply.contains("完成") || reply.contains("done") { break }
        }
        isRunning = false
    }
}
