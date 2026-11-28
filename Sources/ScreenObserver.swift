import UIKit

/// 实时读屏：定时截图 + 界面元素描述，供 Agent 每一步看屏幕。
/// 第一版在 App 内实时读屏；跨 App 读屏要走系统自动化能力，见 DESIGN.md。
public final class ScreenObserver: ObservableObject {
    /// 公开初始化器：AgentLoop 的公开 init 用 ScreenObserver() 作默认参数，需要公开的 init。
    public init() {}

    @Published public private(set) var lastScreenshot: UIImage?
    @Published public private(set) var lastDescription: String = ""
    private var timer: Timer?

    public func startLive(interval: TimeInterval = 1.0) {
        stopLive()
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.captureOnce() }
        }
        Task { @MainActor in await captureOnce() }
    }

    public func stopLive() { timer?.invalidate(); timer = nil }

    @MainActor public func captureOnce() async {
        guard let window = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).flatMap({ $0.windows }).first(where: { $0.isKeyWindow }) else { return }
        let renderer = UIGraphicsImageRenderer(bounds: window.bounds)
        let image = renderer.image { ctx in window.drawHierarchy(in: window.bounds, afterScreenUpdates: false) }
        lastScreenshot = image
        lastDescription = describeWindow(window)
    }

    public func describe() async -> String {
        await captureOnce()
        return lastDescription.isEmpty ? "当前屏幕没有可读的元素" : lastDescription
    }

    private func describeWindow(_ window: UIWindow) -> String {
        var parts: [String] = []
        func walk(_ view: UIView, depth: Int) {
            if depth > 6 { return }
            if let label = view.accessibilityLabel, !label.isEmpty {
                if view is UITextField, (view as? UITextField)?.isSecureTextEntry == true { parts.append("密码输入框（内容不读）") }
                else { parts.append(label) }
            }
            if let button = view as? UIButton, let title = button.title(for: .normal), !title.isEmpty { parts.append("按钮：\(title)") }
            for sub in view.subviews { walk(sub, depth: depth + 1) }
        }
        walk(window, depth: 0)
        return parts.isEmpty ? "屏幕上没有可读的按钮或文字" : parts.joined(separator: "；")
    }
}
