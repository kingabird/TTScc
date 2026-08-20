#!/usr/bin/env python3
import argparse
import json
import os
import re
import subprocess
import sys
from pathlib import Path


DEFAULT_PYTHON = Path("/path/to/index-tts/.venv/bin/python")
DEFAULT_INDEX_ROOT = Path("/path/to/index-tts")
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


def generation_args(payload):
    mapping = {
        "temperature": "--temperature",
        "top_p": "--top-p",
        "top_k": "--top-k",
        "num_beams": "--num-beams",
        "repetition_penalty": "--repetition-penalty",
        "length_penalty": "--length-penalty",
        "max_mel_tokens": "--max-mel-tokens",
    }
    generation = payload.get("generation") or {}
    args = []
    for key, flag in mapping.items():
        if key in generation and generation[key] is not None:
            args.extend([flag, str(generation[key])])
    return args


def index_command(args, payload):
    if args.index_command:
        return [args.index_command]
    python_path = Path(payload.get("python") or DEFAULT_PYTHON)
    return [str(python_path), "-m", "indextts.cli_v2"]


def run_and_stream(command, cwd):
    process = subprocess.Popen(
        command,
        cwd=str(cwd) if cwd else None,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        encoding="utf-8",
        errors="replace",
        env={**os.environ, "PYTHONUNBUFFERED": "1"},
    )
    assert process.stdout is not None
    for line in process.stdout:
        raw_line = line.rstrip("\n")
        emit({"type": "log", "message": raw_line})
        yield raw_line

    return_code = process.wait()
    if return_code != 0:
        raise RuntimeError(f"IndexTTS command failed with exit code {return_code}")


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
    validate_emotion_sources(payload)

    segments = [segment_text(segment) for segment in payload.get("segments", [])]
    segments = [segment for segment in segments if segment]
    if not segments:
        raise ValueError("Payload must include at least one non-empty segment")

    work_dir = Path(payload["work_dir"])
    segments_dir = work_dir / "segments"
    batch_file = work_dir / "batch.jsonl"
    model_dir = Path(payload["model_dir"])
    device = payload.get("device")
    command_base = index_command(args, payload)
    command_cwd = None if args.index_command else Path(payload.get("index_root") or DEFAULT_INDEX_ROOT)

    segments_dir.mkdir(parents=True, exist_ok=True)

    write_jsonl(batch_file, batch_rows_for(payload, segments))

    emit({"type": "job_started", "total": len(segments)})
    emit({"type": "segment_started", "index": 1, "total": len(segments)})
    batch_command = [
        *command_base,
        "batch",
        "--batch-file",
        str(batch_file),
        "--output-dir",
        str(segments_dir),
        "--output-prefix",
        "segment",
        "--model-dir",
        str(model_dir),
        "--no-fp16",
        "--no-deepspeed",
        "--no-cuda-kernel",
        "--force",
        *generation_args(payload),
    ]
    if device:
        batch_command.extend(["--device", str(device)])
    completed = 0
    generated_audio_paths = []
    for raw_line in run_and_stream(batch_command, command_cwd):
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
    command_base = index_command(args, payload)
    command_cwd = None if args.index_command else Path(payload.get("index_root") or DEFAULT_INDEX_ROOT)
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
    concat_command = [
        *command_base,
        "concat",
        "--concat-file",
        str(concat_file),
        "--output",
        str(output),
        "--force",
    ]
    for _raw_line in run_and_stream(concat_command, command_cwd):
        pass

    if audio_segments is None:
        emit({"type": "job_completed", "output": str(output)})


def main(argv=None):
    parser = argparse.ArgumentParser()
    parser.add_argument("--payload", required=True)
    parser.add_argument("--index-command")
    args = parser.parse_args(argv)

    try:
        run_job(args)
    except Exception as exc:
        emit({"type": "job_failed", "message": str(exc)})
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
