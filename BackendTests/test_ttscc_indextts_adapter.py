import importlib.util
import json
import sys
import types
from pathlib import Path

import pytest


def load_adapter_module():
    repo_root = Path(__file__).resolve().parents[1]
    adapter_path = repo_root / "backend" / "ttscc_indextts_adapter.py"
    spec = importlib.util.spec_from_file_location("ttscc_indextts_adapter", adapter_path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def install_fake_factory(monkeypatch, module_name, calls, writes_output=True):
    module = types.ModuleType(module_name)

    class FakeIndexTTS2:
        def __init__(self, **kwargs):
            calls["constructor_count"] = calls.get("constructor_count", 0) + 1
            calls["constructor_kwargs"] = kwargs

        def infer(self, **kwargs):
            calls.setdefault("inference_kwargs", []).append(kwargs)
            if writes_output:
                Path(kwargs["output_path"]).write_bytes(b"RIFF" + bytes(64))

    module.IndexTTS2 = FakeIndexTTS2
    monkeypatch.setitem(sys.modules, module_name, module)


@pytest.mark.parametrize("include_version", [True, False])
def test_run_generation_uses_index_tts_25_and_loads_model_once(tmp_path, monkeypatch, include_version):
    adapter = load_adapter_module()
    calls = {}
    install_fake_factory(monkeypatch, "indextts.infer_v2_5", calls)
    batch_file = tmp_path / "batch.jsonl"
    batch_file.write_text(
        "\n".join(
            [
                json.dumps({"text": "第一段", "voice": "/tmp/voice.wav"}),
                json.dumps({"text": "第二段", "voice": "/tmp/voice.wav"}),
            ]
        ),
        encoding="utf-8",
    )

    outputs = adapter.run_generation(
        {
            **({"backend_version": "2.5"} if include_version else {}),
            "index_root": str(tmp_path / "index-root"),
            "model_dir": str(tmp_path / "models"),
            "batch_file": str(batch_file),
            "output_dir": str(tmp_path / "outputs"),
            "device": "mps",
            "generation": {"temperature": 0.8},
        }
    )

    assert calls["constructor_count"] == 1
    assert calls["constructor_kwargs"]["cfg_path"].endswith("config.yaml")
    assert calls["constructor_kwargs"]["model_dir"] == str(tmp_path / "models")
    assert calls["constructor_kwargs"]["device"] == "mps"
    assert calls["constructor_kwargs"]["use_bf16"] is False
    assert [path.name for path in outputs] == ["segment-0001.wav", "segment-0002.wav"]
    assert calls["inference_kwargs"][0]["temperature"] == 0.8
    assert "use_fp16" not in calls["constructor_kwargs"]
    assert calls["constructor_kwargs"]["use_qwen_emo"] is False
    assert calls["inference_kwargs"][0]["lang"] == "ZH"
    assert calls["inference_kwargs"][0]["duration_factor"] == 1.0


@pytest.mark.parametrize(
    ("row", "expected"),
    [
        (
            {"text": "情绪音频", "voice": "/tmp/voice.wav", "emotion_audio": "/tmp/emotion.wav", "emotion_weight": 0.7},
            {"emo_audio_prompt": "/tmp/emotion.wav", "emo_alpha": 0.7},
        ),
        (
            {"text": "情绪文本", "voice": "/tmp/voice.wav", "emotion_text": "开心", "emotion_weight": 0.6},
            {"use_emo_text": True, "emo_text": "开心", "emo_alpha": 0.6},
        ),
        (
            {"text": "情绪向量", "voice": "/tmp/voice.wav", "emotion_vector": "[0.1, 0.1, 0.1, 0.1, 0.1, 0.1, 0.1, 0.1]", "emotion_weight": 0.5},
            {"emo_vector": [0.1] * 8, "emo_alpha": 0.5},
        ),
    ],
)
def test_inference_kwargs_maps_each_emotion_source_exclusively(tmp_path, row, expected):
    adapter = load_adapter_module()

    kwargs = adapter.inference_kwargs(row, tmp_path / "out.wav", {})

    for key, value in expected.items():
        assert kwargs[key] == value
    emotion_keys = {"emo_audio_prompt", "emo_vector", "emo_text"}
    assert {key for key in emotion_keys if key in kwargs} == ({"emo_text"} if "emo_text" in expected else set(expected) & emotion_keys)


def test_inference_kwargs_normalizes_generation_numeric_types_for_index_tts_25(tmp_path):
    adapter = load_adapter_module()

    kwargs = adapter.inference_kwargs(
        {"text": "数值类型", "voice": "/tmp/voice.wav"},
        tmp_path / "out.wav",
        {
            "temperature": 1,
            "top_p": 1,
            "top_k": 30,
            "num_beams": 3,
            "repetition_penalty": 10,
            "length_penalty": 1,
            "max_mel_tokens": 600,
        },
    )

    for key in ("temperature", "top_p", "repetition_penalty", "length_penalty"):
        assert isinstance(kwargs[key], float)
    for key in ("top_k", "num_beams", "max_mel_tokens"):
        assert type(kwargs[key]) is int
    assert kwargs["repetition_penalty"] == 10.0


def test_run_generation_fails_when_model_does_not_write_output(tmp_path, monkeypatch):
    adapter = load_adapter_module()
    calls = {}
    install_fake_factory(monkeypatch, "indextts.infer_v2_5", calls, writes_output=False)
    batch_file = tmp_path / "batch.jsonl"
    batch_file.write_text(
        json.dumps({"text": "没有输出", "voice": "/tmp/voice.wav"}),
        encoding="utf-8",
    )

    with pytest.raises(RuntimeError, match="did not create audio"):
        adapter.run_generation(
            {
                "backend_version": "2.5",
                "index_root": str(tmp_path / "index-root"),
                "model_dir": str(tmp_path / "models"),
                "batch_file": str(batch_file),
                "output_dir": str(tmp_path / "outputs"),
                "generation": {},
            }
        )


@pytest.mark.parametrize("version", ["2", "3", "", None])
def test_run_generation_rejects_unsupported_version_before_loading_files(version):
    adapter = load_adapter_module()
    with pytest.raises(ValueError, match="Unsupported IndexTTS version"):
        adapter.run_generation({"backend_version": version})


@pytest.mark.parametrize("vector", [[], [0.1] * 7, [0.1] * 9, [True] * 8,
                                    [float("nan")] * 8, [float("inf")] * 8,
                                    [-0.1] * 8, [1.1] * 8, ["0"] * 8])
def test_invalid_emotion_vector_fails_before_model_loading(tmp_path, monkeypatch, vector):
    adapter = load_adapter_module()
    calls = {}
    install_fake_factory(monkeypatch, "indextts.infer_v2_5", calls)
    batch_file = tmp_path / "batch.jsonl"
    batch_file.write_text(json.dumps({"text": "测试", "voice": "/tmp/voice.wav",
                                      "emotion_vector": vector}), encoding="utf-8")
    with pytest.raises(ValueError, match="8 个"):
        adapter.run_generation({"index_root": str(tmp_path), "model_dir": str(tmp_path),
                                "batch_file": str(batch_file), "output_dir": str(tmp_path / "out")})
    assert calls == {}


def test_emotion_vector_accepts_zero_and_one(tmp_path):
    adapter = load_adapter_module()
    vector = [0, 0, 0, 0, 0, 0, 0, 1]
    kwargs = adapter.inference_kwargs(
        {"text": "测试", "voice": "/tmp/voice.wav", "emotion_vector": json.dumps(vector)},
        tmp_path / "out.wav", {})
    assert kwargs["emo_vector"] == vector


def test_constructor_enables_qwen_only_for_emotion_text(tmp_path):
    adapter = load_adapter_module()
    assert adapter.constructor_kwargs(tmp_path, None, True)["use_qwen_emo"] is True
    assert adapter.constructor_kwargs(tmp_path, None, False)["use_qwen_emo"] is False
