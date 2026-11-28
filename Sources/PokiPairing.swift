// 配对状态模型：按 Poki 的思路做真检测，但全部是自己写的代码。
// 核心原则：能真检测的就真检测；公开 API 查不到的（开发者模式、UI Automation、
// DDI 挂载、USB 信任）只能手动确认，并且必须标明“手动确认·未由系统验证”，
// 只保存确认时间，不伪装成系统验证通过。
// 能真检测的：
//   - iOS 版本：UIDevice.current.systemVersion（区分 iOS 27+ 原生路径与 iOS 18–26 WDA 路径）
//   - Runner 可达：GET http://127.0.0.1:8100/status（WebDriverAgentClient.probe）
//   - 读屏：经 Runner 读 AX 树 + 截图（WebDriverAgentClient.readScreen）
//   - 回环隧道 10.7.0.1：TCP 直连 10.7.0.1:62078 探测（Network 框架）
// 不能真检测的：开发者模式、UI Automation、DDI 挂载、USB 信任。
// Runner 可达可作为间接证据（Runner 只能经开发者服务启动），但不等同于已验证。
// v0.1.6：新增“信任此电脑”一步（已配对 / 未配对单独列出）；
// DDI 一步新增 DeveloperDiskImageGuide：按本机 iOS 版本给出真实可用的下载与挂载办法
// （装对应版本 Xcode、Xcode 首次连机自动下载到 /Library/Developer/DeveloperDiskImages/iOS_DDI/Restore、
// 再用 Poki 的 prepare-device 挂载），不再只写一句“请下载”。
// 类型名用 PokiPairingStep：DSHPreferences.swift 里已有旧的演示用 PairingStep，
// 两者不能重名；旧演示模型在设置页被 PokiPairingView 替换后不再使用。
import Foundation
import Network
import UIKit

/// 这一步要去哪里做：电脑上 / 手机设置里 / 本 App 内。
public enum PairingLocation: String {
    case computer = "电脑上做"
    case phoneSettings = "手机设置里做"
    case inApp = "在本 App 里做"
}

/// 状态：已验证（系统真实探测通过）/ 手动确认（未由系统验证）/ 未验证 / 被阻断。
public enum PairingCheckStatus {
    case verified
    case manual
    case unverified
    case blocked

    public var label: String {
        switch self {
        case .verified: return "已验证"
        case .manual: return "手动确认·未由系统验证"
        case .unverified: return "未验证"
        case .blocked: return "被阻断"
        }
    }
}

public struct PokiPairingStep: Identifiable {
    public let id: String
    public let title: String
    public let detail: String
    public let whereToDo: String
    public let location: PairingLocation
    public let isManualOnly: Bool
    public var status: PairingCheckStatus
    public var note: String?
    public var lastCheckedAt: Date?
    public var manualConfirmedAt: Date?

    public init(id: String, title: String, location: PairingLocation, isManualOnly: Bool, status: PairingCheckStatus = .unverified, note: String? = nil, lastCheckedAt: Date? = nil, manualConfirmedAt: Date? = nil, detail: String, whereToDo: String) {
        self.id = id
        self.title = title
        self.detail = detail
        self.whereToDo = whereToDo
        self.location = location
        self.isManualOnly = isManualOnly
        self.status = status
        self.note = note
        self.lastCheckedAt = lastCheckedAt
        self.manualConfirmedAt = manualConfirmedAt
    }
}

/// 开发者磁盘镜像（DDI）按版本下载与挂载指南。
/// 事实依据（Poki 上游 docs/physical-iphone.md）：
/// - DDI 由 Xcode 提供，Xcode 首次连机时自动下载到 /Library/Developer/DeveloperDiskImages/iOS_DDI/Restore；
///   Apple 没有提供 DDI 的单独下载链接，不要从不明网站下载镜像。
/// - Poki 的 prepare-device 只挂载 Mac 上已有的本地镜像，不下载 Apple 文件：
///   node bin/prepare-device.mjs <设备 UDID>，镜像在别的目录时加 --image /绝对路径/Restore。
/// - 触摸与文字输入需要 DDI 提供 com.apple.coredevice.displayservice，否则报 display_service_missing；
///   镜像版本不对会被 Apple 签名服务器拒绝（STATUS=94），Xcode 26.6 的 17F113 镜像因 Cryptex 变体
///   不符会被拒绝，要换更新的 Xcode 或更新的 Apple 签名 Cryptex 镜像。
public enum DeveloperDiskImageGuide {
    /// 本机 iOS 大版本对应的 Xcode 大版本。
    public static func xcodeVersion(for iOSVersion: String) -> String {
        let major = Int(iOSVersion.split(separator: ".").first.map(String.init) ?? "") ?? 0
        switch major {
        case 27...: return "Xcode 27"
        case 26: return "Xcode 26"
        case 18...25: return "Xcode 16"
        case 17: return "Xcode 15"
        default: return "与该 iOS 版本同期发布的 Xcode"
        }
    }

