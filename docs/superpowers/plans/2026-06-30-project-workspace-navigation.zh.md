# Project Workspace Navigation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Split project entry from the active project workspace so import drafts stay local until the user clicks Next.

**Architecture:** `ContentView` owns window UI mode and keeps the launcher sidebar separate from a sidebar-free workspace. `ImportView` is refactored around a reusable form so launcher imports use local state while project-bound imports can still bind to `TaskStore`. `TaskStore` gets a focused action for creating a project from imported text and then splitting it.

**Tech Stack:** SwiftPM, SwiftUI, Observation, XCTest.

---

### Task 1: Store Project Creation API

**Files:**
- Modify: `Sources/TTScc/Stores/TaskStore.swift`
- Test: `Tests/TTSccTests/TaskStoreTests.swift`

- [ ] Add failing tests for creating a project from imported text and exposing whether the current project has content.
- [ ] Run `swift test --filter TaskStoreTests/testCreatingProjectFromImportedTextSplitsAndPersists`.
- [ ] Implement `hasCurrentProjectContent` and `createProjectFromImportedText(_:splitSettings:)`.
- [ ] Run the targeted TaskStore tests.

### Task 2: Local Import Draft

**Files:**
- Modify: `Sources/TTScc/Views/ImportView.swift`
- Test: `Tests/TTSccTests/ImportViewSourceTests.swift`

- [ ] Add failing source tests proving the launcher import view uses local `@State` and does not save on each text edit.
- [ ] Run the new source tests.
- [ ] Extract a reusable import form and add `ImportDraftView`.
- [ ] Run the new source tests.

### Task 3: Root Navigation Modes

**Files:**
- Modify: `Sources/TTScc/Views/ContentView.swift`
- Test: `Tests/TTSccTests/ContentViewSourceTests.swift`

- [ ] Add failing source tests for `RootContentMode`, sidebar-only launcher, and sidebar-free workspace.
- [ ] Run the new source tests.
- [ ] Refactor `ContentView` to switch between launcher and workspace.
- [ ] Add confirmation dialogs for creating/opening over the current project.
- [ ] Run the new source tests.

### Task 4: Menu Entrypoints

**Files:**
- Modify: `Sources/TTScc/App/TTSccApp.swift`
- Modify: `Sources/TTScc/Views/ContentView.swift`
- Test: `Tests/TTSccTests/AppCommandSourceTests.swift`

- [ ] Add failing source tests for menu labels: 新建、打开、最近项目、后端设置.
- [ ] Run the new source tests.
- [ ] Add a lightweight app command model shared by app commands and `ContentView`.
- [ ] Wire menu commands to launcher sections without closing the current project.
- [ ] Run the new source tests.

### Task 5: Documentation And Verification

**Files:**
- Modify: `docs/current-state.zh.md`

- [ ] Update current state with the new navigation and import-draft behavior.
- [ ] Run `script/build_and_run.sh --verify`.
- [ ] Run `swift test`.
- [ ] Run `python3 -m pytest BackendTests/test_ttscc_backend.py -q`.
- [ ] Check `git status --short --untracked-files=all`, `git diff --stat`, and `git diff --check`.
