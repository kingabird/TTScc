# IndexTTS 2.5 并行升级实施计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 在保留现有 IndexTTS 2 环境的前提下建立独立 IndexTTS 2.5 环境，并让 TTScc 通过自有适配层显式选择两个版本。

**Architecture:** 使用蓝绿并行环境：旧 `/path/to/index-tts` 不覆盖，新 `/path/to/index-tts-2.5` 从最新上游创建。TTScc 用版本化本机设置选择运行目录和模型目录，通过自有 Python 适配器直接调用 `infer_v2` 或 `infer_v2_5`，Swift 与 Python 的 JSONL 任务事件保持不变。

**Tech Stack:** Swift 5.10、SwiftUI、Swift Codable、Python 3.11、pytest、uv、IndexTTS 2/2.5、Git worktree

**Spec:** `docs/superpowers/specs/2026-08-20-indextts-2-5-upgrade-design.zh.md`

## Global Constraints

- 旧 IndexTTS 2 环境、`.venv`、`checkpoints`、音色和项目音频不得移动、重命名或删除。
- IndexTTS 2.5 必须使用独立 `/path/to/index-tts-2.5`、独立 `.venv` 和独立 `checkpoints_25`。
- macOS 不使用 `uv sync --all-extras`；只安装基础依赖和测试依赖。
- 旧 TTScc 设置迁移后仍选择 IndexTTS 2；不得在解码设置时创建目录或下载模型。
- 2.5 首版固定 `lang="ZH"` 和 `duration_factor=1.0`，不增加语言或速度 UI。
- 项目快照不保存后端版本；版本只属于本机应用设置。
- 正常生成不得继续依赖对上游 `indextts/cli_v2.py` 的私有参数补丁。
- 模型、输入 JSONL、生成音频、缓存和 `uv.lock` 不进入本地定制保护提交。

---

### Task 1: 收尾现有 TTScc 分支并建立升级分支

**Files:**
- Modify: `Tests/TTSccTests/GenerateViewSourceTests.swift`

**Interfaces:**
- Consumes: `GeneratedAudioReviewView` 顶部和底部都使用 `Toggle(isOn: allSelectableAudioSelection)`。
- Produces: 通过完整验证的 `main`，以及从合并后 `main` 创建的 `codex/indextts-2-5-upgrade` 分支。

- [ ] **Step 1: 修正失效的源码断言**

把 `testGeneratedAudioHeaderStartsWithSelectAllWithoutTitle` 中旧的：

```swift
headerSource.range(of: "Toggle(isOn: Binding(")
```

改为：

```swift
headerSource.range(of: "Toggle(isOn: allSelectableAudioSelection)")
```

保留顶部控件领先于计数、行内边距统一，以及底部全选控件存在的断言。

- [ ] **Step 2: 运行失效测试并确认通过**

Run:

```bash
swift test --filter GenerateViewSourceTests/testGeneratedAudioHeaderStartsWithSelectAllWithoutTitle
```

Expected: 1 test passed, 0 failures.

- [ ] **Step 3: 提交测试修正**

只暂存测试文件，检查 `git diff --cached --check` 后提交：

```bash
git add Tests/TTSccTests/GenerateViewSourceTests.swift
git commit -m "test: align audio selection regression coverage"
```

- [ ] **Step 4: 在功能分支运行完整验证**

Run:

```bash
script/build_and_run.sh --verify
swift test
python3 -m pytest BackendTests/test_ttscc_backend.py -q
```

Expected: 三条命令退出码均为 0，Swift 176 tests 全部通过，Python 10 tests 全部通过。

- [ ] **Step 5: 合并到 main 并验证合并结果**

在 `/path/to/TTScc`：

```bash
git merge --no-ff feature/ttscc-mvp
script/build_and_run.sh --verify
swift test
python3 -m pytest BackendTests/test_ttscc_backend.py -q
```

Expected: 合并成功且完整验证仍通过。保留项目指定的 `.worktrees/feature-ttscc-mvp`，不删除 worktree 或功能分支。

- [ ] **Step 6: 从合并后的 main 创建升级分支**

在主开发 worktree：

```bash
git switch -c codex/indextts-2-5-upgrade main
```

Expected: 当前分支为 `codex/indextts-2-5-upgrade`，工作区干净。

---

### Task 2: 保存 IndexTTS 本地定制并创建 2.5 工作区

