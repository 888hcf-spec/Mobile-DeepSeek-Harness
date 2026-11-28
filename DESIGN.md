# DSH-iOS 设计文档

## 目标
做一个能在 iPhone 上跑的 DSH 风格 Agent：用户说一句话，模型看屏幕、规划、执行，直到做完。第一版先把聊天、API 接入、Agent 循环、动作模型、确认机制做通，操控先在 App 内和模拟界面上跑通，跨 App 真机操控按 Poki 的官方安装路径另行验证。

## 参考
- Poki（JosssphZhou/poki）：iPhone 上读屏、点按、输入；安装一次后独立跑；锁屏和灵动岛会停下来等确认；支持 ChatGPT Plus/Pro、Anthropic、OpenAI、Gemini、DeepSeek、OpenRouter、OpenAI 兼容服务。
- dsh-Go（ccch1mneyyy/dsh-Go）：安卓上内置 Ubuntu + Node.js 跑 DSH 引擎，或 SSH / DSH Remote 连电脑上的 DSH；读屏、点按、输入分三档确认；付款、密码、验证码交回给用户。
- DeepSeek Harness：Agent 框架本身，手机端只接它的 API 思路，不在手机里跑完整引擎。

## 架构
用户任务 → Agent 循环 → 模型（OpenAI 兼容 API）→ 动作执行器 → 屏幕观察 → 再循环
- APIClient：POST /chat/completions，支持流式，超时、重试、Key 不上报。
- AgentLoop：observe → plan → act → verify，带步数上限和停止条件，卡住就问用户。
- ScreenObserver：当前界面截图 + 界面元素描述（第一版用 App 内界面和模拟界面，跨 App 靠系统提供的自动化能力）。
- ActionExecutor：tap / type / swipe / scroll / wait / screenshot / askUser，执行前按确认等级过滤。
- SettingsStore：Base URL、API Key、模型、确认等级，存在手机本地。
- Safety：付款、删除、钱包、密码、验证码、发消息给别人，一律先确认；不知道就问，不猜。

## 确认等级
- 自动：只读、截图、滚动。
- 确认：点按、输入、打开 App。
- 一律确认：付款、删除、改设置、发消息、涉及账号密码验证码。

## 界面
- 聊天页：发任务、看 Agent 每一步在干什么、点确认/取消。
- 任务页：进行中和已完成的任务、每一步的截图和结果。
- 设置页：Base URL、API Key、模型、确认等级、清空记录。

## 构建
project.yml 用 XcodeGen 生成 Xcode 工程，Actions 在 macOS runner 上编译，导出未签名 IPA 到 Artifacts。本地想编需要 Mac + Xcode，iOS 18+。
