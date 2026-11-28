import SwiftUI

// UI token 见 DESIGN.md「设计来源：Apple DESIGN.md」一节与 Sources/LiquidGlass.swift 的 AppleToken。
// 参考 ChatGPT、Claude、Grok、Gemini、Muse（Meta 的 Muse）聊天页共通做法：顶部简洁，
// 中间是小鲸鱼标志与一行状态小字，不堆灰色大卡片；对方消息用浅色卡片、自己消息用蓝色气泡，
// 文字用墨色 #1d1d1f、次要文字 #7a7a7a；液态玻璃用在导航栏、输入框、悬浮状态栏、侧边栏与所有滑块。
// 键盘修复：底部导航栏加 .ignoresSafeArea(.keyboard) 固定在屏幕底部，不被键盘顶上去；
// 输入框留在内容区、用键盘工具栏（完成按钮）避让，只有输入框和消息列表跟着键盘往上顶。
// 侧边栏：左滑或点左上角菜单按钮打开，里面是新对话、历史记录、主聊天、设置入口。

// MARK: - App 入口

@main
struct DSHiOSApp: App {
    @StateObject private var prefs = DSHPreferences()
    @StateObject private var store = ConversationStore()
    @StateObject private var speech = SpeechService()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(prefs)
                .environmentObject(store)
                .environmentObject(speech)
                .preferredColorScheme(prefs.appearance.colorScheme)
        }
    }
}

// MARK: - 主界面：液态玻璃滑动导航 + 侧边栏

struct ContentView: View {
    @State private var tab = 0
    @State private var sidebarOpen = false
    @StateObject private var settings = AppSettings()
    @StateObject private var agent: AgentLoop
    @EnvironmentObject private var prefs: DSHPreferences
    @EnvironmentObject private var store: ConversationStore
    @Namespace private var tabNamespace

    init() {
        let settings = AppSettings()
        _settings = StateObject(wrappedValue: settings)
        _agent = StateObject(wrappedValue: AgentLoop(client: APIClient(provider: settings.provider, apiKey: settings.apiKey, model: settings.model)))
    }

    var body: some View {
        ZStack(alignment: .leading) {
            Group {
                if tab == 0 {
                    ChatView(
                        settings: settings,
                        agent: agent,
                        onOpenSidebar: { withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { sidebarOpen = true } },
                        onNewConversation: startNewConversation
                    )
                } else if tab == 1 {
                    TasksView(settings: settings, agent: agent, onOpenConversation: { conversationID in
                        store.select(conversationID)
                        tab = 0
                    })
                } else {
                    SettingsView(settings: settings)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                GlassTabBar {
                    tabButton(index: 0, title: prefs.t("聊天", "Chat"), icon: "message.fill")
                    tabButton(index: 1, title: prefs.t("任务", "Tasks"), icon: "list.bullet")
                    tabButton(index: 2, title: prefs.t("设置", "Settings"), icon: "gearshape.fill")
                }
                .ignoresSafeArea(.keyboard)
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

            if sidebarOpen {
                Color.black.opacity(0.25)
                    .ignoresSafeArea()
                    .onTapGesture { withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { sidebarOpen = false } }
            }
            SidebarView(
                selectedTab: tab,
                onSelectTab: { selected in
                    tab = selected
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { sidebarOpen = false }
                },
                onNewConversation: startNewConversation,
                onClose: { withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { sidebarOpen = false } }
            )
            .offset(x: sidebarOpen ? 0 : -320)
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: sidebarOpen)
        .gesture(
            DragGesture(minimumDistance: 24)
                .onEnded { value in
                    if value.translation.width > 60 {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { sidebarOpen = true }
                    } else if value.translation.width < -60 {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { sidebarOpen = false }
                    }
                }
        )
        .onAppear { _ = store.ensureCurrent() }
    }

    private func startNewConversation() {
        _ = store.newConversation()
        tab = 0
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { sidebarOpen = false }
    }

    @ViewBuilder
    private func tabButton(index: Int, title: String, icon: String) -> some View {
        Button(action: { withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) { tab = index } }) {
            Label(title, systemImage: icon)
                .font(AppleToken.bodyFont)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
                .background {
                    if tab == index {
                        Color.clear
                            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 14, style: .continuous)).glassEffectID("tabGlass", in: tabNamespace).glassEffectTransition(.matchedGeometry)
                    }
                }
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
        .frame(minWidth: 44, minHeight: 44)
        .foregroundStyle(tab == index ? AppleToken.actionBlue : AppleToken.secondaryText)
    }
}

