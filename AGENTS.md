# TTScc Agent 指令

- 这是只给本机使用的 macOS SwiftPM SwiftUI App。
- 开发前先读 `docs/codex-token-rules.zh.md`，并按其中规则节省 token。
- 新会话优先读 `docs/current-state.zh.md`。除非要追溯历史实现步骤，不要默认读取 `docs/superpowers/plans/2026-06-22-ttscc-mvp.zh.md` 全文。
- 应用依赖本机 IndexTTS 环境：`/path/to/index-tts/.venv` 和现有本地模型/checkpoint 目录。
- 项目主开发 worktree：`/path/to/TTScc/.worktrees/feature-ttscc-mvp`。

## 最小启动上下文

以下路径相对于主开发 worktree。

- `docs/current-state.zh.md`：当前实现状态、常改文件和验证命令。新会话优先读它。
- `docs/codex-token-rules.zh.md`：token 节省规则。
- `Package.swift`：SwiftPM 包配置。
- `Sources/TTScc/`：macOS SwiftUI App 主代码。
- `backend/ttscc_backend.py`：调用 IndexTTS 的本地后端脚本。
- `Tests/TTSccTests/`：Swift 单元测试。
- `BackendTests/`：Python 后端测试。
- `script/build_and_run.sh`：构建、启动和脚本验证入口。

## 当前模块索引

- `Sources/TTScc/Stores/TaskStore.swift`：根状态、项目保存、音色库、拆分、生成和进度事件处理。
- `Sources/TTScc/Models/GeneratedAudio.swift`：项目内分段音频、勾选状态和生成状态模型。
- `Sources/TTScc/Services/ProjectLibraryStore.swift`：已有项目列表、项目快照和自动保存持久化。
- `Sources/TTScc/Services/VoicePresetStore.swift`：音色预设和托管音频文件持久化。
- `Sources/TTScc/Services/PythonJobRunner.swift`：Python 后端进程和 JSONL 事件解析。
- `Sources/TTScc/Services/TextSplitter.swift`：文本拆分。
- `Sources/TTScc/Services/TextFileImporter.swift`：文本、Markdown、RTF 导入。
- `Sources/TTScc/Views/ContentView.swift`：侧边栏、导入新项目、已有项目入口。
- `Sources/TTScc/Views/ImportView.swift`：导入页和文本统计。
- `Sources/TTScc/Views/SegmentEditorView.swift`：分段编辑。
- `Sources/TTScc/Views/GenerateView.swift`：生成设置、音色选择和进度入口。
- `Sources/TTScc/Views/VoiceLibrarySheet.swift`：音色库选择、新建、编辑、删除。

## 默认流程

- 默认不要使用 Computer Use 做 GUI 验证。只做脚本验证，GUI 行为交给用户人工确认。
- 默认验证命令：
  - `script/build_and_run.sh --verify`
  - `swift test`
  - `python3 -m pytest BackendTests/test_ttscc_backend.py -q`
- 提交或汇报完成前，检查 `git status --short --untracked-files=all`、`git diff --stat` 和自己修改文件的关键 diff。
- 不要删除或回滚用户已有改动，除非用户明确要求。

## 文档维护

- 开发完成新功能后，检查是否需要更新 `docs/current-state.zh.md`。
- 若改动包含用户可见能力、工作流、持久化文件、默认验证命令、关键模块或常改文件变化，必须同步更新 `docs/current-state.zh.md`。
- 小型 bugfix、纯内部重构或测试补充不需要更新当前状态文档，除非它改变上述索引或流程。
- 后续新文档只写中文，不再要求中英文成对。
- 不继续往 `docs/superpowers/plans/2026-06-22-ttscc-mvp*.md` 追加新功能细节；新功能需要设计时，另写短中文 spec/plan，并在 `docs/current-state.zh.md` 中保留一句当前状态摘要。
- 新功能短文档路径：
  - 设计：`docs/superpowers/specs/YYYY-MM-DD-<feature>-design.zh.md`
  - 计划：`docs/superpowers/plans/YYYY-MM-DD-<feature>.zh.md`
