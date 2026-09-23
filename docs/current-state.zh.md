# TTScc 当前状态

更新日期：2026-09-23

## 工作区

- 主开发目录：`/path/to/TTScc`，直接在 `main` 分支开发。
- 当前集成分支：`main`
- 已移除与 `main` 同提交的旧 `feature/ttscc-mvp` worktree 和分支；独有的临时音频、设计草稿及笔记已保留到主目录的原相对路径。历史文档中的旧 worktree 操作不再适用。
- IndexTTS 2.5 默认运行目录：`/path/to/index-tts-2.5`；默认模型目录为其 `checkpoints_25`
- 已清理旧 `/path/to/index-tts` 中的 13 个模型权重文件和 `.venv`，删除文件的逻辑大小合计约 11.89 GiB；旧仓库源码、本地修改、配置及输入稿件保留。2.5 运行环境和模型独立保留，已完成短句真实生成及 WAV 合成验证。

## 当前产品能力

- 导入文本、Markdown 和 RTF。
- App 菜单提供简化入口：新建、打开、最近项目和后端设置。
- 启动时若有已保存项目，默认恢复上次打开的项目；没有可恢复项目时先显示后端设置。入口阶段保留 sidebar；用户从导入页点击下一步创建项目，或打开已有项目后，单窗口切换到无 sidebar 的项目工作台。工作台中通过菜单打开新建、打开或后端设置时，以独立入口窗口显示完整 sidebar 入口页，不替换当前项目页面。
- 入口导入页的文本和拆分参数只保存在页面本地内存中；只有点击“下一步”后，才创建新项目、写入文本、拆分并保存。普通已保存项目直接切换；正在生成/合成或音频审核页有未提交文字草稿时才确认。切换前保存当前项目，保存失败时保留原项目和导入草稿并显示错误。
- 显示导入文本统计。
- 按最小/最大字符数拆分文本。
- 编辑分段，支持在已有段后新增、删除、空段提示和字符数显示；空白新增分段只在当前编辑界面暂存，不写入项目快照，输入内容后才会持久化。
- 自动保存有内容的项目，并维护已有项目列表。
- 生成页工作台采用系统 `NavigationSplitView`：左侧生成参数放在可隐藏 sidebar 中，窗口控制按钮旁边提供应用自定义显示/隐藏按钮，按钮通过系统 `toggleSidebar:` 行为切换 sidebar，保留原生动画并移除系统默认 sidebar toggle；左侧从上到下是音色、常用参数和默认收起的高级参数，生成参数标题行提供重置入口，右侧在无音频列表时居中显示进度和生成按钮，开始生成或已有音频后进度移到顶部并在下方显示音频列表。
- 生成参数都有明确系统默认值和 UI 区间限制；数值参数采用检查器风格的紧凑 slider 行，左侧显示参数名、右侧默认显示纯文本数值，点击数值后才切换为输入框；可一键重置参数，重置不影响当前音色。
- Emotion weight 有默认值，但只有填写 Emotion audio/text/vector 任一情绪来源时才会传给后端。
- 运算设备默认“自动”，自动时不向 IndexTTS 推理实例传 `device`，由 IndexTTS 自动选择 CUDA/XPU/MPS/CPU；高级标签可手动指定 MPS、CPU 或 CUDA。
- 侧边栏“后端设置”仅支持 IndexTTS 2.5，保存一套运行目录与模型目录；Python 路径由运行目录自动推导。旧双版本设置读取时保留其中的 2.5 自定义路径，不受旧版本选择影响；只有旧版 2 平面设置时改用默认 2.5 路径，迁移后只保存 `indexTTS25`。
- IndexTTS 2.5 固定使用中文语言标记 `ZH` 和 `duration_factor=1.0`，暂不提供语言或速度控件。已移除 IndexTTS 2 生成和版本切换；现有项目与音频仍可打开、试听、合成及导出。
- 入口 sidebar 提供“外观”设置，可在“原生青绿”“暖纸面”“莓粉 Pro”“暗色 Studio”四套主题间切换，并可选择跟随系统、浅色或深色模式；主题偏好是本机 app 设置，不写入项目快照。
- 工作台使用一整条 unified 系统窗口 toolbar 承载项目标题、状态、返回编辑分段和导出入口，并比入口页保留更高的标题栏空间；主窗口通过 SwiftUI toolbar title removal 隐藏原生标题文字但保留系统标题栏布局，使用透明标题栏背景、隐藏窗口 toolbar 背景并移除 full-size content view，避免左侧生成参数 sidebar 延伸到窗口控制按钮区域，使标题/状态与窗口控制按钮处于同一行，左侧 sidebar 和右侧内容从标题栏下方同线开始。生成参数 sidebar 的默认系统按钮由 SwiftUI toolbar removal 移除，只保留应用放在窗口控制按钮旁边的单个 sidebar toggle。项目标题和状态居中显示，并作为窗口拖拽区域支持后台窗口点击后直接拖动；编辑分段和导出按钮位于最右侧。toolbar 导出 Popover 和应用 File 菜单都支持导出合成、导出所选和导出全部，生成页右下角只保留合成/重新生成等当前阶段动作。
- 生成页进度区只显示阶段和进度；已生成音频列表下方显示合成状态，区分未合成音频和已合成音频。
- 已有项目若包含已生成分段音频或最终合成音频，从项目列表或最近项目菜单打开后直接进入生成页；未生成音频的项目仍进入分段编辑页。打开其他项目时，若当前项目有内容会先确认；从导入文本创建新项目仅在有运行任务或未提交审核草稿时确认，并说明取消任务或丢弃草稿的影响。
- 生成页先生成分段音频，完成后进入音频审核列表；列表不显示文件路径，支持全选/取消全选可合成音频，每条可用多行文本框编辑草稿、试听、重新生成，并通过 Popover 动作按钮向下新增空白草稿行、删除、导出单条，可勾选参与合成。
- 已生成音频列表在每条文本输入框右侧显示轻量波形图；无音频时显示灰色占位，播放时显示进度，点击波形位置可从对应进度开始播放。波形由音频文件解析为归一化峰值并随项目快照缓存，音频文件修改时间变化或重新生成时会重新解析。
- 已生成条目的文本草稿不会立即写回项目；向下新增的空白草稿行也不写入项目，只有草稿有内容并触发生成时才会写入项目。新增草稿默认参与选择，可取消选择；列表顶部和底部均可全选。页脚“重新生成已选”会在一次任务中写入已选条目的文本修改、提交有内容的已选新增草稿，并生成整个选中范围，未选条目和草稿保持不变；全选后即覆盖全部条目。选中范围存在未生成音频、文本修改或新增草稿时，合成所选不可用，避免遗漏内容；重新生成单条或已选前会二次确认。
- 单条试听会停止上一条正在播放的音频，避免多次点击导致重叠播放；已生成音频列表的原播放按钮支持播放/暂停切换，播放结束后会恢复为播放状态。列表头部可开启连续播放，从当前点击条目开始按列表顺序跳过不可试听条目，最后一条结束后停止；当前播放行沿用 hover 边框效果，并在开始或自动切换时滚动到可见区域。
- 合成由用户手动触发，默认使用当前勾选且已生成的音频；支持导出单条、所选、全部和最终合成音频。右上角导出 Popover 和 File 菜单均支持导出所选文稿，File 菜单的导出项为一级菜单：按审核列表顺序写入选中条目的当前文本和选中的新增草稿，文本修改无需先重新生成音频；默认文件名为导出日期加文稿前 12 个字符。
- 生成页当前音色使用可点击卡片打开音色库；当前音色可用固定按钮试听，并通过 Popover 动作按钮选择或清除音色，清除选择不删除音色库预设。
- 音色库支持新建、选择、编辑、删除和试听；音频文件复制到应用托管目录。
- 通过 Python 后端串行调用 IndexTTS，使用 JSON payload 和 JSONL 事件汇报进度；TTScc 自有 `ttscc_indextts_adapter.py` 仅调用 `infer_v2_5`，每个任务只加载一次模型。
- 分段 WAV 的合成由 TTScc 后端使用 Python 标准库完成；合成前检查声道、采样宽度和采样率，并通过同目录临时文件原子替换目标。
- 项目音频放在项目专属目录；删除项目会删除该项目托管的分段音频和合成音频。
- 生成中可取消；取消后忽略旧事件，避免污染下一次任务。

