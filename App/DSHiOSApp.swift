import SwiftUI

// UI token 见 DESIGN.md「设计来源：Apple DESIGN.md」一节与 Sources/LiquidGlass.swift 的 AppleToken。
// Apple token 为底，液态玻璃风格保留：悬浮栏、卡片、按钮、导航、搜索框全部保持液态玻璃。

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
        ZStack(alignment: .bottom) {
            Group {
                if tab == 0 { ChatView(settings: settings, agent: agent) }
                else if tab == 1 { TasksView(settings: settings) }
                else { SettingsView(settings: settings) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            GlassTabBar {
                Button(action: { tab = 0 }) { Label("聊天", systemImage: "message.fill") }
                    .foregroundStyle(tab == 0 ? AppleToken.actionBlue : AppleToken.secondaryText)
                Spacer()
                Button(action: { tab = 1 }) { Label("任务", systemImage: "list.bullet") }
                    .foregroundStyle(tab == 1 ? AppleToken.actionBlue : AppleToken.secondaryText)
                Spacer()
                Button(action: { tab = 2 }) { Label("设置", systemImage: "gearshape.fill") }
                    .foregroundStyle(tab == 2 ? AppleToken.actionBlue : AppleToken.secondaryText)
            }
        }
        .appleCanvasBackground()
        .overlay(alignment: .top) {
            if agent.isRunning {
                AgentStatusBar(agent: agent)
                    .padding(.top, AppleToken.spacing8)
            }
        }
    }
}

/// Agent 执行时的顶端悬浮状态栏：液态玻璃风格，显示当前步骤和当前动作，带暂停/继续按钮。
/// 只在任务进行中显示，没有任务时不显示。
/// 与聊天页顶部的鲸鱼不冲突：鲸鱼在聊天页顶部，悬浮栏只在操控时弹在手机顶端。
private struct AgentStatusBar: View {
    @ObservedObject var agent: AgentLoop