// MARK: - 侧边栏：新对话、历史记录、主聊天、设置入口

struct SidebarView: View {
    @EnvironmentObject private var prefs: DSHPreferences
    @EnvironmentObject private var store: ConversationStore
    let selectedTab: Int
    let onSelectTab: (Int) -> Void
    let onNewConversation: () -> Void
    let onClose: () -> Void
    @Namespace private var sidebarNamespace

    var body: some View {
        VStack(alignment: .leading, spacing: AppleToken.spacing12) {
            HStack {
                Text("Mobile DeepSeek Harness").font(AppleToken.headlineFont).lineLimit(1).minimumScaleFactor(0.8).foregroundStyle(AppleToken.ink)
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AppleToken.secondaryText)
                        .frame(width: 30, height: 30)
                        .liquidGlassCircle()
                }
                .buttonStyle(.plain)
            }
            Button(action: onNewConversation) {
                Label(prefs.t("新对话", "New chat"), systemImage: "square.and.pencil")
                    .font(AppleToken.bodyFont)
                    .foregroundStyle(AppleToken.actionBlue)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.plain)
            .liquidGlassCapsule()
            VStack(spacing: 4) {
                sidebarOption(index: 0, title: prefs.t("主聊天", "Chat"), icon: "message.fill")
                sidebarOption(index: 2, title: prefs.t("设置", "Settings"), icon: "gearshape.fill")
            }
            Text(prefs.t("历史记录", "History"))
                .font(AppleToken.headlineFont)
                .foregroundStyle(AppleToken.secondaryText)
                .padding(.top, AppleToken.spacing8)
            ScrollView {
                VStack(spacing: 4) {
                    ForEach(store.conversations) { conversation in
                        HStack(spacing: 8) {
                            Button(action: { store.select(conversation.id); onSelectTab(0) }) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(store.displayTitle(conversation, prefs: prefs))
                                        .font(AppleToken.bodyFont)
                                        .foregroundStyle(AppleToken.ink)
                                        .lineLimit(1)
                                    Text(conversation.createdAt.formatted(date: .abbreviated, time: .shortened))
                                        .font(AppleToken.footnoteFont)
                                        .foregroundStyle(AppleToken.secondaryText)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                            }
                            .buttonStyle(.plain)
                            Button(action: { store.delete(conversation.id) }) {
                                Image(systemName: "trash")
                                    .font(.system(size: 12))
                                    .foregroundStyle(AppleToken.secondaryText)
                            }
                            .buttonStyle(.plain)
                            .padding(.trailing, 10)
                        }
                        .background {
                            if store.currentID == conversation.id {
                                Color.clear
                                    .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 12, style: .continuous)).glassEffectID("historyGlass", in: sidebarNamespace).glassEffectTransition(.matchedGeometry)
                            }
                        }
                    }
                    if store.conversations.isEmpty {
                        Text(prefs.t("还没有对话记录", "No conversations yet"))
                            .font(AppleToken.footnoteFont)
                            .foregroundStyle(AppleToken.secondaryText)
                            .padding(.top, 8)
                    }
                }
            }
            Spacer()
        }
        .padding(AppleToken.spacing17)
        .frame(width: 300)
        .frame(maxHeight: .infinity)
        .liquidGlass(cornerRadius: 0)
        .overlay(alignment: .trailing) { Rectangle().fill(AppleToken.hairline).frame(width: 0.5) }
    }

    @ViewBuilder
    private func sidebarOption(index: Int, title: String, icon: String) -> some View {
        Button(action: { onSelectTab(index) }) {
            HStack(spacing: 10) {
                Image(systemName: icon).font(.system(size: 15, weight: .semibold))
                Text(title).font(AppleToken.bodyFont)
            }
            .foregroundStyle(selectedTab == index ? AppleToken.actionBlue : AppleToken.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background {
                if selectedTab == index {
                    Color.clear
                        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 12, style: .continuous)).glassEffectID("sidebarTabGlass", in: sidebarNamespace).glassEffectTransition(.matchedGeometry)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 顶部悬浮状态栏（只在运行时出现）

private struct AgentStatusBar: View {
    @ObservedObject var agent: AgentLoop

    var body: some View {
        if agent.isRunning || agent.isPaused {
            HStack(spacing: AppleToken.spacing8) {
                Image(systemName: agent.isPaused ? "pause.fill" : "bolt.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppleToken.actionBlue)
                Text(agent.currentStepText.isEmpty ? "执行中…" : agent.currentStepText)
                    .font(AppleToken.bodyFont)
                    .foregroundStyle(AppleToken.ink)
                    .lineLimit(1)
                Spacer()
                Button(agent.isPaused ? "继续" : "暂停") {
                    if agent.isPaused { agent.resume() } else { agent.pause() }
                }
                .buttonStyle(AppleSecondaryButtonStyle())
            }
            .padding(AppleToken.spacing12)
            .liquidGlass()
        }
    }
}

// MARK: - 模型服务设置

final class AppSettings: ObservableObject {
    @Published var providerID = "deepseek"
    @Published var apiKey = ""
    @Published var model = "deepseek-chat"
    @Published var autonomousMode = true

    var provider: ProviderPreset {
        allProviders.first(where: { $0.id == providerID }) ?? allProviders[5]
    }
}

// MARK: - 聊天页

struct ChatView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var agent: AgentLoop
    let onOpenSidebar: () -> Void
    let onNewConversation: () -> Void
    @EnvironmentObject private var prefs: DSHPreferences
    @EnvironmentObject private var store: ConversationStore
    @EnvironmentObject private var speech: SpeechService
    @State private var inputText = ""
    @FocusState private var isInputFocused: Bool
    @State private var messages: [ChatMessage] = []
    @State private var isSpeakingReply = false
    @State private var justCompleted = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: AppleToken.spacing12) {
                Button(action: onOpenSidebar) {
                    Image(systemName: "line.3.horizontal")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(AppleToken.ink)
                        .frame(width: 38, height: 38)
                }
                .buttonStyle(.plain)
                .liquidGlassCircle()
                .accessibilityLabel(prefs.t("打开侧边栏", "Open sidebar"))
                Spacer()
                Text("Mobile DeepSeek Harness").font(AppleToken.headlineFont).lineLimit(1).minimumScaleFactor(0.8).foregroundStyle(AppleToken.ink)
                Spacer()
                Button(action: onNewConversation) {
                    Label(prefs.t("新对话", "New chat"), systemImage: "square.and.pencil")
                        .font(AppleToken.bodyFont)
                        .foregroundStyle(AppleToken.actionBlue)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
                .liquidGlassCapsule()
                .accessibilityLabel(prefs.t("新对话", "New chat"))
            }
            .padding(.horizontal, AppleToken.spacing17)
            .padding(.top, AppleToken.spacing8)

            WhaleStatusView(agent: agent, speaking: speech.isSpeaking || isSpeakingReply, justCompleted: justCompleted)

            ScrollView {
                VStack(alignment: .leading, spacing: AppleToken.spacing12) {
                    if messages.isEmpty {
                        Text(prefs.t("你好，我是", "Hi, I'm") + " " + prefs.displayName)
                            .font(AppleToken.titleFont)
                            .foregroundStyle(AppleToken.ink)
                            .padding(.top, AppleToken.spacing24)
                        Text(prefs.effectiveGreeting)
                            .font(AppleToken.bodyFont)
                            .foregroundStyle(AppleToken.secondaryText)
                        Text(prefs.t("说一个任务，我来做：比如「打开微信，给张三发消息：我到了」", "Tell me a task and I'll do it, for example: \"Open WeChat and message Zhang San: I'm here\""))
                            .font(AppleToken.bodyFont)
                            .foregroundStyle(AppleToken.secondaryText)
                        Text(prefs.t("打开「自动执行」，我会一步步做完。", "Turn on \"Auto-run\" and I'll finish it step by step."))
                            .font(AppleToken.footnoteFont)
                            .foregroundStyle(AppleToken.secondaryText)
                    }
                    ForEach(messages, id: \.self) { message in
                        if message.role == "user" {
                            HStack {
                                Spacer()
                                Text(message.content)
                                    .font(AppleToken.bodyFont)
                                    .foregroundStyle(Color.white)
                                    .padding(.horizontal, AppleToken.spacing12)
                                    .padding(.vertical, AppleToken.spacing8)
                                    .background(AppleToken.actionBlue, in: RoundedRectangle(cornerRadius: AppleToken.radiusMD, style: .continuous))
                            }
                        } else {
                            Text(message.content)
                                .font(AppleToken.bodyFont)
                                .foregroundStyle(AppleToken.ink)
                                .padding(AppleToken.spacing12)
                                .background(AppleToken.white, in: RoundedRectangle(cornerRadius: AppleToken.radiusMD, style: .continuous))
                        }
                    }
                }
                .padding(.horizontal, AppleToken.spacing17)
                .padding(.bottom, AppleToken.spacing24)
            }
            .scrollDismissesKeyboard(.interactively)

            // 输入框：留在内容区，键盘弹起时跟着往上顶；长按语音按钮说话转文字。
            HStack(spacing: AppleToken.spacing8) {
                Button(action: {}) {
                    Image(systemName: speech.isListening ? "mic.fill" : "mic")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(speech.isListening ? Color.white : AppleToken.actionBlue)
                        .frame(width: 44, height: 44)
                        .background(speech.isListening ? AppleToken.actionBlue : Color.clear, in: Circle())
                }
                .buttonStyle(.plain)
                .liquidGlassCircle()
                .accessibilityLabel(prefs.t("按住说话", "Hold to speak"))
                .simultaneousGesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in
                            if !speech.isListening { speech.startListening(language: prefs.language) }
                        }
                        .onEnded { _ in speech.stopListening() }
                )

                TextField(prefs.t("给 DSH 发消息…", "Message DSH…"), text: $inputText)
                    .font(AppleToken.bodyFont)
                    .focused($isInputFocused)
                    .submitLabel(.send)
                    .onSubmit { send() }
                    .padding(.horizontal, AppleToken.spacing12)
                    .frame(height: 44)
                    .liquidGlassCapsule()

                Button(action: { send() }) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Color.white)
                        .frame(width: 36, height: 36)
                }
                .buttonStyle(ApplePrimaryButtonStyle())
                .disabled(inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, AppleToken.spacing17)
            .padding(.vertical, AppleToken.spacing8)
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button(prefs.t("完成", "Done")) { isInputFocused = false }
            }
        }
        .onAppear {
            loadCurrentMessages()
            speech.onFinalTranscript = { text in send(text) }
        }
        .onChange(of: store.currentID) { _ in loadCurrentMessages() }
        .onChange(of: speech.liveTranscript) { newValue in
            if speech.isListening { inputText = newValue }
        }
        .onChange(of: speech.isSpeaking) { newValue in
            if !newValue { isSpeakingReply = false }
        }
    }

    private func loadCurrentMessages() {
        if let current = store.current {
            messages = current.messages
        } else {
            messages = []
        }
    }

    private func send(_ spokenText: String? = nil) {
        let text = (spokenText ?? inputText).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        _ = store.ensureCurrent()
        messages.append(ChatMessage(role: "user", content: text))
        store.updateCurrent(messages: messages)
        inputText = ""
        justCompleted = false
        Task {
            await agent.run(task: text)
            await MainActor.run {
                justCompleted = true
                if prefs.voiceBroadcastEnabled {
                    let reply = agent.currentStepText.isEmpty ? prefs.t("任务完成了", "Task done") : agent.currentStepText
                    speech.speak(reply, language: prefs.language)
                    isSpeakingReply = true
                }
            }
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            await MainActor.run {
                justCompleted = false
                isSpeakingReply = false
            }
        }
    }
}

