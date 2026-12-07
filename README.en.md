<p align="center">
  <img src="Resources/AppIcon.svg" width="112" alt="TTScc icon">
</p>

# TTScc

[简体中文](README.md) | English

A native macOS app for long-form narration, powered by **IndexTTS 2.5** running locally.

Import a script, split and edit its segments, choose a reference voice, preview or regenerate individual segments, then combine and export the selected audio. Projects are saved automatically so you can resume editing later.

This project distributes source code only. No prebuilt App download is provided; build it locally using the instructions below.

## Features

- Import plain text, Markdown, and RTF; split by character count and edit segments.
- Manage reference voices and adjust generation and emotion parameters.
- View generation progress and waveforms; preview individual segments or play them continuously.
- Edit text after generation and selectively regenerate or combine audio.
- Export combined audio, selected audio, all audio, or selected text.
- Save projects automatically and reopen existing projects.
- Native collapsible sidebar, four color themes, and light, dark, or system appearance.

Only IndexTTS 2.5 is supported. The adapter currently uses the Chinese language tag `ZH` and `duration_factor=1.0`; there is no language or speaking-speed selector. The app interface is currently in Chinese; this English README does not add an English UI.

## Screenshots

Light appearance with original demo text.

<table width="100%">
  <tr>
    <td width="33%" valign="top" align="center">
      <strong>Import a script</strong><br>
      <a href="docs/images/import-light.jpg"><img src="docs/images/import-light.jpg" width="100%" alt="Script import in light appearance"></a>
    </td>
    <td width="33%" valign="top" align="center">
      <strong>Review generated audio</strong><br>
      <a href="docs/images/review-light.jpg"><img src="docs/images/review-light.jpg" width="100%" alt="Segment audio review in light appearance"></a>
    </td>
    <td width="33%" valign="top"></td>
  </tr>
</table>

## Requirements

| Component | Requirement |
| --- | --- |
| Building the client | Full Xcode 26 or later, including the macOS SDK; Command Line Tools alone are insufficient |
| Running the client | Minimum deployment target: macOS 14. Local validation was performed on macOS 27.2.1. Earlier versions, including macOS 14, 15, and 26, have not completed compatibility testing; a deployment target is not a verified compatibility claim |
| Hardware | Apple Silicon Macs (M series, arm64); Intel Macs are outside the current support scope |
| Speech backend | A separate installation of IndexTTS 2.5, its `.venv` Python environment, and model files |
| Python | Python 3.11 is recommended for the backend; follow the requirements of the selected upstream version |
| Storage | Allow space for models and generated audio. Models can reside on an external drive, which must remain connected during generation |

