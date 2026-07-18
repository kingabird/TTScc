# 连续播放 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 在音频审核列表中增加按当前顺序连续播放、当前条目边框高亮和切换时同步滚动。

**Architecture:** 新建纯内存 `GeneratedAudioPlaybackQueue`，仅保存可继续播放的条目 ID；`GeneratedAudioReviewView` 负责从队列取下一条并创建 `NSSound`。`GenerateView` 在现有外层 `ScrollView` 外包一层 `ScrollViewReader`，把滚动闭包传给审核列表，因此不嵌套滚动容器。

**Tech Stack:** Swift 6、SwiftUI、AppKit `NSSound`、XCTest。

## 全局约束

- 队列状态不写入 `TaskStore`、项目快照或持久化文件。
- 队列只包含 `status == .completed` 且存在 `audioPath` 的条目，并在最后一条结束后停止，不循环。
- 手动暂停、关闭连续播放和审核视图消失必须清空队列。
- 播放行只复用既有的外边框 hover 效果，不改变背景、文本或按钮可见性。
- 只在开始播放或自动切换条目时滚动；播放进度定时器不得触发滚动。

---

### Task 1: 可测试的播放队列

**Files:**
- Create: `Sources/TTScc/Support/GeneratedAudioPlaybackQueue.swift`
- Create: `Tests/TTSccTests/GeneratedAudioPlaybackQueueTests.swift`

**Interfaces:**
- Produces: `GeneratedAudioPlaybackQueue.start(from:playableAudioIDs:)`、`nextAudioID()` 和 `stop()`。
- Consumes: `GeneratedAudio.ID`，不依赖 SwiftUI 或音频对象。

- [x] **Step 1: Write the failing test**

```swift
func testQueueReturnsPlayableIDsAfterStartIDInOrder() {
    var queue = GeneratedAudioPlaybackQueue()
    let first = UUID()
    let second = UUID()
    let third = UUID()

    queue.start(from: second, playableAudioIDs: [first, second, third])

    XCTAssertEqual(queue.nextAudioID(), third)
    XCTAssertNil(queue.nextAudioID())
}

func testStoppingQueueDiscardsRemainingAudioIDs() {
    var queue = GeneratedAudioPlaybackQueue()
    let first = UUID()
    let second = UUID()
    queue.start(from: first, playableAudioIDs: [first, second])
    queue.stop()

    XCTAssertNil(queue.nextAudioID())
}
```

- [x] **Step 2: Run test to verify it fails**

Run: `swift test --filter GeneratedAudioPlaybackQueueTests`

Expected: 编译失败，提示 `GeneratedAudioPlaybackQueue` 尚未定义。

- [x] **Step 3: Write minimal implementation**

```swift
struct GeneratedAudioPlaybackQueue {
    private var pendingAudioIDs: [GeneratedAudio.ID] = []

    mutating func start(from audioID: GeneratedAudio.ID, playableAudioIDs: [GeneratedAudio.ID]) {
        guard let startIndex = playableAudioIDs.firstIndex(of: audioID) else {
            pendingAudioIDs = []
            return
        }
        pendingAudioIDs = Array(playableAudioIDs.dropFirst(startIndex + 1))
    }

    mutating func nextAudioID() -> GeneratedAudio.ID? {
        guard !pendingAudioIDs.isEmpty else { return nil }
        return pendingAudioIDs.removeFirst()
    }

    mutating func stop() {
        pendingAudioIDs = []
    }
}
```

- [x] **Step 4: Run test to verify it passes**

Run: `swift test --filter GeneratedAudioPlaybackQueueTests`

Expected: 2 tests passed.

### Task 2: 审核列表的连续播放与播放态边框

**Files:**
- Modify: `Sources/TTScc/Views/GeneratedAudioReviewView.swift`
- Modify: `Tests/TTSccTests/GenerateViewSourceTests.swift`

**Interfaces:**
- Consumes: `GeneratedAudioPlaybackQueue` 和 `scrollToGeneratedAudio: (GeneratedAudio.ID) -> Void`。
- Produces: 连续播放开关、自动播放下一条和播放行的边框状态。

- [x] **Step 1: Write the failing source test**