    /// 按本机 iOS 版本生成的下载与挂载步骤，配对页直接照这个渲染。
    public static func steps(for iOSVersion: String) -> [String] {
        let xcode = xcodeVersion(for: iOSVersion)
        return [
            "1. 先查手机版本：设置 > 通用 > 关于本机，记下 iOS 版本（本机是 \(iOSVersion)）与内部版本号；DDI 必须与它匹配，版本不对会被 Apple 签名服务器拒绝（STATUS=94）。",
            "2. 装对应 Xcode：Mac 上从 App Store 或 developer.apple.com/download 装 \(xcode)（iOS 26 用 Xcode 26；iOS 27 用 Xcode 27；iOS 18 用 Xcode 16）。",
            "3. 取镜像：\(xcode) 首次 USB 连机时会自动把 DDI 下载到 /Library/Developer/DeveloperDiskImages/iOS_DDI/Restore；到该目录确认已有 BuildManifest.plist 与 payloads。Apple 没有提供 DDI 的单独下载链接，不要从不明网站下载镜像。",
            "4. 挂载：USB 连上 iPhone、解锁后，在 Poki 仓库目录运行 node bin/prepare-device.mjs <设备 UDID>；镜像在别的目录时加 --image /绝对路径/Restore。prepare-device 只挂载本地镜像，不下载 Apple 文件。",
            "5. 验证：挂载后在本 App 配对页点“重新检测”，Runner 可达且读屏有 AX 树；再试一次点按——若报 display_service_missing，说明 DDI 缺少 com.apple.coredevice.displayservice，换更新的镜像重挂。",
            "6. 排错：若报“另一镜像已挂载 /System/Developer（17: File exists）”，先退出 Xcode、重启 iPhone、重新 USB 连接再跑；若报 Cryptex 变体不符（Xcode 26.6 的 17F113 镜像），换更新的 Xcode 或更新的 Apple 签名 Cryptex 镜像。"
        ]
    }
}

@MainActor
public final class PokiPairingModel: ObservableObject {
    @Published public private(set) var steps: [PokiPairingStep] = []
    @Published public private(set) var isRefreshing = false
    @Published public private(set) var lastRefreshAt: Date?

    private let controller: DeviceController
    private let defaults: UserDefaults

    public init(controller: DeviceController = WebDriverAgentClient(), defaults: UserDefaults = .standard) {
        self.controller = controller
        self.defaults = defaults
        self.steps = Self.initialSteps(manualConfirmations: Self.loadManualConfirmations(from: defaults))
    }

    /// 控制通道是否已通：Runner 可达且读屏成功。Agent 启动前检查这一项。
    public var controlReady: Bool {
        step(id: "runner")?.status == .verified && step(id: "screen")?.status == .verified
    }

    /// 按本机 iOS 版本生成的 DDI 下载与挂载步骤，配对页在 DDI 一步下面展开显示。
    public var ddiDownloadSteps: [String] {
        DeveloperDiskImageGuide.steps(for: UIDevice.current.systemVersion)
    }

    public func step(id: String) -> PokiPairingStep? {
        steps.first { $0.id == id }
    }

    /// 重新检测：跑一遍所有能真检测的步骤，记录时间与结果。
    public func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        let now = Date()
        var updated = steps

        func update(id: String, status: PairingCheckStatus, note: String?) {
            guard let index = updated.firstIndex(where: { $0.id == id }) else { return }
            updated[index].status = status
            updated[index].note = note
            updated[index].lastCheckedAt = now
        }

        // 1. iOS 版本（真检测）
        let version = UIDevice.current.systemVersion
        let major = Int(version.split(separator: ".").first.map(String.init) ?? "") ?? 0
        if major >= 27 {
            update(id: "iosVersion", status: .verified, note: "iOS \(version)：走原生服务控制路径")
        } else if major >= 18 {
            update(id: "iosVersion", status: .verified, note: "iOS \(version)：走 WebDriverAgent（XCTest 会话）路径，需开 UI Automation")
        } else {
            update(id: "iosVersion", status: .blocked, note: "iOS \(version) 不受支持，需要 iOS 18 或以上")
        }

