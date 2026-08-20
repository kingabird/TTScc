#!/usr/bin/env python3
from __future__ import annotations

import argparse
import importlib
import json
import sys
from pathlib import Path


SUPPORTED_VERSIONS = {"2", "2.5"}
FLOAT_GENERATION_KEYS = (
    "temperature",
    "top_p",
    "repetition_penalty",
    "length_penalty",
)
INTEGER_GENERATION_KEYS = (
    "top_k",
    "num_beams",
    "max_mel_tokens",
)
GENERATION_KEYS = FLOAT_GENERATION_KEYS + INTEGER_GENERATION_KEYS


def load_payload(path: Path) -> dict:
    return json.loads(Path(path).read_text(encoding="utf-8"))


def load_tts_factory(version: str):
    if version == "2":
        module_name = "indextts.infer_v2"
    elif version == "2.5":
        module_name = "indextts.infer_v2_5"
    else:
        raise ValueError(f"Unsupported IndexTTS version: {version}")
    return importlib.import_module(module_name).IndexTTS2


def constructor_kwargs(
    version: str,
    model_dir: Path,
    device: str | None,
    uses_emotion_text: bool,
) -> dict:
    if version not in SUPPORTED_VERSIONS:
        raise ValueError(f"Unsupported IndexTTS version: {version}")

    kwargs = {
        "cfg_path": str(model_dir / "config.yaml"),
        "model_dir": str(model_dir),
        "device": device,
        "use_cuda_kernel": False,
        "use_deepspeed": False,
    }
    if version == "2":
        kwargs["use_fp16"] = False
    else:
        kwargs["use_bf16"] = False
        kwargs["use_qwen_emo"] = uses_emotion_text
    return kwargs


def inference_kwargs(version: str, row: dict, output_path: Path, generation: dict) -> dict:
    emotion_sources = [
        key
        for key in ("emotion_audio", "emotion_text", "emotion_vector")
        if row.get(key) is not None
    ]
    if len(emotion_sources) > 1:
        raise ValueError("Only one emotion source may be provided")

    kwargs = {
        "spk_audio_prompt": str(row["voice"]),
        "text": str(row["text"]),
        "output_path": str(output_path),
    }
    if row.get("emotion_audio") is not None:
        kwargs["emo_audio_prompt"] = row["emotion_audio"]
    elif row.get("emotion_text") is not None:
        kwargs["use_emo_text"] = True
        kwargs["emo_text"] = row["emotion_text"]
    elif row.get("emotion_vector") is not None:
        emotion_vector = row["emotion_vector"]
        if isinstance(emotion_vector, str):
            emotion_vector = json.loads(emotion_vector)
        if not isinstance(emotion_vector, list) or not all(
            isinstance(value, (int, float)) for value in emotion_vector
        ):
            raise ValueError("Emotion vector must be a JSON array of numbers")
        kwargs["emo_vector"] = emotion_vector

    if emotion_sources and row.get("emotion_weight") is not None:
        kwargs["emo_alpha"] = row["emotion_weight"]

    for key in GENERATION_KEYS:
        if generation.get(key) is not None:
            caster = float if key in FLOAT_GENERATION_KEYS else int
            kwargs[key] = caster(generation[key])

    if version == "2.5":
        kwargs["lang"] = "ZH"
        kwargs["duration_factor"] = 1.0
    elif version != "2":
        raise ValueError(f"Unsupported IndexTTS version: {version}")
    return kwargs


def _load_batch_rows(path: Path) -> list[dict]:
    rows = []
    for line_number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), start=1):
        if not line.strip():
            continue
        row = json.loads(line)
        if not str(row.get("text", "")).strip():
            raise ValueError(f"Batch row {line_number} must include non-empty text")
        if not str(row.get("voice", "")).strip():
            raise ValueError(f"Batch row {line_number} must include a voice path")
        rows.append(row)
    if not rows:
        raise ValueError("Batch file must include at least one row")
    return rows


def run_generation(payload: dict) -> list[Path]:
    version = str(payload.get("backend_version", ""))
    if version not in SUPPORTED_VERSIONS:
        raise ValueError(f"Unsupported IndexTTS version: {version}")

    index_root = Path(payload["index_root"])
    model_dir = Path(payload["model_dir"])
    batch_file = Path(payload["batch_file"])
    output_dir = Path(payload["output_dir"])
    generation = payload.get("generation") or {}
    rows = _load_batch_rows(batch_file)
    output_dir.mkdir(parents=True, exist_ok=True)

    index_root_string = str(index_root)
    if index_root_string not in sys.path:
        sys.path.insert(0, index_root_string)

    factory = load_tts_factory(version)
    uses_emotion_text = any(row.get("emotion_text") is not None for row in rows)
    tts = factory(
        **constructor_kwargs(
            version,
            model_dir,
            payload.get("device"),
            uses_emotion_text,
        )
    )

    outputs = []
    for index, row in enumerate(rows, start=1):
        output_path = output_dir / f"segment-{index:04d}.wav"
        tts.infer(**inference_kwargs(version, row, output_path, generation))
        if not output_path.is_file() or output_path.stat().st_size <= 44:
            raise RuntimeError(f"IndexTTS did not create audio: {output_path}")
        outputs.append(output_path)
        print(f"Generated: {output_path}", flush=True)
    return outputs


def main(argv=None) -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--payload", required=True, type=Path)
    args = parser.parse_args(argv)

    try:
        run_generation(load_payload(args.payload))
    except Exception as exc:
        print(f"IndexTTS adapter failed: {exc}", file=sys.stderr, flush=True)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
