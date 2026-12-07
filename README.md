<p align="center">
  <img src="Resources/AppIcon.svg" width="112" alt="TTScc 图标">
</p>

# TTScc

简体中文 | [English](README.en.md)

一个面向长文本配音的 macOS 原生应用，使用本机 **IndexTTS 2.5** 生成音频。

导入文稿后，可以拆分和编辑段落、选择参考音色、逐段试听与重新生成，再将选中的音频合成导出。项目会自动保存，方便继续修改。

本项目只发布源码，不提供预编译 App 下载；请按下文在本机构建。

## 功能

- 导入纯文本、Markdown 和 RTF，按字符数拆分并编辑段落。
- 管理参考音色，调整生成参数和情绪参数。
- 查看生成进度、音频波形，逐段或连续试听。
- 编辑已生成段落的文稿，选择段落重新生成或合成。
- 导出合成音频、所选音频、全部音频及所选文稿。
- 自动保存项目，恢复已有项目。
- 原生可折叠侧栏，四套配色，支持浅色、深色和跟随系统。

目前只接入 IndexTTS 2.5；适配器固定使用中文语言标记 `ZH` 和 `duration_factor=1.0`，没有语言或语速选择器。

## 界面预览

浅色模式，使用原创示例文稿。

<table width="100%">
  <tr>
    <td width="33%" valign="top" align="center">
      <strong>导入文稿</strong><br>
      <a href="docs/images/import-light.jpg"><img src="docs/images/import-light.jpg" width="100%" alt="浅色模式下的文稿导入界面"></a>
    </td>
    <td width="33%" valign="top" align="center">
      <strong>音频审核</strong><br>
      <a href="docs/images/review-light.jpg"><img src="docs/images/review-light.jpg" width="100%" alt="浅色模式下的分段音频审核界面"></a>
    </td>
    <td width="33%" valign="top"></td>
  </tr>
</table>

## 环境要求

| 部分 | 要求 |
| --- | --- |
| 构建客户端 | 完整 Xcode 26 或更新版本，包含 macOS SDK；不能只安装 Command Line Tools |
| 运行客户端 | 最低部署版本为 macOS 14；本轮实测为 macOS 27.2.1。macOS 14、15、26 等较早版本尚未完成兼容性验证，最低部署版本不等于已验证版本 |
| 硬件 | 当前支持范围为 Apple Silicon Mac（M 系列，arm64）；Intel Mac 不在支持范围内 |
| 语音后端 | 单独安装 IndexTTS 2.5、其 `.venv` Python 环境和模型 |
| Python | 后端环境建议使用 Python 3.11；具体范围以选定的上游版本为准 |
| 模型存储 | 为模型和生成音频预留空间；模型可放外置磁盘，生成时需保持连接 |

