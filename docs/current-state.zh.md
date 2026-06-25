# TTScc 当前状态

更新日期：2026-06-25

## 工作区

- 主开发 worktree：`/path/to/TTScc/.worktrees/feature-ttscc-mvp`
- 当前分支：`feature/ttscc-mvp`
- 本机 IndexTTS Python：`/path/to/index-tts/.venv/bin/python`
- 默认模型目录：`/path/to/index-tts/checkpoints`

## 当前产品能力

- 导入文本、Markdown 和 RTF。
- 显示导入文本统计。
- 按最小/最大字符数拆分文本。
- 编辑分段，支持新增、删除、空段提示和字符数显示。
- 自动保存有内容的项目，并维护已有项目列表。
- 生成页选择输出 WAV、模型目录、设备、静音间隔和高级生成参数。
- 音色库支持新建、选择、编辑、删除；音频文件复制到应用托管目录。
- 通过 Python 后端串行调用 IndexTTS，使用 JSON payload 和 JSONL 事件汇报进度。
- 生成中可取消；取消后忽略旧事件，避免污染下一次任务。

## 架构摘要

- `TaskStore` 是根状态和动作入口，连接 UI、持久化、拆分和生成。
- `ProjectLibraryStore` 保存项目快照，供“已有项目”列表恢复；当前不再维护独立 `recent-task.json`。
- `VoicePresetStore` 保存音色元数据，并管理 `Application Support/TTScc/voices` 下的音频文件。
- `PythonJobRunner` 创建任务工作目录、写 `payload.json`、启动后端脚本并解析事件。
- `backend/ttscc_backend.py` 写 IndexTTS batch/concat manifest，调用 IndexTTS，并输出结构化事件。

## 常改文件

- 导入体验：`Sources/TTScc/Views/ImportView.swift`、`Sources/TTScc/Services/TextFileImporter.swift`
- 分段逻辑：`Sources/TTScc/Services/TextSplitter.swift`、`Sources/TTScc/Views/SegmentEditorView.swift`
- 生成流程：`Sources/TTScc/Views/GenerateView.swift`、`Sources/TTScc/Views/GenerationProgressView.swift`、`Sources/TTScc/Services/PythonJobRunner.swift`
- 音色库：`Sources/TTScc/Models/VoicePreset.swift`、`Sources/TTScc/Services/VoicePresetStore.swift`、`Sources/TTScc/Views/VoiceLibrarySheet.swift`
- 项目恢复：`Sources/TTScc/Services/ProjectLibraryStore.swift`、`Sources/TTScc/Stores/TaskStore.swift`
- 本机路径：`Sources/TTScc/Support/Paths.swift`
- 后端：`backend/ttscc_backend.py`

## 测试索引

- Swift 状态和持久化：`Tests/TTSccTests/TaskStoreTests.swift`
- 音色库：`Tests/TTSccTests/VoicePresetStoreTests.swift`
- 项目库：`Tests/TTSccTests/ProjectLibraryStoreTests.swift`
- 导入：`Tests/TTSccTests/TextFileImporterTests.swift`
- 文本统计：`Tests/TTSccTests/TextStatisticsTests.swift`
- 拆分：`Tests/TTSccTests/TextSplitterTests.swift`
- Python runner：`Tests/TTSccTests/PythonJobRunnerTests.swift`
- 后端脚本：`BackendTests/test_ttscc_backend.py`

## 默认验证

```bash
script/build_and_run.sh --verify
swift test
python3 -m pytest BackendTests/test_ttscc_backend.py -q
```

GUI 默认不远程验证。涉及界面行为时，最终写 `GUI manual check: pending`。

## 历史文档

- `docs/superpowers/specs/2026-06-22-ttscc-design.zh.md` 是 MVP 原始设计基线。
- `docs/superpowers/plans/2026-06-22-ttscc-mvp.zh.md` 是 MVP 历史执行计划，不是当前最小上下文。
- 新功能优先写短中文 spec/plan，不继续往 1000 行历史计划里追加。
- 新设计写入 `docs/superpowers/specs/YYYY-MM-DD-<feature>-design.zh.md`。
- 新计划写入 `docs/superpowers/plans/YYYY-MM-DD-<feature>.zh.md`。
