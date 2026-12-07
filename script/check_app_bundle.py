#!/usr/bin/env python3
"""Check a detached macOS bundle without opening the UI or loading real models."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import plistlib
import shutil
import subprocess
import sys
import tempfile
import wave


SCRIPT_NAMES = ("ttscc_backend.py", "ttscc_indextts_adapter.py")


def validate_resources(app, source_root):
    contents = app / "Contents"
    with (contents / "Info.plist").open("rb") as handle:
        info = plistlib.load(handle)
    if info.get("CFBundlePackageType") != "APPL":
        raise ValueError("Bundle is not an APPL package")
    executable = contents / "MacOS" / info["CFBundleExecutable"]
    if not executable.is_file() or not os.access(executable, os.X_OK):
        raise ValueError("App executable is missing or not executable")
    resources = contents / "Resources"
    if not (resources / info["CFBundleIconFile"]).is_file():
        raise ValueError("App icon is missing")
    resource_bundle = resources / "TTScc_TTSccBackendResources.bundle"
    scripts = {}
    for name in SCRIPT_NAMES:
        matches = list(resource_bundle.rglob(name))
        if len(matches) != 1 or not matches[0].resolve().is_relative_to(resources.resolve()):
            raise ValueError(f"Expected exactly one bundled {name}")
        source = source_root / "backend" / name
        if hashlib.sha256(matches[0].read_bytes()).digest() != hashlib.sha256(source.read_bytes()).digest():
            raise ValueError(f"Bundled {name} does not match source")
        scripts[name] = matches[0]
    if scripts[SCRIPT_NAMES[0]].parent != scripts[SCRIPT_NAMES[1]].parent:
        raise ValueError("Backend and adapter must be in the same directory")
    return scripts[SCRIPT_NAMES[0]]


def check_app_bundle(app, source_root):
    validate_resources(app, source_root)
    with tempfile.TemporaryDirectory(prefix="ttscc-bundle-check-") as directory:
        temporary = Path(directory)
        detached_app = temporary / "Detached TTScc.app"
        shutil.copytree(app, detached_app, symlinks=True)
        script = validate_resources(detached_app, source_root)
        # A fake IndexTTS module proves both packaged scripts execute together.
        # No model, audio fixture, user settings, or network access is needed.
        index_root = temporary / "mock index"
        module = index_root / "indextts"
        module.mkdir(parents=True)
        (module / "__init__.py").write_text("", encoding="utf-8")
        (module / "infer_v2_5.py").write_text(
            "import wave\n"
            "class IndexTTS2:\n"
            "    def __init__(self, **kwargs): pass\n"
            "    def infer(self, **kwargs):\n"
            "        with wave.open(kwargs['output_path'], 'wb') as audio:\n"
            "            audio.setparams((1, 2, 22050, 0, 'NONE', 'not compressed'))\n"
            "            audio.writeframes(bytes(20))\n",
            encoding="utf-8",
        )
        output = temporary / "combined.wav"
        payload = temporary / "payload.json"
        payload.write_text(json.dumps({
            "operation": "full_job",
            "python": sys.executable,
            "index_root": str(index_root),
            "segments": ["第一段。", "第二段。"],
            "voice": str(temporary / "unused-voice.wav"),
            "model_dir": str(temporary / "unused-models"),
            "work_dir": str(temporary / "job"),
            "output": str(output),
            "silence_ms": 0,
        }), encoding="utf-8")
        environment = {**os.environ, "PYTHONNOUSERSITE": "1", "PYTHONPATH": ""}
        environment.pop("TTSCC_BACKEND_SCRIPT", None)
        result = subprocess.run(
            [sys.executable, str(script), "--payload", str(payload)],
            cwd=temporary, env=environment, capture_output=True, text=True,
            encoding="utf-8", timeout=30,
        )
        if result.returncode:
            raise RuntimeError(f"Packaged backend failed:\n{result.stdout}\n{result.stderr}")
        events = [json.loads(line) for line in result.stdout.splitlines()]
        if not events or events[-1].get("type") != "job_completed":
            raise ValueError("Packaged backend did not complete the job")
        if sum(event.get("type") == "segment_completed" for event in events) != 2:
            raise ValueError("Packaged adapter did not generate both segments")
        with wave.open(str(output), "rb") as audio:
            if (audio.getnchannels(), audio.getsampwidth(), audio.getframerate(), audio.getnframes()) != (1, 2, 22050, 20):
                raise ValueError("Concatenated audio format or length is incorrect")
    print("Bundle check passed: executable, icon, scripts, detached mock generation and concatenation.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("app", type=Path)
    args = parser.parse_args()
    try:
        check_app_bundle(args.app.resolve(), Path(__file__).resolve().parents[1])
    except (OSError, ValueError, KeyError, RuntimeError, subprocess.SubprocessError) as error:
        print(f"Bundle check failed: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
