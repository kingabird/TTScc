# TTScc 设计规格

日期：2026-06-22

## 当前阅读说明

本文是 MVP 原始设计基线，不是当前完整实现清单。新会话需要当前状态时，优先读取 `docs/current-state.zh.md`；只有需要追溯初始架构取舍时再读取本文。

截至 2026-06-24，代码已在原设计基础上扩展了已有项目列表、音色库、托管音频文件、RTF 导入和文本统计。不要把本文中的“第一版”描述误认为当前功能上限。

## 文档语言

历史项目规划文档曾同时提供英文版和中文版。本文是中文设计规格，对应英文版为：

`2026-06-22-ttscc-design.md`

从 2026-06-24 起，后续新功能文档只写中文，不再要求中英文成对输出。

## 目标

构建 `TTScc`，一个本机专用的 macOS 应用，用现有 IndexTTS 安装把长文本转换成语音。

这个应用只服务当前这台机器，直接依赖：

- Python：`/path/to/index-tts/.venv/bin/python`
- IndexTTS 根目录：`/path/to/index-tts`
- 模型目录：`/path/to/index-tts/checkpoints`

第一版优先保证本机工作流可靠，不考虑打包分发、模型安装或给其他机器使用。

## 产品流程

TTScc 使用三步向导：

1. 导入
2. 编辑分段
3. 生成

这个流程保持线性，因为长文本 TTS 的自然顺序就是：导入原文、检查拆分后的文本块、再合成音频。

## 导入步骤

导入页支持：

- 拖入 UTF-8 文本文件或 Markdown 文件。
- 直接粘贴文本。
- 设置拆分参数：
  - 每段最小字符数，默认 `1`
  - 每段最大字符数，默认 `100`
  - 每段后的静音时长，单位毫秒

点击开始后，应用把文本拆分为可编辑的分段列表。拆分阶段不应要求 voice 音频、模型文件或生成参数。
每段最小和最大字符数都是可编辑参数，默认范围为 `1-100`。

## 分段编辑步骤

分段编辑页显示拆分后的文本列表。

必需操作：

- 新增分段。
- 编辑整条分段文本。
- 删除分段。
- 保持分段顺序。

第一版完成后的可选增强：

- 拖拽排序。
- 复制分段。
- 显示每段字符数。

编辑器里的分段列表就是最终要合成的文本。生成阶段必须使用用户编辑后的分段列表，而不是原始文本文件。

## 生成步骤

生成页收集：

- 说话人参考音频。整篇文章使用同一个 voice 文件。
- 输出 WAV 路径。
- 运行设置：
  - 模型目录，默认 `/path/to/index-tts/checkpoints`
  - 设备，默认 `mps`
- 生成参数：
  - temperature
  - top-p
  - top-k
  - num-beams
  - repetition-penalty
  - length-penalty
  - max-mel-tokens
- 可选情感来源：
  - emotion audio、emotion text 或 emotion vector
  - emotion weight

第一版可以把高级生成参数放在可折叠区域或次要区域。主要必填项是 voice 音频和输出路径。

## 生成策略

生成是串行的。第一版不应并行运行多个 IndexTTS 合成任务。

选择串行是因为 IndexTTS 推理会占用较多资源。并行任务会增加内存压力、MPS/GPU 争用和失败复杂度，不保证能更快完成。

SwiftUI 界面应保持响应。Python 生成任务通过后台 `Process` 运行。

## 后端工作流

TTScc 项目内应包含一个小型 Python 包装脚本。这个脚本负责编排 IndexTTS，但不修改 IndexTTS 核心代码。

后端流程：

1. 从 Swift 接收编辑后的分段和生成设置。
2. 创建每次任务独立的工作目录。
3. 写入 `batch.jsonl`，每个分段一行。
4. 调用 IndexTTS batch 生成独立分段 WAV 文件：
   - `segment_0001.wav`
   - `segment_0002.wav`
   - `segment_0003.wav`
5. 从 IndexTTS 输出中跟踪已生成的分段文件。
6. 写入 `concat.jsonl`。
7. 调用 IndexTTS concat 生成最终 WAV。
8. 向 Swift 输出结构化 JSONL 状态事件。

最终音频合并应使用 IndexTTS 的 concat 能力。TTScc 不在 Swift 里手写 WAV 拼接逻辑。

## 进度模型

UI 显示：

- 当前阶段：
  - 拆分中
  - 生成分段音频中
  - 合成最终音频中
  - 完成
  - 失败
