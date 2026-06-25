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

默认验证命令：

```bash
script/build_and_run.sh --verify
swift test
python3 -m pytest BackendTests/test_ttscc_backend.py -q
```

- 成功时只汇报命令和结果数量。
- 失败时汇报命令、退出码、失败段和相关文件。
- GUI 行为默认由用户人工确认，不使用 Computer Use。
- 涉及 UI 的最终汇报使用 `GUI manual check: pending`，不要写 `GUI verified`。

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