```swift
func testGeneratedAudioReviewSupportsContinuousPlaybackAndPlaybackBorder() throws {
    let source = try generatedAudioReviewSource()

    XCTAssertTrue(source.contains("isContinuousPlaybackEnabled"))
    XCTAssertTrue(source.contains("Image(systemName: \"repeat\")"))
    XCTAssertTrue(source.contains("GeneratedAudioPlaybackQueue"))
    XCTAssertTrue(source.contains("advanceContinuousPlayback"))
    XCTAssertTrue(source.contains("isHovered || isPlaying"))
}
```

- [x] **Step 2: Run test to verify it fails**

Run: `swift test --filter GenerateViewSourceTests/testGeneratedAudioReviewSupportsContinuousPlaybackAndPlaybackBorder`

Expected: 失败，连续播放状态和队列尚未存在。

- [x] **Step 3: Write minimal implementation**

```swift
@State private var isContinuousPlaybackEnabled = false
@State private var playbackQueue = GeneratedAudioPlaybackQueue()
let scrollToGeneratedAudio: (GeneratedAudio.ID) -> Void

private func beginPlayback(_ audio: GeneratedAudio, progress: Double = 0) {
    guard let sound = playableSound(for: audio) else { return }
    if isContinuousPlaybackEnabled {
        playbackQueue.start(from: audio.id, playableAudioIDs: playableAudioIDs)
    } else {
        playbackQueue.stop()
    }
    playbackController.play(sound, id: audio.id, startProgress: progress)
    activePlaybackAudioID = audio.id
    playingAudioID = audio.id
    scrollToGeneratedAudio(audio.id)
}

private func advanceContinuousPlayback(after audioID: GeneratedAudio.ID) {
    guard isContinuousPlaybackEnabled,
          let nextID = playbackQueue.nextAudioID(),
          let nextAudio = store.generatedAudios.first(where: { $0.id == nextID }) else { return }
    beginPlayback(nextAudio)
}
```

在 `GeneratedAudioRow` 的边框颜色与线宽判断中使用 `isHovered || isPlaying`，并使暂停、关闭开关和 `onDisappear` 调用 `playbackQueue.stop()`。

- [x] **Step 4: Run test to verify it passes**

Run: `swift test --filter GenerateViewSourceTests`

Expected: 所有 `GenerateViewSourceTests` passed。

### Task 3: 外层滚动定位和收尾验证

**Files:**
- Modify: `Sources/TTScc/Views/GenerateView.swift`
- Modify: `Tests/TTSccTests/GenerateViewSourceTests.swift`

**Interfaces:**
- Consumes: 审核列表的 `scrollToGeneratedAudio` 闭包。
- Produces: 在同一个外层生成工作区 `ScrollView` 中定位播放行。

- [x] **Step 1: Write the failing source test**

```swift
func testActiveGenerationScrollViewProvidesGeneratedAudioScrollCallback() throws {
    let source = try generateViewSource()

    XCTAssertTrue(source.contains("ScrollViewReader { proxy in"))
    XCTAssertTrue(source.contains("proxy.scrollTo(audioID, anchor: .center)"))
    XCTAssertTrue(source.contains("scrollToGeneratedAudio:"))
}
```

- [x] **Step 2: Run test to verify it fails**

Run: `swift test --filter GenerateViewSourceTests/testActiveGenerationScrollViewProvidesGeneratedAudioScrollCallback`

Expected: 失败，外层尚未提供 `ScrollViewReader` 代理。

- [x] **Step 3: Write minimal implementation**

```swift
ScrollViewReader { proxy in
    ScrollView {
        // 现有内容保持不变。
        GeneratedAudioReviewView(
            store: store,
            pendingDeleteAudio: $pendingDeleteAudio,
            actionError: $actionError,
            scrollToGeneratedAudio: { audioID in
                withAnimation {
                    proxy.scrollTo(audioID, anchor: .center)
                }
            }
        )
    }
}
```

在 `GeneratedAudioRow` 的根视图添加 `.id(audio.id)`。

- [x] **Step 4: Run focused verification**

Run: `swift test --filter GeneratedAudioPlaybackQueueTests && swift test --filter GenerateViewSourceTests && script/build_and_run.sh --verify`

Expected: 三条命令退出码为 0。

- [x] **Step 5: Inspect the final change set**

Run: `git diff --check && git status --short --untracked-files=all && git diff --stat`

Expected: 无空白错误；只包含本功能的源码、测试和状态文档更新。