**Files:**
- Existing modified: `/path/to/index-tts/indextts/cli_v2.py`
- Existing modified: `/path/to/index-tts/cli_tests/test_cli_v2_batch.py`
- Existing untracked: `/path/to/index-tts/tools/long_tts.py`
- Existing untracked: `/path/to/index-tts/cli_tests/test_long_tts_tool.py`
- Preserve unstaged: `/path/to/index-tts/uv.lock`
- Preserve untracked: `/path/to/index-tts/checkpoints/config.yaml`
- Preserve untracked: `/path/to/index-tts/inputs/*.jsonl`

**Interfaces:**
- Consumes: 当前 IndexTTS 工作区的四个本地源码/测试文件。
- Produces: `codex/index-tts-local-customizations` 保护提交和干净的 `/path/to/index-tts-2.5` 工作区。

- [ ] **Step 1: 记录并核对本地改动分类**

Run:

```bash
git status --short --untracked-files=all
git diff -- indextts/cli_v2.py cli_tests/test_cli_v2_batch.py
git diff --numstat -- uv.lock
```

Expected: 只把四个源码/测试文件纳入保护范围；`uv.lock`、模型配置和输入数据保持未暂存。

- [ ] **Step 2: 验证本地定制**

Run:

```bash
.venv/bin/python -m pytest cli_tests/test_cli_v2_batch.py cli_tests/test_long_tts_tool.py -q
```

Expected: 相关测试全部通过；失败则停止，不创建保护提交。

- [ ] **Step 3: 创建保护分支并提交允许范围**

```bash
git switch -c codex/index-tts-local-customizations
git add indextts/cli_v2.py cli_tests/test_cli_v2_batch.py tools/long_tts.py cli_tests/test_long_tts_tool.py
git diff --cached --check
git commit -m "feat: preserve local IndexTTS CLI tools"
```

Expected: `git diff --cached --name-only` 不出现 `uv.lock`、`checkpoints` 或 `inputs`。

- [ ] **Step 4: 从上游创建独立 2.5 工作区**

```bash
git worktree add -b codex/index-tts-2-5 /path/to/index-tts-2.5 origin/main
```

Expected: 新工作区 HEAD 为 `origin/main` 的 `ee40fa7` 或执行时更新后的快进提交；旧目录和旧环境保持原状。

- [ ] **Step 5: 安装 macOS 所需环境并运行非 GPU 测试**

在 `/path/to/index-tts-2.5`：

```bash
uv sync --extra test
uv run pytest -m "not gpu" -q
```

Expected: `.venv` 创建成功，非 GPU 测试退出码为 0；不得安装 `deepspeed` 或 `accel` extras。

---

### Task 3: 下载并独立验证 IndexTTS 2.5 模型

**Files:**
- Create runtime data: `/path/to/index-tts-2.5/checkpoints_25/`
- Create verification output: `/private/tmp/ttscc-indextts25-smoke.wav`

**Interfaces:**
- Consumes: `codex/index-tts-2-5` 环境、官方 `IndexTeam/IndexTTS-2.5` 模型。
- Produces: 可加载的 `checkpoints_25/config_v2_5.yaml` 与一条非空中文 WAV。

- [ ] **Step 1: 下载 2.5 模型到独立目录**

Run:

```bash
uv tool run --from huggingface-hub hf download IndexTeam/IndexTTS-2.5 --local-dir checkpoints_25
```

Expected: `checkpoints_25/config_v2_5.yaml` 存在；旧 `/path/to/index-tts/checkpoints` 未变化。

- [ ] **Step 2: 验证模块导入和模型配置**

Run:

```bash
uv run python -c "from indextts.infer_v2_5 import IndexTTS2; from pathlib import Path; assert Path('checkpoints_25/config_v2_5.yaml').is_file(); print('IndexTTS 2.5 import OK')"
```

Expected: 输出 `IndexTTS 2.5 import OK`。

- [ ] **Step 3: 选择现有参考音频并执行中文冒烟生成**

使用已有参考音频 `/path/to/index-tts/examples/voice_01.wav`，不复制、不提交。运行：

```python
from indextts.infer_v2_5 import IndexTTS2

tts = IndexTTS2(
    cfg_path="checkpoints_25/config_v2_5.yaml",
    model_dir="checkpoints_25",
    use_bf16=False,
    device="mps",
)
tts.infer(
    spk_audio_prompt="/path/to/index-tts/examples/voice_01.wav",
    text="这是 IndexTTS 二点五升级验证。",
    output_path="/private/tmp/ttscc-indextts25-smoke.wav",
    lang="ZH",
    duration_factor=1.0,
    verbose=True,
)
```

