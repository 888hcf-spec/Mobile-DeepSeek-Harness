// 真机控制客户端：按 Poki 的架构走 WebDriverAgent 的本机回环通道，
// 但全部是自己写的代码，没有复制 Poki（AGPL）的源码。
// 链路：本 App → http://127.0.0.1:8100 → 手机自身的开发者服务 → WebDriverAgent Runner。
// 只连本机回环，不连任何外部服务器；Runner 只能经电脑安装并经开发者服务启动，
// 所以本文件只负责“控制通道”，安装与配对见 Sources/PokiPairing.swift 与 docs/PAIRING.md。
// 用的是公开的 WebDriver / WDA HTTP 协议：
//   GET /status、POST /session、GET /session/:id/source（AX 树）、
//   GET /session/:id/screenshot、POST /session/:id/actions（W3C 动作：点按、滑动）、
//   POST /session/:id/keys（向当前焦点输入文字）、
//   POST /session/:id/wda/apps/launch（启动 App）。
import Foundation

/// 归一化坐标：0…1，(0, 0) 左上，(1, 1) 右下。
/// 模型只输出归一化坐标，客户端再按 Runner 返回的窗口尺寸换算成像素。
public struct DevicePoint {
    public var x: Double
    public var y: Double
    public init(x: Double, y: Double) { self.x = x; self.y = y }
    public var isValid: Bool { (0...1).contains(x) && (0...1).contains(y) }
}

/// 读屏结果：AX 树（文字描述）+ 截图（PNG 数据）。
public struct DeviceScreen {
    public let axTreeXML: String
    public let screenshotPNG: Data?
    /// 给模型的精简描述：AX 树截断，避免一次塞进过多内容。
    public var screenDescription: String {
        let limit = 12000
        if axTreeXML.count <= limit { return axTreeXML }
        return String(axTreeXML.prefix(limit)) + "\n…（AX 树已截断）"
    }
    public init(axTreeXML: String, screenshotPNG: Data?) {
        self.axTreeXML = axTreeXML
        self.screenshotPNG = screenshotPNG
    }
}

public enum DeviceProbeResult {
    case reachable(build: String?)
    case unreachable(reason: String)
}

public enum DeviceControlError: Error, LocalizedError {
    case runnerUnreachable(String)
    case sessionFailed(String)
    case httpError(status: Int, body: String)
    case invalidResponse(String)
    case invalidCoordinate

    public var errorDescription: String? {
        switch self {
        case .runnerUnreachable(let reason): return "Runner 不可达：\(reason)"
        case .sessionFailed(let detail): return "建会话失败：\(detail)"
        case .httpError(let status, let body): return "Runner 返回 HTTP \(status)：\(body)"
        case .invalidResponse(let detail): return "Runner 返回无法解析：\(detail)"
        case .invalidCoordinate: return "坐标超出 0…1 范围"
        }
    }
}

/// 设备控制器协议：Agent 只依赖这个协议，不直接依赖 Runner 的实现。
public protocol DeviceController: AnyObject {
    var isAvailable: Bool { get }
    func probe() async -> DeviceProbeResult
    func readScreen() async throws -> DeviceScreen
    func tap(at point: DevicePoint) async throws
    func typeText(_ text: String) async throws
    func swipe(from: DevicePoint, to: DevicePoint, duration: TimeInterval) async throws
    func launchApp(bundleID: String) async throws
}

/// WebDriverAgent 客户端：只连本机回环 127.0.0.1:8100。
/// 不要把地址改成外网地址：控制通道只能在本机回环上，
/// Runner 本身也只绑定 127.0.0.1，这是 Poki 架构的安全边界。
public final class WebDriverAgentClient: DeviceController {
    public static let runnerHost = "127.0.0.1"
    public static let runnerPort = 8100
    public static var runnerBaseURLString: String { "http://\(runnerHost):\(runnerPort)" }

