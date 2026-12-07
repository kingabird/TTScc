import argparse
import importlib.util
import json
import os
import subprocess
import sys
import wave
from pathlib import Path

import pytest


def load_backend_module():
    repo_root = Path(__file__).resolve().parents[1]
    backend_path = repo_root / "backend" / "ttscc_backend.py"
    spec = importlib.util.spec_from_file_location("ttscc_backend", backend_path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def read_jsonl(path):
    return [json.loads(line) for line in path.read_text(encoding="utf-8").splitlines()]


def write_fake_index(path, generated_names=None, skip_generated_indexes=None):
    names_literal = repr(generated_names)
    skipped_literal = repr(skip_generated_indexes or [])
    path.write_text(
        f"""#!/usr/bin/env python3
import argparse
import json
import wave
from pathlib import Path

GENERATED_NAMES = {names_literal}
SKIP_GENERATED_INDEXES = set({skipped_literal})

parser = argparse.ArgumentParser()
parser.add_argument("--payload", required=True)
args = parser.parse_args()
payload = json.loads(Path(args.payload).read_text(encoding="utf-8"))
lines = Path(payload["batch_file"]).read_text(encoding="utf-8").splitlines()
output_dir = Path(payload["output_dir"])
output_dir.mkdir(parents=True, exist_ok=True)
for index, _line in enumerate(lines, start=1):
    if GENERATED_NAMES is None:
        name = f"segment-{{index:04d}}.wav"
    else:
        name = GENERATED_NAMES[index - 1]
    segment = output_dir / name
    with wave.open(str(segment), "wb") as wav_file:
        wav_file.setnchannels(1)
        wav_file.setsampwidth(2)
        wav_file.setframerate(22050)
        wav_file.writeframes(b"\\x01\\x00")
    if index not in SKIP_GENERATED_INDEXES:
        print(f"Generated: {{segment}}")
""",
        encoding="utf-8",
    )
    path.chmod(0o755)


def run_backend(backend, payload_path, fake_index=None):
    command = [sys.executable, str(backend), "--payload", str(payload_path)]
    if fake_index is not None:
        command.extend(["--index-command", str(fake_index)])

    return subprocess.run(
        command,
        capture_output=True,
        text=True,
        encoding="utf-8",
        env={**os.environ, "PYTHONIOENCODING": "utf-8"},
        check=False,
    )


def test_index_command_uses_python_payload_key():
    backend = load_backend_module()
    args = argparse.Namespace(index_command=None)

    command = backend.index_command(args, {"python": "/custom/python"})

    assert command == ["/custom/python", str(backend.ADAPTER_PATH)]


def write_pcm_wav(path, frames, channels=1, sample_width=2, frame_rate=22050):
    with wave.open(str(path), "wb") as wav_file:
        wav_file.setnchannels(channels)
        wav_file.setsampwidth(sample_width)
        wav_file.setframerate(frame_rate)
        wav_file.writeframes(frames)


def test_concatenate_wav_segments_appends_requested_silence(tmp_path):
    backend = load_backend_module()
    first = tmp_path / "first.wav"
    second = tmp_path / "second.wav"
    output = tmp_path / "combined.wav"
    write_pcm_wav(first, b"\x01\x00\x02\x00", frame_rate=1000)
    write_pcm_wav(second, b"\x03\x00", frame_rate=1000)

    backend.concatenate_wav_segments(
        [
            {"audio": str(first), "silence_after_ms": 2},
            {"audio": str(second), "silence_after_ms": 0},
        ],
        output,
    )

    with wave.open(str(output), "rb") as wav_file:
        assert wav_file.getparams()[:4] == (1, 2, 1000, 5)
        assert wav_file.readframes(5) == b"\x01\x00\x02\x00\x00\x00\x00\x00\x03\x00"


def test_concatenate_wav_segments_rejects_mismatched_format_without_output(tmp_path):
    backend = load_backend_module()
    first = tmp_path / "first.wav"
    second = tmp_path / "second.wav"
    output = tmp_path / "combined.wav"
    write_pcm_wav(first, b"\x01\x00", frame_rate=22050)
    write_pcm_wav(second, b"\x02\x00", frame_rate=24000)

    with pytest.raises(ValueError, match="format does not match"):
        backend.concatenate_wav_segments(
            [
                {"audio": str(first), "silence_after_ms": 0},
                {"audio": str(second), "silence_after_ms": 0},
            ],
            output,
        )

    assert not output.exists()
    assert list(tmp_path.glob("*.tmp")) == []


def test_backend_writes_manifests_and_streams_fake_index_events(tmp_path):
    repo_root = Path(__file__).resolve().parents[1]
    backend = repo_root / "backend" / "ttscc_backend.py"
    fake_index = tmp_path / "fake_index.py"
    work_dir = tmp_path / "work"
    output = tmp_path / "final.wav"
    payload_path = tmp_path / "payload.json"

    write_fake_index(fake_index)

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

    result = run_backend(backend, payload_path, fake_index)

    assert result.returncode == 0, result.stderr + result.stdout

    events = [json.loads(line) for line in result.stdout.splitlines()]
    assert any(event["type"] == "log" for event in events)

    progress_events = [event for event in events if event["type"] != "log"]
    assert progress_events[0] == {"type": "job_started", "total": 2}
    assert progress_events[1] == {"type": "segment_started", "index": 1, "total": 2}
    assert progress_events[2]["type"] == "segment_completed"
    assert progress_events[2]["index"] == 1
    assert progress_events[2]["total"] == 2
    assert progress_events[3] == {"type": "segment_started", "index": 2, "total": 2}
    assert progress_events[4]["type"] == "segment_completed"
    assert progress_events[4]["index"] == 2
    assert progress_events[4]["total"] == 2
    assert progress_events[5] == {"type": "concat_started", "total": 2}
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


def test_generate_segments_omits_device_argument_when_payload_device_missing(tmp_path):
    repo_root = Path(__file__).resolve().parents[1]
    backend = repo_root / "backend" / "ttscc_backend.py"
    fake_index = tmp_path / "fake_index.py"
    work_dir = tmp_path / "work"
    payload_path = tmp_path / "payload.json"

    write_fake_index(fake_index)

    payload = {
        "operation": "generate_segments",
        "segments": ["你好，世界。"],
        "voice": "/tmp/voice.wav",
        "output": str(tmp_path / "final.wav"),
        "work_dir": str(work_dir),
        "model_dir": "/tmp/model",
        "silence_ms": 400,
        "generation": {"temperature": 1.0},
    }
    payload_path.write_text(json.dumps(payload, ensure_ascii=False), encoding="utf-8")

    result = run_backend(backend, payload_path, fake_index)

    assert result.returncode == 0, result.stderr + result.stdout
    assert "Generated:" in result.stdout


def test_generate_segments_ignores_emotion_weight_without_emotion_source(tmp_path):
    repo_root = Path(__file__).resolve().parents[1]
    backend = repo_root / "backend" / "ttscc_backend.py"
    fake_index = tmp_path / "fake_index.py"
    work_dir = tmp_path / "work"
    payload_path = tmp_path / "payload.json"

    write_fake_index(fake_index)

    payload = {
        "operation": "generate_segments",
        "segments": ["你好，世界。"],
        "voice": "/tmp/voice.wav",
        "output": str(tmp_path / "final.wav"),
        "work_dir": str(work_dir),
        "model_dir": "/tmp/model",
        "silence_ms": 250,
        "emotion_weight": 1.0,
    }
    payload_path.write_text(json.dumps(payload, ensure_ascii=False), encoding="utf-8")

    result = run_backend(backend, payload_path, fake_index)

    assert result.returncode == 0, result.stderr + result.stdout
    assert read_jsonl(work_dir / "batch.jsonl") == [
        {"text": "你好，世界。", "voice": "/tmp/voice.wav"},
    ]


def test_generate_segments_operation_does_not_concat(tmp_path):
    repo_root = Path(__file__).resolve().parents[1]
    backend = repo_root / "backend" / "ttscc_backend.py"
    fake_index = tmp_path / "fake_index.py"
    work_dir = tmp_path / "work"
    output = tmp_path / "final.wav"
    payload_path = tmp_path / "payload.json"

    write_fake_index(fake_index)

    payload = {
        "operation": "generate_segments",
        "segments": ["第一段。", "第二段。"],
        "voice": "/tmp/voice.wav",
        "output": str(output),
        "work_dir": str(work_dir),
        "model_dir": "/tmp/model",
        "device": "cpu",
        "silence_ms": 400,
    }
    payload_path.write_text(json.dumps(payload, ensure_ascii=False), encoding="utf-8")

    result = run_backend(backend, payload_path, fake_index)

    assert result.returncode == 0, result.stderr + result.stdout
    events = [json.loads(line) for line in result.stdout.splitlines()]
    progress_events = [event for event in events if event["type"] != "log"]
    assert not any(event["type"] == "concat_started" for event in progress_events)
    assert progress_events[-1] == {"type": "segments_completed", "total": 2}
    assert not output.exists()
    assert not (work_dir / "concat.jsonl").exists()


def test_concat_audio_operation_uses_selected_audio_segments(tmp_path):
    repo_root = Path(__file__).resolve().parents[1]
    backend = repo_root / "backend" / "ttscc_backend.py"
    fake_index = tmp_path / "fake_index.py"
    work_dir = tmp_path / "work"
    output = tmp_path / "selected.wav"
    payload_path = tmp_path / "payload.json"
    audio_one = tmp_path / "segment-0001.wav"
    audio_three = tmp_path / "segment-0003.wav"
    write_pcm_wav(audio_one, b"\x01\x00")
    write_pcm_wav(audio_three, b"\x03\x00")

    write_fake_index(fake_index)

    payload = {
        "operation": "concat_audio",
        "audio_segments": [str(audio_one), str(audio_three)],
        "output": str(output),
        "work_dir": str(work_dir),
        "silence_ms": 350,
    }
    payload_path.write_text(json.dumps(payload, ensure_ascii=False), encoding="utf-8")

    result = run_backend(backend, payload_path, fake_index)

    assert result.returncode == 0, result.stderr + result.stdout
    events = [json.loads(line) for line in result.stdout.splitlines()]
    progress_events = [event for event in events if event["type"] != "log"]
    assert progress_events[0] == {"type": "concat_started", "total": 2}
    assert progress_events[-1] == {"type": "job_completed", "output": str(output)}
    assert read_jsonl(work_dir / "concat.jsonl") == [
        {"audio": str(audio_one), "silence_after_ms": 350},
        {"audio": str(audio_three), "silence_after_ms": 350},
    ]


def test_missing_silence_ms_defaults_concat_rows_to_250(tmp_path):
    repo_root = Path(__file__).resolve().parents[1]
    backend = repo_root / "backend" / "ttscc_backend.py"
    fake_index = tmp_path / "fake_index.py"
    work_dir = tmp_path / "work"
    payload_path = tmp_path / "payload.json"
    write_fake_index(fake_index)

    payload = {
        "segments": ["默认静音。"],
        "voice": "/tmp/voice.wav",
        "output": str(tmp_path / "final.wav"),
        "work_dir": str(work_dir),
        "model_dir": "/tmp/model",
        "device": "cpu",
    }
    payload_path.write_text(json.dumps(payload, ensure_ascii=False), encoding="utf-8")

    result = run_backend(backend, payload_path, fake_index)

    assert result.returncode == 0, result.stderr + result.stdout
    assert read_jsonl(work_dir / "concat.jsonl") == [
        {"audio": str(work_dir / "segments" / "segment-0001.wav"), "silence_after_ms": 250},
    ]


def test_concat_manifest_uses_generated_audio_paths(tmp_path):
    repo_root = Path(__file__).resolve().parents[1]
    backend = repo_root / "backend" / "ttscc_backend.py"
    fake_index = tmp_path / "fake_index.py"
    work_dir = tmp_path / "work"
    payload_path = tmp_path / "payload.json"
    write_fake_index(fake_index, generated_names=["actual-0001.wav"])

    payload = {
        "segments": ["非标准文件名。"],
        "voice": "/tmp/voice.wav",
        "output": str(tmp_path / "final.wav"),
        "work_dir": str(work_dir),
        "model_dir": "/tmp/model",
        "device": "cpu",
    }
    payload_path.write_text(json.dumps(payload, ensure_ascii=False), encoding="utf-8")

    result = run_backend(backend, payload_path, fake_index)

    assert result.returncode == 0, result.stderr + result.stdout
    assert read_jsonl(work_dir / "concat.jsonl") == [
        {"audio": str(work_dir / "segments" / "actual-0001.wav"), "silence_after_ms": 250},
    ]


def test_missing_generated_segment_fails_before_concat(tmp_path):
    repo_root = Path(__file__).resolve().parents[1]
    backend = repo_root / "backend" / "ttscc_backend.py"
    fake_index = tmp_path / "fake_index.py"
    payload_path = tmp_path / "payload.json"
    write_fake_index(fake_index, skip_generated_indexes=[2])

    payload = {
        "segments": ["第一段。", "第二段。"],
        "voice": "/tmp/voice.wav",
        "output": str(tmp_path / "final.wav"),
        "work_dir": str(tmp_path / "work"),
        "model_dir": "/tmp/model",
        "device": "cpu",
    }
    payload_path.write_text(json.dumps(payload, ensure_ascii=False), encoding="utf-8")

    result = run_backend(backend, payload_path, fake_index)

    assert result.returncode == 1
    events = [json.loads(line) for line in result.stdout.splitlines()]
    progress_events = [event for event in events if event["type"] != "log"]
    assert not any(event["type"] == "concat_started" for event in progress_events)
    assert progress_events[-1]["type"] == "job_failed"
    assert progress_events[-1]["message"] == "Expected 2 generated segments, got 1"


def test_job_failed_event_uses_message_field(tmp_path):
    repo_root = Path(__file__).resolve().parents[1]
    backend = repo_root / "backend" / "ttscc_backend.py"
    payload_path = tmp_path / "payload.json"
    payload = {
        "segments": ["", "   "],
        "voice": "/tmp/voice.wav",
        "output": str(tmp_path / "final.wav"),
        "work_dir": str(tmp_path / "work"),
        "model_dir": "/tmp/model",
        "device": "cpu",
    }
    payload_path.write_text(json.dumps(payload, ensure_ascii=False), encoding="utf-8")

    result = run_backend(backend, payload_path)

    assert result.returncode == 1
    events = [json.loads(line) for line in result.stdout.splitlines()]
    assert events[-1]["type"] == "job_failed"
    assert "message" in events[-1]
    assert "error" not in events[-1]
    assert "non-empty segment" in events[-1]["message"]


@pytest.mark.parametrize("version", ["2", "3", "", None])
def test_generation_rejects_unsupported_version_before_creating_job_files(tmp_path, version):
    backend = load_backend_module()
    with pytest.raises(ValueError, match="only 2.5 is supported"):
        backend.run_generate_segments(argparse.Namespace(index_command=None), {"backend_version": version})


def test_generation_uses_explicit_index_tts_25_runtime(tmp_path, monkeypatch):
    backend = load_backend_module()
    observed = {}

    def capture_command(command, cwd):
        observed["command"] = command
        observed["payload"] = json.loads(Path(command[-1]).read_text())
        yield "Generated: /tmp/segment.wav"

    monkeypatch.setattr(backend, "run_and_stream", capture_command)
    backend.run_generate_segments(argparse.Namespace(index_command=None), {
        "work_dir": str(tmp_path), "model_dir": "/custom/models25",
        "python": "/custom/python", "index_root": "/custom/index-tts",
        "voice": "/tmp/voice.wav", "segments": ["你好。"],
    })
    assert observed["command"][0] == "/custom/python"
    assert observed["payload"]["backend_version"] == "2.5"
    assert observed["payload"]["index_root"] == "/custom/index-tts"
    assert observed["payload"]["model_dir"] == "/custom/models25"


def test_index_command_uses_current_interpreter_when_not_supplied():
    backend = load_backend_module()
    assert backend.index_command(argparse.Namespace(index_command=None), {})[0] == sys.executable


@pytest.mark.parametrize("cancel_signal", ["SIGTERM", "SIGINT"])
@pytest.mark.parametrize("ignores_term", [False, True])
def test_cancellation_stops_child_and_grandchild(tmp_path, cancel_signal, ignores_term):
    import signal
    import time

    helper = tmp_path / "fake_index.py"
    # The worker never writes stdout: cancellation must also interrupt a silent model.
    worker = """import os, pathlib, signal, time
if IGNORES_TERM:
    signal.signal(signal.SIGTERM, signal.SIG_IGN)
pathlib.Path(PID_PATH).write_text(str(os.getpid()))
while True:
    pathlib.Path(HEARTBEAT_PATH).write_text(str(time.monotonic_ns()))
    time.sleep(0.03)
""".replace("IGNORES_TERM", repr(ignores_term)).replace("PID_PATH", repr(str(tmp_path / "grandchild.pid"))).replace("HEARTBEAT_PATH", repr(str(tmp_path / "heartbeat")))
    helper.write_text(
        "#!" + sys.executable + "\nimport os, pathlib, subprocess, sys, signal, time\n"
        + ("signal.signal(signal.SIGTERM, signal.SIG_IGN)\n" if ignores_term else "")
        + "pathlib.Path(" + repr(str(tmp_path / "child.pid")) + ").write_text(str(os.getpid()))\n"
        + "subprocess.Popen([sys.executable, '-c', " + repr(worker) + "])\n"
        + "time.sleep(60)\n"
    )
    helper.chmod(0o755)
    payload = tmp_path / "payload.json"
    payload.write_text(json.dumps({
        "operation": "generate_segments", "segments": ["test"], "voice": "fake.wav",
        "work_dir": str(tmp_path / "job"), "model_dir": str(tmp_path / "models"),
        "index_root": str(tmp_path),
    }))
    backend = Path(__file__).resolve().parents[1] / "backend" / "ttscc_backend.py"
    process = subprocess.Popen([sys.executable, str(backend), "--payload", str(payload),
                                "--index-command", str(helper)], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    try:
        deadline = time.monotonic() + 5
        while not (tmp_path / "heartbeat").exists() and time.monotonic() < deadline:
            time.sleep(0.02)
        assert (tmp_path / "heartbeat").exists(), "worker failed to start"
        process.send_signal(getattr(signal, cancel_signal))
        if ignores_term:
            time.sleep(0.05)
            process.send_signal(getattr(signal, cancel_signal))
        stdout, stderr = process.communicate(timeout=8)
        assert process.returncode == 130, (stdout, stderr)
        assert b'job_failed' not in stdout
        assert b'Traceback' not in stderr
        # Waiting for communicate also verifies that descendants released the inherited pipe.
        before = (tmp_path / "heartbeat").read_text()
        time.sleep(0.12)
        assert (tmp_path / "heartbeat").read_text() == before
    finally:
        if process.poll() is None:
            process.kill()
        process.wait(timeout=3)
        for name in ("grandchild.pid", "child.pid"):
            if (tmp_path / name).exists():
                try:
                    os.kill(int((tmp_path / name).read_text()), signal.SIGKILL)
                except ProcessLookupError:
                    pass


def test_cancelled_concatenation_preserves_output_and_removes_temporary_file(tmp_path, monkeypatch):
    backend = load_backend_module()
    source = tmp_path / "source.wav"
    output = tmp_path / "output.wav"
    write_pcm_wav(source, b"\x01\x00")
    output.write_bytes(b"original output")

    def cancel_read(*_):
        raise backend.JobCancelled()

    monkeypatch.setattr(wave.Wave_read, "readframes", cancel_read)
    with pytest.raises(backend.JobCancelled):
        backend.concatenate_wav_segments([{"audio": str(source)}], output)
    assert output.read_bytes() == b"original output"
    assert list(tmp_path.glob("*.tmp")) == []
