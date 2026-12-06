import SwiftUI
import PhotosUI
import UIKit
import UniformTypeIdentifiers

// UI token 见 DESIGN.md「设计来源：Apple DESIGN.md」一节与 Sources/LiquidGlass.swift 的 AppleToken。
// 参考 ChatGPT、Claude、Grok、Gemini、Muse（Meta 的 Muse）聊天页共通做法：顶部简洁，
// 中间是小鲸鱼标志与一行状态小字，不堆灰色大卡片；对方消息用浅色卡片、自己消息用蓝色气泡，
// 文字用墨色 #1d1d1f、次要文字 #7a7a7a；液态玻璃用在导航栏、输入框、悬浮状态栏、侧边栏与所有滑块。
// v0.1.7 修复（在 v0.1.6 设计上）：选中块定宽 76×58 贴合当前项、选中白字加粗、未选中低对比灰、抽屉打开时导航栏隐藏；设置/任务标题固定在顶部安全区；语言切换按语言重建视图；小鲸鱼预览用底盘/光晕/描边反映样式颜色；配对按步骤折叠分组、状态分色、按优先级排序；侧边栏滑入动画与抽屉不透明度与打开动画同弹簧。
// 底部导航栏是悬浮在内容上方的深色液态玻璃大胶囊，4 项（聊天 / 任务 / 配对 / 设置），
// 图标在上、文字在下，选中项背后是一块更深色的圆角 18 小块（不是整个胶囊变色）；
// 输入栏也是悬浮胶囊，左边“+”、中间输入、右边麦克风、最右发送键（蓝色玻璃圆 36、上箭头）；
// 点“+”弹出附件菜单（拍照、相册、文件），菜单本身是液态玻璃大圆角卡片；
// 聊天首页内容居中：圆形吉祥物在中间偏上，下面是问候语，大量留白，不顶满屏幕。
// v0.1.6 修复 v0.1.5 实拍的重叠问题：v0.1.5 用 .safeAreaInset 在内容区底部留空间，
// 但它只改安全区、不改 VStack 的布局高度，输入栏仍贴在屏幕底部、被导航栏胶囊盖住，
// 占位文字和发送键从导航栏后面透出来。改成各页根视图用 .padding(.bottom) 做布局预留：
// 聊天页 96（输入栏在上、导航栏在下，中间留 16 空隙）、其他页 88；导航栏定高 72；
// 消息列表在输入栏上方、底部留白，聊天内容不被输入栏和导航栏任何一个盖住。
// 键盘修复：底部导航栏用 .overlay(alignment: .bottom) 固定在屏幕底部，不被键盘顶上去。
// 键盘弹起时导航栏固定在屏幕底部不动，输入框紧贴键盘上方；键盘收起后回到悬浮位置。
// 侧边栏：左滑或点左上角菜单按钮打开，里面是新对话、历史记录、主聊天（设置只留在底部导航栏）。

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
                } else if tab == 2 {
                    PairingView()
                } else {
                    SettingsView(settings: settings)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .bottom) {
                GlassTabBar {
                    tabButton(index: 0, title: prefs.t("聊天", "Chat"), icon: "message.fill")
                    tabButton(index: 1, title: prefs.t("任务", "Tasks"), icon: "list.bullet")
                    tabButton(index: 2, title: prefs.t("配对", "Pairing"), icon: "iphone")
                    tabButton(index: 3, title: prefs.t("设置", "Settings"), icon: "gearshape.fill")
                }
                .frame(height: 72).opacity(sidebarOpen ? 0 : 1).allowsHitTesting(!sidebarOpen).animation(.spring(response: 0.35, dampingFraction: 0.85), value: sidebarOpen).id(prefs.language).ignoresSafeArea(.keyboard)
                .padding(.horizontal, AppleToken.spacing17).padding(.bottom, AppleToken.spacing8)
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
                Color.black.opacity(0.45)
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
            .offset(x: sidebarOpen ? 0 : -320).animation(.spring(response: 0.35, dampingFraction: 0.85), value: sidebarOpen)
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
            VStack(spacing: 4) { Image(systemName: icon).font(.system(size: 20, weight: tab == index ? .bold : .semibold)); Text(title).font(tab == index ? AppleToken.captionFont.weight(.bold) : AppleToken.captionFont).lineLimit(1) }
                .font(AppleToken.bodyFont)
                .padding(.horizontal, 10)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
                .background {
                    if tab == index {
                        Color.clear.frame(width: 76, height: 58)
                            .glassEffect(.regular.tint(Color.black.opacity(0.20)).interactive(), in: RoundedRectangle(cornerRadius: AppleToken.radiusSelected, style: .continuous)).glassEffectID("tabGlass", in: tabNamespace).glassEffectTransition(.matchedGeometry)
                    }
                }
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
        .frame(minWidth: 44, minHeight: 44)
        .foregroundStyle(tab == index ? Color.white : AppleToken.secondaryText)
    }
}