## 架构摘要

- 主工作台使用具名的单实例 `Window`。`AppCommands` 发出导航请求时显式打开/唤回主窗口；入口完成导入或打开项目后先打开工作台，再关闭入口。主窗口重新出现时处理待办导航并保留内存中的项目，避免重新加载快照覆盖当前内容；关闭全部窗口后仍可通过菜单新建。
- `ContentView` 只保留主窗口入口/工作台状态切换和 App 菜单命令路由；入口窗口、入口 sidebar、工作台框架、toolbar、后端设置和已有项目列表已拆为独立 SwiftUI 视图文件。
- `AppTheme` 和 `ThemeEnvironment` 提供全局语义色板；`TTSccApp` 通过 `AppStorage` 保存主题和明暗模式，并把 `ThemePalette` 注入两个窗口根视图。
- `TaskStore` 是根状态和动作入口，连接 UI、持久化、拆分和生成。
- `ProjectLibraryStore` 保存项目快照，供“已有项目”列表恢复；当前不再维护独立 `recent-task.json`。
- `VoicePresetStore` 保存音色元数据，并管理 `Application Support/TTScc/voices` 下的音频文件。
- `AudioWaveformAnalyzer` 读取本地音频文件并下采样为轻量峰值数组，用于已生成音频列表的波形预览缓存。
- `BackendSettingsStore` 只保存 IndexTTS 2.5 运行配置；旧设置读取时原子迁移到仅含 `indexTTS25` 的格式。当前只支持本地进程模式，不支持 HTTP 后端。
- `PythonJobRunner` 创建任务工作目录、写 `payload.json`/`concat-payload.json`、启动后端脚本并解析事件。
- `backend/ttscc_backend.py` 支持 `generate_segments` 与 `concat_audio` 两种 operation；生成通过 `backend/ttscc_indextts_adapter.py` 进入 IndexTTS 2.5 模块，本地完成 WAV 合成；旧 `full_job` 仍保留兼容。

