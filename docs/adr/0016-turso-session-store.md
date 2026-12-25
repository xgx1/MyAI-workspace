# ADR-0016 · 会话存储换成 Turso 单库

- 日期：2026-11-28
- 状态：已落地（dev 2026-11-29 00:46 切、生产 2026-11-29 12:17 切；旧 `sessions/` 目录原地留作回滚副本）
- 相关：`deepseek-harness-dev/AGENTS.md`「DSH 改动落点」

## 要回答的问题

DSH 现在把每个会话存成一份 append-only JSONL 代文件（`$DSH_HOME/sessions/<cwd编码>/session-<uuid>/session.v4.jsonl.zstd`，zstd 压缩、按 cwd 分目录）。
要换成 Turso 单库后端（`@deepseek-ai/dsh-session-persistence-turso`）：一个 `sessions.db`，每会话一行 header + 每事件一行 event，不压缩。

## 决定（用户 2026-11-28 拍板）

| 项 | 决定 | 理由 |
|---|---|---|
| 目标后端 | `session-persistence-turso`，**不压缩** | 用户明确要求读写最快；该后端本就不压缩、不打包，一行事件一条 JSON 文本。压缩会引入解码成本 |
| 库粒度 | 单个 `$DSH_HOME/sessions.db`，所有 workspace 混存，归属靠 header 的 `cwd` | 后端 Config 只有 `path`；按 workspace 拆库等于自己写新后端 |
| 库盘位 | `~/.dsh/sessions.db`（本机 nvme0n1p5，可用 35–39G） | 机械盘上 WAL 会抖；先按原盘，涨到阈值再议 |
| 切换面 | **只在 profile 层**：`~/.dsh-dev/profiles/web/cordis.patch.toml` 用 `[[entry]] id="session-persistence-jsonl" disabled = true` 关掉 base 行，再 `[[entry.insert]]` 挂 turso | patch 没有 remove 操作，后层按 id 单键覆盖 `disabled` 就够；改 base bundle 要连带加依赖 + 改 6 个按磁盘布局断言的 e2e 夹具 |
| fork/子 agent | 先补齐 turso 包的 `parentSource` 复制语义 + 契约测试 | 该包 `create()` 完全忽略 `parentSource`，种子事件不落库而游标仍从 0 起，后续 append 必被 `assertContiguous` 拒 —— fork 与派子 agent 当场失败 |
| 迁移 | 复用既有 `scripts/migrate-session-store.ts`（200 条批次、已存在则跳过、按 eventCount 核对） | 已存在且目标就是 turso；免写新脚本 |
| 旧文件 | `sessions/` 原地保留当回滚副本，不删不改名 | Turso Database 未到 1.0，后端 README 自己要求留备份 |
| 连带改造 | `~/.dsh/bin/dsh-guard.py:120`、`dsh-observe.py:226-256` 改成查 `sessions.db` | 两者按文件路径 glob 会话日志，换库后静默失效；其余按文件读日志的都是一次性工具或不走文件的产品路径 |
| 实施顺序 | dev 先行（仓库改动 + 迁移 + 3081 验证）→ 生产切换（停 `dsh-web.service`、迁移、重启） | 生产切换会中断正在进行的对话 |

## 被否的选项

- **改 `packages/bundle/base/` 让 Turso 随包默认**：多出依赖声明 + 重装 + 6 个 e2e 夹具改造，且 dev 改完而生产未切期间，3080 下次重启就会换库。
- **改用 `session-persistence-sqlite`**：它自带 JSONL legacy 导入，但库落在 `<root>/.segments/sessions.sqlite` + 每会话路由文件，且用 `node:sqlite` 不是 Turso。
- **给 turso 包加压缩**：从「换后端」变成「改后端 + 改格式 + 改测试」，且与「最快读写」的目标相反。
- **启动时自动导入 JSONL**（sqlite 后端那种做法）：把迁移逻辑塞进生产代码并改变默认后端行为。

## 后果

- 会话目录结构（`--<cwd>--` 编码目录）在存储层消失；产品侧会话列表仍走 `SessionPersistence.list()`，不受影响。
- `SessionPersistenceSnapshot` 的 `location` / `sizeBytes` / `formatStatus` 在 Turso 下为空：Markdown 导出正文少一段「Session file」路径，会话列表不再标 `migration-required`。两者都是静默降级，非破坏。
- 全文检索（`session-query-sqlite`）的摄取来源是 `persistence.list()`，切库后首次搜索会全量重建索引，不需要额外动作。
- 库里没有压缩，2.4 GB 代文件（实测 zstd 膨胀 ≈3.5×）搬进去约 5 GB 量级。
- Turso 的单写者所有权只在进程内互斥：迁移前必须确保目标实例已停，两个进程同时写同一库不会被拒。

## 2026-12-25 校准

- **单主目录与退役 dev 实例**：原 `deepseek-harness-dev` 与 `~/.dsh-dev`（`:3081`）已退役，现仅维护单一 `~/.dsh/sessions.db`；隔离开发统一使用临时 git worktree。
- **配合统一任务管理器 v3 与预设收敛**：任务编排与工作流统一收口至 `dsh-task-manager` Schema v3（独立 `task-manager.db`），废除旧 3 套 `task-console-*` 预设、统一单档 `auto-router/auto`（见 [ADR-0018](0018-task-manager-dev-test-acceptance-pipeline.md)、[ADR-0021](0021-unified-task-manager-v3-prefix-cache-and-skill-evo.md)）；会话事件事实源仍由 `sessions.db` 承接。
- **夜间进化无锁只读桥接**：夜间技能进化流水线通过 `dsh-evo-bridge` 复用 `@tursodatabase/database` 以**只读**方式读取 `sessions.db`、`task-manager.db` 与 OpenViking，导出 SkillOpt / SkillLens 所需的镜像与轨迹，不破坏 Turso 单写者语义。
- **上下文分组持久化**：`dsh-context-groups` 0.2.0 将已加载分组（`loadedGroups`）持久化到会话状态，重启或恢复会话后自动保活已加载分组与 MCP，不再因纯内存 WeakMap 丢失（见 [ADR-0020](0020-context-groups-for-skills-and-mcp.md)）。