// MARK: - 侧边栏：新对话、历史记录、主聊天（设置只留在底部导航栏）

struct SidebarView: View {
    @EnvironmentObject private var prefs: DSHPreferences
    @EnvironmentObject private var store: ConversationStore
    let selectedTab: Int
    let onSelectTab: (Int) -> Void
    let onNewConversation: () -> Void
    let onClose: () -> Void
    @Namespace private var sidebarNamespace

    var body: some View {
        GlassEffectContainer(spacing: 0) { VStack(alignment: .leading, spacing: AppleToken.spacing12) {
            HStack {
                Text("M-DSH").font(AppleToken.headlineFont).lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(AppleToken.ink)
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
                sidebarOption(index: 1, title: prefs.t("任务", "Tasks"), icon: "list.bullet")
                sidebarOption(index: 2, title: prefs.t("配对", "Pairing"), icon: "iphone")
                sidebarOption(index: 3, title: prefs.t("设置", "Settings"), icon: "gearshape.fill")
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
                                    .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: AppleToken.radiusSelected, style: .continuous)).glassEffectID("historyGlass", in: sidebarNamespace).glassEffectTransition(.matchedGeometry)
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
        }.padding(AppleToken.spacing17)
        .frame(width: UIScreen.main.bounds.width * 0.82)
        .frame(maxHeight: .infinity).background(Color(red: 0.96, green: 0.97, blue: 0.98).opacity(0.97))
        .glassEffect(.regular.tint(Color.black.opacity(0.12)).interactive(), in: UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 0, bottomTrailingRadius: AppleToken.radiusCard, topTrailingRadius: AppleToken.radiusCard)).ignoresSafeArea()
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
                        .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: AppleToken.radiusSelected, style: .continuous)).glassEffectID("sidebarTabGlass", in: sidebarNamespace).glassEffectTransition(.matchedGeometry)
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
    @State private var showAttachmentMenu = false
    @State private var showPhotoPicker = false
    @State private var photoPickerItem: PhotosPickerItem?
    @State private var showFileImporter = false
    @State private var showCamera = false
    @State private var attachments: [String] = []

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
                WhaleStatusCapsule(agent: agent, !messages.isEmpty, isSpeakingReply, justCompleted)
                Spacer()
                Button(action: onNewConversation) {
                    Image(systemName: "square.and.pencil")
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

            if messages.isEmpty {
                centeredHome
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: AppleToken.spacing12) {
                        ForEach(messages, id: \.self) { message in
                            if message.role == "user" {
                                HStack {
                                    Spacer()
                                    Text(message.content)
                                        .font(AppleToken.bodyFont)
                                        .foregroundStyle(Color.white)
                                        .padding(.horizontal, AppleToken.spacing12)
                                        .padding(.vertical, AppleToken.spacing8)
                                        .glassEffect(.regular.tint(AppleToken.actionBlue).interactive(), in: RoundedRectangle(cornerRadius: AppleToken.radiusMD, style: .continuous))
                                }
                            } else {
                                Text(message.content)
                                    .font(AppleToken.bodyFont)
                                    .foregroundStyle(AppleToken.ink)
                                    .padding(AppleToken.spacing12)
                                    .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: AppleToken.radiusMD, style: .continuous))
                            }
                        }
                    }
                    .padding(.horizontal, AppleToken.spacing17)
                    // 消息列表底部留白：列表在输入栏上方，最后一条消息离输入栏 32，
                    // 输入栏下方还有 96 的底部预留，内容不被输入栏和导航栏盖住。
                    .padding(.bottom, AppleToken.spacing32)
                }
                .scrollDismissesKeyboard(.interactively).contentMargins(.bottom, 200, for: .scrollContent).onTapGesture { isInputFocused = false }
            }
        }
    
            
        // v0.1.7：输入栏改为底部悬浮覆盖层，浮在消息列表之上，与导航栏留空隙；消息从胶囊后面透出来。
        // v0.1.5 的 safeAreaInset 只改安全区、不改 VStack 布局高度，输入栏仍贴底、被导航栏盖住；这里用 .padding 做布局预留。
        .overlay(alignment: .bottom) { inputArea.padding(.bottom, isInputFocused ? 0 : 96) }
        .photosPicker(isPresented: $showPhotoPicker, selection: $photoPickerItem, matching: .images)
        .onChange(of: photoPickerItem?.itemIdentifier) { _ in
            guard let item = photoPickerItem else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    attachments.append(prefs.t("照片", "Photo") + "（\(data.count / 1024) KB）")
                } else {
                    attachments.append(prefs.t("照片", "Photo"))
                }
                photoPickerItem = nil
            }
        }
        .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            if case .success(let urls) = result {
                for url in urls { attachments.append(url.lastPathComponent) }
            }
        }
        .sheet(isPresented: $showCamera) {
            CameraPicker { _ in
                attachments.append(prefs.t("照片", "Photo"))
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

    /// 聊天首页（照 Claude 录屏）：内容居中，圆形吉祥物在中间偏上，
    /// 下面是问候语，上下大量留白，不要把内容顶满屏幕；
    /// v0.1.5 实拍里问候语和说明文字靠左对齐，这里圆形吉祥物、名字、问候语、说明文字全部居中对齐。
    private var centeredHome: some View {
        VStack(spacing: AppleToken.spacing24) {
            Spacer(minLength: 24)
            WhaleStatusView(agent: agent, speaking: speech.isSpeaking || isSpeakingReply, justCompleted: justCompleted)
            VStack(spacing: AppleToken.spacing12) {
                Text(prefs.t("你好，我是", "Hi, I'm") + " " + prefs.displayName)
                    .font(AppleToken.titleFont)
                    .foregroundStyle(AppleToken.ink)
                    .multilineTextAlignment(.center)
                Text(prefs.effectiveGreeting)
                    .font(AppleToken.bodyFont)
                    .foregroundStyle(AppleToken.secondaryText)
                    .multilineTextAlignment(.center)
                Text(prefs.t("说一个任务，我来做：比如「打开微信，给张三发消息：我到了」", "Tell me a task and I'll do it, for example: \"Open WeChat and message Zhang San: I'm here\""))
                    .font(AppleToken.bodyFont)
                    .foregroundStyle(AppleToken.secondaryText)
                    .multilineTextAlignment(.center)
                Text(prefs.t("打开「自动执行」，我会一步步做完。", "Turn on \"Auto-run\" and I'll finish it step by step."))
                    .font(AppleToken.footnoteFont)
                    .foregroundStyle(AppleToken.secondaryText)
                    .multilineTextAlignment(.center)
            }
            .multilineTextAlignment(.center)
            Spacer(minLength: 96)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, AppleToken.spacing32)
    }

    /// 输入区：悬浮胶囊（照 Claude 录屏），与底部导航栏之间留空隙。
    /// 左边“+”、中间输入、右边麦克风（按住说话）、最右发送键（蓝色玻璃圆 36、上箭头）；
    /// 键盘弹起时导航栏固定在屏幕底部不动，输入框紧贴键盘上方；键盘收起后回到悬浮位置。
    private var inputArea: some View {
        VStack(spacing: AppleToken.spacing8) {
            if !attachments.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: AppleToken.spacing8) {
                        ForEach(attachments.indices, id: \.self) { index in
                            HStack(spacing: 4) {
                                Text(attachments[index])
                                    .font(AppleToken.footnoteFont)
                                    .foregroundStyle(AppleToken.ink)
                                    .lineLimit(1)
                                Button(action: { attachments.remove(at: index) }) {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(AppleToken.secondaryText)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .liquidGlassCapsule()
                        }
                    }
                }
            }
            HStack(spacing: AppleToken.spacing8) {
                Button(action: { withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { showAttachmentMenu.toggle() } }) {
                    Image(systemName: "plus")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(AppleToken.actionBlue)
                        .frame(width: 36, height: 36)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(prefs.t("添加附件", "Add attachment"))

                TextField(prefs.t("给 \(prefs.displayName) 发消息…", "Message \(prefs.displayName)…"), text: $inputText)
                    .font(AppleToken.bodyFont)
                    .focused($isInputFocused)
                    .submitLabel(.send)
                    .onSubmit { send() }
                    .frame(height: 44)

                Button(action: {}) {
                    Image(systemName: speech.isListening ? "mic.fill" : "mic")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(speech.isListening ? Color.white : AppleToken.actionBlue)
                        .frame(width: 36, height: 36)
                        .glassEffect(speech.isListening ? .regular.tint(AppleToken.actionBlue).interactive() : .regular.interactive(), in: .circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(prefs.t("按住说话", "Hold to speak"))
                .simultaneousGesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in
                            if !speech.isListening { speech.startListening(language: prefs.language) }
                        }
                        .onEnded { _ in speech.stopListening() }
                )
                
                Button(action: { send() }) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Color.white)
                        .frame(width: 36, height: 36)
                }
                .buttonStyle(.plain).glassEffect(.regular.tint(AppleToken.actionBlue).interactive(), in: .circle)
                .disabled(inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && attachments.isEmpty)
                .opacity(inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && attachments.isEmpty ? 0.45 : 1.0)
                .accessibilityLabel(prefs.t("发送", "Send"))
            }
            .padding(.horizontal, AppleToken.spacing12)
            .padding(.vertical, 6)
            .liquidGlassCapsule()
        }
        .padding(.horizontal, AppleToken.spacing17)
        .padding(.top, AppleToken.spacing8)
        .padding(.bottom, AppleToken.spacing12).sheet(isPresented: $showAttachmentMenu) { attachmentMenu.presentationDetents([.medium]) }
    }

    /// “+”附件菜单（照 ChatGPT 的做法）：拍照、相册、文件；
    /// 菜单本身也是液态玻璃大圆角卡片（圆角 28）。
    private var attachmentMenu: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(prefs.t("添加附件", "Add attachment"))
                .font(AppleToken.footnoteFont)
                .foregroundStyle(AppleToken.secondaryText)
                .padding(.horizontal, AppleToken.spacing12)
                .padding(.top, AppleToken.spacing8)
            attachmentRow(title: prefs.t("拍照", "Take photo"), icon: "camera") { showCamera = true }
            attachmentRow(title: prefs.t("相册", "Photo library"), icon: "photo.on.rectangle") { showPhotoPicker = true }
            attachmentRow(title: prefs.t("文件", "Files"), icon: "folder") { showFileImporter = true }
            Button(action: { showAttachmentMenu = false }) {
                Text(prefs.t("取消", "Cancel"))
                    .font(AppleToken.bodyFont)
                    .foregroundStyle(AppleToken.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, AppleToken.spacing12)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.plain)
        }
        .padding(AppleToken.spacing8)
        .liquidGlass(cornerRadius: AppleToken.radiusSheet).presentationBackground(.clear)
    }

    private func attachmentRow(title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: { showAttachmentMenu = false; action() }) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AppleToken.actionBlue)
                    .frame(width: 24, height: 24)
                Text(title)
                    .font(AppleToken.bodyFont)
                    .foregroundStyle(AppleToken.ink)
                Spacer()
            }
            .padding(.horizontal, AppleToken.spacing12)
            .padding(.vertical, 10)
        }
        .buttonStyle(.plain)
        .disabled(icon == "camera" && !UIImagePickerController.isSourceTypeAvailable(.camera))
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
        guard !text.isEmpty || !attachments.isEmpty else { return }
        let attachmentNote = attachments.isEmpty ? "" : "\n[附件：" + attachments.joined(separator: "、") + "]"
        let fullText = text + attachmentNote
        _ = store.ensureCurrent()
        messages.append(ChatMessage(role: "user", content: fullText))
        store.updateCurrent(messages: messages)
        inputText = ""
        attachments = []
        justCompleted = false
        Task {
            await agent.run(task: fullText)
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


/// 拍照：系统相机（UIImagePickerController）。没有相机时“拍照”一行不可点。
private struct CameraPicker: UIViewControllerRepresentable {
    var onImage: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(parent: CameraPicker) { self.parent = parent }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { parent.onImage(image) }
            parent.dismiss()
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}

// MARK: - 配对页：底部导航栏第 3 项

struct PairingView: View {
    var body: some View {
        ScrollView {
            PokiPairingView()
                .padding(.horizontal, AppleToken.spacing17)
                .padding(.top, AppleToken.spacing32)
                .padding(.bottom, AppleToken.spacing24)
        }
        // 底部布局预留 88：内容不被定高 72 的导航栏胶囊盖住。
        .safeAreaInset(edge: .top) { FixedTitle(zh: "配对", en: "Pairing") }.padding(.bottom,88)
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
                EmptyView()
                GlassOptionPicker(sheetTitle: prefs.t("任务筛选", "Task filter"),selection: $filter, options: TaskFilter.allCases, title: { $0.title(prefs: prefs) }, icon: { option in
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
        // 底部布局预留 88：内容不被定高 72 的导航栏胶囊盖住。
        .safeAreaInset(edge: .top) { FixedTitle(zh: "任务", en: "Tasks") }.padding(.bottom,88)
    }

    @ViewBuilder
    private func statusPill(_ status: TaskFilter) -> some View {
        Text(status.title(prefs: prefs))
            .font(AppleToken.footnoteFont)
            .foregroundStyle(status == .running ? AppleToken.actionBlue : status == .done ? Color.green : status == .upcoming ? Color.orange : Color.secondary)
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
                EmptyView()

                settingsSection(title: prefs.t("语言", "Language")) {
                    GlassOptionPicker(sheetTitle: prefs.t("语言", "Language"),
                        selection: Binding(get: { prefs.language }, set: { prefs.language = $0 }),
                        options: DSHLanguage.allCases,
                        title: { $0.title }
                    )
                    Text(prefs.t("切换后，聊天、任务、设置等界面文字会跟着变。", "Switching updates the text across Chat, Tasks and Settings."))
                        .font(AppleToken.footnoteFont)
                        .foregroundStyle(AppleToken.secondaryText)
                }

                settingsSection(title: prefs.t("外观", "Appearance")) {
                    GlassOptionPicker(sheetTitle: prefs.t("外观", "Appearance"),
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
                    GlassOptionPicker(sheetTitle: prefs.t("小鲸鱼样式", "Whale style"),
                        selection: Binding(get: { prefs.whaleStyle }, set: { prefs.whaleStyle = $0 }),
                        options: WhaleStyle.allCases,
                        title: { $0.title(prefs: prefs) }
                    )
                    Text(prefs.t("小鲸鱼颜色", "Whale color")).font(AppleToken.bodyFont).foregroundStyle(AppleToken.ink)
                    GlassOptionPicker(sheetTitle: prefs.t("小鲸鱼颜色", "Whale color"),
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
                        subtitle: prefs.t("打开后，\(prefs.displayName) 回复的话用语音读出来。", "When on, \(prefs.displayName) reads its replies out loud."),
                        icon: "speaker.wave.2.fill",
                        isOn: $prefs.voiceBroadcastEnabled
                    )
                    Divider()
                    Text(prefs.t("按住说话：在聊天页输入框旁边的语音按钮上按住说话，松开后识别到的文字会发出去。", "Hold to speak: hold the mic button next to the chat input, and the recognized text is sent when you let go.."))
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
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(AppleToken.secondaryText)
                                .frame(width: 30, height: 30)
                                .liquidGlassCircle()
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
                        subtitle: prefs.t("打开后，\(prefs.displayName) 会一步步做完任务。", "When on, \(prefs.displayName) finishes tasks step by step."),
                        icon: "bolt.fill",
                        isOn: $settings.autonomousMode
                    )
                }

                settingsSection(title: prefs.t("真机配对", "Pairing")) {
                    Text(prefs.t("真机配对已移到“底部导航栏的「配对」页：每一步的状态都来自真实探测或明确标注的手动确认，详见 docs/PAIRING.md。", "Pairing has moved to the \"Pairing\" tab in the bottom bar: every step shows a real probe result or a clearly labelled manual confirmation. See docs/PAIRING.md."))
                        .font(AppleToken.footnoteFont)
                        .foregroundStyle(AppleToken.secondaryText)
                }
            }
            .padding(.horizontal, AppleToken.spacing17)
            .padding(.bottom, AppleToken.spacing24)
        }
        // 底部布局预留 88：内容不被定高 72 的导航栏胶囊盖住。
        .safeAreaInset(edge: .top) { FixedTitle(zh: "设置", en: "Settings") }.padding(.bottom,88)
    }

    @ViewBuilder
    private func settingsSection<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: AppleToken.spacing12) {
            Text(title).font(AppleToken.headlineFont).foregroundStyle(AppleToken.secondaryText)
            // v0.1.8：改用 GlassCard，与配对页头、步骤卡片统一（视觉效果与原来相同）。
            GlassCard {
                VStack(alignment: .leading, spacing: AppleToken.spacing12) {
                    content()
                }
                .padding(AppleToken.spacing12)
            }
        }
    }
}
