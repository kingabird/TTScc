import json
import os
import subprocess
import sys
from pathlib import Path


def read_jsonl(path):
    return [json.loads(line) for line in path.read_text(encoding="utf-8").splitlines()]


def test_backend_writes_manifests_and_streams_fake_index_events(tmp_path):
    repo_root = Path(__file__).resolve().parents[1]
    backend = repo_root / "backend" / "ttscc_backend.py"
    fake_index = tmp_path / "fake_index.py"
    work_dir = tmp_path / "work"
    output = tmp_path / "final.wav"
    payload_path = tmp_path / "payload.json"

    fake_index.write_text(
        """#!/usr/bin/env python3
import argparse
from pathlib import Path


parser = argparse.ArgumentParser()
subparsers = parser.add_subparsers(dest="command", required=True)

batch = subparsers.add_parser("batch")
batch.add_argument("--batch-file", required=True)
batch.add_argument("--output-dir", required=True)
batch.add_argument("--output-prefix")
batch.add_argument("--model-dir")
batch.add_argument("--device")
batch.add_argument("--no-fp16", action="store_true")
batch.add_argument("--no-deepspeed", action="store_true")
batch.add_argument("--no-cuda-kernel", action="store_true")
batch.add_argument("--force", action="store_true")
batch.add_argument("--temperature")

concat = subparsers.add_parser("concat")
concat.add_argument("--concat-file", required=True)
concat.add_argument("--output", required=True)
concat.add_argument("--force", action="store_true")

args = parser.parse_args()

if args.command == "batch":
    lines = Path(args.batch_file).read_text(encoding="utf-8").splitlines()
    output_dir = Path(args.output_dir)
    output_dir.mkdir(parents=True, exist_ok=True)
    for index, _line in enumerate(lines, start=1):
        segment = output_dir / f"segment-{index:04d}.wav"
        segment.write_bytes(b"fake wav")
        print(f"Generated: {segment}")
elif args.command == "concat":
    output = Path(args.output)
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_bytes(b"final wav")
    print(f"Generated: {output}")
""",
        encoding="utf-8",
    )
    fake_index.chmod(0o755)

    payload = {
        "segments": ["你好，世界。", "第二段中文。"],
        "voice": "/tmp/voice.wav",
        "output": str(output),
        "work_dir": str(work_dir),
        "model_dir": "/tmp/model",
        "device": "cpu",
        "silence_ms": 400,
        "generation": {"temperature": 1.0},
    }
    payload_path.write_text(json.dumps(payload, ensure_ascii=False), encoding="utf-8")

    result = subprocess.run(
        [
            sys.executable,
            str(backend),
            "--payload",
            str(payload_path),
            "--index-command",
            str(fake_index),
        ],
        capture_output=True,
        text=True,
        encoding="utf-8",
        env={**os.environ, "PYTHONIOENCODING": "utf-8"},
        check=False,
    )

    assert result.returncode == 0, result.stderr + result.stdout

    events = [json.loads(line) for line in result.stdout.splitlines()]
    assert any(event["type"] == "log" for event in events)

    progress_events = [event for event in events if event["type"] != "log"]
    assert progress_events[0] == {"type": "job_started", "total": 2}
    assert progress_events[1]["type"] == "segment_completed"
    assert progress_events[1]["index"] == 1
    assert progress_events[1]["total"] == 2
    assert progress_events[2]["type"] == "segment_completed"
    assert progress_events[2]["index"] == 2
    assert progress_events[2]["total"] == 2
    assert progress_events[3]["type"] == "concat_started"
    assert progress_events[-1] == {"type": "job_completed", "output": str(output)}

    batch_rows = read_jsonl(work_dir / "batch.jsonl")
    assert batch_rows == [
        {"text": "你好，世界。", "voice": "/tmp/voice.wav"},
        {"text": "第二段中文。", "voice": "/tmp/voice.wav"},
    ]

    concat_rows = read_jsonl(work_dir / "concat.jsonl")
    assert concat_rows == [
        {"audio": str(work_dir / "segments" / "segment-0001.wav"), "silence_after_ms": 400},
        {"audio": str(work_dir / "segments" / "segment-0002.wav"), "silence_after_ms": 400},
    ]