        // 2. Runner 可达（真检测）
        let probe = await controller.probe()
        let runnerOK: Bool
        switch probe {
        case .reachable(let build):
            runnerOK = true
            update(id: "runner", status: .verified, note: build.map { "Runner 已应答，构建 \($0)" } ?? "Runner 已应答 /status")
        case .unreachable(let reason):
            runnerOK = false
            update(id: "runner", status: .unverified, note: "Runner 不可达：\(reason)。先在电脑上安装并启动 Runner，见 docs/PAIRING.md")
        }

        // 3. 读屏（真检测，仅当 Runner 可达时）
        if runnerOK {
            do {
                let screen = try await controller.readScreen()
                if screen.axTreeXML.isEmpty {
                    update(id: "screen", status: .unverified, note: "Runner 返回的 AX 树为空")
                } else if let png = screen.screenshotPNG {
                    update(id: "screen", status: .verified, note: "已读到 AX 树（\(screen.axTreeXML.count) 字符）与截图（\(png.count) 字节）")
                } else {
                    update(id: "screen", status: .verified, note: "已读到 AX 树（\(screen.axTreeXML.count) 字符）；截图失败，但 AX 树已够 Agent 看屏")
                }
            } catch {
                update(id: "screen", status: .unverified, note: "读屏失败：\((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)")
            }
        } else {
            update(id: "screen", status: .unverified, note: "Runner 不可达，先解决上一步")
        }

        // 4. 回环隧道 10.7.0.1（真检测）
        let tunnelOK = await tcpProbe(host: "10.7.0.1", port: 62078, timeout: 2)
        if tunnelOK {
            update(id: "loopback", status: .verified, note: "10.7.0.1:62078 可接受 TCP，可经回环连开发者服务")
        } else {
            update(id: "loopback", status: .blocked, note: "本 IPA 未内置 packet tunnel（需要 Network Extension 权利），不能从本机自启 Runner；Runner 须在电脑上启动，本 App 再经 127.0.0.1:8100 连接。回环不通不影响已启动的 Runner")
        }

        // 5–8. 只能手动确认的步骤：状态保持，只补一句间接证据提示。
        for index in updated.indices where updated[index].isManualOnly {
            if runnerOK, updated[index].status == .unverified {
                updated[index].note = "Runner 已可达，说明开发者服务已启动，可作间接证据，但不等同于系统验证"
            }
        }