Expected: 退出码 0，输出文件存在且大小大于 44 bytes。若 MPS 明确失败，再用 `device="cpu"` 验证并如实记录；不得把失败的 MPS 结果描述为通过。

---

### Task 4: 为双版本后端设置建立可迁移数据模型

**Files:**
- Modify: `Sources/TTScc/Models/BackendSettings.swift`
- Modify: `Sources/TTScc/Services/BackendSettingsStore.swift`
- Modify: `Tests/TTSccTests/BackendSettingsStoreTests.swift`

**Interfaces:**
- Consumes: 旧 JSON `{indexTTSRootPath, modelDirectoryPath}`。
- Produces: `IndexTTSVersion`、`IndexTTSRuntimeSettings`、版本化 `BackendSettings`，以及继续可用的活动运行时计算属性。

- [ ] **Step 1: 写旧设置迁移和双配置持久化失败测试**

新增测试，覆盖以下期望：

```swift
XCTAssertEqual(loaded.selectedVersion, .v2)
XCTAssertEqual(loaded.indexTTS2.rootPath, "/legacy/index-tts")
XCTAssertEqual(loaded.indexTTS2.modelDirectoryPath, "/legacy/models")
XCTAssertEqual(loaded.indexTTS25.rootPath, "/path/to/index-tts-2.5")
XCTAssertEqual(loaded.activeRuntime, loaded.indexTTS2)
```

再验证选择 `.v2_5` 后编码/解码仍保留两个运行时配置。

- [ ] **Step 2: 运行测试确认失败**

Run: `swift test --filter BackendSettingsStoreTests`

Expected: FAIL，缺少 `IndexTTSVersion` 或版本化属性。

- [ ] **Step 3: 实现最小版本化模型和旧 JSON 解码**

实现以下接口：

```swift
public enum IndexTTSVersion: String, Codable, CaseIterable, Identifiable {
    case v2 = "2"
    case v2_5 = "2.5"
    public var id: String { rawValue }
}

public struct IndexTTSRuntimeSettings: Codable, Equatable {
    public var rootPath: String
    public var modelDirectoryPath: String?
}

public struct BackendSettings: Codable, Equatable {
    public var selectedVersion: IndexTTSVersion
    public var indexTTS2: IndexTTSRuntimeSettings
    public var indexTTS25: IndexTTSRuntimeSettings
    public var activeRuntime: IndexTTSRuntimeSettings { get set }
    public var indexTTSRootPath: String { get }
    public var indexTTSPythonPath: String { get }
    public var defaultModelDirectoryPath: String { get }
    public var expectedConfigFilename: String { get }
}
```

自定义 `init(from:)`：新键不存在时读取旧键，迁移到 v2，并给 v2.5 填入独立默认路径。编码只写新格式。

- [ ] **Step 4: 运行设置测试并提交**

Run: `swift test --filter BackendSettingsStoreTests`

Expected: PASS。

```bash
git add Sources/TTScc/Models/BackendSettings.swift Sources/TTScc/Services/BackendSettingsStore.swift Tests/TTSccTests/BackendSettingsStoreTests.swift
git commit -m "feat: persist versioned IndexTTS runtimes"
```

---

### Task 5: 建立 TTScc 自有 IndexTTS Python 适配器

**Files:**
- Create: `backend/ttscc_indextts_adapter.py`
- Create: `BackendTests/test_ttscc_indextts_adapter.py`

**Interfaces:**
- Consumes: `--version`, `--index-root`, `--model-dir`, `--batch-file`, `--output-dir`,可选 `--device` 和采样参数。
- Produces: 每个成功分段一行形如 `Generated: /private/tmp/segment-0001.wav`，非零退出码与可读错误文本。

- [ ] **Step 1: 写版本路由、参数映射和单次加载失败测试**

测试用假 `indextts.infer_v2` 与 `indextts.infer_v2_5` 模块注入 `sys.modules`，断言：

```python
assert calls["constructor_count"] == 1
assert calls["v2_kwargs"]["cfg_path"].endswith("config.yaml")
assert calls["v25_kwargs"]["cfg_path"].endswith("config_v2_5.yaml")
assert calls["v25_infer"]["lang"] == "ZH"
assert calls["v25_infer"]["duration_factor"] == 1.0
assert calls["infer"]["temperature"] == 0.8
```

覆盖情绪音频、情绪文本、情绪向量互斥映射，以及模型未写输出文件时返回失败。

- [ ] **Step 2: 运行测试确认失败**

