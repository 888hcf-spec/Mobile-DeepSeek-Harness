import SwiftUI
import AVFoundation
import Speech
import Combine

// MARK: - 语言 / 外观 / 小鲸鱼个性化（全部持久化在 UserDefaults）

public enum DSHLanguage: String, CaseIterable, Identifiable {
    case system = "system", chinese = "zh"
    case english = "en", traditional = "zh-Hant", japanese = "ja", korean = "ko"
    public var id: String { rawValue }
    public var title: String { self == .system ? "跟随系统" : self == .chinese ? "简体中文" : self == .traditional ? "繁體中文" : self == .japanese ? "日本語" : self == .korean ? "한국어" : "English" }
    public var speechLocale: String { self == .system ? (Locale.preferredLanguages.first ?? "zh-CN") : self == .chinese ? "zh-CN" : self == .traditional ? "zh-TW" : self == .japanese ? "ja-JP" : self == .korean ? "ko-KR" : "en-US" }
}

public enum DSHAppearance: String, CaseIterable, Identifiable {
    case system = "system"
    case light = "light"
    case dark = "dark"
    public var id: String { rawValue }
    public func title(prefs: DSHPreferences) -> String {
        switch self {
        case .system: return prefs.t("跟随系统", "System")
        case .light: return prefs.t("浅色", "Light")
        case .dark: return prefs.t("深色", "Dark")
        }
    }
    public var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

public enum WhaleStyle: String, CaseIterable, Identifiable {
    case classic = "classic"
    case round = "round"
    case bubble = "bubble"
    public var id: String { rawValue }
    public func title(prefs: DSHPreferences) -> String {
        switch self {
        case .classic: return prefs.t("经典", "Classic")
        case .round: return prefs.t("圆润", "Chubby")
        case .bubble: return prefs.t("气泡", "Bubble")
        }
    }
}

public enum WhaleColorChoice: String, CaseIterable, Identifiable {
    case blue = "blue"
    case teal = "teal"
    case pink = "pink"
    case purple = "purple"
    case orange = "orange"
    public var id: String { rawValue }
    public var color: Color {
        switch self {
        case .blue: return AppleToken.actionBlue
        case .teal: return Color(red: 0.0, green: 0.65, blue: 0.62)
        case .pink: return Color(red: 0.95, green: 0.45, blue: 0.62)
        case .purple: return Color(red: 0.55, green: 0.45, blue: 0.95)
        case .orange: return Color(red: 0.95, green: 0.55, blue: 0.2)
        }
    }
    public func title(prefs: DSHPreferences) -> String {
        switch self {
        case .blue: return prefs.t("深海蓝", "Ocean blue")
        case .teal: return prefs.t("薄荷青", "Mint teal")
        case .pink: return prefs.t("珊瑚粉", "Coral pink")
        case .purple: return prefs.t("星空紫", "Star purple")
        case .orange: return prefs.t("落日橙", "Sunset orange")
        }
    }
}

// MARK: - 全 App 偏好设置

public final class DSHPreferences: ObservableObject {
    @AppStorage("dsh.language") public var languageRaw: String = DSHLanguage.chinese.rawValue
    @AppStorage("dsh.appearance") public var appearanceRaw: String = DSHAppearance.system.rawValue
    @AppStorage("dsh.userName") public var userName: String = ""
    @AppStorage("dsh.greeting") public var greeting: String = ""
    @AppStorage("dsh.whaleStyle") public var whaleStyleRaw: String = WhaleStyle.classic.rawValue
    @AppStorage("dsh.whaleColor") public var whaleColorRaw: String = WhaleColorChoice.blue.rawValue
    @AppStorage("dsh.voiceBroadcast") public var voiceBroadcastEnabled: Bool = false
    @AppStorage("dsh.pairing.0") public var pairingStep0Done: Bool = false
    @AppStorage("dsh.pairing.1") public var pairingStep1Done: Bool = false
    @AppStorage("dsh.pairing.2") public var pairingStep2Done: Bool = false
    @AppStorage("dsh.pairing.3") public var pairingStep3Done: Bool = false

    public init() {}

    public var language: DSHLanguage {
        get { DSHLanguage(rawValue: languageRaw) ?? .chinese }
        set { languageRaw = newValue.rawValue }
    }
    public var appearance: DSHAppearance {
        get { DSHAppearance(rawValue: appearanceRaw) ?? .system }
        set { appearanceRaw = newValue.rawValue }
    }
    public var whaleStyle: WhaleStyle {
        get { WhaleStyle(rawValue: whaleStyleRaw) ?? .classic }
        set { whaleStyleRaw = newValue.rawValue }
    }
    public var whaleColorChoice: WhaleColorChoice {
        get { WhaleColorChoice(rawValue: whaleColorRaw) ?? .blue }
        set { whaleColorRaw = newValue.rawValue }
    }
    public var whaleColor: Color { whaleColorChoice.color }