## 常改文件

- 入口与工作台框架：`Sources/TTScc/Views/ContentView.swift`、`Sources/TTScc/Views/LauncherWindowView.swift`、`Sources/TTScc/Views/LauncherContentView.swift`、`Sources/TTScc/Views/ProjectWorkflowView.swift`、`Sources/TTScc/Views/ProjectWorkspaceToolbar.swift`、`Sources/TTScc/Views/WindowAccessor.swift`
- 外观主题：`Sources/TTScc/Models/AppTheme.swift`、`Sources/TTScc/Support/ThemeEnvironment.swift`、`Sources/TTScc/Views/AppearanceSettingsView.swift`
- 导入体验：`Sources/TTScc/Views/ImportView.swift`、`Sources/TTScc/Services/TextFileImporter.swift`
- 分段逻辑：`Sources/TTScc/Services/TextSplitter.swift`、`Sources/TTScc/Views/SegmentEditorView.swift`
- 生成流程：`Sources/TTScc/Views/GenerateView.swift`、`Sources/TTScc/Views/GenerationParameterSidebarView.swift`、`Sources/TTScc/Views/GeneratedAudioReviewView.swift`、`Sources/TTScc/Views/GenerationParameterRows.swift`、`Sources/TTScc/Views/GenerationProgressView.swift`、`Sources/TTScc/Services/PythonJobRunner.swift`
- 生成音频状态：`Sources/TTScc/Models/GeneratedAudio.swift`、`Sources/TTScc/Stores/TaskStore.swift`
- 音频波形：`Sources/TTScc/Support/AudioWaveformAnalyzer.swift`、`Sources/TTScc/Views/AudioWaveformView.swift`、`Sources/TTScc/Views/GeneratedAudioReviewView.swift`
- 音频试听：`Sources/TTScc/Support/AudioPlaybackController.swift`、`Sources/TTScc/Support/NSSound+PlayableAudio.swift`、`Sources/TTScc/Views/GeneratedAudioReviewView.swift`
- 后端设置：`Sources/TTScc/Models/BackendSettings.swift`、`Sources/TTScc/Services/BackendSettingsStore.swift`、`Sources/TTScc/Views/BackendSettingsView.swift`、`Sources/TTScc/Views/LauncherContentView.swift`
- 音色库：`Sources/TTScc/Models/VoicePreset.swift`、`Sources/TTScc/Services/VoicePresetStore.swift`、`Sources/TTScc/Views/VoiceLibrarySheet.swift`
- 项目恢复：`Sources/TTScc/Services/ProjectLibraryStore.swift`、`Sources/TTScc/Stores/TaskStore.swift`、`Sources/TTScc/Views/ExistingProjectsView.swift`
- 本机路径：`Sources/TTScc/Support/Paths.swift`
- 后端：`backend/ttscc_backend.py`、`backend/ttscc_indextts_adapter.py`

