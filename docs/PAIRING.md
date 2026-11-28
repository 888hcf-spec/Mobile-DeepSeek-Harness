# 配对与真机操控（按 Poki 的思路）

本文写清 Mobile DeepSeek Harness（简称 DSH）怎么像 Poki 那样真正操控 iPhone：
Poki 是怎么做的、DSH 里哪些接上了、哪些步骤必须在电脑上做、哪些必须在手机设置里做、
以及当前这个 IPA 确实做不到的环节。设置页的配对界面（`Sources/PokiPairingView.swift`）
就是按这篇文档渲染的，每一步的状态都来自真实探测或明确标注的手动确认。

上游参考：Poki 仓库 <https://github.com/JosssphZhou/poki>（AGPL-3.0-only）。
DSH 没有复制 Poki 的源码，是按它的架构用自己的代码实现的。

## 1. Poki 真正操控 iPhone 是怎么实现的

Poki 完全在 iPhone 上运行，运行时不依赖 Poki 自己的服务器；唯一的中继是用户自己的
Cloudflare Worker，承载 MCP，不存储内容。

- **结构**：PokiCore（Swift，MCP、look/do、审批）、PokiLauncher（Rust，Runner 启动与保活）、
  App Shell（SwiftUI 设置、Live Activity、审批）。
- **控制链路**：Poki App → TCP `10.7.0.1:*` 回环隧道 → 手机自身的开发者服务 →
  WebDriverAgent Runner `127.0.0.1:8100`。PokiCore 在 App 内拨打 `127.0.0.1:8100`。
- **Runner**：Appium WebDriverAgent（BSD-3-Clause），固定版本 v16.15.3、提交 `02cb92f0`，
  构建为 `WebDriverAgentRunner` UI 测试宿主，品牌化为 Poki Runner。GitHub Actions 工作流
  `.github/workflows/ios-runner.yml` 在 macOS 上用 `xcodebuild build-for-testing` 构建，产出未签名 IPA
  （`poki-runner-unsigned.ipa` 不含 XCTest 库，`poki-runner-unsigned-with-frameworks.ipa` 含 XCTest 库），
  安装时签名（当时用 AltStore + 用户 Apple ID）。
- **回环隧道**：内嵌 packet tunnel，`10.7.0.1/32`，仅包含目的地 `10.7.0.1/32`，仅 IPv4 TCP，
  无 DNS/IPv6/代理，MTU 1500。设置通过的条件是 RemotePairing 49152、Bonjour 端口或 lockdown 62078
  经 `10.7.0.1` 可接受 TCP。需要 Network Extension 的 packet-tunnel-provider 权利和 App Groups，
  免费个人团队不一定能配置 Network Extension。
- **版本分路**：iOS 27+ 用原生服务控制 iPhone；iOS 18–26 用 XCTest 会话，需要在开发者设置里开 UI Automation。
- **真机准备**：USB 信任、开发者模式 + UI Automation（开发者设置）、挂载开发者磁盘镜像（DDI）。
  触摸/文字输入需要 `com.apple.coredevice.displayservice`，否则截图/AX 读取/启动 App 可能正常，
  但触摸会失败并报 `display_service_missing`。还要把自动锁定设为永不、关闭睡眠专注、保持解锁。
- **安装**：先在 Mac 或 Windows 电脑上装一次；USB 连接并解锁 iPhone，免费 Apple Account 可用，7 天签名；
  可用 Poki Setup（macOS `.dmg` 或 Windows `.exe`）或让编码代理执行 `node bin/install-iphone.mjs run --json`；
  要信任电脑、开开发者模式、信任开发者；首次打开 Poki 会要求开 Automation，点 Continue 并输入 iPhone 密码；
  若取消，重新打开 Poki 会再次询问。

Poki 文档：安装指南 <https://github.com/JosssphZhou/poki/blob/main/docs/iphone-guide.zh-CN.md>、
`docs/ios-core.md`、`docs/ios-loopback.md`、`docs/physical-iphone.md`、
`skills/install-poki/SKILL.md`、`native/ios-runner/README.md`。

## 2. DSH 里接上的部分

