<p align="center">
  <img src="Resources/AppIcon.svg" width="112" alt="TTScc 图标">
</p>

# TTScc

一个面向长文本配音的 macOS 原生应用，使用本机 **IndexTTS 2.5** 生成音频。

导入文稿后，可以拆分和编辑段落、选择参考音色、逐段试听与重新生成，再将选中的音频合成导出。项目会自动保存，方便继续修改。

当前提供源码构建方式，尚未提供经过 Developer ID 签名和公证的正式安装包。

## 功能

- 导入纯文本、Markdown 和 RTF，按字符数拆分并编辑段落。
- 管理参考音色，调整生成参数和情绪参数。
- 查看生成进度、音频波形，逐段或连续试听。
- 编辑已生成段落的文稿，选择段落重新生成或合成。
- 导出合成音频、所选音频、全部音频及所选文稿。
- 自动保存项目，恢复已有项目。
- 原生可折叠侧栏，四套配色，支持浅色、深色和跟随系统。

目前只接入 IndexTTS 2.5；适配器固定使用中文语言标记 `ZH` 和 `duration_factor=1.0`，没有语言或语速选择器。

## 环境要求

| 部分 | 要求 |
| --- | --- |
| 构建客户端 | 完整 Xcode 26 或更新版本，包含 macOS SDK；不能只安装 Command Line Tools |
| 运行客户端 | 部署目标为 macOS 14；较新的窗口外观按系统版本启用。尚未完成所有旧系统的兼容性验证 |
| 硬件 | 当前以 Apple Silicon Mac 为验证目标；Intel Mac 尚未验证 |
| 语音后端 | 单独安装 IndexTTS 2.5、其 `.venv` Python 环境和模型 |
| Python | 后端环境建议使用 Python 3.11；具体范围以选定的上游版本为准 |
| 模型存储 | 为模型和生成音频预留空间；模型可放外置磁盘，生成时需保持连接 |

**App 包含任务脚本和 IndexTTS 适配脚本，但不包含 Python、IndexTTS 本体或模型权重。** 仅构建客户端和运行自动测试，不需要下载模型。

## 构建并启动

下载或克隆本仓库后，在包含 `Package.swift` 的仓库根目录执行：

```bash
xcode-select -p
xcodebuild -version
./script/build_and_run.sh
```

若当前开发目录指向 Command Line Tools，请先在 Xcode 的 Settings → Locations 中选择完整 Xcode 的 Command Line Tools。

构建结果位于 `dist/TTScc.app`。默认命令会关闭现有 TTScc 进程后重建并启动，请先结束正在运行的生成任务。

其他构建方式：

```bash
# 只构建，不关闭或启动应用
./script/build_and_run.sh --build-only

# 只构建 Release 配置的 App
./script/build_and_run.sh --build-only release

# 构建、启动并检查进程是否存在
./script/build_and_run.sh --verify
```

这些命令生成的是本地开发包；Release 配置本身不等于完成签名、公证或发行验证。`--verify` 只检查启动，不代表真实模型推理已经验证。

## 准备 IndexTTS 2.5

已有可用环境时，可以直接在 App 中选择目录，不必重复安装。

