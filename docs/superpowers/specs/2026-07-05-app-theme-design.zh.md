# TTScc App 主题配色设计

日期：2026-07-05

## 背景

TTScc 当前主要使用 macOS 系统色、材质和少量散落的 `Color.accentColor`、`Color.secondary.opacity(...)`。这保持了原生感，但主题气质不稳定，波形、选中态、卡片边框和状态色缺少统一语义。

本设计为 app 增加一套可选择的全局配色系统。主题是本机偏好，不写入项目文件，也不改变生成参数、项目快照或后端行为。

## 目标

- 提供三套可选主题：
  - `原生青绿`：macOS 原生感，使用青绿/蓝绿作为音频与主操作强调色。
  - `暖纸面`：低压、偏阅读和长文本编辑的暖色界面。
  - `暗色 Studio`：更接近音频控制台，强调波形、进度和状态。
- 提供独立明暗模式：
  - `跟随系统`
  - `浅色`
  - `深色`
- 第一版覆盖全 app：
  - 入口页、导入、已有项目、后端设置、分段编辑、生成页、音色库。
- 保留 macOS 原生控件行为，不重做完整组件库。
- 将颜色集中为语义 token，避免继续新增散落硬编码色。

## 非目标

- 不把主题写进项目快照。
- 不支持用户自定义色板。
- 不重绘所有原生控件。
- 不新增多窗口独立主题；所有窗口共享同一全局主题。
- 不改变生成流程、音色库数据结构、后端设置或导出行为。

## 信息架构

入口 sidebar 新增 `外观`：

- 标题：`外观`
- SF Symbol：`paintpalette`
- 与 `导入文本`、`已有项目`、`后端设置` 同级。

`AppearanceSettingsView` 放在入口窗口 detail 区。工作台中通过现有菜单入口打开入口窗口后，也可以切换到 `外观`。

## 设置 UI

`AppearanceSettingsView` 包含两个主要区域。

### 主题

三张可点击预览卡片：

- `原生青绿`
- `暖纸面`
- `暗色 Studio`

每张卡片显示：

- 小型界面预览。
- 4 个代表色块。
- 当前选中态描边和 `checkmark.circle.fill` 标识。

点击后即时生效并持久化，无需保存按钮。

### 模式

使用 segmented control：

- `跟随系统`
- `浅色`
- `深色`

选择 `浅色` 或 `深色` 后，通过 SwiftUI `.preferredColorScheme(...)` 影响 app 根视图。选择 `跟随系统` 时不强制 color scheme。

底部提供 `恢复默认`：

- 默认主题：`原生青绿`
- 默认模式：`跟随系统`

## 数据模型

新增主题模型：

```swift
enum AppTheme: String, CaseIterable, Codable {
    case nativeTeal
    case warmPaper
    case studioContrast
}

enum AppAppearanceMode: String, CaseIterable, Codable {
    case system
    case light
    case dark
}
```

新增语义色板：

```swift
struct ThemePalette: Equatable {
    var windowBackground: Color
    var sidebarBackground: Color
    var surface: Color
    var surfaceMuted: Color
    var surfaceRaised: Color
    var border: Color
    var borderStrong: Color
    var accent: Color
    var accentSoft: Color
    var textPrimary: Color
    var textSecondary: Color
    var waveformBase: Color
    var waveformPlayed: Color
    var statusSuccess: Color
    var statusWarning: Color
    var statusError: Color
}
```

色板由 `AppTheme + AppAppearanceMode + 当前系统 colorScheme` 解析。`system` 模式使用当前系统 `colorScheme`；`light` 和 `dark` 模式使用用户选择的固定明暗。

## 持久化

使用 `AppStorage` 保存全局偏好：

- `appearanceTheme`
- `appearanceMode`

这些值属于本机 app 偏好，不进入 `ProjectSnapshot`，也不进入项目自动保存文件。

## 注入方式

根部 `TTSccApp` 持有主题偏好，并在窗口根视图注入：

- `ContentView`
- `LauncherWindowView`

注入内容：

- `ThemePalette`
- 当前 `AppTheme`
- 当前 `AppAppearanceMode`
- 修改主题和模式的 binding 或 closure

View 层读取 environment 中的 palette，不直接判断具体主题。

## 视图覆盖范围

第一版改造以下区域使用语义 token：

- `LauncherContentView`
  - sidebar 选中态和 detail 背景。
- `ImportView`
  - 拖拽区、文本输入区、统计区、错误提示。
- `ExistingProjectsView`
  - 项目卡片、hover、阶段标签。
- `BackendSettingsView`
  - 设置面板、检查结果、状态图标。
- `SegmentEditorView`
  - 分段卡片、空段提示、新增态和 hover。
- `GenerateView`
  - 主背景、合成状态、错误提示和主要动作区域。
- `GenerationParameterSidebarView`
  - sidebar 背景、音色卡片、参数分组。
- `GenerationParameterRows`
  - 紧凑数值 chip、边框和禁用态。
- `GenerationProgressView`
  - 进度面板、状态文本。
- `GeneratedAudioReviewView`
  - 音频条目、文本编辑区、状态、选择态。
- `AudioWaveformView`
  - base/played 波形颜色和外框。
- `VoiceLibrarySheet`
  - 音色卡片、导入区、选择态、错误态。
- `ActionPopoverButton`
  - hover/pressed/accent 状态。

系统 destructive/error 语义仍显示红色，但统一从 `palette.statusError` 获取。

## 设计约束

- 不使用大面积渐变或装饰性背景。
- 卡片圆角保持现有 8px 左右。
- 工具按钮继续使用系统图标和原生按钮行为。
- 色彩变化服务于可读性、状态识别和音频工作流，不做营销式视觉。
- 主题切换必须即时生效，不要求重启 app。

## 测试策略

新增或更新 SourceTests：

- `LauncherContentView` 包含 `外观` sidebar 项和 `paintpalette` 图标。
- app 根视图注入主题 environment，并使用 `.preferredColorScheme(...)`。
- `ProjectSnapshot` 不包含主题字段。
- 关键 UI 文件使用 palette token，避免继续新增 `Color.accentColor` 作为主要强调色。
- `AudioWaveformView` 使用 palette 的 waveform token。

验证范围：

- 主题实现属于 Swift UI 样式和源码结构改动，优先跑相关 SourceTests。
- 最终收尾前按影响面跑 `swift test`。
- GUI 行为默认由用户人工确认，最终汇报标记 `GUI manual check: pending`。

## 风险与处理

- 改动面较广：先建立主题模型和环境，再分视图替换，避免一次性混改难以定位。
- macOS 原生控件可主题化程度有限：第一版只控制外围表面、边框、强调和状态色，不强行重写系统控件。
- 暗色 Studio 在浅色模式下可能对比过强：每套主题都提供 light/dark 两组 palette，避免单一深色直接套到浅色系统。
- SourceTests 只能验证结构，不能替代视觉判断：保留人工 GUI 检查。

## 默认值

- 默认主题：`原生青绿`
- 默认模式：`跟随系统`

## 交付顺序建议

1. 新增主题模型、palette、environment 和默认值。
2. 在 app 根部持久化并注入主题。
3. 新增 `外观` sidebar 项和 `AppearanceSettingsView`。
4. 替换入口页和设置页颜色。
5. 替换工作台、生成页、音频审核和音色库颜色。
6. 补 SourceTests 和必要的状态文档更新。