// MARK: - 任务页：液态玻璃筛选

private enum TaskFilter: String, CaseIterable {
    case all = "all"
    case running = "running"
    case done = "done"
    case upcoming = "upcoming"

    func title(prefs: DSHPreferences) -> String {
        switch self {
        case .all: return prefs.t("全部", "All")
        case .running: return prefs.t("进行中", "Running")
        case .done: return prefs.t("已完成", "Done")
        case .upcoming: return prefs.t("未开始", "Not started")
        }
    }
}

struct TasksView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var agent: AgentLoop
    let onOpenConversation: (UUID) -> Void
    @EnvironmentObject private var prefs: DSHPreferences
    @EnvironmentObject private var store: ConversationStore
    @State private var filter: TaskFilter = .all

    private func status(of conversation: ChatConversation) -> TaskFilter {
        if store.currentID == conversation.id && agent.isRunning { return .running }
        if conversation.messages.isEmpty { return .upcoming }
        return .done
    }

    private var filteredConversations: [ChatConversation] {
        store.conversations.filter { filter == .all || status(of: $0) == filter }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppleToken.spacing24) {
                Text(prefs.t("任务", "Tasks"))
                    .font(AppleToken.titleFont)
                    .foregroundStyle(AppleToken.ink)
                    .padding(.top, AppleToken.spacing17)
                GlassSegmentedControl(selection: $filter, options: TaskFilter.allCases, title: { $0.title(prefs: prefs) }, icon: { option in
                    switch option {
                    case .all: return "list.bullet"
                    case .running: return "bolt.fill"
                    case .done: return "checkmark.circle.fill"
                    case .upcoming: return "clock"
                    }
                })
                if filteredConversations.isEmpty {
                    Text(store.conversations.isEmpty
                        ? prefs.t("还没有任务。先在聊天页说一个任务，我来做。", "No tasks yet. Tell me a task in Chat and I'll do it.")
                        : prefs.t("这个筛选下没有任务。", "No tasks in this filter."))
                        .font(AppleToken.bodyFont)
                        .foregroundStyle(AppleToken.secondaryText)
                }
                ForEach(filteredConversations) { conversation in
                    Button(action: { onOpenConversation(conversation.id) }) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(store.displayTitle(conversation, prefs: prefs))
                                    .font(AppleToken.bodyFont)
                                    .foregroundStyle(AppleToken.ink)
                                    .lineLimit(1)
                                Text(conversation.createdAt.formatted(date: .abbreviated, time: .shortened))
                                    .font(AppleToken.footnoteFont)
                                    .foregroundStyle(AppleToken.secondaryText)
                            }
                            Spacer()
                            statusPill(status(of: conversation))
                        }
                        .padding(AppleToken.spacing12)
                    }
                    .buttonStyle(.plain)
                    .liquidGlass()
                }
            }
            .padding(.horizontal, AppleToken.spacing17)
            .padding(.bottom, AppleToken.spacing24)
        }
    }

    @ViewBuilder
    private func statusPill(_ status: TaskFilter) -> some View {
        Text(status.title(prefs: prefs))
            .font(AppleToken.footnoteFont)
            .foregroundStyle(status == .running ? AppleToken.actionBlue : AppleToken.secondaryText)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .liquidGlassCapsule()
    }
}