Run: `python3 -m pytest BackendTests/test_ttscc_indextts_adapter.py -q`

Expected: FAIL，因为适配器文件不存在。

- [ ] **Step 3: 实现最小适配器**

实现并保持以下函数边界：

```python
def load_payload(path: Path) -> dict: ...
def load_tts_factory(version: str): ...
def constructor_kwargs(version: str, model_dir: Path, device: str | None, uses_emotion_text: bool) -> dict: ...
def inference_kwargs(version: str, row: dict, output_path: Path, generation: dict) -> dict: ...
def run_generation(payload: dict) -> list[Path]: ...
def main(argv=None) -> int: ...
```

适配器在导入前把 `index_root` 插入 `sys.path`；每次任务构造一次模型；逐行读取 batch JSONL；输出路径采用 `segment-0001.wav` 顺序命名；每条成功后打印 `Generated:`。

- [ ] **Step 4: 运行适配器测试并提交**

Run: `python3 -m pytest BackendTests/test_ttscc_indextts_adapter.py -q`

Expected: PASS。

```bash
git add backend/ttscc_indextts_adapter.py BackendTests/test_ttscc_indextts_adapter.py
git commit -m "feat: add versioned IndexTTS adapter"
```

---

### Task 6: 将任务后端切换到自有适配器并本地合成 WAV

**Files:**
- Modify: `backend/ttscc_backend.py`
- Modify: `BackendTests/test_ttscc_backend.py`

**Interfaces:**
- Consumes: payload 键 `backend_version`, `python`, `index_root`, `model_dir`, `generation`。
- Produces: 保持现有 `job_started`、`segment_started`、`segment_completed`、`segments_completed`、`concat_started`、`job_completed`、`job_failed` JSONL 协议。

- [ ] **Step 1: 写适配命令和本地合成失败测试**

断言生产命令形态：

```python
assert command[:2] == ["/custom/python", str(backend.ADAPTER_PATH)]
assert payload["backend_version"] in {"2", "2.5"}
```

新增 WAV 合成测试：两个同格式 PCM WAV 按 `silence_after_ms` 合成；声道、采样宽度或采样率不一致时失败且不留下部分目标文件。

- [ ] **Step 2: 运行测试确认失败**

Run: `python3 -m pytest BackendTests/test_ttscc_backend.py -q`

Expected: FAIL，仍调用 `indextts.cli_v2`。

- [ ] **Step 3: 实现适配命令和原子本地合成**

生产生成命令改为调用 `ttscc_indextts_adapter.py --payload /absolute/job/adapter-payload.json`；保留 `--index-command` 测试注入入口。实现：

```python
def concatenate_wav_segments(rows, output_path): ...
```

使用标准库 `wave` 检查格式，把结果先写入同目录临时文件，再用 `os.replace` 原子替换。合成不再调用上游 CLI。

- [ ] **Step 4: 运行后端全部测试并提交**

Run:

```bash
python3 -m pytest BackendTests/test_ttscc_backend.py BackendTests/test_ttscc_indextts_adapter.py -q
```

Expected: PASS。

```bash
git add backend/ttscc_backend.py BackendTests/test_ttscc_backend.py
git commit -m "refactor: own IndexTTS generation boundary"
```

---

### Task 7: 把版本化设置接入 Swift payload、Store 和界面

**Files:**
- Modify: `Sources/TTScc/Support/Paths.swift`
- Modify: `Sources/TTScc/Services/PythonJobRunner.swift`
- Modify: `Sources/TTScc/Stores/TaskStore.swift`
- Modify: `Sources/TTScc/Views/BackendSettingsView.swift`
- Modify: `Tests/TTSccTests/PythonJobRunnerTests.swift`
- Modify: `Tests/TTSccTests/TaskStoreTests.swift`
- Modify: `Tests/TTSccTests/ContentViewSourceTests.swift`

**Interfaces:**
- Consumes: Task 4 的 `BackendSettings.selectedVersion` 与活动运行时。
- Produces: payload `backend_version`，以及可选择并分别编辑 v2/v2.5 路径的设置界面。

- [ ] **Step 1: 写 payload、Store 与界面失败测试**

Swift payload 测试断言：

```swift
XCTAssertEqual(payload["backend_version"] as? String, "2.5")
XCTAssertEqual(payload["index_root"] as? String, "/tmp/index-tts-2.5")
XCTAssertEqual(payload["model_dir"] as? String, "/tmp/checkpoints_25")
```

