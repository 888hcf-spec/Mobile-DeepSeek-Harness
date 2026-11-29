// GlassOptionSheet.swift — v0.1.7
//
// 大的液态玻璃长方形选项卡：点一个东西弹出，大圆角、半透明、带选项列表，当前选中的那项带对勾。
// 用在：语言、外观、鲸鱼样式、鲸鱼颜色、任务筛选、聊天“+”附件（拍照、相册、文件）。
// 厂商选择保持原有的 Picker 菜单效果；历史记录不做弹出（点开进对话、左滑删除）。
// 呈现方式：调用处用 .sheet 弹出本组件，并加 .presentationDetents([.medium]) 与 .presentationBackground(.clear)，
// 卡片本身是液态玻璃大圆角，浮在变暗的主内容之上；选一项后回调并自动关闭。
// 选项用 GlassOption（id + 标题 + 可选图标）；调用处按枚举的 allCases 生成，selectedID 传当前选中项的 id。
import SwiftUI

public struct GlassOption: Identifiable {
    public let id: String
    public let title: String
    public let icon: String?
    public init(id: String, title: String, icon: String? = nil) {
        self.id = id
        self.title = title
        self.icon = icon
    }
}

public struct GlassOptionSheet: View {
    public let title: String
    public let options: [GlassOption]
    public let selectedID: String
    public let onSelect: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    public init(title: String, options: [GlassOption], selectedID: String, onSelect: @escaping (String) -> Void) {
        self.title = title
        self.options = options
        self.selectedID = selectedID
        self.onSelect = onSelect
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(AppleToken.headlineFont)
                .foregroundStyle(AppleToken.secondaryText)
                .padding(.horizontal, AppleToken.spacing12)
                .padding(.top, AppleToken.spacing8)
            ForEach(options) { option in
                Button(action: { onSelect(option.id); dismiss() }) {
                    HStack(spacing: 10) {
                        if let icon = option.icon {
                            Image(systemName: icon)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(AppleToken.actionBlue)
                                .frame(width: 24, height: 24)
                        }
                        Text(option.title)
                            .font(AppleToken.bodyFont)
                            .foregroundStyle(AppleToken.ink)
                        Spacer()
                        if option.id == selectedID {
                            Image(systemName: "checkmark")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(AppleToken.actionBlue)
                        }
                    }
                    .padding(.horizontal, AppleToken.spacing12)
                    .padding(.vertical, 10)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(AppleToken.spacing8)
        .liquidGlass(cornerRadius: AppleToken.radiusSheet)
        .padding(.horizontal, AppleToken.spacing17)
        .padding(.vertical, AppleToken.spacing8)
    }
}

// MARK: - 语言解析（v0.1.7）：跟随系统时按设备语言解析；日韩用英文文案回退。
extension DSHPreferences {
    /// 跟随系统时按设备首选语言解析；其他直接用所选语言。
    public var resolvedLanguage: DSHLanguage {
        guard language == .system else { return language }
        let tag = (Locale.preferredLanguages.first ?? "zh").lowercased()
        if tag.hasPrefix("zh-hant") || tag.hasPrefix("zh-tw") || tag.hasPrefix("zh-hk") { return .traditional }
        if tag.hasPrefix("zh") { return .chinese }
        if tag.hasPrefix("ja") { return .japanese }
        if tag.hasPrefix("ko") { return .korean }
        if tag.hasPrefix("en") { return .english }
        return .chinese
    }

    /// 界面是否用英文文案：英文、日文、韩文都用英文文案回退；中文（简/繁）用中文文案。
    public var isEnglishUI: Bool {
        resolvedLanguage == .english || resolvedLanguage == .japanese || resolvedLanguage == .korean
    }
}