## 测试索引

- Swift 状态和持久化：`Tests/TTSccTests/TaskStoreTests.swift`
- 音色库：`Tests/TTSccTests/VoicePresetStoreTests.swift`
- 项目库：`Tests/TTSccTests/ProjectLibraryStoreTests.swift`
- 后端设置：`Tests/TTSccTests/BackendSettingsStoreTests.swift`
- 导入：`Tests/TTSccTests/TextFileImporterTests.swift`
- 文本统计：`Tests/TTSccTests/TextStatisticsTests.swift`
- 拆分：`Tests/TTSccTests/TextSplitterTests.swift`
- Python runner：`Tests/TTSccTests/PythonJobRunnerTests.swift`
- 音频审核、合成选择和项目音频清理：`Tests/TTSccTests/TaskStoreTests.swift`
- 音频波形解析和缓存持久化：`Tests/TTSccTests/AudioWaveformAnalyzerTests.swift`、`Tests/TTSccTests/ProjectLibraryStoreTests.swift`
- 音频试听互斥播放：`Tests/TTSccTests/AudioPlaybackControllerTests.swift`
- 后端脚本：`BackendTests/test_ttscc_backend.py`
- IndexTTS 版本路由与参数适配：`BackendTests/test_ttscc_indextts_adapter.py`

## 验证策略

按 `docs/codex-token-rules.zh.md` 的“验证”小节执行。完整验证命令也以该文档为准。

GUI 默认不远程验证。涉及界面行为时，最终写 `GUI manual check: pending`。

## 历史文档

- `docs/superpowers/specs/2026-06-22-ttscc-design.zh.md` 是 MVP 原始设计基线。
- `docs/superpowers/plans/2026-06-22-ttscc-mvp.zh.md` 是 MVP 历史执行计划，不是当前最小上下文。
- 新功能优先写短中文 spec/plan，不继续往 1000 行历史计划里追加。
- 新设计写入 `docs/superpowers/specs/YYYY-MM-DD-<feature>-design.zh.md`。
- 新计划写入 `docs/superpowers/plans/YYYY-MM-DD-<feature>.zh.md`。

## 近期新功能文档

- `docs/superpowers/specs/2026-06-25-audio-review-design.zh.md`：音频审核与手动合成设计。
- `docs/superpowers/plans/2026-06-25-audio-review.zh.md`：音频审核与手动合成实现计划。
- `docs/superpowers/specs/2026-08-20-indextts-2-5-upgrade-design.zh.md`：IndexTTS 2.5 蓝绿并行升级设计。
- `docs/superpowers/plans/2026-08-20-indextts-2-5-upgrade.zh.md`：IndexTTS 2.5 并行升级实施计划。
