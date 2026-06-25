# TTScc Design Spec

Date: 2026-06-22

## Current Reading Note

This document is the original MVP design baseline, not the current complete implementation map. For new-session orientation, read `docs/current-state.zh.md` first. Read this document only when you need to trace the initial architecture decisions.

As of 2026-06-24, the code has expanded beyond this baseline with an existing-project list, voice library, managed voice audio files, RTF import, and text statistics. Do not treat the "first version" descriptions below as the current feature ceiling.

## Documentation Language

Historical project planning documents were produced in both English and Chinese.
This file is the English design spec. The matching Chinese spec is
`2026-06-22-ttscc-design.zh.md`.

Starting 2026-06-24, new feature docs are Chinese-only.

## Goal

Build `TTScc`, a local-only macOS app for turning long text into speech through the existing IndexTTS installation.

The app is for this machine only. It will directly depend on:

- Python: `/path/to/index-tts/.venv/bin/python`
- IndexTTS root: `/path/to/index-tts`
- Model directory: `/path/to/index-tts/checkpoints`

The first version should prioritize a reliable local workflow over packaging, distribution, or model installation.

## Product Flow

TTScc uses a three-step wizard:

1. Import
2. Edit Segments
3. Generate

The flow is intentionally linear because long-form TTS work has a natural order: import source text, inspect generated text chunks, then synthesize audio.

## Import Step

The import page supports:

- Dragging in a UTF-8 text or Markdown file.
- Pasting text directly into the app.
- Choosing split settings:
  - minimum characters per segment, default `1`
  - maximum characters per segment, default `100`
  - silence after each segment in milliseconds

On Start, the app splits the text into editable segment rows. Splitting must not require voice audio, model files, or generation parameters.
The minimum and maximum segment character counts are user-editable parameters, with `1-100` as the default range.

## Segment Editor Step

The segment editor shows the split text as a list.

Required operations:

- Add a new segment.
- Edit an entire segment.
- Delete a segment.
- Preserve segment order.

Nice-to-have after the first working version:

- Reorder segments.
- Duplicate a segment.
- Show segment character counts.

The editor owns the final text that will be synthesized. Generation must use the edited segment list, not the original source file.

## Generate Step

The generation page collects:

- Voice reference audio. One voice file applies to the entire article.
- Output WAV path.
- Runtime settings:
  - model directory, defaulting to `/path/to/index-tts/checkpoints`
  - device, defaulting to `mps`
- Generation parameters:
  - temperature
  - top-p
  - top-k
  - num-beams
  - repetition-penalty
  - length-penalty
  - max-mel-tokens
- Optional emotion source:
  - emotion audio, emotion text, or emotion vector
  - emotion weight

The first version can show advanced generation parameters in a collapsible area or secondary section. The primary required choices are voice audio and output path.

## Generation Strategy

Generation is serial. The app must not run multiple IndexTTS synthesis jobs in parallel in the first version.

Serial generation is chosen because IndexTTS model inference is resource-heavy. Parallel jobs would increase memory pressure, MPS/GPU contention, and failure complexity without guaranteeing faster output.

The app should keep the SwiftUI interface responsive by running Python through a background `Process`.

## Backend Workflow

TTScc should include a small Python wrapper script in the TTScc project. The wrapper coordinates IndexTTS without modifying IndexTTS core code.

The backend workflow:

1. Receive edited segments and generation settings from Swift.
2. Create a per-job working directory.
3. Write `batch.jsonl`, with one row per segment.
4. Run IndexTTS batch generation to create individual segment WAV files:
   - `segment_0001.wav`
   - `segment_0002.wav`
   - `segment_0003.wav`
5. Track generated segment files from IndexTTS output.
6. Write `concat.jsonl`.
7. Run IndexTTS concat to create the final WAV.
8. Emit structured JSONL status events to Swift.

The final audio merge should use IndexTTS concat functionality. TTScc should not hand-roll WAV concatenation in Swift.

## Progress Model

The UI shows:

