# Mobile DeepSeek Harness 设计文档

## 目标
做一个能在 iPhone 上跑的 DSH 风格 Agent：用户说一句话，模型看屏幕、规划、执行，直到做完。第一版先把聊天、API 接入、Agent 循环、动作模型、确认机制做通，跨 App 真实操控已按 Poki 的架构接上（WebDriverAgent 本机回环通道 + 配对页真实检测），详见 docs/PAIRING.md。

## 参考
- Poki（JossphZhou/poki）：iPhone 上读屏、点按、输入；安装一次后独立跑；锁屏和灵动岛会停下来等确认；支持 ChatGPT Plus/Pro、Anthropic、OpenAI、Gemini、DeepSeek、OpenRouter、OpenAI 兼容服务。
- dsh-Go（ccch1mneyyy/dsh-Go）：安卓上内置 Ubuntu + Node.js 跑 DSH 引擎，或 SSH / DSH Remote 连电脑上的 DSH；读屏、点按、输入分三档确认；付款、密码、验证码交给用户。
- DeepSeek Harness：Agent 框架本身，手机端只接它的 API 思路，不在手机里跑完整引擎。

## 架构
用户任务 → Agent 循环 → 模型（OpenAI 兼容 API）→ 动作执行器 → 屏幕观察 → 再循环
- APIClient：POST /chat/completions，支持流式，超时、重试、Key 不上报。
- AgentLoop：observe → plan → act → verify，带步数上限和停止条件，卡住就问用户。Agent 执行时顶端有悬浮的实时状态栏（液态玻璃风格），显示当前步骤和当前动作，带暂停/继续按钮，暂停会停住当前任务，继续会接着做。
- ScreenObserver：当前界面截图 + 界面元素描述（App 内界面直接读；跨 App 走 WebDriverAgent 本机回环通道读 AX 树与截图）。
- ActionExecutor：tap / type / swipe / scroll / wait / screenshot / askUser，执行前按确认等级过滤。
- SettingsStore：Base URL、API Key、模型、确认等级，存在手机本地。
- Safety：付款、删除、钱包、密码、验证码、发消息给别人，一律先确认；不知道就问，不猜。

## 确认等级
默认自动操作：常规点按、输入、滑动、滚动都不用每次跟用户确认，Agent 自己连续做下去，做完再告诉用户结果。Settings 里 autonomousMode 默认 true。只有付款、删除、钱包、密码、验证码、给别人发消息这几类必须停下来等确认，无视自动开关。

## 界面
- 聊天页：发任务、看 Agent 每一步在干什么、点确认/取消。
- 任务页：进行中和已完成的任务、每一步的截图和结果。
- 配对页（底部导航栏第 3 项，v0.1.6 从设置页移出来）：Poki 配对每一步的真实状态，DDI 按本机 iOS 版本给下载与挂载步骤。
- 设置页：Base URL、API Key、模型、确认等级、清空记录。

## 液态玻璃风格
整体软件风格全部用苹果液态玻璃风格：iOS 26+ 用 glassEffect，要求 iOS 26；悬浮胶囊 Tab Bar、顶部导航、玻璃按钮、玻璃卡片、玻璃搜索框、玻璃弹窗全部统一；保留品牌色，圆角统一、柔和阴影，支持浅色和深色模式；按压有形变，切换有弹簧动画。
聊天、任务、配对、设置各界面全部用 Sources/LiquidGlass.swift 里的组件（liquidGlass、liquidGlassCapsule、GlassButtonStyle、GlassCard、GlassTabBar、GlassNavBar、GlassSearchBar），不要只改一部分；后面加 App 界面时也用这些。

## 构建
project.yml 用 XcodeGen 生成 Xcode 工程，Actions 在 macOS runner 上编译，导出未签名 IPA 到 Artifacts。本地想编需要 Mac + Xcode，iOS 18+。

## 技术方向
以苹果原生 API 为核心，开源项目为补充。
- 原生 SwiftUI 获得真正的系统 Liquid Glass：iOS 26+ 用 glassEffect，要求 iOS 26，不做低版本回退。
- 第三方开源库只用来补充组件、动画和兼容性，不直接依赖第三方库的 UI。
- 自己封装一套 UI Kit：GlassButton、GlassCard、GlassTabBar、GlassNavBar、GlassSheet、GlassSearchBar 等，全部在 Sources/LiquidGlass.swift 里，不要直接用第三方库的 UI 组件。
- 本仓库目前没有引入任何第三方 UI 库，Sources/LiquidGlass.swift 就是这套自己的 UI Kit。
## 设计来源：Apple DESIGN.md

