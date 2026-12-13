# dsh-task-manager 统一重设计与极简化架构方案

- 关联决策：[ADR-0017](../../docs/adr/0017-task-manager-unified-redesign.md)
- 关联功能文档：[task-manager-redesign.md](../../docs/functional/task-manager-redesign.md)
- 目标工作区：`dsh-extensions-dev/plugins/dsh-task-manager` + `~/.dsh-dev/profiles/web/`（`:3081` 验收后再切生产 `:3080`）

## 核心删减清单（从 24,049 行砍到极简架构）

| 模块 / 能力 | 动作 | 理由 |
|---|---|---|
| `captains` 队长体系（存储/路由/3个工具） | **彻底删除** | 已废止，与两层管理器冲突 |
| `managed.rs`（1,033 行 session-manager 视图） | **彻底删除** | 依赖未启用插件 |
| `settings` 情形模型路由 & `task_test_doc` | **彻底删除** | 沿用 DSH 默认模型；验收说明并入 Markdown 汇报 |
| `git.rs` 自动 `git merge` 与冲突回滚 | **彻底删除** | 仅保留安全的 `worktree add / remove / list / root` |
| `render.rs` 1,338 行手工 HTML 消毒渲染器 | **彻底删除** | Rust 只输出精简简报文本与结构化 JSON/Markdown，前端安全渲染 |
| 前端 6 列看板、设置弹窗、测试文档弹窗 | **彻底删除** | 收口为单主面板（左列表+右详情）+ 紧凑侧边栏实时栏 |
| 旧 JSON 迁移与历史 5 条任务兼容逻辑 | **彻底删除** | 用户拍板清空旧任务，全新干净 schema |

## 极简 Rust 核心模块结构（`rust/src/`）

从 15 个臃肿文件（~11.5k 行）收敛为 **8 个单一职责模块**（目标 ~2,500–3,200 行含单测）：

- `models.rs`：5 态枚举（`queued` / `running` / `waiting` / `done` / `failed`）、`Task` / `TaskQuestion` / `TaskReport` / `ConsoleState` / `SidebarDoneState` / `ResumeCandidate` 类型定义与校验（不含子步骤；步骤归官方 `@deepseek-ai/dsh-timeline`）。
- `store.rs`：全新干净 SQLite（WAL + `STRICT` + `busy_timeout=5s` + 退出 `wal_checkpoint(TRUNCATE)`），清晰表：`tasks`、`console_managers`、`sidebar_done`、`active_turns`、`processed_triggers`，无旧 schema 迁移代码。
- `git.rs`：精简 git 辅助（解析 git 根、校验分支名、安全创建/清理 worktree、脏树检查；**零自动 merge**）。
- `orchestrator.rs`：全部核心业务——两层路由（大管理器 → 项目管理器 → 执行会话）、卡片 CRUD、非阻塞问答转递、执行汇报自动回告项目管理器、侧边栏已读/确认态维护、中断续跑决策与 `reconcile` 巡检看门狗、本地 inbox 扫描与 webhook 触发处理。
- `tools.rs`：6 个 LLM 工具的 schema、角色鉴权（大管理器/项目管理器/执行会话/普通会话）与分发。
- `http.rs`：10 条 HTTP 路由、严格方法检查（405 + `Allow`）、体积/Content-Type/JSON 校验。
- `rpc.rs` + `bridge.rs` + `main.rs`：复用现有经过验证的双向 NDJSON over stdio 复用器（去掉死代码与冗余回调），新增 `resume.event` / `resume.sweep` 与 `sidebar_done` RPC 能力。

## 薄 TypeScript 边界（`src/`）

- `src/index.ts`：注册 Rust 核心租约、`webServer` 路由转发、周期 `reconcile` 定时器、`inbox` 目录轮询（或触发 Rust 扫描），以及接管原 `dsh-resume-sessions` 的 DSH 钩子（监听 `session/event` 的 `turn/start` / `turn/end` 写 Rust `active_turns`，在 `appReady` 时把待续跑清单交 Rust 过滤后通过 `sessionController.resolveAgent` 串行冷恢复）。
- `src/host-bridge.ts`：精简为必要 DSH 回调（`createSession`、`deliverMessage`、`probeSession`、`listWorkspaces`、`ensureWorkspaceSeat`、`getSessionMeta`、`isSessionArchived`、`getGoalPhase`），删掉 `subagentStart`/`subagentFollowup`/`selectModel`/`listModelCatalog`/`readSessionManagerSnapshot` 等死回调。
- `src/core.ts`、`src/tools.ts`、`src/tools-entry.ts`：保持单进程租约共享与 `/tools` 子路径入口（ADR-0004）。
- `src/client/`：
  - `SidebarBar.tsx` + `sidebar-mount.tsx`：挂载在 `[data-slot="sidebar.workspaces"]` 上方，订阅 `sessions.list` + `uiSession.sessionStatus` + 任务卡关联，并与 Rust `/plugins/dsh-task-manager/sidebar-done` 同步绿点确认态（完全替代 `dsh-sidebar-taskbar`）。
  - `TaskPanel.tsx` + `model.ts` + `styles.ts`：Dracula 令牌化单主面板（顶部快速派发条+多行弹窗 + 状态/项目筛选 + 左列表 + 右详情：需求正文、问题回复框、一键打开大/项目/执行会话、Markdown 汇报、确认/重试/删除）。

