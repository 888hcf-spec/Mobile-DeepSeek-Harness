import SwiftUI

// MARK: - 固定在顶部安全区的页面标题（v0.1.7）
// v0.1.6 时“设置”“任务”等页的标题写在 ScrollView 内容里，
// 随内容一起滚动，滑到顶部安全区时会被裁切、半截露出。
// v0.1.7：标题改由各页 ScrollView 的 safeAreaInset(edge: .top) 固定在
// 顶部安全区内，不随内容滚动；内容滚动时标题完整显示、不被裁切。
// 标题文案从 prefs.t 取中英文，语言切换时随 prefs.language 重建，
// 不与旧文案拼在一起、不截断。

public struct FixedTitle: View {
    public let zh: String
    public let en: String
    @EnvironmentObject private var prefs: DSHPreferences

    public init(zh: String, en: String) {
        self.zh = zh
        self.en = en
    }

    public var body: some View {
        Text(prefs.t(zh, en))
            .font(.largeTitle)
            .fontWeight(.bold)
            .foregroundStyle(AppleToken.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.top, 4)
            .padding(.bottom, 8)
            // v0.1.8：标题栏改成液态玻璃（不再是不透明画布底色），
            // 内容滚动到标题下面时在玻璃后柔和模糊，像 iOS 原生大标题导航栏。
            .background {
                Rectangle()
                    .fill(Color.clear)
                    .glassEffect(.regular, in: Rectangle())
            }
    }
}