来源：VoltAgent/awesome-design-md 里的 Apple DESIGN.md（design-md/apple/DESIGN.md），MIT License。Mobile DeepSeek Harness 的液态玻璃 UI 按这套 Apple 设计语言的 token 来做，不照搬网页版，只取 token。

颜色：
- Action Blue #0066cc，Focus Blue #0071e3，Sky Link Blue #2997ff（深色面上用）
- 画布白 #ffffff，羊皮纸 #f5f5f7，珍珠 #fafafc
- 近黑墨 #1d1d1f，深色面 #272729 / #2a2a2c / #252527，纯黑 #000000
- 文字次要 #7a7a7a，分隔线 #f0f0f0，细线 #e0e0e0

字体：
- 标题 SF Pro Display，系统字体回退；正文 SF Pro Text
- 大标题 56px/600/行高 1.07/字距 -0.28px，标题 40px/600/1.1，正文 17px/400/1.47/字距 -0.374px
- iOS 里直接用系统字体 .system，大小按上面比例换算，不要引入外部字体文件

圆角与间距：
- 圆角（Apple DESIGN.md 原文）：0 / 5 / 8 / 11 / 18 / 胶囊 9999
- v0.1.6 起 App 内的 token 全部加大（AppleToken）：卡片 24、选中小块 18、弹窗 28、输入栏与导航栏用胶囊，不再用 5 / 8 / 11 / 14 的小圆角
- 间距：4 / 8 / 12 / 17 / 24 / 32 / 48 / 80

组件原则：
- 只有一个蓝色，所有可点元素都用它；不要第二个品牌色
- 按钮分两种：蓝色胶囊主按钮，白色珍珠胶囊次按钮
- 界面 chrome 尽量隐形，内容说话；不要装饰性渐变，不要在 chrome 上加阴影
- 液态玻璃只加在悬浮栏、卡片、按钮上，iOS 26+ 用系统 glassEffect，要求 iOS 26，不做低版本回退

## UI 落地说明

UI 已按 Apple DESIGN.md 重做，token 见“设计来源：Apple DESIGN.md”一节。Apple token 为底，液态玻璃风格保留：悬浮栏、卡片、按钮、导航、搜索框全部保持液态玻璃，iOS 26+ 用系统 glassEffect（带折射、边缘高光、柔和反光），要求 iOS 26，不做低版本回退；不做成纯扁平的 Apple 网页风。

聊天页顶部有一只小鲸鱼（Sources/WhaleStatusView.swift）：DeepSeek 原图标的鲸鱼造型、DSH 液态玻璃风格；任务运行时上下浮动、眨眼、呼吸，停下来就静止。鲸鱼下面一行小灰字实时显示 Agent 当前状态，如“正在思考…”，直接取 AgentLoop 每一步的 currentActionText；顶端悬浮状态栏保持不变，鲸鱼在聊天页顶部，悬浮栏只在操控时弹在手机顶端，两者不冲突。

## v0.1.6（照 Claude 录屏 + ChatGPT 附件菜单做法 + v0.1.5 实拍反馈）