// MARK: - 设置页

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    @EnvironmentObject private var prefs: DSHPreferences
    @State private var showKey = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppleToken.spacing24) {
                Text(prefs.t("设置", "Settings"))
                    .font(AppleToken.titleFont)
                    .foregroundStyle(AppleToken.ink)
                    .padding(.top, AppleToken.spacing17)

                settingsSection(title: prefs.t("语言", "Language")) {
                    GlassSegmentedControl(
                        selection: Binding(get: { prefs.language }, set: { prefs.language = $0 }),
                        options: DSHLanguage.allCases,
                        title: { $0.title }
                    )
                    Text(prefs.t("切换后，聊天、任务、设置等界面文字会跟着变。", "Switching updates the text across Chat, Tasks and Settings."))
                        .font(AppleToken.footnoteFont)
                        .foregroundStyle(AppleToken.secondaryText)
                }

                settingsSection(title: prefs.t("外观", "Appearance")) {
                    GlassSegmentedControl(
                        selection: Binding(get: { prefs.appearance }, set: { prefs.appearance = $0 }),
                        options: DSHAppearance.allCases,
                        title: { $0.title(prefs: prefs) },
                        icon: { option in
                            switch option {
                            case .light: return "sun.max.fill"
                            case .dark: return "moon.fill"
                            case .system: return "circle.lefthalf.filled"
                            }
                        }
                    )
                    Text(prefs.t("深色下液态玻璃同样带折射与边缘高光。", "Liquid glass keeps its refraction and edge highlights in Dark mode."))
                        .font(AppleToken.footnoteFont)
                        .foregroundStyle(AppleToken.secondaryText)
                }

                settingsSection(title: prefs.t("个性化", "Personalization")) {
                    HStack {
                        Text(prefs.t("名字", "Name")).font(AppleToken.bodyFont).foregroundStyle(AppleToken.ink)
                        Spacer()
                        TextField(prefs.t("小鲸鱼", "Little Whale"), text: $prefs.userName)
                            .multilineTextAlignment(.trailing)
                            .font(AppleToken.bodyFont)
                    }
                    Divider()
                    VStack(alignment: .leading, spacing: 4) {
                        Text(prefs.t("问候语", "Greeting")).font(AppleToken.bodyFont).foregroundStyle(AppleToken.ink)
                        TextField(prefs.t("你好，我是小鲸鱼。", "Hi, I'm the little whale."), text: $prefs.greeting, axis: .vertical)
                            .font(AppleToken.bodyFont)
                            .lineLimit(3)
                    }
                    Divider()
                    Text(prefs.t("小鲸鱼样式", "Whale style")).font(AppleToken.bodyFont).foregroundStyle(AppleToken.ink)
                    GlassSegmentedControl(
                        selection: Binding(get: { prefs.whaleStyle }, set: { prefs.whaleStyle = $0 }),
                        options: WhaleStyle.allCases,
                        title: { $0.title(prefs: prefs) }
                    )
                    Text(prefs.t("小鲸鱼颜色", "Whale color")).font(AppleToken.bodyFont).foregroundStyle(AppleToken.ink)
                    GlassSegmentedControl(
                        selection: Binding(get: { prefs.whaleColorChoice }, set: { prefs.whaleColorChoice = $0 }),
                        options: WhaleColorChoice.allCases,
                        title: { $0.title(prefs: prefs) }
                    )
                    PixelWhaleView(state: .idle, style: prefs.whaleStyle, color: prefs.whaleColor)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 4)
                }

                settingsSection(title: prefs.t("语音", "Voice")) {
                    GlassToggleRow(
                        title: prefs.t("语音播报", "Voice replies"),
                        subtitle: prefs.t("打开后，DSH 回复的话用语音读出来。", "When on, DSH reads its replies out loud."),
                        icon: "speaker.wave.2.fill",
                        isOn: $prefs.voiceBroadcastEnabled
                    )
                    Divider()
                    Text(prefs.t("按住说话：在聊天页输入框旁边的语音按钮上按住说话，松开后识别到的文字会发出去。", "Hold to speak: hold the mic button next to the chat input, and the recognized text is sent when you let go."))
                        .font(AppleToken.footnoteFont)
                        .foregroundStyle(AppleToken.secondaryText)
                }

                settingsSection(title: prefs.t("模型服务", "Model service")) {
                    Picker(prefs.t("服务商", "Provider"), selection: $settings.providerID) {
                        ForEach(allProviders) { provider in
                            Text(provider.name).tag(provider.id)
                        }
                    }
                    .pickerStyle(.menu)
                    HStack {
                        Text("API Key").font(AppleToken.bodyFont).foregroundStyle(AppleToken.ink)
                        Spacer()
                        if showKey {
                            TextField("sk-...", text: $settings.apiKey)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled(true)
                                .multilineTextAlignment(.trailing)
                                .font(AppleToken.bodyFont)
                        } else {
                            SecureField("sk-...", text: $settings.apiKey)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled(true)
                                .multilineTextAlignment(.trailing)
                                .font(AppleToken.bodyFont)
                        }
                        Button(action: { showKey.toggle() }) {
                            Image(systemName: showKey ? "eye.slash" : "eye")
                                .foregroundStyle(AppleToken.secondaryText)
                        }
                        .buttonStyle(.plain)
                    }
                    HStack {
                        Text(prefs.t("模型", "Model")).font(AppleToken.bodyFont).foregroundStyle(AppleToken.ink)
                        Spacer()
                        TextField("deepseek-chat", text: $settings.model)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled(true)
                            .multilineTextAlignment(.trailing)
                            .font(AppleToken.bodyFont)
                    }
                    GlassToggleRow(
                        title: prefs.t("自动执行", "Auto-run"),
                        subtitle: prefs.t("打开后，DSH 会一步步做完任务。", "When on, DSH finishes tasks step by step."),
                        icon: "bolt.fill",
                        isOn: $settings.autonomousMode
                    )
                }

                settingsSection(title: prefs.t("配对设置：用 Poki 的方法操控 iPhone", "Pairing: control iPhone like Poki")) {
                    HStack {
                        Text(prefs.t("已完成", "Done") + " \(prefs.pairingCompletedCount)/\(pairingSteps.count)")
                            .font(AppleToken.bodyFont)
                            .foregroundStyle(AppleToken.ink)
                        Spacer()
                        if prefs.pairingAllDone {
                            Text(prefs.t("已全部完成", "All done"))
                                .font(AppleToken.footnoteFont)
                                .foregroundStyle(AppleToken.actionBlue)
                        }
                    }
                    HStack(spacing: 6) {
                        ForEach(pairingSteps) { step in
                            Capsule()
                                .fill(prefs.pairingDone(step.id) ? AppleToken.actionBlue : Color.gray.opacity(0.25))
                                .frame(maxWidth: .infinity)
                                .frame(height: 8)
                        }
                    }
                    ForEach(pairingSteps) { step in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: AppleToken.spacing8) {
                                Text("\(step.id + 1)")
                                    .font(AppleToken.bodyFont)
                                    .foregroundStyle(Color.white)
                                    .frame(width: 24, height: 24)
                                    .background(AppleToken.actionBlue, in: Circle())
                                Text(step.title(prefs: prefs))
                                    .font(AppleToken.bodyFont)
                                    .foregroundStyle(AppleToken.ink)
                                Spacer()
                                GlassCheckButton(isDone: Binding(get: { prefs.pairingDone(step.id) }, set: { prefs.setPairingDone(step.id, $0) }))
                            }
                            Text(step.detail(prefs: prefs))
                                .font(AppleToken.footnoteFont)
                                .foregroundStyle(AppleToken.secondaryText)
                                .padding(.leading, 32)
                            Text(prefs.pairingDone(step.id) ? prefs.t("已完成", "Done") : prefs.t("未完成", "Not done"))
                                .font(AppleToken.footnoteFont)
                                .foregroundStyle(prefs.pairingDone(step.id) ? AppleToken.actionBlue : AppleToken.secondaryText)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .liquidGlassCapsule()
                                .padding(.leading, 32)
                        }
                        if step.id < pairingSteps.count - 1 { Divider() }
                    }
                }
            }
            .padding(.horizontal, AppleToken.spacing17)
            .padding(.bottom, AppleToken.spacing24)
        }
    }

    @ViewBuilder
    private func settingsSection<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: AppleToken.spacing12) {
            Text(title).font(AppleToken.headlineFont).foregroundStyle(AppleToken.secondaryText)
            VStack(alignment: .leading, spacing: AppleToken.spacing12) {
                content()
            }
            .padding(AppleToken.spacing12)
            .liquidGlass()
        }
    }
}