    /// 界面文字：中文 / English 跟随语言设置切换。
    public func t(_ zh: String, _ en: String) -> String {
        language == .english ? en : zh
    }

    public var displayName: String {
        userName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? t("小鲸鱼", "Little Whale") : userName
    }

    public var effectiveGreeting: String {
        greeting.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? t("你好，我是\(displayName)。想让我帮你做什么？", "Hi, I'm \(displayName). What can I do for you?")
            : greeting
    }

    // MARK: Poki 配对指引：每一步都有完成状态
    public func pairingDone(_ index: Int) -> Bool {
        switch index {
        case 0: return pairingStep0Done
        case 1: return pairingStep1Done
        case 2: return pairingStep2Done
        default: return pairingStep3Done
        }
    }
    public func setPairingDone(_ index: Int, _ done: Bool) {
        switch index {
        case 0: pairingStep0Done = done
        case 1: pairingStep1Done = done
        case 2: pairingStep2Done = done
        default: pairingStep3Done = done
        }
    }
    public var pairingCompletedCount: Int {
        [pairingStep0Done, pairingStep1Done, pairingStep2Done, pairingStep3Done].filter { $0 }.count
    }
    public var pairingAllDone: Bool { pairingCompletedCount == pairingSteps.count }
}

// MARK: - Poki 操控 iPhone 配对指引（4 步，每步带状态）

public struct PairingStep: Identifiable {
    public let id: Int
    public let titleZh: String
    public let titleEn: String
    public let detailZh: String
    public let detailEn: String
    public func title(prefs: DSHPreferences) -> String { prefs.language == .english ? titleEn : titleZh }
    public func detail(prefs: DSHPreferences) -> String { prefs.language == .english ? detailEn : detailZh }
}

public let pairingSteps: [PairingStep] = [
    PairingStep(
        id: 0,
        titleZh: "用数据线把 iPhone 连到电脑配对",
        titleEn: "Connect iPhone to your computer with a cable",
        detailZh: "用 Lightning 或 USB-C 数据线把 iPhone 连到 Mac 或 Windows 电脑，在 iPhone 上点「信任此电脑」，在电脑上完成配对（Mac 用访达，Windows 用 iTunes 或 Apple 设备应用）。",
        detailEn: "Connect your iPhone to a Mac or Windows computer with a Lightning or USB-C cable, tap \"Trust This Computer\" on the iPhone, and finish pairing on the computer (Finder on Mac, iTunes or Apple Devices on Windows)."
    ),
    PairingStep(
        id: 1,
        titleZh: "下载对应 iOS 版本的开发者磁盘镜像",
        titleEn: "Download the Developer Disk Image for your iOS version",
        detailZh: "按这台 iPhone 的 iOS 版本号，下载对应的开发者磁盘镜像（Developer Disk Image），放到电脑上备用。镜像版本必须和手机系统版本一致，否则无法挂载。",
        detailEn: "Download the matching Developer Disk Image for this iPhone's iOS version and keep it on the computer. The image version must match the phone's system version, otherwise it cannot be mounted."
    ),
    PairingStep(
        id: 2,
        titleZh: "打开 iPhone 开发者模式",
        titleEn: "Turn on Developer Mode on iPhone",
        detailZh: "在 iPhone 上打开「设置 > 隐私与安全性 > 开发者模式」，按提示确认并重新启动 iPhone，重启后开发者模式才会生效。",
        detailEn: "On iPhone, go to Settings > Privacy & Security > Developer Mode, confirm, and restart the iPhone. Developer Mode only takes effect after the restart."
    ),
    PairingStep(
        id: 3,
        titleZh: "打开 UI 自动化（Automation）",
        titleEn: "Turn on UI Automation",
        detailZh: "在 iPhone 上打开「设置 > 开发者」，打开「UI 自动化」（Automation）。打开后，DSH 才能通过已配对的电脑读取屏幕、点按和输入，操控这台 iPhone。",
        detailEn: "On iPhone, go to Settings > Developer and turn on UI Automation. Only then can DSH read the screen, tap and type on this iPhone through the paired computer."
    )
]

// MARK: - 对话历史：按对话存，点一条回到那次对话

public struct ChatConversation: Identifiable, Codable, Equatable {
    public var id: UUID = UUID()
    public var title: String = ""
    public var createdAt: Date = Date()
    public var messages: [ChatMessage] = []
    public init(id: UUID = UUID(), title: String = "", createdAt: Date = Date(), messages: [ChatMessage] = []) {
        self.id = id; self.title = title; self.createdAt = createdAt; self.messages = messages
    }
}

public final class ConversationStore: ObservableObject {
    @Published public private(set) var conversations: [ChatConversation] = []
    @Published public var currentID: UUID?
    private let storageKey = "dsh.conversations.v1"

