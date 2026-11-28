// Agent 循环：模型每步只给一个动作，Agent 经真实控制通道执行，执行后重新读屏验证。
// 控制链路：本 App → WebDriverAgentClient → http://127.0.0.1:8100 → WebDriverAgent Runner。
// 规则：
//   - 执行前先探测 Runner 是否可达，不可达就停下，如实记录失败原因，不再写“已执行”。
//   - 模型回复必须以 ACTION 开头、一次一个动作；解析不到可执行动作时记为“未执行”，不冒充。
//   - 每步先经 Runner 读屏（AX 树），再问模型；执行后重新读屏，对比 AX 树是否变化来验证。
//   - Runner 读不到时退回 ScreenObserver 的 App 内读屏，并写明只能看到本 App 自己。
//   - 敏感操作（付款、删除、发消息、密码、验证码）一律先停下来等确认，不执行。
import Foundation

/// Agent 动作：一次只做一个动作。坐标是 0…1 的归一化坐标，(0,0) 左上，(1,1) 右下。
public enum AgentAction: Hashable {
    case tap(x: Double, y: Double, label: String?)
    case typeText(String)
    case swipeUp
    case swipeDown
    case swipeLeft
    case swipeRight
    case scrollDown
    case scrollUp
    case screenshot
    case wait(seconds: Double)
    case askUser(String)
    case launchApp(bundleID: String)
    case done(String)

