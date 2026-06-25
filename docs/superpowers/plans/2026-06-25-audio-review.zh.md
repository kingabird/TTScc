# 音频审核与手动合成 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 生成分段音频后进入审核列表，由用户选择、删除、导出并手动合成。

**Architecture:** 后端拆出 `generate_segments` 和 `concat_audio` 两个 operation；Swift 层在 `TaskStore` 保存项目音频列表和合成状态；UI 在生成页展示每条音频的状态和操作。项目音频统一放入项目专属目录，删除项目时清理。

**Tech Stack:** SwiftPM、SwiftUI Observation、AppKit 文件面板、Python 后端脚本、XCTest、pytest。

---

### Task 1: 后端拆分生成与合成

**Files:**
- Modify: `backend/ttscc_backend.py`
- Modify: `BackendTests/test_ttscc_backend.py`

- [ ] 写 pytest：`operation=generate_segments` 时只输出分段事件，不输出 `concat_started`，不创建最终输出。
- [ ] 写 pytest：`operation=concat_audio` 时使用 `audio_segments` 写 `concat.jsonl` 并输出 `job_completed`。
- [ ] 实现 `run_generate_segments` 和 `run_concat_audio`，默认 operation 保持向后兼容。
- [ ] 运行 `python3 -m pytest BackendTests/test_ttscc_backend.py -q`。

### Task 2: Swift runner 和模型

**Files:**
- Create: `Sources/TTScc/Models/GeneratedAudio.swift`
- Modify: `Sources/TTScc/Services/PythonJobRunner.swift`
- Modify: `Sources/TTScc/Services/ProjectLibraryStore.swift`
- Modify: `Tests/TTSccTests/PythonJobRunnerTests.swift`

- [ ] 写 XCTest：payload 支持 `operation`、项目音频输出目录、合成音频列表。
- [ ] 新增 `GeneratedAudio` 模型和状态枚举。
- [ ] 扩展 runner 协议，支持启动分段生成和合成。
- [ ] Project snapshot 保存 `generatedAudios`。
- [ ] 运行相关 Swift 测试。

### Task 3: TaskStore 用户动作

**Files:**
- Modify: `Sources/TTScc/Stores/TaskStore.swift`
- Modify: `Tests/TTSccTests/TaskStoreTests.swift`

- [ ] 写 XCTest：`segment_completed` 保存音频条目并进入等待合成。
- [ ] 写 XCTest：删除音频同步删除对应文本和文件。
- [ ] 写 XCTest：合成只使用选中且存在音频的条目。
- [ ] 写 XCTest：删除项目清理项目音频目录。
- [ ] 实现选择、删除、重新生成、合成、导出所需状态方法。
- [ ] 运行 `swift test`。

### Task 4: 生成页 UI

**Files:**
- Modify: `Sources/TTScc/Views/GenerateView.swift`
- Modify: `Sources/TTScc/Views/GenerationProgressView.swift`
- Modify: `Sources/TTScc/Views/ContentView.swift`

- [ ] 在生成页显示音频审核列表。
- [ ] 每条显示勾选、状态、文本、路径、试听、重新生成、删除、导出。
- [ ] 删除使用确认弹窗，提醒会同时删除文本和音频。
- [ ] 顶部保留整体摘要，日志默认折叠。
- [ ] 项目列表删除提示改为会删除项目托管音频。

### Task 5: 文档和验证

**Files:**
- Modify: `docs/current-state.zh.md`

- [ ] 更新当前产品能力、架构摘要、常改文件和测试索引。
- [ ] 运行 `script/build_and_run.sh --verify`。
- [ ] 运行 `swift test`。
- [ ] 运行 `python3 -m pytest BackendTests/test_ttscc_backend.py -q`。
- [ ] 检查 `git status --short --untracked-files=all`、`git diff --stat` 和关键 diff。