    var body: some View {
        GlassCard {
            HStack(spacing: AppleToken.spacing12) {
                VStack(alignment: .leading, spacing: AppleToken.spacing4) {
                    Text("DSH 正在执行 · \(agent.currentStepText)")
                        .font(AppleToken.headlineFont)
                        .appleTitleTracking()
                        .foregroundStyle(AppleToken.ink)
                    Text(agent.currentActionText)
                        .font(AppleToken.captionFont)
                        .foregroundStyle(AppleToken.secondaryText)
                        .lineLimit(2)
                }
                Spacer()
                Button(agent.isPaused ? "继续" : "暂停") {
                    if agent.isPaused {
                        agent.resume()
                    } else {
                        agent.pause()
                    }
                }
                .buttonStyle(AppleSecondaryButtonStyle())
            }
        }
        .padding(.horizontal, AppleToken.spacing17)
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
    @State private var input = ""
    @State private var messages: [String] = ["你好，我是 DSH。说一个任务，我就自己去做，做完告诉你。"]
    @State private var search = ""
    var body: some View {
        VStack(spacing: AppleToken.spacing12) {
            GlassNavBar("DSH")
            // 聊天页顶部的小鲸鱼：任务运行时浮动、眨眼、呼吸，停下来静止；
            // 下面一行小灰字实时显示 Agent 当前状态。
            WhaleStatusView(agent: agent)
            GlassSearchBar(text: $search)
            ScrollView {
                VStack(alignment: .leading, spacing: AppleToken.spacing12) {
                    ForEach(messages, id: \.self) { m in
                        GlassCard {
                            Text(m)
                                .font(AppleToken.bodyFont)
                                .appleBodyTracking()
                                .foregroundStyle(AppleToken.ink)
                        }
                    }
                }.padding(.horizontal, AppleToken.spacing17)
            }
            HStack(spacing: AppleToken.spacing8) {
                TextField("说一个任务…", text: $input)
                    .font(AppleToken.bodyFont)
                    .foregroundStyle(AppleToken.ink)
                    .padding(.horizontal, AppleToken.spacing17).padding(.vertical, AppleToken.spacing12)
                    .liquidGlassCapsule()
                Button("发送") {
                    if !input.isEmpty {
                        let task = input
                        messages.append("你：\(task)")
                        messages.append("DSH：收到，正在自动执行，常规操作不用你确认，做完告诉你。")
                        input = ""
                        Task { await agent.run(task: task); messages.append("DSH：做完了。") }
                    }
                }
                .buttonStyle(ApplePrimaryButtonStyle())
            }.padding(.horizontal, AppleToken.spacing17)
            Text("自动执行已开（设置里可关）。付款、删除、钱包、密码、验证码、给别人发消息会停下来等你确认。")
                .font(AppleToken.footnoteFont)
                .foregroundStyle(AppleToken.secondaryText)
                .padding(.horizontal, AppleToken.spacing17)
        }.padding(.top, AppleToken.spacing8)
    }
}

struct TasksView: View {
    @ObservedObject var settings: AppSettings
    var body: some View {
        VStack(spacing: AppleToken.spacing12) {
            GlassNavBar("任务")
            GlassCard {
                VStack(alignment: .leading, spacing: AppleToken.spacing8) {
                    Text("暂无进行中的任务").font(AppleToken.headlineFont).foregroundStyle(AppleToken.ink)
                    Text("在聊天里说一个任务，Agent 会一步步做，每一步都记在这里。").font(AppleToken.bodyFont).foregroundStyle(AppleToken.secondaryText)
                }
            }
            GlassCard {
                VStack(alignment: .leading, spacing: AppleToken.spacing8) {
                    Text("示例").font(AppleToken.headlineFont).foregroundStyle(AppleToken.ink)
                    Text("打开备忘录记一条 · 帮我搜一下今天的天气 · 整理一下相册").font(AppleToken.bodyFont).foregroundStyle(AppleToken.secondaryText)
                }
            }
            Spacer()
        }.padding(.horizontal, AppleToken.spacing17).padding(.top, AppleToken.spacing8)
    }
}

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    var body: some View {
        ScrollView {
            VStack(spacing: AppleToken.spacing12) {
                GlassNavBar("设置")
                GlassCard {
                    VStack(alignment: .leading, spacing: AppleToken.spacing12) {
                        Text("模型厂商").font(AppleToken.headlineFont).foregroundStyle(AppleToken.ink)
                        Picker("厂商", selection: $settings.providerID) { ForEach(allProviders) { p in Text("\(p.name)（\(p.region)）").tag(p.id) } }.pickerStyle(.menu)
                        Text(settings.provider.keyHint).font(AppleToken.footnoteFont).foregroundStyle(AppleToken.secondaryText)
                        TextField("API Key（只存在手机本地）", text: $settings.apiKey)
                            .font(AppleToken.bodyFont)
                            .foregroundStyle(AppleToken.ink)
                            .padding(.horizontal, AppleToken.spacing12).padding(.vertical, AppleToken.spacing8)
                            .liquidGlass(cornerRadius: AppleToken.radiusMD)
                        TextField("模型名", text: $settings.model)
                            .font(AppleToken.bodyFont)
                            .foregroundStyle(AppleToken.ink)
                            .padding(.horizontal, AppleToken.spacing12).padding(.vertical, AppleToken.spacing8)
                            .liquidGlass(cornerRadius: AppleToken.radiusMD)
                        Text("当前：\(settings.provider.name) · \(settings.provider.baseURL)").font(AppleToken.footnoteFont).foregroundStyle(AppleToken.secondaryText)
                    }
                }
                GlassCard {
                    VStack(alignment: .leading, spacing: AppleToken.spacing8) {
                        Toggle("自动执行（默认开）", isOn: $settings.autonomousMode)
                            .font(AppleToken.bodyFont)
                            .foregroundStyle(AppleToken.ink)
                            .tint(AppleToken.actionBlue)
                        Text("开着时常规点按、输入、滑动都不用每次确认；付款、删除、钱包、密码、验证码、给别人发消息一定会停下来等你确认。").font(AppleToken.footnoteFont).foregroundStyle(AppleToken.secondaryText)
                    }
                }
                GlassCard {
                    Text("App 名：DSH\n图标：DeepSeek 原图标鲸鱼造型微调后的液态玻璃版，深蓝底色。")
                        .font(AppleToken.bodyFont)
                        .foregroundStyle(AppleToken.ink)
                }
            }.padding(.horizontal, AppleToken.spacing17)
        }.padding(.top, AppleToken.spacing8)
    }
}
