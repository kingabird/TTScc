# Codex Token 节省规则

适用：TTScc 长任务、实现加验证、多轮测试和 UI 相关工作。

## 新会话读取顺序

1. 读 `AGENTS.md`。
2. 读本文件。
3. 读 `docs/current-state.zh.md`。
4. 只在需要追溯历史设计时读取 `docs/superpowers/specs/2026-06-22-ttscc-design.zh.md`。
5. 不要默认读取 `docs/superpowers/plans/2026-06-22-ttscc-mvp.zh.md` 全文；它是历史执行计划，超过 1000 行。

## 文件读取

- 优先用 `rg --files`、`rg -n` 定位，再用 `sed -n` 读取局部片段。
- 大文件按类型、函数、测试用例或 diff hunk 读取，通常一次 80-180 行。
- 成功日志只保留摘要；失败日志再展开错误段和相关上下文。
- 搜索默认排除 `.git`、`.build`、`.venv`、`node_modules` 和缓存目录。

## 验证

采用分层验证，开发中优先跑能覆盖本次改动的最窄测试，不要每次小改都默认跑全量。

- 按改动类型选择验证：
  - 纯文档或注释：只检查 `git diff`，不跑测试。
  - Swift UI 视图样式、布局或源码结构：跑相关 `*SourceTests` 或对应 `swift test --filter ...`；窗口 chrome、toolbar、sidebar 相关改动可补跑 `script/build_and_run.sh --verify`。
  - Swift 状态、Store、Service、模型或持久化：跑对应单元测试；影响范围不清时补跑完整 `swift test`。
  - 生成参数、后端 payload、Python 后端脚本或音频路径：跑相关 Swift 测试，并跑 `python3 -m pytest BackendTests/test_ttscc_backend.py -q`。
  - 跨 Swift UI、Store、Service、backend 任意多层的改动：优先跑覆盖各层的相关测试，收尾前跑完整验证。
- 连续修错、根因不确定、跨模块影响、提交前或最终汇报前：跑完整验证。

完整验证命令：

```bash
script/build_and_run.sh --verify
swift test
python3 -m pytest BackendTests/test_ttscc_backend.py -q
```

- 成功时只汇报命令和结果数量。
- 失败时汇报命令、退出码、失败段和相关文件。
- 最终汇报必须说明本次实际验证范围；如果没有跑完整验证，说明原因，例如“纯文档改动，仅检查 diff”或“只改 UI 源码结构，跑了相关 SourceTests，未跑后端测试”。
- 允许使用 Computer Use 进行 GUI 测试；涉及可见样式或交互的改动，应在构建后实际操作并检查界面。
- GUI 验证应覆盖本次改动涉及的状态（例如选中、展开/收起、明暗模式），测试后恢复原设置，不修改用户业务数据。
- 最终汇报说明实际验证过的 GUI 行为；未验证的部分明确标注，不将编译或启动成功视为 GUI 验证通过。

## Git

提交前至少检查：

```bash
git status --short --untracked-files=all
git diff --stat
git diff -- <changed-file>
```

- 只 stage 本次任务范围内的文件。
- 不删除或回滚用户已有改动，除非用户明确要求。

## 真实 IndexTTS 验证

真实生成只保留关键事件摘要：

- `job_started`
- `segment_completed`
- `concat_started`
- `job_completed`

失败时再展开 tqdm、warning 和后端日志。
