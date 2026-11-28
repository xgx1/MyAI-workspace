---
tags: [DSH, 会话存储, 实现计划, Turso]
status: 进行中
---

# 会话存储切到 Turso：实现计划

配套行为说明书见 [[turso-session-store]]，决策与被否选项见 [[ADR-0016]]。

## 已决口径

| 项 | 值 |
|---|---|
| 后端 | `@deepseek-ai/dsh-session-persistence-turso`，不压缩 |
| 库路径 | `~/.dsh/sessions.db`（dev: `~/.dsh-dev/sessions.db`），`$DSH_HOME` 下的单文件 |
| journal | 默认 `wal` |
| 切换面 | profile 层：`[[entry]] id="session-persistence-jsonl" disabled = true` + `[[entry.insert]]` 挂 turso |
| 搬什么 | 每个会话的**当前代**；v3/v0 由迁移链解码后搬；`*.bak` 不搬 |
| 证据 | 迁移脚本第 4 参数写 `sha256` 清单，迁后从库重读比对；独立 sqlite 客户端可复核 |
| 旧数据 | `sessions/` 原地保留当回滚副本 |
| 连带 | `dsh-guard.py` 改查库 `events` 表；`dsh-observe.py` 活跃会话改查库 |

## 任务

### 后端补齐（已做）

- `packages/session/session-persistence-turso/src/index.ts` 的 `create()` 支持 `parentSource` 复制语义；新增 fork 契约测试；中英 README 设计段补一条。
- 验收：`vitest run packages/session/session-persistence-turso` 23 用例通过（含「stores the complete fork history and continues from its end」）。

### 迁移证据（已做）

- `scripts/migrate-session-store.ts` 加第 4 参数 `digest-path`：源事件流 `sha256` → 迁后从目标库重读比对；不一致即报错列 id。
- 验收：`vitest run scripts/migrate-session-store.spec.ts` 2 用例通过；dev 语料副本 414 会话 32s 全搬，另用 python `sqlite3` 独立重算 414 个会话摘要 **0 处不一致**。

### composition 切换

- 在 `~/.dsh-dev/profiles/web/cordis.patch.toml` 末尾追加两段：`disabled = true` 关掉 base 的 `session-persistence-jsonl` 行；`[[entry.insert]]` 挂 `session-persistence-turso`，`path = "js:dshHomePath('sessions.db')"`。
- 依赖解析：profile 的 `package.json` 需能解析该包名。dev profile 现无 `@deepseek-ai/dsh-session-*` 声明，走 app manifest 的 BFS（`apps/cli/package.json:165` 已声明 turso）。若启动报 `did not activate`，再往 profile manifest 加一行 `link:`。
- 验收：`dsh --profile web --dump-config`（或 dev 启动日志）里 `session-persistence-jsonl` 为 disabled、`session-persistence-turso` 已挂；`~/.dsh-dev/sessions.db` 被创建。

### 迁移落库（dev）

- 停 `dsh-web-dev.service` → 跑 `scripts/migrate-session-store.ts ~/.dsh-dev/sessions ~/.dsh-dev/sessions.db zstd ~/.dsh/tmp/dev-digests.txt` → 起服务。
- 验收：脚本输出 `found == imported`、`already stored: 0`；`sqlite3 ~/.dsh-dev/sessions.db 'select count(*) from sessions'` 与目录里会话数一致；digests 行数一致。

### 连带工具

- `~/.dsh/bin/dsh-guard.py`：`transcript_files()` 与 `scan_transcript()` 改为查库——按 `sessions` 表找出 `revision` 或最近事件时间在 24h 内的会话，用 `SELECT event FROM events WHERE session_id=? AND seq>?` 逐行喂给现有 `check_record`；`session_ids()` 的 `ws/sid/home` 改从库表与 header `cwd` 取。state.json 的游标键从「文件路径」改为「home+session id」。
- `~/.dsh/bin/dsh-observe.py`：`active_sessions()` 改为查库，`cwd` 取 header，`idle_s` 取该会话最新事件的 `time`。
- 验收：两个脚本在 dev 库上跑，输出与 JSONL 时代等价的会话列表；`dsh-guard.py status` 仍打印 active sessions。

### dev 端到端验证

- 3081 上：历史会话能打开并续聊；新建会话能落库；**fork 一个历史会话**成功；派一个子 agent 成功；会话全文搜索第一次触发后能返回结果；侧边栏列表正常。
- 证据落 `~/.dsh/tmp/`（命令、退出码、关键查询结果）。
- 另跑：`nub run build:artifacts`、`nub run build:check`、`nub run lint`、`nub run typecheck`（按仓库 pre-push 口径，只跑与本改动相关的）。

### 生产切换（等放行）

- 停 `dsh-web.service` → 迁移 `~/.dsh/sessions` → `~/.dsh` 生产 patch 追加同两段 → 起服务。**当前对话会断。**
- 验收：重启后本会话能打开；库里会话数与源目录一致；digests 全对。

## 顺序与依赖

后端补齐与迁移证据已完成，剩下按序：composition 切换（dev）→ 迁移落库（dev）→ 连带工具 → dev 端到端验证 → 生产切换。

## 相关文档

- [[turso-session-store]]
- [[ADR-0016]]