    private let baseURL: URL
    private let session: URLSession
    private var sessionID: String?
    private var cachedWindowSize: (width: Double, height: Double)?
    private var lastProbeOK = false

    public var isAvailable: Bool { lastProbeOK }

    public init() {
        self.baseURL = URL(string: Self.runnerBaseURLString)!
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 15
        self.session = URLSession(configuration: config)
    }

    // MARK: - 探测

    /// 探测 Runner 是否可达：GET /status，超时 3 秒。
    /// 不可达不抛错，返回原因，供配对页如实显示。
    public func probe() async -> DeviceProbeResult {
        do {
            let (data, response) = try await send(path: "status", method: "GET", body: nil, timeout: 3)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                lastProbeOK = false
                return .unreachable(reason: "Runner 返回 HTTP \((response as? HTTPURLResponse)?.statusCode ?? -1)")
            }
            let json = try jsonObject(data)
            let value = json["value"] as? [String: Any]
            let build = (value?["build"] as? [String: Any])?["version"] as? String
            lastProbeOK = true
            return .reachable(build: build)
        } catch {
            lastProbeOK = false
            return .unreachable(reason: (error as? LocalizedError)?.errorDescription ?? error.localizedDescription)
        }
    }

    // MARK: - 读屏

    public func readScreen() async throws -> DeviceScreen {
        let id = try await ensureSession()
        let (sourceData, _) = try await send(path: "session/\(id)/source", method: "GET", body: nil, timeout: 10)
        let sourceJSON = try jsonObject(sourceData)
        guard let axTree = sourceJSON["value"] as? String else {
            throw DeviceControlError.invalidResponse("source 未返回 AX 树字符串")
        }
        // 截图失败不影响读屏：AX 树已拿到，截图记为 nil。
        var png: Data? = nil
        do {
            let (shotData, _) = try await send(path: "session/\(id)/screenshot", method: "GET", body: nil, timeout: 10)
            let shotJSON = try jsonObject(shotData)
            if let base64 = shotJSON["value"] as? String {
                png = Data(base64Encoded: base64)
            }
        } catch {
            png = nil
        }
        return DeviceScreen(axTreeXML: axTree, screenshotPNG: png)
    }

    // MARK: - 点按 / 输入 / 滑动 / 启动

    public func tap(at point: DevicePoint) async throws {
        guard point.isValid else { throw DeviceControlError.invalidCoordinate }
        let (px, py) = try await pixels(for: point)
        let actions: [String: Any] = [
            "actions": [[
                "type": "pointer",
                "id": "finger1",
                "parameters": ["pointerType": "touch"],
                "actions": [
                    ["type": "pointerMove", "duration": 0, "x": px, "y": py],
                    ["type": "pointerDown", "button": 0],
                    ["type": "pause", "duration": 100],
                    ["type": "pointerUp", "button": 0]
                ]
            ]]
        ]
        let id = try await ensureSession()
        _ = try await send(path: "session/\(id)/actions", method: "POST", body: actions, timeout: 10)
    }

    /// 向当前获得焦点的输入框输入文字。调用前应先点按目标输入框获得焦点；
    /// 没有焦点时 Runner 会报错，调用方如实记录失败，不要假装已输入。
    public func typeText(_ text: String) async throws {
        let id = try await ensureSession()
        let body: [String: Any] = ["value": text.map { String($0) }]
        _ = try await send(path: "session/\(id)/keys", method: "POST", body: body, timeout: 10)
    }

    public func swipe(from: DevicePoint, to: DevicePoint, duration: TimeInterval) async throws {
        guard from.isValid, to.isValid else { throw DeviceControlError.invalidCoordinate }
        let (x1, y1) = try await pixels(for: from)
        let (x2, y2) = try await pixels(for: to)
        let moveMs = max(100, Int(duration * 1000))
        let actions: [String: Any] = [
            "actions": [[
                "type": "pointer",
                "id": "finger1",
                "parameters": ["pointerType": "touch"],
                "actions": [
                    ["type": "pointerMove", "duration": 0, "x": x1, "y": y1],
                    ["type": "pointerDown", "button": 0],
                    ["type": "pointerMove", "duration": moveMs, "x": x2, "y": y2],
                    ["type": "pointerUp", "button": 0]
                ]
            ]]
        ]
        let id = try await ensureSession()
        _ = try await send(path: "session/\(id)/actions", method: "POST", body: actions, timeout: 10)
    }

    public func launchApp(bundleID: String) async throws {
        let id = try await ensureSession()
        let body: [String: Any] = ["bundleId": bundleID]
        _ = try await send(path: "session/\(id)/wda/apps/launch", method: "POST", body: body, timeout: 10)
    }

    /// 丢弃当前会话：Runner 重启或会话失效后，下一次调用会重建会话。
    public func dropSession() {
        sessionID = nil
        cachedWindowSize = nil
    }

    // MARK: - 会话与请求

    private func ensureSession() async throws -> String {
        if let sessionID { return sessionID }
        let body: [String: Any] = [
            "capabilities": [
                "alwaysMatch": [
                    "platformName": "iOS",
                    "automationName": "XCUITest"
                ]
            ]
        ]
        do {
            let (data, _) = try await send(path: "session", method: "POST", body: body, timeout: 10)
            let json = try jsonObject(data)
            if let value = json["value"] as? [String: Any], let id = value["sessionId"] as? String {
                sessionID = id
                return id
            }
            if let id = json["sessionId"] as? String {
                sessionID = id
                return id
            }
            throw DeviceControlError.sessionFailed("返回里没有 sessionId")
        } catch let error as DeviceControlError {
            throw error
        } catch {
            throw DeviceControlError.sessionFailed((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)
        }
    }

    private func pixels(for point: DevicePoint) async throws -> (Int, Int) {
        let size = try await windowSize()
        return (Int(point.x * size.width), Int(point.y * size.height))
    }

    private func windowSize() async throws -> (width: Double, height: Double) {
        if let cachedWindowSize { return cachedWindowSize }
        let id = try await ensureSession()
        let (data, _) = try await send(path: "session/\(id)/window/size", method: "GET", body: nil, timeout: 10)
        let json = try jsonObject(data)
        guard let value = json["value"] as? [String: Any],
              let width = number(value["width"]),
              let height = number(value["height"]) else {
            throw DeviceControlError.invalidResponse("window/size 未返回宽高")
        }
        let size = (width: width, height: height)
        cachedWindowSize = size
        return size
    }

    private func number(_ value: Any?) -> Double? {
        if let number = value as? NSNumber { return number.doubleValue }
        if let double = value as? Double { return double }
        if let int = value as? Int { return Double(int) }
        return nil
    }

    private func jsonObject(_ data: Data) throws -> [String: Any] {
        guard let object = try? JSONSerialization.jsonObject(with: data),
              let json = object as? [String: Any] else {
            throw DeviceControlError.invalidResponse("不是 JSON 对象")
        }
        return json
    }

    private func send(path: String, method: String, body: [String: Any]?, timeout: TimeInterval) async throws -> (Data, URLResponse) {
        var request = URLRequest(url: baseURL.appendingPathComponent(path))
        request.httpMethod = method
        request.timeoutInterval = timeout
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let body {
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw DeviceControlError.invalidResponse("没有 HTTP 响应")
            }
            guard (200...299).contains(http.statusCode) else {
                let text = String(data: data, encoding: .utf8) ?? ""
                throw DeviceControlError.httpError(status: http.statusCode, body: String(text.prefix(500)))
            }
            return (data, response)
        } catch let error as DeviceControlError {
            throw error
        } catch let error as URLError {
            throw DeviceControlError.runnerUnreachable(error.localizedDescription)
        }
    }
}