    /// 敏感动作：输入密码/验证码。敏感动作与敏感任务一律先停下来等确认。
    public var isSensitive: Bool {
        switch self {
        case .typeText(let text):
            let lower = text.lowercased()
            return lower.contains("密码") || lower.contains("验证码") || lower.contains("password")
        default:
            return false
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

/// 默认自动操作：常规点按、输入、滑动、滚动不用每次跟用户确认，自己连续做下去，做完再告诉用户结果。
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
    private let deviceController: DeviceController

    public init(client: APIClient, observer: ScreenObserver = ScreenObserver(), deviceController: DeviceController = WebDriverAgentClient()) {
        self.client = client; self.observer = observer; self.deviceController = deviceController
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
        case .launchApp(let bundleID):
            return "正在打开 App：\(bundleID)"
        case .done(let summary):
            return "正在完成任务：\(String(summary.prefix(40)))"
        }
    }

    public func run(task: String) async {
        isRunning = true
        steps = []
        isPaused = false
        currentStepText = ""
        currentActionText = "正在检查控制通道……"
        defer { isRunning = false }
        var finished = false

        // 先探测 Runner 是否可达：不可达就停下，如实记录，不再假装已执行。
        switch await deviceController.probe() {
        case .reachable:
            break
        case .unreachable(let reason):
            let message = "Runner 不可达，已停止：\(reason)。请先去设置页完成 Poki 配对。"
            currentActionText = message
            steps.append(AgentStep(index: 0, action: .askUser(message), thought: "", result: "未执行：控制通道未通"))
            return
        }

        var messages: [ChatMessage] = [
            ChatMessage(role: "system", content: Self.systemPrompt),
            ChatMessage(role: "user", content: task)
        ]
        for i in 0..<maxSteps {
            await waitIfPaused()
            currentStepText = "第 \(i + 1) 步，共 \(maxSteps) 步"
            currentActionText = "正在查看屏幕，决定下一步……"
            // 每步先经 Runner 读屏（AX 树），再问模型。
            let screen = await readScreen()
            messages.append(ChatMessage(role: "user", content: "当前屏幕：\n\(String(screen.text.prefix(8000)))"))
            if messages.count > 12 {
                // 只保留最近的对话，系统提示与任务不动。
                messages = Array(messages.prefix(2)) + Array(messages.suffix(10))
            }
            let reply: String
            do {
                reply = try await client.chat(messages: messages)
            } catch {
                currentActionText = "模型调用失败，已停止：\(error.localizedDescription)"
                finished = true
                break
            }
            messages.append(ChatMessage(role: "assistant", content: reply))
            // 模型回复必须以 ACTION 开头、一次一个动作；解析不到就记为未执行。
            guard let action = parseAction(from: reply) else {
                steps.append(AgentStep(index: i, action: .askUser(reply), thought: reply, result: "未执行：模型未给出可执行的动作（需以 ACTION 开头，一次一个动作）"))
                messages.append(ChatMessage(role: "user", content: "上一步未执行：没有解析到 ACTION 动作。请只按 ACTION 格式给一个动作。"))
                currentActionText = "模型未给出可执行的动作，继续尝试……"
                continue
            }
            // 敏感操作先停下来等确认，不执行。
            if needsConfirmation(action, taskText: task) {
                steps.append(AgentStep(index: i, action: action, thought: reply, result: "未执行：敏感操作，需你先确认"))
                currentActionText = "已停下等你确认：\(describe(action: action))"
                finished = true
                break
            }
            if case .done(let summary) = action {
                steps.append(AgentStep(index: i, action: action, thought: reply, result: "已完成：\(summary)"))
                currentActionText = "任务完成"
                finished = true
                break
            }
            if case .askUser(let question) = action {
                steps.append(AgentStep(index: i, action: action, thought: reply, result: "未执行：等你回答"))
                currentActionText = "需要你回答：\(question)"
                finished = true
                break
            }
            currentActionText = describe(action: action)
            do {
                try await execute(action)
                let verification = await verifyScreenChange(before: screen.axTree)
                steps.append(AgentStep(index: i, action: action, thought: reply, result: "已执行；\(verification)"))
                messages.append(ChatMessage(role: "user", content: "上一步已执行：\(describe(action: action))。\(verification)"))
            } catch {
                let message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
                steps.append(AgentStep(index: i, action: action, thought: reply, result: "未执行：\(message)"))
                messages.append(ChatMessage(role: "user", content: "上一步执行失败：\(message)。请换一个动作重试，或说明做不到。"))
                currentActionText = "执行失败：\(message)"
                if let deviceError = error as? DeviceControlError, case .runnerUnreachable = deviceError {
                    currentActionText = "Runner 不可达，已停止：\(message)"
                    finished = true
                    break
                }
            }
        }
        if !finished {
            currentActionText = "已达最大步数（\(maxSteps) 步），任务未完成"
        }
    }

    // MARK: - 读屏 / 执行 / 验证

    /// 经 Runner 读屏（AX 树 + 截图）；Runner 读不到时退回 App 内读屏，并写明只能看到本 App 自己。
    private func readScreen() async -> (text: String, axTree: String?) {
        do {
            let screen = try await deviceController.readScreen()
            return (screen.screenDescription, screen.axTreeXML)
        } catch {
            let message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            let fallback = await observer.describe()
            return ("经 Runner 读屏失败（\(message)），改用 App 内读屏（只能看到本 App 自己的界面）：\(fallback)", nil)
        }
    }

    /// 执行后重新读屏验证：对比执行前后的 AX 树，屏幕变了才算动作生效。
    private func verifyScreenChange(before: String?) async -> String {
        guard let before else { return "未验证：执行前没有读到屏幕" }
        do {
            let after = try await deviceController.readScreen()
            if after.axTreeXML == before {
                return "验证：执行后屏幕无变化，请检查动作是否生效"
            }
            return "验证：已重新读屏，屏幕已变化"
        } catch {
            return "验证失败：执行后读屏出错：\((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)"
        }
    }

    /// 经真实控制通道执行一个动作。抛出的错误由调用方如实记录，不写成“已执行”。
    private func execute(_ action: AgentAction) async throws {
        switch action {
        case .tap(let x, let y, _):
            try await deviceController.tap(at: DevicePoint(x: x, y: y))
        case .typeText(let text):
            try await deviceController.typeText(text)
        case .swipeUp:
            try await deviceController.swipe(from: DevicePoint(x: 0.5, y: 0.7), to: DevicePoint(x: 0.5, y: 0.3), duration: 0.4)
        case .swipeDown:
            try await deviceController.swipe(from: DevicePoint(x: 0.5, y: 0.3), to: DevicePoint(x: 0.5, y: 0.7), duration: 0.4)
        case .swipeLeft:
            try await deviceController.swipe(from: DevicePoint(x: 0.7, y: 0.5), to: DevicePoint(x: 0.3, y: 0.5), duration: 0.4)
        case .swipeRight:
            try await deviceController.swipe(from: DevicePoint(x: 0.3, y: 0.5), to: DevicePoint(x: 0.7, y: 0.5), duration: 0.4)
        case .scrollDown:
            try await deviceController.swipe(from: DevicePoint(x: 0.5, y: 0.7), to: DevicePoint(x: 0.5, y: 0.3), duration: 0.4)
        case .scrollUp:
            try await deviceController.swipe(from: DevicePoint(x: 0.5, y: 0.3), to: DevicePoint(x: 0.5, y: 0.7), duration: 0.4)
        case .screenshot:
            _ = try await deviceController.readScreen()
        case .wait(let seconds):
            try await Task.sleep(nanoseconds: UInt64(max(0, seconds) * 1_000_000_000))
        case .launchApp(let bundleID):
            try await deviceController.launchApp(bundleID: bundleID)
        case .askUser, .done:
            break
        }
    }

    /// 严格解析模型回复：只认以 ACTION 开头的一行，一次一个动作。
    /// 格式：ACTION tap 0.50 0.30 [标签] / ACTION type 文字 / ACTION swipe up|down|left|right /
    /// ACTION scroll up|down / ACTION screenshot / ACTION wait 3 /
    /// ACTION launch <bundleID> / ACTION ask 问题 / ACTION done 总结。
    private func parseAction(from reply: String) -> AgentAction? {
        for rawLine in reply.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard line.hasPrefix("ACTION ") else { continue }
            let rest = String(line.dropFirst("ACTION ".count)).trimmingCharacters(in: .whitespaces)
            let parts = rest.split(separator: " ", omittingEmptySubsequences: true)
            guard let verb = parts.first.map({ String($0).lowercased() }) else { continue }
            switch verb {
            case "tap":
                guard parts.count >= 3,
                      let x = Double(String(parts[1])),
                      let y = Double(String(parts[2])) else { return nil }
                let label = parts.count > 3 ? parts[3...].joined(separator: " ") : nil
                return .tap(x: x, y: y, label: label)
            case "type":
                let text = rest.dropFirst("type".count).trimmingCharacters(in: .whitespaces)
                return text.isEmpty ? nil : .typeText(text)
            case "swipe":
                guard parts.count >= 2 else { return nil }
                switch String(parts[1]).lowercased() {
                case "up": return .swipeUp
                case "down": return .swipeDown
                case "left": return .swipeLeft
                case "right": return .swipeRight
                default: return nil
                }
            case "scroll":
                guard parts.count >= 2 else { return nil }
                switch String(parts[1]).lowercased() {
                case "up": return .scrollUp
                case "down": return .scrollDown
                default: return nil
                }
            case "screenshot":
                return .screenshot
            case "wait":
                let seconds = parts.count >= 2 ? Double(String(parts[1])) ?? 2 : 2
                return .wait(seconds: seconds)
            case "launch":
                guard parts.count >= 2 else { return nil }
                return .launchApp(bundleID: String(parts[1]))
            case "ask":
                let question = rest.dropFirst("ask".count).trimmingCharacters(in: .whitespaces)
                return question.isEmpty ? nil : .askUser(question)
            case "done":
                let summary = rest.dropFirst("done".count).trimmingCharacters(in: .whitespaces)
                return .done(summary.isEmpty ? "已完成" : summary)
            default:
                return nil
            }
        }
        return nil
    }

    private static let systemPrompt = """
    你是 iPhone 上的 Mobile DeepSeek Harness（简称 DSH）Agent。你在真机上操控 iPhone：每次先看屏幕（我会把当前屏幕的 AX 树发给你），再决定下一步动作。
    你每次只输出一个动作，格式严格是下面一种，写在一行，开头必须是 ACTION：
    ACTION tap 0.50 0.30
    ACTION tap 0.50 0.30 搜索框
    ACTION type 要输入的文字
    ACTION swipe up
    ACTION swipe down
    ACTION swipe left
    ACTION swipe right
    ACTION scroll up
    ACTION scroll down
    ACTION screenshot
    ACTION wait 3
    ACTION launch com.apple.MobileSMS
    ACTION ask 需要问用户的问题
    ACTION done 任务已完成，简述结果
    坐标是 0 到 1 的归一化坐标，(0,0) 是左上角，(1,1) 是右下角；只点屏幕上真实存在的元素，不要猜坐标。
    一次只给一个动作，不要在回复里解释，也不要输出多余文字；付款、删除、发消息等敏感操作会先停下来问用户，你只管按格式给动作。
    """
}