## 6 个 LLM 工具与角色权限（Rust 单一裁决）

| 工具名 | 允许角色 | 作用 |
|---|---|---|
| `task_dispatch` | 大管理器、普通会话 | 按项目目录路由给对应项目管理器并创建/复用任务卡 |
| `task_create` | 项目管理器、普通会话 | 在指定项目直接创建任务卡（可选步骤、工作模式、需确认） |
| `task_start` | 项目管理器、普通会话 | 为任务卡创建或唤醒全功能执行会话（`cwd` 或 `worktree`） |
| `task_question` | 项目管理器、执行会话 | 向卡片挂一条非阻塞问题（附推荐答案），卡片显式标待回复 |
| `task_report` | 执行会话、项目管理器 | 提交 Markdown 执行汇报与证据，置 `done` 或 `failed`，并自动回告项目管理器 |
| `task_list` | 全部角色 | 查询任务清单/单卡详情/大与项目管理器注册表状态 |

## HTTP 路由（从 18 条收敛到 10 条）

基路径 `/plugins/dsh-task-manager`：
- `GET /state`：任务列表、项目汇总、管理器注册表快照
- `GET /context`：当前工作区列表与默认目录
- `POST /dispatch`：面板快速派发给大管理器
- `POST /tasks`：直接新建任务卡（并可选立即启动）
- `POST /start`：启动或唤醒指定任务卡的执行会话
- `POST /answer`：提交卡片问题的用户答复并自动转递给关联会话
- `POST /status`：确认完成（消绿点）、改状态、重试或删除（`action` 区分）
- `GET|PUT /sidebar-done`：侧边栏实时栏「运行结束待确认」持久化态
- `POST /trigger`：外部 HTTP webhook 事件入口（转交大管理器路由）
- `POST /reconcile`：巡检看门狗 + 扫描本地 inbox 目录 + 卡死重试/转失败

## DSH 预设修复（`~/.dsh-dev/profiles/web/cordis.patch.toml`）

- **`preset-task-exec` (`task-exec`)**：**彻底修复现网缺工具 bug**——挂载与 `preset-all` 完整对齐的工具集（`agent-instructions`、`tool-bash`/`tool-pwsh`、`tool-fs`、`tool-jobs`、`skill-filesystem`、`tool-skill`、`command-goal`、`tool-goal`、`planning`、`compaction`、`delegation`、`tool-ask-user`、`tool-web`、`tool-presentation`、MCP 工具）+ 执行会话 persona + `dsh-task-manager/tools`。
- **`preset-all` (`all`)**：追加一行 `dsh-task-manager/tools`，让任意普通对话也能查/派/建任务。
- **`preset-task-console-global` / `preset-task-console-project`**：更新精简 persona，仅引用新的 6 个工具，移除全部废止的队长/旧工具与子步骤提示词，明确步骤由官方 `@deepseek-ai/dsh-timeline` 管理。
- **`:3081` 替代验证配置**：在 `~/.dsh-dev/profiles/web/` 停用 `dsh-sidebar-taskbar`、`dsh-resume-sessions`、`dsh-super-agent`（源码保留不动），重新启用官方 `@deepseek-ai/dsh-timeline` 并接入 `dsh-agy-native`（将 `subagent-model-selection-settings` 由不可用的 `open-design-go-2` 切换为 `nvidia-nim/moonshotai/kimi-k3.1-pro`）。

## v0.9 增量演进（项目编排图 + 模型路由 v1）

- Rust 新增 `graph.rs`（纯 DAG 校验/级联暂停/软硬验收门禁）、`project_graphs` 表（非破坏建表）与 `meta['model_routing']`；工具面 7 个（+`task_refactor`）、HTTP 路由 12 条（+`POST /graph/action`、`GET|PUT /routing`）、宿主回调 11 个（+`readTimelineProgress`、`selectModel`、`listModelCatalog`）。
- 前端新增 `[ 任务清单 | 项目编排图 ]` 视图、`ProjectGraphView.tsx` + `graph-layout.ts`（SVG 功能目标圈、多验收圈、下方只读官方 Timeline 实时进度图表）与「模型路由」设置弹窗（管理器推荐模型 + AI 自动选模 + 5 档弱→强返工自动升级阶梯）。