        steps = updated
        lastRefreshAt = now
    }

    /// 手动确认：只保存确认时间与结果，不写成系统验证。
    public func confirmManually(stepID: String) {
        guard let index = steps.firstIndex(where: { $0.id == stepID }), steps[index].isManualOnly else { return }
        let now = Date()
        defaults.set(now.timeIntervalSince1970, forKey: Self.manualKey(stepID: stepID))
        steps[index].status = .manual
        steps[index].manualConfirmedAt = now
    }

    public func clearManualConfirmation(stepID: String) {
        guard let index = steps.firstIndex(where: { $0.id == stepID }) else { return }
        defaults.removeObject(forKey: Self.manualKey(stepID: stepID))
        steps[index].status = .unverified
        steps[index].manualConfirmedAt = nil
        steps[index].note = nil
    }

    // MARK: - 初始步骤

    private static func manualKey(stepID: String) -> String {
        "dsh.pairing.manual.\(stepID)"
    }

    private static func loadManualConfirmations(from defaults: UserDefaults) -> [String: Date] {
        var result: [String: Date] = [:]
        for id in ["developerMode", "uiAutomation", "ddi", "trust"] {
            let value = defaults.double(forKey: manualKey(stepID: id))
            if value > 0 { result[id] = Date(timeIntervalSince1970: value) }
        }
        return result
    }

    private static func initialSteps(manualConfirmations: [String: Date]) -> [PokiPairingStep] {
        func manualStatus(id: String) -> PairingCheckStatus {
            manualConfirmations[id] == nil ? .unverified : .manual
        }
        return [
            PokiPairingStep(
                id: "iosVersion", title: "iOS 版本", location: .inApp, isManualOnly: false,
                detail: "iOS 27+ 走原生服务控制；iOS 18–26 走 WebDriverAgent（XCTest 会话）。",
                whereToDo: "本 App 自动检测"
            ),
            PokiPairingStep(
                id: "trust", title: "已点“信任此电脑”", location: .phoneSettings, isManualOnly: true,
                status: manualStatus(id: "trust"), manualConfirmedAt: manualConfirmations["trust"],
                detail: "首次 USB 连电脑时手机会弹“信任此电脑？”；公开 API 查不到是否已信任，只能手动确认。Runner 可达是间接证据，但不等同于已验证。",
                whereToDo: "电脑 USB 连上 iPhone 后，在手机弹窗上点“信任此电脑”，并输入锁屏密码"
            ),
            PokiPairingStep(
                id: "runner", title: "Runner 已安装并运行", location: .computer, isManualOnly: false,
                detail: "WebDriverAgent Runner 在 127.0.0.1:8100 应答 /status。电脑上启动：xcodebuild -project WebDriverAgent.xcodeproj -scheme WebDriverAgentRunner -destination 'id=<设备 UDID>' test，或用 Poki Setup 安装后启动。",
                whereToDo: "电脑上安装并启动 Runner，见 docs/PAIRING.md 第 3 节"
            ),
            PokiPairingStep(
                id: "screen", title: "读屏已通", location: .inApp, isManualOnly: false,
                detail: "经 Runner 读到 AX 树与截图，Agent 才能看到屏幕。",
                whereToDo: "Runner 可达后本 App 自动检测"
            ),
            PokiPairingStep(
                id: "loopback", title: "回环隧道 10.7.0.1", location: .computer, isManualOnly: false,
                detail: "Poki 用内嵌 packet tunnel 经 10.7.0.1 连开发者服务；本 IPA 未内置该隧道。",
                whereToDo: "本 IPA 暂不支持自启 Runner，Runner 须在电脑上启动"
            ),
            PokiPairingStep(
                id: "developerMode", title: "开发者模式已开", location: .phoneSettings, isManualOnly: true,
                status: manualStatus(id: "developerMode"), manualConfirmedAt: manualConfirmations["developerMode"],
                detail: "公开 API 查不到开发者模式，只能手动确认。",
                whereToDo: "设置 > 隐私与安全 > 开发者模式，打开并重启 iPhone"
            ),
            PokiPairingStep(
                id: "uiAutomation", title: "UI Automation 已开", location: .phoneSettings, isManualOnly: true,
                status: manualStatus(id: "uiAutomation"), manualConfirmedAt: manualConfirmations["uiAutomation"],
                detail: "iOS 18–26 的 XCTest 会话需要它；公开 API 查不到，只能手动确认。",
                whereToDo: "设置 > 开发者 > UI Automation，打开"
            ),
            PokiPairingStep(
                id: "ddi", title: "开发者磁盘镜像（DDI）已下载并挂载", location: .computer, isManualOnly: true,
                status: manualStatus(id: "ddi"), manualConfirmedAt: manualConfirmations["ddi"],
                detail: "触摸与文字输入需要与手机 iOS 版本匹配的 DDI（提供 com.apple.coredevice.displayservice）；公开 API 查不到挂载状态，只能手动确认。Runner 可达且能读屏是间接证据。下面是按本机 iOS 版本生成的真实下载与挂载办法。",
                whereToDo: "电脑上：装对应版本 Xcode，Xcode 首次连机自动下载 DDI 到 /Library/Developer/DeveloperDiskImages/iOS_DDI/Restore，再用 node bin/prepare-device.mjs <设备 UDID> 挂载；详见下面步骤与 docs/PAIRING.md 第 3.5 节"
            )
        ]
    }

    // MARK: - TCP 探测

    /// 与指定主机端口建一条 TCP 连接，能连上即为可达，超时按不可达算。
    private func tcpProbe(host: String, port: UInt16, timeout: TimeInterval) async -> Bool {
        await withCheckedContinuation { continuation in
            let queue = DispatchQueue(label: "dsh.tcp-probe")
            guard let nwPort = NWEndpoint.Port(rawValue: port) else {
                continuation.resume(returning: false)
                return
            }
            let connection = NWConnection(host: NWEndpoint.Host(host), port: nwPort, using: .tcp)
            var finished = false
            let finish: (Bool) -> Void = { ok in
                guard !finished else { return }
                finished = true
                connection.cancel()
                continuation.resume(returning: ok)
            }
            connection.stateUpdateHandler = { state in
                switch state {
                case .ready: finish(true)
                case .failed, .cancelled: finish(false)
                default: break
                }
            }
            connection.start(queue: queue)
            queue.asyncAfter(deadline: .now() + timeout) { finish(false) }
        }
    }
}