当前构建产物为 arm64，未提供 Intel / Universal 安装包。固定的 IndexTTS 环境依赖 PyTorch 2.8，而 PyTorch 已停止发布 Intel macOS 官方二进制包；因此即使另行编译客户端，也不代表完整语音生成流程支持 Intel。[PyTorch 官方说明](https://dev-discuss.pytorch.org/t/pytorch-macos-x86-builds-deprecation-starting-january-2024/1690)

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
# 固定本项目验证的 2.5 源码版本，避免跟随 main 自动变化
git checkout --detach ee40fa7d6c6b8a2c7f06105f9f1e65775b74868c
uv --no-config sync --locked --python 3.11.13 --default-index https://pypi.org/simple

# 使用后端环境内的 hf，下载固定模型版本到默认模型目录
HF_ENDPOINT=https://huggingface.co .venv/bin/hf download IndexTeam/IndexTTS-2.5 \
  --revision c39ce5ba981572cb187443877ff559dfb246ce63 --local-dir checkpoints_25

# 检查模块能否导入；不会加载模型进行生成
.venv/bin/python -c 'from indextts.infer_v2_5 import IndexTTS2; print("IndexTTS 2.5 导入成功")'
```

macOS 的这条安装路径只使用基础依赖，不需要 WebUI、CUDA 或 DeepSpeed 的可选依赖。`--locked` 保留上游依赖锁定结果；`--no-config` 和显式源地址避免本机全局镜像设置改变解析。已有可用环境不必重装，也不要在使用中的目录直接升级源码。

如果当前网络无法连接 PyPI 文件服务器，可使用可访问的镜像：

```bash
uv --no-config sync --python 3.11.13 --default-index https://mirrors.aliyun.com/pypi/simple/
```

切换源会更新 `uv.lock` 中的下载地址，因此这条备用命令不加 `--locked`。本次镜像安装的包版本及文件哈希与上述 commit 的原始锁文件一致。安装验证的具体范围和网络限制见 [验证记录](docs/validation-2026-12-07.zh.md)。

Hugging Face 下载超时或被限流时，也可以使用官方 ModelScope 仓库：

```bash
.venv/bin/modelscope download --model IndexTeam/IndexTTS-2.5 \
  --revision master --local_dir checkpoints_25
```

ModelScope 的 `master` 不是固定版本。下载后可在模型目录中运行 `shasum -a 256 -c /path/to/TTScc/docs/indextts-2.5-model-sha256.txt`，将 `/path/to/TTScc` 替换成客户端源码目录；[校验清单](docs/indextts-2.5-model-sha256.txt) 覆盖上述 Hugging Face 固定版本的 19 个主模型运行文件，不包含首次运行下载的辅助模型。校验不一致时不要将其视为已验证版本。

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
2. 默认使用根目录下的 `checkpoints_25`。模型放在其他目录或外置硬盘时，开启 **模型存放在其他位置** 并选择模型目录。选择后自动保存并检查；已有自定义路径会自动显示。
3. 新建项目，粘贴或导入文本，调整拆分参数并进入分段编辑。
4. 进入生成页，通过音色选择入口导入参考音频并选择音色；首次建议用短文本和清晰的 WAV 参考音频。
5. 生成后逐段试听。需要修改时编辑文稿，重新生成对应段落，再合成选中音频。
6. 使用窗口右上角的导出入口保存音频或文稿。

页面显示简要配置状态，可点击 **重新检查**；**诊断详情** 默认折叠，展开可查看各项路径。检查仅验证路径、文件和 Python 可执行权限，不会加载模型。即使检查通过，仍需用一次短文本生成验证依赖、模型完整性和运算设备。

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
| 提示先选择 IndexTTS 目录 | 新安装没有预填本机路径，请在后端设置中选择目录，选择后自动保存 |
| Python 不存在或不可执行 | 确认选择的是包含 `.venv/bin/python` 的后端根目录，并已完成依赖安装 |
| 缺少 `infer_v2_5.py` | 检查上游版本，TTScc 不支持用旧版 IndexTTS 2 模块代替 |
| 模型检查失败 | 检查 `config.yaml`、实际模型目录，以及外置磁盘是否连接 |
| 配置检查通过，但生成失败 | 展开诊断日志；检查模块导入、模型文件和可用内存，先用短文本验证 |
| 开发包重建后一直停在启动模型 | 在后端设置中重新选择原运行目录和模型目录。开发包签名变化可能使原目录访问授权失效；路径检查通过不代表 Python 子进程已有目录访问权限 |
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

TTScc 自行编写的客户端和两个后端脚本采用 [MIT 许可证](LICENSE)，允许使用、修改和商业分发，分发时须保留版权及许可声明，软件按原样提供。

IndexTTS 2.5 的代码与模型使用 **bilibili 模型使用许可协议**，不属于本项目的 MIT 授权范围，也不随本项目分发。其许可包含额外商业授权门槛和使用限制；使用者需自行安装并遵守相应条款。版本链接、中英文条款差异及其他依赖说明见 [第三方许可说明](THIRD_PARTY_NOTICES.md)。请只使用你有权使用的文稿和参考音频。