The current local build produces an arm64 app, not an Intel or Universal build. The pinned IndexTTS environment requires PyTorch 2.8, and PyTorch has discontinued official Intel macOS binaries. Compiling the client separately therefore does not establish support for the full generation workflow on Intel. See the [PyTorch announcement](https://dev-discuss.pytorch.org/t/pytorch-macos-x86-builds-deprecation-starting-january-2024/1690).

**The app bundles the task and IndexTTS adapter scripts, but not Python, IndexTTS itself, or model weights.** Building the client and running automated tests do not require downloading models.

## Build and launch

Download or clone this repository, then run these commands from its root directory, which contains `Package.swift`:

```bash
xcode-select -p
xcodebuild -version
./script/build_and_run.sh
```

If the active developer directory points to the standalone Command Line Tools, select the full Xcode installation under Xcode → Settings → Locations → Command Line Tools first.

The output is `dist/TTScc.app`. The default command closes any existing TTScc process before rebuilding and launching it, so finish any active generation task first.

Other build options:

```bash
# Build only, without closing or launching the app
./script/build_and_run.sh --build-only

# Build the app in Release configuration without launching it
./script/build_and_run.sh --build-only release

# Build, launch, and check that the process is running
./script/build_and_run.sh --verify
```

These commands produce local development builds. Release configuration alone does not mean a build has completed signing, notarization, or distribution validation. `--verify` checks launch only; it does not validate real model inference.

## Set up IndexTTS 2.5

If you already have a working environment, select its directory in the app without reinstalling it.

For a new environment, first read the [official IndexTTS installation instructions](https://github.com/index-tts/index-tts) and [upstream license](https://github.com/index-tts/index-tts/blob/main/LICENSE). The following example uses [uv](https://docs.astral.sh/uv/getting-started/installation/) to prepare a separate environment. Run it in the directory where you want to store the backend:

```bash
git clone https://github.com/index-tts/index-tts.git
cd index-tts
# Pin the validated 2.5 source revision instead of following main
git checkout --detach ee40fa7d6c6b8a2c7f06105f9f1e65775b74868c
uv --no-config sync --locked --python 3.11.13 --default-index https://pypi.org/simple

# Use hf from the backend environment to download the pinned model revision
HF_ENDPOINT=https://huggingface.co .venv/bin/hf download IndexTeam/IndexTTS-2.5 \
  --revision c39ce5ba981572cb187443877ff559dfb246ce63 --local-dir checkpoints_25

# Check the module import without loading the model for generation
.venv/bin/python -c 'from indextts.infer_v2_5 import IndexTTS2; print("IndexTTS 2.5 import succeeded")'
```

This macOS setup uses the base dependencies; optional WebUI, CUDA, and DeepSpeed dependencies are not required. `--locked` preserves the upstream dependency resolution. `--no-config` and the explicit index URL prevent local global mirror settings from changing resolution. Do not reinstall a working environment or upgrade source files in an environment that is in use.

If your network cannot reach the PyPI file servers, you can use an accessible mirror:

```bash
uv --no-config sync --python 3.11.13 --default-index https://mirrors.aliyun.com/pypi/simple/
```

Switching indexes updates download URLs in `uv.lock`, so this fallback omits `--locked`. In the validation run, package versions and file hashes from the mirror matched the original lockfile at the pinned commit. See the [validation report (Chinese)](docs/validation-2026-12-07.zh.md) for the tested scope and network limitations.

If Hugging Face downloads time out or are rate-limited, you can also use the official ModelScope repository:

```bash
.venv/bin/modelscope download --model IndexTeam/IndexTTS-2.5 \
  --revision master --local_dir checkpoints_25
```

ModelScope's `master` is not a pinned revision. After downloading, run `shasum -a 256 -c /path/to/TTScc/docs/indextts-2.5-model-sha256.txt` from the model directory, replacing `/path/to/TTScc` with your client source directory. The [checksum manifest](docs/indextts-2.5-model-sha256.txt) covers 19 primary model runtime files from the pinned Hugging Face revision, excluding auxiliary models downloaded on first use. A checksum mismatch means the download should not be treated as the validated version.

TTScc expects this directory structure:

```text
index-tts/
├── .venv/bin/python
├── indextts/infer_v2_5.py
└── checkpoints_25/
    ├── config.yaml
    └── …model files
```

You can also download models into `checkpoints` or another directory according to the upstream instructions, then explicitly select that model directory in the app. Models must match the 2.5 module; IndexTTS 2 weights cannot be substituted directly.

Downloading models and dependencies requires a network connection. Some upstream auxiliary resources may download on first use. TTScc does not provide a cloud TTS service; generation runs in your configured local Python environment.

## First use

The Chinese labels below match the app interface.

1. Open **Backend Settings (后端设置)** and select the IndexTTS root directory. The app derives the `.venv/bin/python` path automatically.
2. The default model directory is `checkpoints_25` inside that root. If models are elsewhere or on an external drive, enable **Models are stored elsewhere (模型存放在其他位置)** and select their directory. Changes are saved and checked automatically; existing custom paths are shown automatically.
3. Create a project, paste or import text, adjust the split settings, and proceed to segment editing.
4. On the generation page, use the voice selection control to import reference audio and select a voice. Start with short text and a clear WAV reference recording.
5. Preview the generated segments. To make changes, edit their text, regenerate the affected segments, and combine the selected audio.
6. Use the export control at the top right of the window to save audio or text.

The settings page shows a brief configuration status and a **Check Again (重新检查)** button. **Diagnostic Details (诊断详情)** is collapsed by default; expand it to inspect the paths. These checks validate paths, files, and Python executable permissions without loading the model. Even after they pass, generate a short sample to verify dependencies, model integrity, and the compute device.

Canceling generation terminates the task's model process and workers in the same process group, forcing termination after a timeout. Completed segments remain available. Canceling audio concatenation does not overwrite the previous output.

## Data and backups

Application data is stored in:

```text
~/Library/Application Support/TTScc/
├── projects.json          # Project records
├── backend-settings.json  # Local backend configuration
├── voice-presets.json     # Voice records
├── voices/                # Imported reference audio
└── projects/              # Project audio and task files
```

Theme preferences are stored in macOS UserDefaults. Models stay in the selected backend model directory and are not copied into the app.

Back up the entire data directory and your external models. Project records may contain absolute paths; after moving to another computer, check backend, voice, and audio paths. Exported WAV files and text can be used independently.

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| Asked to select an IndexTTS directory | New installations do not prefill machine-specific paths. Select a directory in Backend Settings; it is saved automatically |
| Python is missing or not executable | Select the backend root containing `.venv/bin/python` and complete dependency installation |
| Missing `infer_v2_5.py` | Check the upstream version. The older IndexTTS 2 module cannot replace it |
| Model checks fail | Check `config.yaml`, the actual model directory, and whether the external drive is connected |
| Configuration checks pass, but generation fails | Expand the diagnostic log; check module imports, model files, and available memory. Try short text first |
| A rebuilt development app stays at model startup | Reselect the existing backend and model directories in Backend Settings. Changes to a development build's signature may invalidate directory access permissions; passing path checks does not establish access for the Python child process |
| Compute device error | Start with automatic device selection. If necessary, try CPU to isolate device issues; CPU generation may be slower |
| Missing backend script | Rebuild using this repository's build script. Do not copy just the Swift executable; the app needs its resource bundle |
| Audio does not change after editing text | Editing text does not run inference automatically. Regenerate the affected segments |

When reporting an issue, include your macOS version, chip, Xcode version (for build issues), Python version, IndexTTS commit, reproduction steps, and relevant error logs. Do not upload complete project data, unauthorized voice recordings, or task files containing private text.

## Development and automated checks

Test dependencies are separate from the IndexTTS environment. From the repository root, run:

```bash
python3 -m venv .venv
.venv/bin/python -m pip install -r requirements-dev.txt
swift test
.venv/bin/python -m pytest BackendTests -q
./script/build_and_run.sh --build-only release
.venv/bin/python script/check_app_bundle.py dist/TTScc.app
```

Tests cover project persistence, parameter mapping, audio concatenation, process cancellation, and some UI source constraints. The bundle check copies the app to a temporary directory, verifies its resources, then uses a mock IndexTTS backend to generate and combine two segments. It does not access your project data or load real models.

The [GitHub Actions workflow](.github/workflows/ci.yml) runs these checks on pushes, pull requests, and manual dispatch. It is configured for macOS 26 ARM64, Xcode 26.6, and Python 3.11. It does not publish app downloads or use signing keys, and it does not replace GUI or real model testing. You can run the same commands locally before configuring a GitHub remote.

Main directories:

| Directory | Contents |
| --- | --- |
| `Sources/TTScc/` | SwiftUI views, state, services, and models |
| `backend/` | Task scripts, IndexTTS adapter, and SwiftPM resource entry point |
| `Tests/TTSccTests/` | Swift tests |
| `BackendTests/` | Python tests using a mock backend |
| `script/` | Build, launch, and bundle checks |
| `Resources/` | App icons |
| `docs/` | Development state and historical design notes, not user installation instructions |

Follow [AGENTS.md (Chinese)](AGENTS.md) when developing the app.

## License and third-party components

The client and two backend scripts authored for TTScc are licensed under the [MIT License](LICENSE). It permits use, modification, and commercial distribution, requires preservation of copyright and license notices, and provides the software as is.

IndexTTS 2.5 code and models use the **bilibili Model Use License Agreement**. They are outside this project's MIT grant and are not distributed with this project. Their license includes additional commercial licensing thresholds and usage restrictions; users must install them separately and comply with the applicable terms. See [Third-Party Notices](THIRD_PARTY_NOTICES.en.md) for version links, differences between the upstream Chinese and English terms, and other dependencies. Use only text and reference audio you are authorized to use.