- Current phase:
  - splitting
  - generating segments
  - concatenating
  - complete
  - failed
- Completed segments and total segments.
- Current segment text preview.
- Log output.
- Final output path after completion.
- Cancel action while generation is running.

Structured JSONL events from the Python wrapper are the primary progress contract.
The reliable first-version progress signal is segment completion. A precise
`segment_started` event is optional because the initial wrapper can drive
IndexTTS through a single `batch --output-dir` subprocess and parse completed
`Generated:` lines.

Expected event types:

```json
{"type":"job_started","total":11}
{"type":"segment_completed","index":1,"total":11,"audio":".../segment_0001.wav"}
{"type":"concat_started","total":11}
{"type":"job_completed","output":".../final.wav"}
{"type":"job_failed","message":"...","index":3}
```

Plain IndexTTS logs may also be shown in a log panel, but the app should not depend on human-oriented `tqdm` output as its only progress source.

## Failure Handling

On failure:

- Stop the job.
- Show the error message.
- Show the failed segment index if known.
- Keep the job working directory for troubleshooting.
- Preserve the edited segment list and settings through autosave.

On cancellation:

- Terminate the Python process.
- Mark the job as cancelled.
- Keep partial files until a later cleanup policy exists.

## Autosave

TTScc automatically saves the most recent task state.

Saved state includes:

- Source text.
- Edited segment list.
- Split settings.
- Voice reference path.
- Output path.
- Model directory.
- Device.
- Generation parameters.
- Last known job status.

On launch, the app restores the most recent task if autosave data exists.

Autosave can be implemented as a JSON file under:

`~/Library/Application Support/TTScc/recent-task.json`

## App Architecture

Use SwiftPM SwiftUI App.

Suggested file structure:

```text
TTScc/
  Package.swift
  Sources/
    TTScc/
      App/
        TTSccApp.swift
      Views/
        ContentView.swift
        ImportView.swift
        SegmentEditorView.swift
        GenerateView.swift
        ProgressView.swift
      Models/
        Segment.swift
        GenerationSettings.swift
        TaskState.swift
        JobEvent.swift
      Stores/
        TaskStore.swift
      Services/
        TextSplitter.swift
        PythonJobRunner.swift
        RecentTaskStore.swift
      Support/
        Paths.swift
  scripts/
    build_and_run.sh
  backend/
    ttscc_backend.py
```

State ownership:

- Root app owns `TaskStore`.
- Views receive store state and call explicit store actions.
- `PythonJobRunner` owns active process lifecycle.
- `RecentTaskStore` owns autosave persistence.

## Testing Strategy

Python backend:

- Unit test text split behavior.
- Unit test batch and concat manifest writing.
- Unit test JSONL event parsing and event order with mocked IndexTTS commands.

Swift:

- Unit test `JobEvent` decoding.
- Unit test `RecentTaskStore` save and restore.
- Unit test settings-to-command payload construction.

Manual verification:

- Drag a text file into the import page.
- Split text and edit segments.
- Generate a small sample with the known local voice file.
- Confirm the final WAV exists and opens.
- Confirm the UI remains responsive while Python runs.
- Force a failure with an invalid voice path and verify the error state.

## Out Of Scope For First Version

- Packaging for other machines.
- Bundling Python, models, or IndexTTS.
- Downloading models.
- Parallel generation.
- Multi-voice per segment.
- Full project file management beyond restoring the most recent task.
- Polished audio preview and waveform editing.

## Open Implementation Notes

- The first implementation should prefer a small Python wrapper over changes to IndexTTS core files.
- The wrapper can first call one `indextts.cli_v2 batch --output-dir` subprocess for all segments, then one `indextts.cli_v2 concat` subprocess for the final WAV. This preserves IndexTTS model reuse inside the batch command while still allowing TTScc to parse completed segment outputs.
- If finer progress events are needed later, the wrapper can import IndexTTS directly and emit events around each in-process inference call while keeping the model loaded for the whole job.
- Because the app is local-only, hardcoded default paths are acceptable, but they should still be visible and editable in settings.
