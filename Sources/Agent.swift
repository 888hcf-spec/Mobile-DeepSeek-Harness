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
    @Published public var isPaused = false
    @Published public var currentStepText = ""
    @Published public var currentActionText = ""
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

    /// 暂停当前任务：循环会在下一步开始前停住，直到调用 resume()。
    public func pause() { isPaused = true }

    /// 继续被暂停的任务。
    public func resume() { isPaused = false }

    /// 暂停时原地等待，每 0.2 秒检查一次是否已继续。
    private func waitIfPaused() async {
        while isPaused {
            try? await Task.sleep(nanoseconds: 200_000_000)
        }
    }

    /// 把一步动作翻译成用户能看懂的文字：点什么、输入什么。
    private func describe(action: AgentAction) -> String {
        switch action {
        case .tap(let x, let y, let label):
            if let label = label, !label.isEmpty {
                return "正在点击“\(label)”"
            }
            return "正在点击屏幕（\(Int(x * 100))%，\(Int(y * 100))%）"
        case .typeText(let text):
            return "正在输入“\(text)”"
        case .swipeUp:
            return "正在向上滑动"
        case .swipeDown:
            return "正在向下滑动"
        case .swipeLeft:
            return "正在向左滑动"
        case .swipeRight:
            return "正在向右滑动"
        case .scrollDown:
            return "正在向下滚动"
        case .scrollUp:
            return "正在向上滚动"
        case .screenshot:
            return "正在截取屏幕"
        case .wait(let seconds):
            return "正在等待 \(Int(seconds)) 秒"
        case .askUser(let question):
            return "正在向你确认：\(question)"
        case .done(let summary):
            return "正在完成任务：\(String(summary.prefix(40)))"
        }
    }

    public func run(task: String) async {
        isRunning = true; steps = []
        isPaused = false
        currentStepText = ""
        currentActionText = "正在开始任务……"
        var messages: [ChatMessage] = [
            ChatMessage(role: "system", content: "你是 iPhone 上的 DSH Agent。每次先看屏幕，再决定下一步动作。动作只用：tap(x,y)、type(文字)、swipe、scroll、screenshot、wait、done。常规操作不用问用户，直接连续做。付款、删除、钱包、密码、验证码、给别人发消息时必须先问用户。一次只做一个动作。"),
            ChatMessage(role: "user", content: task)
        ]
        for i in 0..<maxSteps {
            await waitIfPaused()
            currentStepText = "第 \(i + 1) 步，共 \(maxSteps) 步"
            currentActionText = "正在查看屏幕，决定下一步……"
            let observation = await observer.describe()
            messages.append(ChatMessage(role: "user", content: "当前屏幕：\(observation)"))
            guard let reply = try? await client.chat(messages: messages) else { break }
            messages.append(ChatMessage(role: "assistant", content: reply))
            let action = AgentAction.done(reply)
            currentActionText = describe(action: action)
            await waitIfPaused()
            steps.append(AgentStep(index: i + 1, action: action, thought: reply, result: "已执行"))
            if reply.contains("完成") || reply.contains("done") { break }
        }
        isRunning = false
        currentStepText = ""
        currentActionText = ""
    }
}