Store 测试断言切换到 2.5 后只更新 2.5 路径，切回 v2 后旧路径仍存在。SourceTests 断言设置页有 `Picker("版本"`，且不出现语言或速度控件。

- [ ] **Step 2: 运行相关测试确认失败**

Run:

```bash
swift test --filter BackendSettingsStoreTests
swift test --filter PythonJobRunnerTests
swift test --filter ContentViewSourceTests
```

Expected: 至少一个版本化行为断言失败。

- [ ] **Step 3: 实现 payload 和 Store 动作**

`PythonJobPayload.make` 增加：

```swift
payload["backend_version"] = backendSettings.selectedVersion.rawValue
```

`TaskStore` 增加并持久化：

```swift
public func selectBackendVersion(_ version: IndexTTSVersion)
public func updateBackendIndexTTSRootPath(_ path: String)
public func updateBackendModelDirectoryPath(_ path: String)
```

后两个动作只修改活动运行时。`AppPaths.backendAdapterScript` 从 `backendScript` 的同目录解析 `ttscc_indextts_adapter.py`。`backendSettingsChecks()` 额外检查 `expectedConfigFilename`、适配脚本，以及活动根目录下的 `indextts/infer_v2.py` 或 `indextts/infer_v2_5.py`。该检查不导入 Torch；导入错误由 Python 适配器在生成时报告。

- [ ] **Step 4: 实现后端设置界面**

增加版本 Picker，选择变化时刷新两个路径草稿和检查结果。路径控件继续沿用现有样式，只显示活动版本；恢复默认重置两套运行时。界面不创建目录、不下载模型。

- [ ] **Step 5: 运行相关测试并提交**

Run:

```bash
swift test --filter BackendSettingsStoreTests
swift test --filter PythonJobRunnerTests
swift test --filter TaskStoreTests
swift test --filter ContentViewSourceTests
```

Expected: PASS。

```bash
git add Sources/TTScc/Support/Paths.swift Sources/TTScc/Services/PythonJobRunner.swift Sources/TTScc/Stores/TaskStore.swift Sources/TTScc/Views/BackendSettingsView.swift Tests/TTSccTests/PythonJobRunnerTests.swift Tests/TTSccTests/TaskStoreTests.swift Tests/TTSccTests/ContentViewSourceTests.swift
git commit -m "feat: select IndexTTS backend version"
```

---

### Task 8: 文档、完整验证与真实 A/B

**Files:**
- Modify: `docs/current-state.zh.md`
- Modify if verification requires: files from Tasks 4-7 only

**Interfaces:**
- Consumes: 两个可用本机环境与 TTScc 版本选择。
- Produces: 自动化全绿、真实 v2/v2.5 音频证据和明确回滚结果。

- [ ] **Step 1: 更新当前状态文档**

记录：两个后端版本、分别持久化的目录、2.5 中文固定语言、TTScc 自有适配层、旧设置迁移、回滚方式和新增测试文件。不要把模型下载状态写成产品能力。

- [ ] **Step 2: 运行完整自动化验证**

Run:

```bash
script/build_and_run.sh --verify
swift test
python3 -m pytest BackendTests -q
```

Expected: 全部退出码为 0；记录实际 Swift/Python 测试数量。

- [ ] **Step 3: 用同一参考音频完成真实 A/B**

分别构造 `backend_version="2"` 与 `backend_version="2.5"` 的单段 payload，使用相同参考音频和文本，通过各自 `.venv/bin/python backend/ttscc_backend.py --payload ...` 生成到 `/private/tmp`。

Expected: 两次都包含 `job_started`、`segment_completed`、`segments_completed`，两个 WAV 均存在且非空；记录设备与文件大小。真实生成失败则保留旧版默认并报告具体失败，不把升级标记完成。

- [ ] **Step 4: 验证回滚路径**

将测试用 BackendSettings 从 2.5 切回 2，确认 payload 恢复旧 Python、旧根目录与旧模型目录；不得修改项目快照或音频文件。

- [ ] **Step 5: 检查最终范围并提交文档**

```bash
git status --short --untracked-files=all
git diff --stat main...HEAD
git diff --check
git add docs/current-state.zh.md
git commit -m "docs: document IndexTTS 2.5 backend"
```

Expected: TTScc 提交不包含模型、真实参考音频、生成 WAV、输入 JSONL 或 IndexTTS `.venv`。

- [ ] **Step 6: 最终汇报**

汇报两个仓库的分支和提交、自动化测试数量、真实 v2/v2.5 结果、未保存的运行产物、回滚方式，并标记 `GUI manual check: pending`。
