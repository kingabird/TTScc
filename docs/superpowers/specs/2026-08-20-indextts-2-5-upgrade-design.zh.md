# IndexTTS 2.5 并行升级设计

## 背景

TTScc 当前通过本机 `/path/to/index-tts` 的 `.venv` 调用 `indextts.cli_v2`。该 IndexTTS 仓库停留在 `5ad3403`，远端 `origin/main` 已前进到 `ee40fa7`，包含 IndexTTS 2.5 与后续修复。

现有 IndexTTS 工作区不能直接更新：它包含 TTScc 依赖的 CLI 生成参数补丁、长文本工具与测试，同时 `cli_v2.py`、对应测试和 `uv.lock` 也被上游修改。直接 pull 既可能冲突，也可能移除 TTScc 当前使用的 `--temperature`、`--top-p`、`--max-mel-tokens` 等参数。

## 目标

- 保持当前 IndexTTS 2 环境可用，在升级失败时可立即回退。
- 在独立目录、独立虚拟环境和独立模型目录中安装 IndexTTS 2.5。
- 把 TTScc 专用的调用适配从上游 `index-tts` 仓库移入 TTScc，避免继续维护对 `cli_v2.py` 的长期私有补丁。
- 让用户在后端设置中明确选择 IndexTTS 2 或 IndexTTS 2.5，并为两个版本分别保存运行目录和模型目录。
- 保持现有 Swift 与 Python 之间的 JSONL 任务事件协议不变。

## 非目标

- 本次不删除旧 IndexTTS 2 环境、模型或本地工具。
- 本次不把 IndexTTS 2.5 设为无条件默认；旧设置迁移后仍选择 IndexTTS 2。
- 本次不实现自动下载模型、自动升级或静默修改 Python 环境。
- 本次不增加完整的多语言选择界面；首版 2.5 适配固定使用中文语言标记 `ZH`。
- 本次不引入 HTTP 后端、远程推理或 CUDA/DeepSpeed 配置界面。

## 总体方案

采用并行的蓝绿升级：

- 旧环境：`/path/to/index-tts`，继续承载 IndexTTS 2 与现有本地定制。
- 新环境：`/path/to/index-tts-2.5`，从最新 `origin/main` 创建，使用自己的 `.venv`。
- 旧模型：保留现有 `checkpoints`。
- 新模型：使用独立 `checkpoints_25`，不得与旧模型混放。
- TTScc 根据后端设置选择环境和模型；切换版本不修改或迁移项目内容。

升级过程先验证新环境本身，再接入 TTScc，最后才允许用户主动选择 2.5。任何阶段失败都保留旧环境和旧设置。

## IndexTTS 本地改动保护

在更新前，从当前 IndexTTS `main` 创建保护分支 `codex/index-tts-local-customizations`，只提交需要长期保存的源码和测试：

- `indextts/cli_v2.py`
- `cli_tests/test_cli_v2_batch.py`
- `tools/long_tts.py`
- `cli_tests/test_long_tts_tool.py`

以下内容不进入保护提交：

- `checkpoints/config.yaml` 与其他模型文件
- `inputs/*.jsonl` 运行输入
- 生成音频、缓存和临时文件
- `uv.lock`，除非审查证明它包含必须保留的显式依赖变化；否则在新环境中由上游 `pyproject.toml` 重新解析

保护分支只用于保存和比对本地定制。IndexTTS 2.5 环境从 `origin/main` 单独创建，不把整个旧工作区直接合并进去。

## 2.5 环境

新环境从 `origin/main` 创建分支 `codex/index-tts-2.5`。macOS 环境不使用 `uv sync --all-extras`，避免安装只面向 CUDA/DeepSpeed 的可选依赖；安装基础依赖、测试依赖，以及确有需要时的 WebUI 依赖。

2.5 模型下载到 `checkpoints_25`。官方模型实际配置文件名仍为 `config.yaml`；版本由独立模型目录与 `infer_v2_5` 模块共同区分，不得复用旧版 `checkpoints/config.yaml`。首次接入 TTScc 前必须先通过独立 Python 冒烟测试：

- 能导入 `indextts.infer_v2_5.IndexTTS2`。
- 能从 `checkpoints_25` 加载模型。
- 自动设备或 MPS 能生成一条短中文 WAV。
- MPS 不可用时，CPU 回退能给出明确结果或错误，不静默切换后宣称成功。

## TTScc 适配层

新增 TTScc 自有的 Python 适配脚本，由现有 `backend/ttscc_backend.py` 以所选环境的 Python 启动。适配脚本负责：