- 已完成分段数和总分段数。
- 当前分段文本预览。
- 日志输出。
- 完成后的最终输出路径。
- 生成运行中的取消按钮。

Python 包装脚本输出的结构化 JSONL 事件是主要进度契约。第一版可靠的进度信号是“分段完成”。精确的 `segment_started` 事件是可选项，因为初始包装脚本可以通过单个 `batch --output-dir` 子进程驱动 IndexTTS，并解析完成后的 `Generated:` 行。

预期事件类型：

```json
{"type":"job_started","total":11}
{"type":"segment_completed","index":1,"total":11,"audio":".../segment_0001.wav"}
{"type":"concat_started","total":11}
{"type":"job_completed","output":".../final.wav"}
{"type":"job_failed","message":"...","index":3}
```

普通 IndexTTS 日志也可以显示在日志面板中，但应用不应把面向人的 `tqdm` 输出作为唯一进度来源。

## 失败处理

失败时：

- 停止任务。
- 显示错误信息。
- 如果能确定，显示失败分段序号。
- 保留任务工作目录，方便排查。
- 通过自动保存保留编辑后的分段列表和设置。

取消时：

- 终止 Python 进程。
- 把任务标记为已取消。
- 在有清理策略前保留部分生成文件。

## 自动保存

TTScc 自动保存最近一次任务状态。

保存内容包括：

- 原始文本。
- 编辑后的分段列表。
- 拆分设置。
- voice 参考音频路径。
- 输出路径。
- 模型目录。
- 设备。
- 生成参数。
- 最后已知任务状态。

应用启动时，如果存在自动保存数据，则恢复最近一次任务。

自动保存可以实现为这个路径下的 JSON 文件：

`~/Library/Application Support/TTScc/recent-task.json`

## 应用架构

使用 SwiftPM SwiftUI App。

建议文件结构：

```text
TTScc/
  Package.swift
  Sources/
    TTScc/
      App/
        TTSccApp.swift
      Views/
        ContentView.swift
        ImportView.swift
        SegmentEditorView.swift
        GenerateView.swift
        ProgressView.swift
      Models/
        Segment.swift
        GenerationSettings.swift
        TaskState.swift
        JobEvent.swift
      Stores/
        TaskStore.swift
      Services/
        TextSplitter.swift
        PythonJobRunner.swift
        RecentTaskStore.swift
      Support/
        Paths.swift
  scripts/
    build_and_run.sh
  backend/
    ttscc_backend.py
```

状态归属：

- 根应用持有 `TaskStore`。
- 各视图读取 store 状态，并调用明确的 store action。
- `PythonJobRunner` 管理运行中的进程生命周期。
- `RecentTaskStore` 管理自动保存持久化。

## 测试策略

Python 后端：

- 单元测试文本拆分行为。
- 单元测试 batch 和 concat manifest 写入。
- 使用模拟 IndexTTS 命令测试 JSONL 事件解析和事件顺序。

Swift：

- 单元测试 `JobEvent` 解码。
- 单元测试 `RecentTaskStore` 保存和恢复。
- 单元测试设置到命令负载的构造。

手动验证：

- 把文本文件拖入导入页。
- 拆分文本并编辑分段。
- 使用已知本地 voice 文件生成一段小样。
- 确认最终 WAV 存在并可打开。
- 确认 Python 运行时 UI 仍然响应。
- 用无效 voice 路径强制失败，并验证错误状态。

## 第一版不包含

- 给其他机器打包。
- 打包 Python、模型或 IndexTTS。
- 下载模型。
- 并行生成。
- 每段不同 voice。
- 除“恢复最近任务”以外的完整项目文件管理。
- 精细音频预览和波形编辑。

## 实现备注

- 第一版应优先使用小型 Python 包装脚本，而不是修改 IndexTTS 核心文件。
- 包装脚本可以先为所有分段调用一次 `indextts.cli_v2 batch --output-dir` 子进程，再调用一次 `indextts.cli_v2 concat` 子进程生成最终 WAV。这样可以保留 IndexTTS 在 batch 命令内部的模型复用，同时允许 TTScc 解析已完成的分段输出。
- 如果后续需要更细粒度进度事件，包装脚本可以直接导入 IndexTTS，在一次任务中保持模型加载，并围绕每次进程内推理输出事件。
- 因为应用只在本机使用，硬编码默认路径可以接受，但这些路径仍应在设置中可见且可编辑。
