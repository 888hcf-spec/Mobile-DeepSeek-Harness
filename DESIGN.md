# DSH-iOS 设计文档

## 目标
做一个能在 iPhone 上跑的 DSH 风格 Agent：用户说一句话，模型看屏幕、规划、执行，直到做完。第一版先把聊天、API 接入、Agent 循环、动作模型、确认机制做通，操控先在 App 内和模拟界面上跑通，跨 App 真实操控按 Poki 的官方安装路径另行验证。

## 参考
- Poki（JossphZhou/poki）：iPhone 上读屏、点按、输入；安装一次后独立跑；锁屏和灵动岛会停下来等确认；支持 ChatGPT Plus/Pro、Anthropic、OpenAI、Gemini、DeepSeek、OpenRouter、OpenAI 兼容服务。
- dsh-Go（ccch1mneyyy/dsh-Go）：安卓上内置 Ubuntu + Node.js 跑 DSH 引擎，或 SSH / DSH Remote 连电脑上的 DSH；读屏、点按、输入分三档确认；付款、密码、验证码交给用户。
- DeepSeek Harness：Agent 框架本身，手机端只接它的 API 思路，不在手机里跑完整引擎。

## 架构
用户任务 → Agent 循环 → 模型（OpenAI 兼容 API）→ 动作执行器 → 屏幕观察 → 再循环
- APIClient：POST /chat/completions，支持流式，超时、重试、Key 不上报。
- AgentLoop：observe → plan → act → verify，带步数上限和停止条件，卡住就问用户。Agent 执行时顶端有悬浮的实时状态栏（液态玻璃风格），显示当前步骤和当前动作，带暂停/继续按钮，暂停会停住当前任务，继续会接着做。
- ScreenObserver：当前界面截图 + 界面元素描述（第一版用 App 内界面和模拟界面，跨 App 靠系统提供的自动化能力）。
- ActionExecutor：tap / type / swipe / scroll / wait / screenshot / askUser，执行前按确认等级过滤。
- SettingsStore：Base URL、API Key、模型、确认等级，存在手机本地。
- Safety：付款、删除、钱包、密码、验证码、发消息给别人，一律先确认；不知道就问，不猜。

## 确认等级
默认自动操作：常规点按、输入、滑动、滚动都不用每次跟用户确认，Agent 自己连续做下去，做完再告诉用户结果。Settings 里 autonomousMode 默认 true。只有付款、删除、钱包、密码、验证码、给别人发消息这几类必须停下来等确认，无视自动开关。

## 界面
- 聊天页：发任务、看 Agent 每一步在干什么、点确认/取消。
- 任务页：进行中和已完成的任务、每一步的截图和结果。
- 设置页：Base URL、API Key、模型、确认等级、清空记录。

## 液态玻璃风格
整体软件风格全部用苹果液态玻璃风格：iOS 26+ 用 glassEffect，旧版用 ultraThinMaterial 兜底；悬浮胶囊 Tab Bar、顶部导航、玻璃按钮、玻璃卡片、玻璃搜索框、玻璃弹窗全部统一；保留品牌色，圆角统一、柔和阴影，支持浅色和深色模式；按压有形变，切换有弹簧动画。
聊天、任务、设置各界面全部用 Sources/LiquidGlass.swift 里的组件（liquidGlass、liquidGlassCapsule、GlassButtonStyle、GlassCard、GlassTabBar、GlassNavBar、GlassSearchBar），不要只改一部分；后面加 App 界面时也用这些。

## 构建
project.yml 用 XcodeGen 生成 Xcode 工程，Actions 在 macOS runner 上编译，导出未签名 IPA 到 Artifacts。本地想编需要 Mac + Xcode，iOS 18+。

## 技术方向
以苹果原生 API 为核心，开源项目为补充。
- 原生 SwiftUI 获得真正的系统 Liquid Glass：iOS 26+ 用 glassEffect，低版本用 ultraThinMaterial 回退。
- 第三方开源库只用来补充组件、动画和兼容性，不直接依赖第三方库的 UI。
- 自己封装一套 UI Kit：GlassButton、GlassCard、GlassTabBar、GlassNavBar、GlassSheet、GlassSearchBar 等，全部在 Sources/LiquidGlass.swift 里，不要直接用第三方库的 UI 组件。
- 本仓库目前没有引入任何第三方 UI 库，Sources/LiquidGlass.swift 就是这套自己的 UI Kit。
