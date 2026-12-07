#!/usr/bin/env python3
import argparse
import json
import os
import re
import signal
import subprocess
import sys
import tempfile
import wave
from pathlib import Path


ADAPTER_PATH = Path(__file__).resolve().with_name("ttscc_indextts_adapter.py")
GENERATED_RE = re.compile(r"^Generated:\s+(.+)$")


def emit(event):
    print(json.dumps(event, ensure_ascii=False), flush=True)


def load_payload(path):
    return json.loads(Path(path).read_text(encoding="utf-8"))


def write_jsonl(path, rows):
    with Path(path).open("w", encoding="utf-8") as file:
        for row in rows:
            file.write(json.dumps(row, ensure_ascii=False))
            file.write("\n")


def index_command(args, payload):
    if args.index_command:
        return [args.index_command]
    python_path = Path(payload.get("python") or sys.executable)
    return [str(python_path), str(ADAPTER_PATH)]


class JobCancelled(BaseException):
    """Cancellation is control flow, not a failed generation."""


class Cancellation:
    def __init__(self):
        self.requested = False
        self.starting_process = False
        self.cleaning_up = False

    def __enter__(self):
        self.requested = False
        self.previous_handlers = {
            sig: signal.signal(sig, self.handle_signal)
            for sig in (signal.SIGTERM, signal.SIGINT)
        }
        return self

    def __exit__(self, *_):
        for sig, handler in self.previous_handlers.items():
            signal.signal(sig, handler)

    def handle_signal(self, _signum, _frame):
        self.requested = True
        # Do not interrupt Popen before it returns the process handle, or cleanup
        # before it has reaped the model. Both would leak a child on repeated cancel.
        if not self.starting_process and not self.cleaning_up:
            raise JobCancelled()

    def check(self):
        if self.requested:
            raise JobCancelled()


_cancellation = Cancellation()


def stop_process_group(process, grace_seconds=2.0):
    """Only signal the private session created for this job, including workers."""
    try:
        os.killpg(process.pid, signal.SIGTERM)
    except ProcessLookupError:
        process.wait()
        return
    try:
        process.wait(timeout=grace_seconds)
    except subprocess.TimeoutExpired:
        pass

    # The group may still contain workers even after its leader exits.
    try:
        os.killpg(process.pid, signal.SIGKILL)
    except ProcessLookupError:
        pass
    except PermissionError:
        # Darwin can report EPERM for a group containing only exited processes.
        # Never suppress it while our direct child is still alive.
        if process.poll() is None:
            raise
    process.wait()


def run_and_stream(command, cwd):
    process = None
    try:
        _cancellation.check()
        _cancellation.starting_process = True
        try:
            process = subprocess.Popen(
                command,
                cwd=str(cwd) if cwd else None,
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
                text=True,
                encoding="utf-8",
                errors="replace",
                env={**os.environ, "PYTHONUNBUFFERED": "1"},
                start_new_session=True,
            )
        finally:
            _cancellation.starting_process = False
        _cancellation.check()
        assert process.stdout is not None
        for line in process.stdout:
            raw_line = line.rstrip("\n")
            emit({"type": "log", "message": raw_line})
            yield raw_line

        return_code = process.wait()
        if return_code != 0:
            raise RuntimeError(f"IndexTTS command failed with exit code {return_code}")
    finally:
        if process is not None:
            _cancellation.cleaning_up = True
            try:
                stop_process_group(process)
                if process.stdout is not None:
                    process.stdout.close()
            finally:
                _cancellation.cleaning_up = False
    _cancellation.check()


def segment_text(segment):
    if isinstance(segment, dict):
        return str(segment.get("text", "")).strip()
    return str(segment).strip()


def validate_emotion_sources(payload):
    sources = [
        "emotion_audio",
        "emotion_text",
        "emotion_vector",
    ]
    selected = [source for source in sources if payload.get(source) is not None]
    if len(selected) > 1:
        raise ValueError("Only one emotion source may be provided")


def batch_rows_for(payload, segments):
    emotion_source_fields = [
        "emotion_audio",
        "emotion_text",
        "emotion_vector",
    ]
    has_emotion_source = any(payload.get(field) is not None for field in emotion_source_fields)
    rows = []
    for text in segments:
        row = {
            "text": text,
            "voice": payload["voice"],
        }
        for field in emotion_source_fields:
            if payload.get(field) is not None:
                row[field] = payload[field]
        if has_emotion_source and payload.get("emotion_weight") is not None:
            row["emotion_weight"] = payload["emotion_weight"]
        rows.append(row)
    return rows


def run_job(args):
    payload = load_payload(args.payload)
    validate_emotion_sources(payload)
    operation = payload.get("operation", "full_job")

    if operation == "generate_segments":
        run_generate_segments(args, payload)
        return

    if operation == "concat_audio":
        run_concat_audio(args, payload)
        return

    if operation != "full_job":
        raise ValueError(f"Unsupported operation: {operation}")

    generated_audio_paths = run_generate_segments(args, payload, emit_completion=False)
    run_concat_audio(args, payload, audio_segments=generated_audio_paths)
    emit({"type": "job_completed", "output": str(Path(payload["output"]))})


