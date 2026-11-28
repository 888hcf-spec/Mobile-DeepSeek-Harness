import SwiftUI


// UI token 见 DESIGN.md「设计来源：Apple DESIGN.md」一节与 Sources/LiquidGlass.swift 的 AppleToken。
// 参考 ChatGPT、Claude、Grok、Gemini、Muse（Meta 的 Muse）聊天页共通做法：顶部简洁，
// 中间是小鲸鱼标志与一行状态小字，不堆灰色大卡片；对方消息用浅色卡片、自己消息用蓝色气泡，
// 文字用墨色 #1d1d1f、次要文字 #7a7a7a；液态玻璃只用在导航栏、输入框、悬浮状态栏。
// 触摸与遮挡修复（按手机实拍图）：Tab 栏用 safeAreaInset 嵌在最底部，内容底部留够它的高度；
// 输入框固定在导航栏上方，键盘弹起时跟着往上顶；顶端悬浮栏只在运行时出现，出现时除暂停/继续按钮外不占触摸；
// 液态玻璃的反光 overlay 在 LiquidGlass.swift 里已加 .allowsHitTesting(false)，不再挡按钮。
@main
struct DSHiOSApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}

struct ContentView: View {
    @State private var tab = 0
    @StateObject private var settings = AppSettings()
    @StateObject private var agent: AgentLoop
    init() {
        let settings = AppSettings()
        _settings = StateObject(wrappedValue: settings)
        _agent = StateObject(wrappedValue: AgentLoop(client: APIClient(provider: settings.provider, apiKey: settings.apiKey, model: settings.model)))
    }
    var body: some View {
        Group {
            if tab == 0 { ChatView(settings: settings, agent: agent) }
            else if tab == 1 { TasksView(settings: settings) }
            else { SettingsView(settings: settings) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            GlassTabBar {
                Button(action: { tab = 0 }) { Label("聊天", systemImage: "message.fill") }
                    .buttonStyle(.plain)
                    .contentShape(Rectangle())
                    .frame(minWidth: 44, minHeight: 44)
                    .foregroundStyle(tab == 0 ? AppleToken.actionBlue : AppleToken.secondaryText)
                Spacer().allowsHitTesting(false)
                Button(action: { tab = 1 }) { Label("任务", systemImage: "list.bullet") }
                    .buttonStyle(.plain)
                    .contentShape(Rectangle())
                    .frame(minWidth: 44, minHeight: 44)
                    .foregroundStyle(tab == 1 ? AppleToken.actionBlue : AppleToken.secondaryText)
                Spacer().allowsHitTesting(false)
                Button(action: { tab = 2 }) { Label("设置", systemImage: "gearshape.fill") }
                    .buttonStyle(.plain)
                    .contentShape(Rectangle())
                    .frame(minWidth: 44, minHeight: 44)
                    .foregroundStyle(tab == 2 ? AppleToken.actionBlue : AppleToken.secondaryText)
            }
            .allowsHitTesting(true)
        }
        .appleCanvasBackground()
        .overlay(alignment: .top) {
            if agent.isRunning {
                AgentStatusBar(agent: agent)
                    .padding(.top, AppleToken.spacing8)
                    .padding(.horizontal, AppleToken.spacing17)
                    .allowsHitTesting(false)
            }
        }
    }
}
/// Agent 执行时的顶端悬浮状态栏：液态玻璃风格，显示当前步骤和当前动作，带暂停/继续按钮。
/// 只在任务进行中显示，没有任务时不显示、不占触摸；出现时文字和空白区不占触摸，只有暂停/继续按钮能点。
/// 与聊天页顶部的鲸鱼不冲突：鲸鱼在聊天页顶部，悬浮栏只在操控时弹在手机顶端。
private struct AgentStatusBar: View {
    @ObservedObject var agent: AgentLoop
    var body: some View {
        GlassCard {
            HStack(spacing: AppleToken.spacing12) {
                VStack(alignment: .leading, spacing: AppleToken.spacing4) {
                    Text("DSH 正在执行 · \(agent.currentStepText)")
                        .font(AppleToken.headlineFont)
                        .foregroundStyle(AppleToken.ink)
                        .lineLimit(1)
                    Text(agent.currentActionText)
                        .font(AppleToken.footnoteFont)
                        .foregroundStyle(AppleToken.secondaryText)
                        .lineLimit(1)
                }
                .allowsHitTesting(false)
                Spacer().allowsHitTesting(false)
                Button(action: { agent.isPaused ? agent.resume() : agent.pause() }) {
                    Text(agent.isPaused ? "继续" : "暂停")
                }
                .buttonStyle(AppleSecondaryButtonStyle())
                .contentShape(Capsule())
                .frame(minWidth: 44, minHeight: 44)
                .allowsHitTesting(true)
            }
        }
        .allowsHitTesting(false)
    }
}

final class AppSettings: ObservableObject {
    @Published var providerID = "deepseek"
    @Published var apiKey = ""
    @Published var model = "deepseek-chat"
    @Published var autonomousMode = true
    var provider: ProviderPreset { allProviders.first(where: { $0.id == providerID }) ?? allProviders[5] }
}

struct ChatView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var agent: AgentLoop
    @State private var inputText = ""
    @FocusState private var isInputFocused: Bool
    @State private var messages: [ChatMessage] = []
    var body: some View {
        VStack(spacing: AppleToken.spacing12) {
            ScrollView {
                VStack(alignment: .leading, spacing: AppleToken.spacing24) {
                    WhaleStatusView(agent: agent)
                        .frame(maxWidth: .infinity)
                        .allowsHitTesting(false)
                        .padding(.top, AppleToken.spacing24)
                    if messages.isEmpty {
                        VStack(spacing: AppleToken.spacing8) {
                            Text("你好，我是 DSH")
                                .font(AppleToken.titleFont)
                                .appleTitleTracking()
                                .foregroundStyle(AppleToken.ink)
                                .multilineTextAlignment(.center)
                            Text("说一个任务，我来做：打开 App、点按、输入、截图、查信息。")
                                .font(AppleToken.bodyFont)
                                .appleBodyTracking()
                                .foregroundStyle(AppleToken.ink)
                                .multilineTextAlignment(.center)
                            Text("默认自动执行，不用每次确认。")
                                .font(AppleToken.bodyFont)
                                .foregroundStyle(AppleToken.secondaryText)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, AppleToken.spacing17)
                    } else {
                        ForEach(messages, id: \.self) { m in
                            if m.role == "user" {
                                HStack { Spacer(); Text(m.content).font(AppleToken.bodyFont).foregroundStyle(.white).padding(.horizontal, AppleToken.spacing17).padding(.vertical, AppleToken.spacing12).background(AppleToken.actionBlue, in: RoundedRectangle(cornerRadius: AppleToken.radiusLG)) }
                            } else {
                                VStack(alignment: .leading, spacing: AppleToken.spacing8) {
                                    Text(m.content).font(AppleToken.bodyFont).foregroundStyle(AppleToken.ink)
                                }
                                .padding(AppleToken.spacing17)
                                .background(AppleToken.white, in: RoundedRectangle(cornerRadius: AppleToken.radiusLG))
                                .overlay(RoundedRectangle(cornerRadius: AppleToken.radiusLG).stroke(AppleToken.hairline, lineWidth: 0.5))
                            }
                        }
                    }
                    Text("自动执行开关（设置里可关）。付款、删除、钱包、密码、验证码、给别人发消息时，会停下来先问你。")
                        .font(AppleToken.footnoteFont)
                        .foregroundStyle(AppleToken.secondaryText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, AppleToken.spacing8)
                        .padding(.bottom, AppleToken.spacing24)
                }
                .padding(.horizontal, AppleToken.spacing17)
            }
            .scrollDismissesKeyboard(.interactively)
            HStack(spacing: AppleToken.spacing8) {
                TextField("说一个任务…", text: $inputText)
                    .font(AppleToken.bodyFont)
                    .foregroundStyle(AppleToken.ink)
                    .submitLabel(.send)
                    .focused($isInputFocused)
                    .onSubmit { send() }
                    .padding(.horizontal, AppleToken.spacing17)
                    .padding(.vertical, AppleToken.spacing12)
                    .frame(minHeight: 48)
                    .background(AppleToken.white, in: Capsule())
                    .liquidGlassCapsule()
                    .allowsHitTesting(true)
                Button(action: send) {
                    Image(systemName: "arrow.up")
                        .font(AppleToken.headlineFont)
                        .foregroundStyle(.white)
                }
                .buttonStyle(ApplePrimaryButtonStyle())
                .contentShape(Capsule())
                .frame(minWidth: 44, minHeight: 44)
                .allowsHitTesting(true)
            }
            .padding(.horizontal, AppleToken.spacing17)
            .padding(.bottom, AppleToken.spacing12)
        }
        .padding(.top, AppleToken.spacing8)
    }
    private func send() {
        let text = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        messages.append(ChatMessage(role: "user", content: text))
        inputText = ""
        Task { await agent.run(task: text) }
    }
}