- 底部导航栏：悬浮在内容上方的深色液态玻璃大胶囊（GlassTabBar 用 Capsule，定高 72），4 项（聊天 / 任务 / 配对 / 设置），图标在上、文字在下；选中项背后是一块更深色的圆角 18 小块（glassEffectID + glassEffectTransition 的玻璃滑块，tint 黑色 28%），不是整个胶囊变色；选中文字白色，未选中墨色。
- 输入栏：悬浮胶囊，左边“+”、中间输入（占位符“给小鲸鱼发消息…”不变，名字用设置里的名字）、右边麦克风（按住说话）与语音波形按钮（点按开始 / 停止语音输入），发送键直径 36、蓝色玻璃圆；点“+”弹出附件菜单（拍照、相册、文件），菜单本身是液态玻璃大圆角卡片（圆角 28）。
- 聊天首页：内容居中，圆形吉祥物在中间偏上，下面是问候语，大量留白，不顶满屏幕；圆形吉祥物、名字、问候语、说明文字全部居中对齐（v0.1.5 实拍里它们靠左对齐）。
- 重叠修复（v0.1.5 实拍：导航栏胶囊盖住输入框，占位文字和发送键从导航栏后面透出来）：根因是 v0.1.5 用 `.safeAreaInset` 在内容区底部留空间，但它只改安全区、不改 VStack 的布局高度，输入栏仍贴在屏幕底部。v0.1.6 改成各页根视图用 `.padding(.bottom)` 做布局预留——聊天页 96（输入栏在上、导航栏在下，中间留 16 空隙）、任务 / 配对 / 设置页 88；消息列表在输入栏上方、底部留白 32，聊天内容不被输入栏和导航栏任何一个盖住。键盘仍不顶导航栏（导航栏用 `.overlay(alignment: .bottom)` 固定在屏幕底部）。
- 圆角：卡片 24、选中小块 18、弹窗 28、胶囊全圆角，不要小圆角。
- 真操控：配对页新增“信任此电脑”一步（已配对 / 未配对单独列出），DDI 一步按本机 iOS 版本生成真实可用的下载与挂载办法（装对应版本 Xcode、Xcode 首次连机自动下载到 `/Library/Developer/DeveloperDiskImages/iOS_DDI/Restore`、再用 Poki 的 `prepare-device` 挂载），详见 docs/PAIRING.md 第 3.5、3.6 节。


## v0.1.7（导航栏透镜定宽 + 弹出大选项卡 + 配对分步卡片 + 键盘与鲸鱼状态胶囊）

- 底部导航栏：选中透镜定宽 76×58 贴合当前项（`Color.clear.frame(width: 76, height: 58)` + `glassEffectID("tabGlass")` + `glassEffectTransition(.matchedGeometry)`），滑动时透镜放大扭曲、边缘彩色折射；选中白字加粗、未选中低对比灰；抽屉打开时导航栏隐藏；导航栏 `ignoresSafeArea(.keyboard)`，键盘不顶导航栏。
- 弹出大选项卡：`GlassOptionSheet` / `GlassOptionPicker`（大液态玻璃长方形选项卡，大圆角、半透明、当前选中带对勾）用于语言（跟随系统、简体中文、English、繁體中文、日本語、한국어）、外观、鲸鱼样式、鲸鱼颜色、任务筛选；聊天点“+”弹出附件卡片（拍照、相册、文件）；厂商选择保持原有效果。
- 配对页：每步一个 `PokiPairingStepCard` 卡片（标题 + 一句话说明 + 展开看详情），详情行高约 1.6，未完成的标题加粗高亮，DDI 命令用等宽字体单独成块；状态彩色胶囊（已验证绿、待验证灰、失败红、手动确认琥珀），按优先级排序（被阻断 → 未验证 → 手动确认 → 已验证）；手动确认/取消、备注、上次检测时间保留在展开详情里。
- 键盘：去掉键盘上方的“完成”按钮；键盘弹出时导航栏固定在底部不动，输入框紧贴键盘上方无空隙，收起后回到悬浮位置；输入栏是悬浮覆盖层（`overlay`），消息列表点空白处或下滑收起键盘。
- 聊天页鲸鱼状态胶囊：对话开始后鲸鱼收在顶部（`WhaleStatusCapsule`），圆形头像下挂小液态玻璃胶囊，停下来显示名字，活动时实时显示 Agent 状态（正在思考…、正在点击“发送”、做完了等）。
- 设置/任务/配对三页：标题用 `FixedTitle` 固定在顶部安全区（`safeAreaInset(edge: .top)`），不随内容滚动、不被裁切；切换语言后按语言重建视图（`.id(prefs.language)`），文案完整重绘。
- 个性化预览：`PixelWhaleView` 实时反映样式与颜色（经典=圆形底盘、圆润=大圆角方底盘、气泡=气泡框+漂浮小气泡+右下尾巴；颜色体现在底盘、光晕、描边）。
- 版本：`CFBundleShortVersionString` 0.1.7，`CFBundleVersion` 7。
