# ADR-0017: 任务台统一重设计与极大简化（替代多插件拼盘）

- 状态：已由用户拍板（2026-12-05）
- 取代：[ADR-0011](0011-manager-task-list-as-view.md)、[ADR-0014](0014-task-console-two-layer-manager.md) 中「以 Super Agent 工单库为事实源」的决定
- 沿用：[ADR-0004](0004-dual-entry-host-service-and-tools-subpath.md)（主入口与 `/tools` 双入口）、[ADR-0012](0012-non-blocking-questions.md)（非阻塞提问）、[ADR-0013](0013-questions-live-on-the-task-card.md)（问题留在任务卡片上）

## 背景

旧版 `dsh-task-manager` 历经四代迭代（队长编排 → `session-manager` 托管视图 → 两层控制台 → 手工看板/自动合并/模型路由/测试文档），代码膨胀到 24,049 行（18 条 HTTP 路由、14 个工具、1,033 行 `managed.rs`、1,338 行手工 HTML 渲染器、2,876 行单文件 React 客户端），且存在致命现网缺陷：

- `cordis.patch.toml` 中的 `preset-task-exec` 仅挂载 `persona` 与 `dsh-task-manager/tools`，缺失 `bash` / `fs` / `skills` / `compaction` / `mcp`，导致任务台拉起的执行会话完全无法干活；
- 普通「基础模式 (`all`)」未挂载任务工具，用户日常同时维护 5 套分散工具（手动开会话、`dsh-sidebar-taskbar`、`dsh-resume-sessions`、`dsh-super-agent`、`timeline`）。

## 决策

> _Contradicts ADR-0014 (Super Agent as fact source), superseding it because `dsh-super-agent` is not enabled in production and coupling to it caused duplicate storage and split control planes._

- **单一事实源与全新干净 schema**：`dsh-task-manager` 的 Rust 核心独占 `<DSH_HOME>/task-manager/task-manager.db`（SQLite WAL + STRICT 关系表），启动新版本时彻底移除历史旧任务与兼容代码。
- **严格分层（薄 TS 边界 + 全功能 Rust 核心）**：TypeScript 仅负责与 DSH Cordis 服务交互（`webServer`、`sessionController`、`sessions`、`agents`、`workspaceRegistry`、`session/event`、`appReady`、`goals`）及前端 React 渲染；全部状态机、编排策略、侧边栏已读/确认态、中断续跑策略、本地 inbox/webhook 触发、worktree 建删、HTTP 路由分发与 6 个 LLM 工具实现全部归 Rust 核心 `dsh-task-manager-core`。
- **保留两层管理器并修通执行链路**：保留 `task-console-global`（大管理器）→ `task-console-project`（项目管理器）→ `task-exec`（执行会话）；`preset-task-exec` 补齐与 `preset-all` 等价的全部编码/技能/压缩/子代理/MCP 工具（排除宿主级单实例 `cua-driver-native`）加执行面任务工具；`preset-all` 亦挂载 `dsh-task-manager/tools`。
- **统一替代三套系统，步骤交还官方 `@deepseek-ai/dsh-timeline`**：
  - 替代 `dsh-sidebar-taskbar`：内置侧边栏实时栏（所有根会话的等待回复/运行中/已完成待确认 + 确认态落 Rust SQLite）。
  - 替代 `dsh-resume-sessions`：内置 `session/event` 追踪与 `appReady` + 周期 `reconcile` 冷恢复续跑（带安全边界与重试上限）。
  - 替代 `dsh-super-agent`：保留面板派发 + 本地 inbox 目录/HTTP webhook 触发 + 可选安全 `git worktree` 隔离（**禁止自动 `git merge`**）+ Rust 巡检看门狗。
  - **清晰职责边界（2026-12-06 用户修订）**：任务台只维护**任务清单**（不提供子步骤字段、UI 或 `task_steps` 工具），会话内步骤拆解与进度仍由官方 `@deepseek-ai/dsh-timeline` 统一管理。
- **激进裁剪冗余**：彻底删除 `captains` 队长体系、`managed.rs` 托管视图、`settings` 情形模型路由、独立 `task_test_doc` 弹窗、自动 `git merge`、子步骤模块、Rust 侧 1,338 行 HTML 消毒渲染器、前端 6 列宽看板与设置弹窗。状态机收敛为 5 态（`queued` / `running` / `waiting` / `done` / `failed`），LLM 工具从 14 个压到 6 个，HTTP 路由从 18 条压到 10 条。

## 备选方案

- 改回纯 TypeScript 单进程插件：虽能省掉 stdio RPC，但用户明确要求保留「薄 TS 交互 DSH + 全部核心逻辑由 Rust 实现」的架构红线，不采用。
- 去掉两层 AI 管理器改纯人工面板：用户明确要求保留大管理器 + 项目管理器以承接自然语言自动路由与项目级拆单，不采用。
- 在旧代码上增量打补丁：四代历史模型交织导致维护成本高、测试脆弱且无法真正简化，不采用。

## 演进补充（2026-12-06 v0.9）

在坚持「薄 TS 边界 + 全 Rust 核心 + 零冗余子步骤」前提下，根据用户实机反馈扩展两项闭环能力：

1. **项目管理器自主重构与项目编排图（`task_refactor` / `POST /graph/action`）**：
   - 项目管理器可跨批次合并去重、拆分多会话、插队重排并维护 `project_graphs`（功能目标圈 `GoalNode` + 软/硬验收圈 `AcceptanceGate`）；主面板提供 `[ 任务清单 | 项目编排图 ]` 视图切换。
   - Rust 编排器按 Kahn 无环图自动链式调度（同项目并发上限 3，Git 仓并发自动从 `cwd` 升 `worktree`、非 Git 串行 1 路，仍严守零自动 `git merge`）；遇失败、手动暂停或阻塞提问（`blocking: true`）仅级联阻塞传递下游，独立并行支路继续。
   - 下方实时进度图表通过 `readTimelineProgress` **只读**同步官方 `@deepseek-ai/dsh-timeline`，不复制子步骤状态。
2. **模型路由 v1 与打回自动升级（`GET|PUT /routing`）**：
   - 废弃旧版复杂情形路由，保留 3 项最小配置：`managerModel`（默认 `sensenova/deepseek-flash`）、`aiAutoSelect`（任务创建/重构由 AI 选模）与 `escalationLadder`（默认 5 档可用模型：`sensenova/deepseek-flash` → `nvidia-nim/moonshotai/kimi-k3.1-pro` → `agy-acp/claude-sonnet-5-5` → `agy-acp/gemini-4-neon` → `agy-acp/claude-opus-5-5`）。
   - 用户验收不满意打回返工时，自动沿阶梯升至下一档更强模型，通过 `sessionController.selectModel` 在**原执行会话原地切模**保留完整历史上下文。

## 后果与验收口径

- 代码体量预期从 ~24,000 行大幅缩减，接口面更小、每条行为都可端到端验证。
- 验证必须在 `dsh-extensions-dev` + `~/.dsh-dev`（`:3081`）下**停用 `dsh-sidebar-taskbar`、`dsh-resume-sessions`、`dsh-super-agent`** 进行完整单测、Rust 测试与真实浏览器端到端验收；经用户确认后再同步切换生产 `:3080`。