struct TasksView: View {
    @ObservedObject var settings: AppSettings
    var body: some View {
        VStack(alignment: .leading, spacing: AppleToken.spacing12) {
            Text("任务")
                .font(AppleToken.titleFont)
                .appleTitleTracking()
                .foregroundStyle(AppleToken.ink)
                .padding(.top, AppleToken.spacing24)
            Text("还没有任务")
                .font(AppleToken.headlineFont)
                .foregroundStyle(AppleToken.ink)
            Text("去聊天页说一个任务，DSH 会一步步做给你看。")
                .font(AppleToken.bodyFont)
                .foregroundStyle(AppleToken.secondaryText)
            Spacer().allowsHitTesting(false)
        }
        .padding(.horizontal, AppleToken.spacing17)
        .padding(.top, AppleToken.spacing8)
        .padding(.bottom, AppleToken.spacing32)
    }
}

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppleToken.spacing24) {
                Text("设置")
                    .font(AppleToken.titleFont)
                    .appleTitleTracking()
                    .foregroundStyle(AppleToken.ink)
                    .padding(.top, AppleToken.spacing24)
                VStack(alignment: .leading, spacing: AppleToken.spacing12) {
                    Text("模型服务")
                        .font(AppleToken.headlineFont)
                        .foregroundStyle(AppleToken.ink)
                    Picker("服务商", selection: $settings.providerID) {
                        ForEach(allProviders) { p in Text(p.name).tag(p.id) }
                    }
                    .pickerStyle(.menu)
                    SecureField("API Key", text: $settings.apiKey)
                        .font(AppleToken.bodyFont)
                        .foregroundStyle(AppleToken.ink)
                        .padding(.horizontal, AppleToken.spacing17)
                        .padding(.vertical, AppleToken.spacing12)
                        .frame(minHeight: 44)
                        .background(AppleToken.white, in: RoundedRectangle(cornerRadius: AppleToken.radiusMD))
                        .overlay(RoundedRectangle(cornerRadius: AppleToken.radiusMD).stroke(AppleToken.hairline, lineWidth: 0.5))
                    TextField("模型", text: $settings.model)
                        .font(AppleToken.bodyFont)
                        .foregroundStyle(AppleToken.ink)
                        .padding(.horizontal, AppleToken.spacing17)
                        .padding(.vertical, AppleToken.spacing12)
                        .frame(minHeight: 44)
                        .background(AppleToken.white, in: RoundedRectangle(cornerRadius: AppleToken.radiusMD))
                        .overlay(RoundedRectangle(cornerRadius: AppleToken.radiusMD).stroke(AppleToken.hairline, lineWidth: 0.5))
                    Text("Key 只存在手机本地，不会上传。")
                        .font(AppleToken.footnoteFont)
                        .foregroundStyle(AppleToken.secondaryText)
                }
                .padding(AppleToken.spacing17)
                .background(AppleToken.white, in: RoundedRectangle(cornerRadius: AppleToken.radiusLG))
                .overlay(RoundedRectangle(cornerRadius: AppleToken.radiusLG).stroke(AppleToken.hairline, lineWidth: 0.5))
                Toggle("自动执行，不用每次确认", isOn: $settings.autonomousMode)
                    .font(AppleToken.bodyFont)
                    .foregroundStyle(AppleToken.ink)
                    .padding(AppleToken.spacing17)
                    .background(AppleToken.white, in: RoundedRectangle(cornerRadius: AppleToken.radiusLG))
                    .overlay(RoundedRectangle(cornerRadius: AppleToken.radiusLG).stroke(AppleToken.hairline, lineWidth: 0.5))
            }
            .padding(.horizontal, AppleToken.spacing17)
            .padding(.top, AppleToken.spacing8)
            .padding(.bottom, AppleToken.spacing32)
        }
    }
}