    public init() { load() }

    public var current: ChatConversation? {
        conversations.first(where: { $0.id == currentID })
    }

    public func displayTitle(_ conversation: ChatConversation, prefs: DSHPreferences) -> String {
        conversation.title.isEmpty ? prefs.t("新对话", "New chat") : conversation.title
    }

    @discardableResult
    public func newConversation() -> ChatConversation {
        let conversation = ChatConversation()
        conversations.insert(conversation, at: 0)
        currentID = conversation.id
        save()
        return conversation
    }

    public func ensureCurrent() -> ChatConversation {
        if let current { return current }
        if let first = conversations.first {
            currentID = first.id
            return first
        }
        return newConversation()
    }

    public func select(_ id: UUID) {
        guard conversations.contains(where: { $0.id == id }) else { return }
        currentID = id
    }

    public func updateCurrent(messages: [ChatMessage]) {
        guard let id = currentID, let index = conversations.firstIndex(where: { $0.id == id }) else { return }
        conversations[index].messages = messages
        if conversations[index].title.isEmpty,
           let firstUser = messages.first(where: { $0.role == "user" }) {
            conversations[index].title = String(firstUser.content.prefix(18))
        }
        save()
    }

    public func delete(_ id: UUID) {
        conversations.removeAll(where: { $0.id == id })
        if currentID == id { currentID = conversations.first?.id }
        save()
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([ChatConversation].self, from: data) else { return }
        conversations = decoded
        currentID = decoded.first?.id
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(conversations) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }
}

// MARK: - 语音：播报 DSH 回复 + 按住说话转文字

public final class SpeechService: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()
    private let audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var recognizer: SFSpeechRecognizer?

    @Published public var isSpeaking = false
    @Published public var isListening = false
    @Published public var liveTranscript = ""
    /// 按住说话松开后，把最终识别到的文字交出去。
    public var onFinalTranscript: ((String) -> Void)?

    public override init() {
        super.init()
        synthesizer.delegate = self
    }

    /// 打开语音播报后，DSH 回复的话用语音读出来。
    public func speak(_ text: String, language: DSHLanguage) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        stopSpeaking()
        let utterance = AVSpeechUtterance(string: trimmed)
        utterance.voice = AVSpeechSynthesisVoice(language: language.speechLocale)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        isSpeaking = true
        synthesizer.speak(utterance)
    }

    public func stopSpeaking() {
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
        isSpeaking = false
    }

    public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        isSpeaking = false
    }

    public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        isSpeaking = false
    }

    public func requestAuthorization(completion: @escaping (Bool) -> Void) {
        SFSpeechRecognizer.requestAuthorization { status in
            DispatchQueue.main.async { completion(status == .authorized) }
        }
    }

    /// 按住说话：开始识别，实时把文字回填到输入框。
    public func startListening(language: DSHLanguage) {
        requestAuthorization { [weak self] authorized in
            guard let self, authorized else { return }
            self.beginRecognition(language: language)
        }
    }

    private func beginRecognition(language: DSHLanguage) {
        stopListening(commit: false)
        recognizer = SFSpeechRecognizer(locale: Locale(identifier: language.speechLocale))
        guard let recognizer, recognizer.isAvailable else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            return
        }
        recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
        guard let recognitionRequest else { return }
        recognitionRequest.shouldReportPartialResults = true
        let inputNode = audioEngine.inputNode
        recognitionTask = recognizer.recognitionTask(with: recognitionRequest) { [weak self] result, error in
            guard let self else { return }
            if let result {
                DispatchQueue.main.async { self.liveTranscript = result.bestTranscription.formattedString }
            }
            if error != nil { self.stopListening(commit: true) }
        }
        let format = inputNode.outputFormat(forBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            self?.recognitionRequest?.append(buffer)
        }
        audioEngine.prepare()
        do {
            try audioEngine.start()
            isListening = true
        } catch {
            stopListening(commit: false)
        }
    }

    /// 松开说话按钮：停止识别，把识别到的文字发出去。
    public func stopListening(commit: Bool = true) {
        if audioEngine.isRunning { audioEngine.stop() }
        audioEngine.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionRequest = nil
        recognitionTask = nil
        let finalText = liveTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
        isListening = false
        liveTranscript = ""
        if commit, !finalText.isEmpty { onFinalTranscript?(finalText) }
    }
}