新环境请先阅读 [IndexTTS 官方安装说明](https://github.com/index-tts/index-tts/blob/main/docs/README_zh.md)和[上游许可证](https://github.com/index-tts/index-tts/blob/main/LICENSE)。下面是使用 [uv](https://docs.astral.sh/uv/getting-started/installation/) 准备独立环境的示例，在你希望保存后端的目录执行：

```bash
git clone https://github.com/index-tts/index-tts.git
cd index-tts
uv sync --python 3.11

# 下载到 TTScc 默认推导的模型目录
uv tool run --from huggingface-hub hf download IndexTeam/IndexTTS-2.5 --local-dir checkpoints_25

# 检查模块能否导入；不会加载模型进行生成
.venv/bin/python -c 'from indextts.infer_v2_5 import IndexTTS2; print("IndexTTS 2.5 导入成功")'
```

macOS 的这条安装路径只使用基础依赖，不需要 WebUI、CUDA 或 DeepSpeed 的可选依赖。上游依赖可能更新，遇到安装错误时请结合所选版本的说明处理；建议记录已验证环境的上游 commit，避免随意升级正在使用的环境。

TTScc 需要以下目录结构：

```text
index-tts/
├── .venv/bin/python
├── indextts/infer_v2_5.py
└── checkpoints_25/
    ├── config.yaml
    └── …模型文件
```

也可以按上游文档下载到 `checkpoints` 或其他目录，然后在 App 中显式选择该模型目录。模型需与 2.5 模块匹配，不能直接复用 IndexTTS 2 的权重。

模型和依赖下载需要联网；上游部分辅助资源可能在首次运行时下载。TTScc 不提供云端 TTS 服务，生成由本机配置的 Python 环境执行。

## 第一次使用

1. 打开 **后端设置**，选择 IndexTTS 根目录。App 会自动推导其中的 `.venv/bin/python`。
2. 选择模型目录，或留空使用根目录下的 `checkpoints_25`，点击 **测试配置**。
3. 新建项目，粘贴或导入文本，调整拆分参数并进入分段编辑。
4. 进入生成页，通过音色选择入口导入参考音频并选择音色；首次建议用短文本和清晰的 WAV 参考音频。
5. 生成后逐段试听。需要修改时编辑文稿，重新生成对应段落，再合成选中音频。
6. 使用窗口右上角的导出入口保存音频或文稿。

“测试配置”检查路径、文件和 Python 可执行权限，不会加载模型。即使检查通过，仍需用一次短文本生成验证依赖、模型完整性和运算设备。

取消生成会终止该任务的模型进程及同进程组工作进程；超时后强制结束。已经完成的段落可继续查看，取消合成不会覆盖原有输出。

## 数据与备份

应用数据保存在：

```text
~/Library/Application Support/TTScc/
├── projects.json          # 项目记录
├── backend-settings.json  # 本机后端配置
├── voice-presets.json     # 音色记录
├── voices/                # 导入的参考音频
└── projects/              # 项目音频与任务文件
```

主题偏好由 macOS UserDefaults 保存。模型仍留在你选择的后端模型目录，不会复制进 App。

备份时请同时保存整个数据目录和外部模型；项目记录可能包含绝对路径，迁移到另一台电脑后需检查后端、音色及音频路径。导出的 WAV/文稿可独立使用。

## 常见问题

| 现象 | 排查方向 |
| --- | --- |
| 提示先选择 IndexTTS 目录 | 新安装没有预填本机路径，请在后端设置中选择目录并保存 |
| Python 不存在或不可执行 | 确认选择的是包含 `.venv/bin/python` 的后端根目录，并已完成依赖安装 |
| 缺少 `infer_v2_5.py` | 检查上游版本，TTScc 不支持用旧版 IndexTTS 2 模块代替 |
| 模型检查失败 | 检查 `config.yaml`、实际模型目录，以及外置磁盘是否连接 |
| 配置检查通过，但生成失败 | 展开诊断日志；检查模块导入、模型文件和可用内存，先用短文本验证 |
| 运算设备报错 | 优先使用“自动”；必要时尝试 CPU 定位设备问题，CPU 生成可能更慢 |
| 后端脚本缺失 | 使用本仓库的构建脚本重新打包；不要只拷贝 Swift 可执行文件，App 必须包含资源 bundle |
| 修改文稿后音频没变 | 文稿编辑不会自动重新推理，需要重新生成对应段落 |

反馈问题时请提供 macOS、芯片、Xcode（构建问题）、Python、IndexTTS commit、复现步骤及相关错误日志。不要上传完整项目数据、未经授权的音色或包含私人文稿的任务文件。

## 开发与自动检查

测试依赖独立于 IndexTTS 环境。在仓库根目录执行：

```bash
python3 -m venv .venv
.venv/bin/python -m pip install -r requirements-dev.txt
swift test
.venv/bin/python -m pytest BackendTests -q
./script/build_and_run.sh --build-only release
.venv/bin/python script/check_app_bundle.py dist/TTScc.app
```

测试覆盖项目持久化、参数映射、音频合成、进程取消及部分 UI 源码约束。打包检查会复制 App 到临时目录，检查资源是否齐全，再用模拟 IndexTTS 完成两段生成和合成，不访问你的项目数据，也不加载真实模型。

[GitHub Actions 工作流](.github/workflows/ci.yml) 在 push、pull request 和手动触发时执行上述检查，配置为 macOS 26 ARM64、Xcode 26.6、Python 3.11。它不发布安装包、不使用签名密钥，也不替代 GUI 和真实模型测试。尚未配置 GitHub remote 时，可先在本地运行同样的命令。

主要目录：

| 目录 | 内容 |
| --- | --- |
| `Sources/TTScc/` | SwiftUI 界面、状态、服务和模型 |
| `backend/` | 任务脚本、IndexTTS 适配器及 SwiftPM 资源入口 |
| `Tests/TTSccTests/` | Swift 测试 |
| `BackendTests/` | Python 测试，使用模拟后端 |
| `script/` | 构建、启动和打包检查 |
| `Resources/` | 应用图标 |
| `docs/` | 开发状态与历史设计资料，不作为用户安装步骤 |

开发时请遵循 [AGENTS.md](AGENTS.md)。

## 许可与第三方组件

TTScc 自身的许可证尚未确定，当前仓库没有 `LICENSE`，不能据此假定已获得 MIT 或其他开源许可。IndexTTS 及其模型遵循各自的[上游许可](https://github.com/index-tts/index-tts/blob/main/LICENSE)，TTScc 不重新授权它们。请只使用你有权使用的文稿和参考音频。