def run_generate_segments(args, payload, emit_completion=True):
    version = str(payload.get("backend_version", "2.5"))
    if version != "2.5":
        raise ValueError(f"Unsupported IndexTTS version: {version}; only 2.5 is supported")
    validate_emotion_sources(payload)

    segments = [segment_text(segment) for segment in payload.get("segments", [])]
    segments = [segment for segment in segments if segment]
    if not segments:
        raise ValueError("Payload must include at least one non-empty segment")

    work_dir = Path(payload["work_dir"])
    segments_dir = work_dir / "segments"
    batch_file = work_dir / "batch.jsonl"
    adapter_payload_file = work_dir / "adapter-payload.json"
    model_dir = Path(payload["model_dir"])
    command_base = index_command(args, payload)

    segments_dir.mkdir(parents=True, exist_ok=True)

    write_jsonl(batch_file, batch_rows_for(payload, segments))
    adapter_payload = {
        "backend_version": "2.5",
        "index_root": str(Path(payload.get("index_root") or Path.cwd())),
        "model_dir": str(model_dir),
        "batch_file": str(batch_file),
        "output_dir": str(segments_dir),
        "generation": payload.get("generation") or {},
    }
    if payload.get("device"):
        adapter_payload["device"] = str(payload["device"])
    adapter_payload_file.write_text(
        json.dumps(adapter_payload, ensure_ascii=False),
        encoding="utf-8",
    )

    emit({"type": "job_started", "total": len(segments)})
    emit({"type": "segment_started", "index": 1, "total": len(segments)})
    batch_command = [
        *command_base,
        "--payload",
        str(adapter_payload_file),
    ]
    completed = 0
    generated_audio_paths = []
    for raw_line in run_and_stream(batch_command, None):
        match = GENERATED_RE.match(raw_line)
        if match:
            completed += 1
            generated_audio_paths.append(match.group(1))
            emit(
                {
                    "type": "segment_completed",
                    "index": completed,
                    "total": len(segments),
                    "audio": match.group(1),
                }
            )
            if completed < len(segments):
                emit({"type": "segment_started", "index": completed + 1, "total": len(segments)})

    if completed != len(segments):
        raise RuntimeError(f"Expected {len(segments)} generated segments, got {completed}")

    if emit_completion:
        emit({"type": "segments_completed", "total": len(segments)})

    return generated_audio_paths


def run_concat_audio(args, payload, audio_segments=None):
    work_dir = Path(payload["work_dir"])
    concat_file = work_dir / "concat.jsonl"
    output = Path(payload["output"])
    silence_ms = payload.get("silence_ms", 250)
    generated_audio_paths = audio_segments or payload.get("audio_segments") or []
    generated_audio_paths = [str(path) for path in generated_audio_paths if str(path).strip()]
    if not generated_audio_paths:
        raise ValueError("Payload must include at least one audio segment")

    work_dir.mkdir(parents=True, exist_ok=True)
    output.parent.mkdir(parents=True, exist_ok=True)

    concat_rows = [
        {
            "audio": audio_path,
            "silence_after_ms": silence_ms,
        }
        for audio_path in generated_audio_paths
    ]
    write_jsonl(concat_file, concat_rows)

    emit({"type": "concat_started", "total": len(generated_audio_paths)})
    concatenate_wav_segments(concat_rows, output)

    if audio_segments is None:
        emit({"type": "job_completed", "output": str(output)})


def concatenate_wav_segments(rows, output_path):
    if not rows:
        raise ValueError("At least one WAV segment is required")

    output_path = Path(output_path)
    output_path.parent.mkdir(parents=True, exist_ok=True)
    temporary = tempfile.NamedTemporaryFile(
        prefix=f"{output_path.name}.",
        suffix=".tmp",
        dir=output_path.parent,
        delete=False,
    )
    temporary_path = Path(temporary.name)
    temporary.close()

    expected_format = None
    try:
        with wave.open(str(temporary_path), "wb") as output_wav:
            for row in rows:
                audio_path = Path(row["audio"])
                with wave.open(str(audio_path), "rb") as input_wav:
                    params = input_wav.getparams()
                    current_format = (
                        params.nchannels,
                        params.sampwidth,
                        params.framerate,
                        params.comptype,
                    )
                    if expected_format is None:
                        expected_format = current_format
                        output_wav.setparams(params)
                    elif current_format != expected_format:
                        raise ValueError(f"WAV format does not match first segment: {audio_path}")
                    output_wav.writeframes(input_wav.readframes(params.nframes))

                silence_ms = max(0, int(row.get("silence_after_ms", 0)))
                silence_frames = round(params.framerate * silence_ms / 1000)
                if silence_frames:
                    output_wav.writeframes(
                        bytes(silence_frames * params.nchannels * params.sampwidth)
                    )
        os.replace(temporary_path, output_path)
    except BaseException:
        temporary_path.unlink(missing_ok=True)
        raise


def main(argv=None):
    parser = argparse.ArgumentParser()
    parser.add_argument("--payload", required=True)
    parser.add_argument("--index-command")
    args = parser.parse_args(argv)

    with _cancellation:
        try:
            run_job(args)
        except JobCancelled:
            return 130
        except Exception as exc:
            emit({"type": "job_failed", "message": str(exc)})
            return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