| 环节 | 实现 | 文件 |
| --- | --- | --- |
| 控制通道 | 只连本机回环 `127.0.0.1:8100` 的 WebDriver 客户端：`GET /status` 探测、建会话、读 AX 树（`GET /session/:id/source`）、读截图（`GET /session/:id/screenshot`）、W3C Actions 点按/滑动、`/session/:id/keys` 输入、`/wda/apps/launch` 启动 App | `Sources/WebDriverAgentClient.swift` |
| 配对状态 | 每步真检测或明确标注手动确认：iOS 版本（`UIDevice`）、Runner 可达（`GET /status`）、读屏（AX 树 + 截图）、回环隧道（TCP 直连 `10.7.0.1:62078`）；开发者模式、UI Automation、DDI 挂载只能手动确认，标“手动确认·未由系统验证”，只保存确认时间 | `Sources/PokiPairing.swift` |
| 配对界面 | 按模型渲染，分“电脑上做 / 手机设置里做 / 在本 App 里做”三组，列出本 IPA 做不到的环节，提供“重新检测” | `Sources/PokiPairingView.swift` |
| Agent 循环 | 执行前探测 Runner；模型回复严格解析为单动作（`ACTION tap/type/swipe/scroll/screenshot/wait/launch/ask/done`，坐标 0–1 归一化）；解析不到记“未执行”；执行后重新读屏，对比 AX 树验证；敏感操作先停下来等确认；Runner 不可达时停止并如实记录 | `Sources/Agent.swift` |

控制通道只连本机回环，不连任何外部服务器；API 密钥只存本机。

## 3. 电脑上做的步骤

1. 准备一台 Mac 或 Windows 电脑，装 Xcode 26（Mac）或 Poki Setup（macOS `.dmg` / Windows `.exe`）。
2. 用 USB 连接 iPhone 并解锁，首次连接时在手机上点“信任此电脑”。
3. 在电脑上安装 WebDriverAgentRunner 并签名：免费 Apple Account 可用，签名 7 天到期后需重新签名安装。
4. 挂载与手机 iOS 版本匹配的开发者磁盘镜像（DDI），例如用 Xcode 26 或 Poki 的 `bin/prepare-device.mjs`。
5. 在电脑上启动 Runner，确认 `127.0.0.1:8100/status` 能应答，再打开 DSH 的设置页点“重新检测”。

## 4. 手机设置里做的步骤

1. 设置 > 隐私与安全 > 开发者模式：打开并重启 iPhone。
2. 设置 > 开发者 > UI Automation（或“启用 UI 自动化”）：打开。iOS 18–26 的 XCTest 会话需要它。
3. 首次打开相关授权时点 Continue 并输入 iPhone 密码；若取消，重新打开会再次询问。
4. 设置 > 显示与亮度 > 自动锁定：永不；关闭睡眠专注；操作期间保持手机解锁。

以上四项公开 API 查不到，只能在设置页手动确认，App 会标明“手动确认·未由系统验证”。
Runner 可达可作为间接证据（Runner 只能经开发者服务启动），但不等同于已验证。

## 5. 安装后验证

在 DSH 设置页点“重新检测”，应看到：Runner 已验证、读屏已通（AX 树与截图均有返回）。
再验证一次真实操作：在聊天页说一句话（例如“打开设置”），看 Agent 是否真的点按、输入、
滑动，每一步的状态是“已执行；验证：已重新读屏，屏幕已变化”，还是如实记了失败原因。

## 6. 当前这个 IPA 确实做不到的环节

- **不能从本机安装或启动 Runner**：本 IPA 没有 packet tunnel（需要 Network Extension 权利），
  也没有 Mac / Windows 安装器；Runner 必须在电脑上装好并启动。
- **不能代开开发者模式与 UI Automation，也不能自动挂载 DDI**：只能在手机设置与电脑上人手做。
- **不能代点系统弹窗**：首次连电脑点“信任此电脑”、首次开 Automation 输 iPhone 密码，都要人手点。
- **免费 Apple ID 签名 7 天到期后 Runner 失效**，需在电脑上重新签名安装。
- **手机重启或 Runner 退出后，控制通道即断开**，需重新在电脑上启动 Runner。
- **模型一次只给一个动作**；付款、删除、发消息等敏感操作执行前会先停下来问你。
- **App 内读屏（`ScreenObserver`）只能看到本 App 自己的界面**；跨 App 读屏必须走 Runner。