- 根据 payload 中的后端版本导入 `indextts.infer_v2.IndexTTS2` 或 `indextts.infer_v2_5.IndexTTS2`。
- 每次任务只加载一次模型，再按 TTScc 已拆分的分段顺序生成音频。
- 把现有音色、情绪来源、情绪权重和采样参数映射到对应版本的 Python API。
- IndexTTS 2.5 固定传入 `lang="ZH"` 和 `duration_factor=1.0`；IndexTTS 2 维持现有参数语义。TTScc 当前没有速度参数，本次不扩展速度控制界面。
- 将模型的普通输出隔离为日志，避免破坏 TTScc 要求的 JSONL 事件流。
- 使用明确退出码和错误文本报告导入失败、模型缺失、设备不可用和生成失败。

现有 `ttscc_backend.py` 继续拥有任务级行为：payload 校验、工作目录、分段进度、取消、合成和 JSONL 事件。Swift 层不直接依赖 IndexTTS 的模块或输出格式。

适配完成后，TTScc 正常生成不再需要上游 `indextts.cli_v2` 的私有生成参数补丁；旧 CLI 和长文本工具仍保留在保护分支，便于独立使用。

## 后端设置与迁移

`BackendSettings` 增加：

- 当前选择的后端版本：IndexTTS 2 或 IndexTTS 2.5。
- IndexTTS 2 的运行目录和可选模型目录。
- IndexTTS 2.5 的运行目录和可选模型目录。

设置文件需要向后兼容。读取旧格式时：

- 旧 `indexTTSRootPath` 与 `modelDirectoryPath` 迁移为 IndexTTS 2 配置。
- 当前版本设置为 IndexTTS 2。
- IndexTTS 2.5 使用预设路径，但不会在读取设置时创建目录、下载模型或切换版本。

后端设置界面提供版本选择，并只编辑当前版本对应的目录。状态检查需要区分：Python 不存在、模型目录不存在、配置文件不匹配版本、适配脚本不存在，以及对应版本的模块入口文件不存在。真正的 Python import 错误由适配器在生成时报告，设置页不加载 Torch 或模型。

项目快照不保存后端版本；版本是本机应用设置。切换版本不会创建新项目或修改原项目内容，只影响后续生成任务。

## 数据与回滚

- 不移动、不重命名、不删除旧 `.venv`、`checkpoints`、音色文件或项目生成音频。
- 2.5 生成结果仍写入项目专属音频目录，与旧版结果使用相同项目持久化协议。
- 回滚只需在后端设置中切回 IndexTTS 2；无需回滚项目数据。
- 如果新环境安装或模型下载失败，删除目标需另行确认；默认保留现场供诊断。
- 如果设置迁移失败，应用报告设置读取错误，不覆盖原设置文件。

## 实施顺序

1. 修复当前 TTScc 失效的全选控件 SourceTests，并完成现有功能分支到 `main` 的合并；保留项目指定的主开发 worktree。
2. 在 IndexTTS 仓库创建本地定制保护分支并提交允许范围内的源码和测试。
3. 从 `origin/main` 创建独立 2.5 环境，安装依赖并下载独立模型。
4. 完成 2.5 独立冒烟测试。
5. 在 TTScc 新分支中先补充设置迁移和 Python 适配层测试，再实现版本选择与适配。
6. 运行完整自动化验证和真实音频 A/B 验证。
7. 保持 IndexTTS 2 为默认，交由用户确认是否长期切换默认版本。

## 验证

### IndexTTS 环境

- 保护分支提交范围不含模型、输入 JSONL、生成音频或缓存。
- 新工作区相对 `origin/main` 的源码改动仅包含确需保留的本地适配，不混入旧 `uv.lock`。
- 运行上游非 GPU 测试和与适配相关的窄测试。
- 真实生成分别验证 IndexTTS 2 与 2.5；使用同一参考音频和短中文文本，记录设备、退出码和输出路径。

### TTScc

- Swift 测试覆盖旧设置迁移、两个版本配置持久化、默认版本和 payload 映射。
- Python 测试使用假模块覆盖版本路由、参数映射、分段顺序、错误转换和日志隔离。
- 运行：
  - `script/build_and_run.sh --verify`
  - `swift test`
  - `python3 -m pytest BackendTests/test_ttscc_backend.py -q`
- 真实 IndexTTS 2 与 2.5 各生成至少一条音频；只有输出文件存在、非空且任务事件完整时才视为通过。
- GUI 行为由用户人工确认，最终标记 `GUI manual check: pending`。

## 完成标准

- 旧 IndexTTS 2 环境和项目数据保持可用。
- IndexTTS 2.5 位于独立环境并通过真实中文生成。
- TTScc 可以显式选择两个版本，旧设置无损迁移且默认保持 IndexTTS 2。
- TTScc 不再依赖修改上游 `cli_v2.py` 才能传递生成参数。
- 自动化测试全部通过，真实 A/B 结果有明确证据，回滚路径已验证。
