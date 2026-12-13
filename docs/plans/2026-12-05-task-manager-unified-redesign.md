# dsh-task-manager 统一重设计与极简化实现计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use `subagent-driven-development` (automatic per `execute-feature-plan`) to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 彻底重设计并极简化 `dsh-task-manager`（薄 TS 边界 + 全功能 Rust 核心），修复 `task-exec` 缺失工具的致命缺陷，单插件完整替代 `dsh-sidebar-taskbar`、`dsh-resume-sessions`、`dsh-super-agent` 与原生 `timeline`，并在 `:3081` 停用旧插件通过全量自动化与实机端到端验收。

**Architecture:** Rust 常驻侧车 `dsh-task-manager-core`（NDJSON over stdio）独占全新干净 SQLite 库（WAL + STRICT，4 张核心表），实现两层管理器（大管理器 + 项目管理器）+ 全功能执行会话编排、5 状态机、一级子步骤、非阻塞问答、7 个角色鉴权工具、10 条 HTTP 路由、侧边栏已读确认态、重启中断续跑策略、安全 `git worktree`（无自动合并）及本地 inbox/webhook 外部触发；TypeScript 仅保留 Cordis 服务桥、会话事件钩子与 Dracula 单主面板 + 侧边栏实时栏。

**Tech Stack:** Rust 2024 (`rusqlite` bundled, `tokio`, `serde`/`serde_json`, `chrono`, `uuid`, `url`, `thiserror`)、TypeScript 5.7、React 18、`tsdown`、`vitest`、DSH Cordis plugin API。

**Spec:**
- 用户视角功能说明书：[docs/functional/task-manager-redesign.md](../functional/task-manager-redesign.md)
- 架构简化设计文档：[.scratch/task-manager-redesign/design.md](../../.scratch/task-manager-redesign/design.md)
- 决策记录：[docs/adr/0017-task-manager-unified-redesign.md](../adr/0017-task-manager-unified-redesign.md)

## Global Constraints

- **严格工作目录隔离**：全部代码改动先落在 `/home/sx/projects/MyAI/dsh-extensions-dev/plugins/dsh-task-manager/` 与 `/home/sx/.dsh-dev/profiles/web/`，**绝不触碰**生产 `dsh-extensions/`、`~/.dsh/` 或重启 `:3080`（待用户最终验收确认后再切生产）。
- **业务全在 Rust、TS 只做 DSH 交互**：任何状态流转、校验、角色权限、路由分发、续跑筛选、触发去重均不得回流到 TypeScript。
- **清空旧任务、零历史包袱**：彻底删除 `captains`、`managed.rs`、情形模型路由 `settings`、`task_test_doc`、自动 `git merge`、1,338 行手工 HTML 渲染器、前端 6 列看板；新库遇旧表直接干净重建（dev 旧库先备份到 `~/.dsh/tmp/`）。
- **零错误零警告硬门槛**：`cargo clippy --all-targets -- -D warnings` = 0、`cargo test` 全绿、`tsc --noEmit` = 0、`vitest run` 全绿、`nub run build` = 0。
- **Ponytail 极简纪律**：不新增未请求的抽象、配置项或兼容层；删除优先于新增。

## File Map（最终精简目录结构）

### 删除的冗余文件（`dsh-extensions-dev/plugins/dsh-task-manager/`）
- `rust/src/managed.rs` (1,033 行)、`rust/src/render.rs` (1,338 行)、`rust/src/orch_exec.rs` (824 行)、`rust/src/orch_types.rs` (142 行)、`rust/src/orch_tests.rs` (2,353 行)、`rust/src/http_router.rs`、`rust/src/tools_api.rs`（由新精简模块替代）
- `src/client/icons.tsx`（并入精简组件）、旧 `tests/*`（替换为与新契约 1:1 对应的精简高价值测试）

### 新建 / 重写文件
- **Rust 核心（`rust/src/`，8 个核心模块）**：
  - `rust/Cargo.toml`（移除 `pulldown-cmark`）
  - `rust/src/models.rs`：5 态枚举、Task/Step/Question/Report/ConsoleState/SidebarDone/ResumeTypes/Role
  - `rust/src/store.rs`：SQLite STRICT WAL 存储（`tasks` / `console_managers` / `sidebar_done` / `active_turns` / `processed_triggers`），遇旧 `docs` 表自动切新 schema
  - `rust/src/git.rs`：`git_root_of`、`ensure_project_repo`、`worktree_add`、`worktree_remove`、`is_clean_worktree`（零 merge）
  - `rust/src/workspaces.rs`：工作区清单与当前目录解析（过滤 console 自用目录）
  - `rust/src/briefs.rs`：大管理器/项目管理器/执行会话/问答转递/回报回告纯文本简报拼装
  - `rust/src/resume.rs`：中断续跑策略（`interrupted_by_shutdown`、`goal_blocks_resume`、`live_agent_needs_resume`、`is_writer_held_error`、`decide_session_event`、`partition_resumes`）
  - `rust/src/bridge.rs`：精简 `HostBridge` trait（8 个 DSH 回调）
  - `rust/src/orchestrator.rs`：统一编排引擎（两层路由、CRUD、子步骤、非阻塞问答、执行启动与回滚、汇报回告、侧边栏已读态、inbox/webhook 触发、看门狗 `reconcile`）
  - `rust/src/tools.rs`：7 个 LLM 工具 schema、按角色过滤与硬鉴权分发
  - `rust/src/http.rs`：10 条 HTTP 路由、405/413/415/400 校验
  - `rust/src/rpc.rs` + `rust/src/lib.rs` + `rust/src/main.rs`：NDJSON-RPC 复用器、panic 恢复、EOF WAL checkpoint
- **TS 宿主薄边界（`src/`）**：
  - `src/host-bridge.ts`（8 个 Cordis 回调）、`src/core.ts`（单进程租约管理）、`src/tools.ts`、`src/tools-entry.ts`（支持 `config.role`）、`src/service.ts`、`src/index.ts`（路由转发 + 巡检定时器 + `session/event` & `appReady` 中断续跑钩子）
- **前端客户端（`src/client/`）**：
  - `src/client/model.ts`（契约类型、i18n、侧边栏分类纯函数、安全 Markdown 块解析）
  - `src/client/styles.ts`（Dracula token + 响应式容器查询 + 侧栏折叠隐藏）
  - `src/client/SidebarBar.tsx` + `src/client/sidebar-mount.tsx`（工作区上方实时栏，替代 `dsh-sidebar-taskbar`）
  - `src/client/TaskPanel.tsx` + `src/client/index.tsx`（单一主面板：顶部派发 + 筛选 + 左列表 + 右详情）
- **配置与文档**：
  - `package.json`（补全 `dsh.client.inject` 与联合 `build` 脚本）、`README.md`（同步最新架构与接口）
  - `~/.dsh-dev/profiles/web/cordis.patch.toml` + `package.json`（修复 `preset-task-exec`、给 `preset-all` 挂任务工具、更新管理器 persona、停用 `dsh-sidebar-taskbar`/`dsh-resume-sessions`/`dsh-super-agent`）

---

## Task 1: Rust 核心基座（模型、全新 SQLite 存储、安全 Git Worktree、工作区）

**Files:** `rust/Cargo.toml`, `rust/src/models.rs`, `rust/src/store.rs`, `rust/src/git.rs`, `rust/src/workspaces.rs`, 删除旧 `managed.rs`/`render.rs`/`orch_exec.rs`/`orch_types.rs`/`orch_tests.rs`/`http_router.rs`/`tools_api.rs`

- [ ] 备份清理说明确认后移除废弃 Rust 模块与 `pulldown-cmark` 依赖。
- [ ] **TDD 红灯**：先在 `models.rs` / `store.rs` / `git.rs` / `workspaces.rs` 编写失败测试——覆盖 5 态解析、4 表 CRUD + 事务一致性 + 旧库自动清空重建 + WAL checkpoint、`worktree_add`/`worktree_remove` 与非法分支名拒绝（确保无 merge 函数）、console 座位目录过滤。
- [ ] 运行 `cargo test --manifest-path rust/Cargo.toml --lib` 验证红灯失败（仅在骨架就绪后）。
- [ ] **TDD 绿灯**：最小实现 `models.rs`、`store.rs`（`tasks` / `console_managers` / `sidebar_done` / `active_turns` / `processed_triggers`）、`git.rs`、`workspaces.rs`。
- [ ] 运行 `cargo test` 与 `cargo clippy --all-targets -- -D warnings` 确认全绿零警告。

## Task 2: Rust 统一编排引擎（两层路由、子步骤、问答、汇报、续跑策略、触发器与看门狗）

**Files:** `rust/src/bridge.rs`, `rust/src/briefs.rs`, `rust/src/resume.rs`, `rust/src/orchestrator.rs`

- [ ] **TDD 红灯**：编写 `resume.rs` 单元测试（覆盖 shutdown `aborted/disposed`、goal `paused/blocked`、live agent `idle` vs `running`、writer-held 错误识别、non-root origin 过滤、归档跳过）与 `orchestrator.rs` 异步测试（使用 Mock `HostBridge` 覆盖：① 大管理器路由与同项目同文案去重；② 直接新建 + 启动执行会话与失败时 worktree 自动回滚；③ 一级子步骤更新；④ 非阻塞提问 + 答复自动转递并恢复 `running`；⑤ 执行汇报自动回告项目管理器 + `needsReview` / 绿点未读确认；⑥ `running` 状态禁止删除守卫；⑦ 外部 webhook 与 `inbox/` 文件扫描去重 + 坏文件容错；⑧ `reconcile` 僵死自动续跑及超 2 次上限转 `failed`）。
- [ ] **TDD 绿灯**：实现 `bridge.rs`（8 个回调）、`briefs.rs`、`resume.rs`、`orchestrator.rs`。
- [ ] 运行 `cargo test` 与 `cargo clippy --all-targets -- -D warnings` 确认全绿零警告。

## Task 3: Rust 7 工具面、10 HTTP 路由与双向 NDJSON-RPC 主程序

**Files:** `rust/src/tools.rs`, `rust/src/http.rs`, `rust/src/rpc.rs`, `rust/src/lib.rs`, `rust/src/main.rs`, `rust/tests/e2e_stdio.rs`

- [ ] **TDD 红灯**：编写 `tools.rs` 测试（7 工具 schema、按角色过滤、`task_dispatch`/`task_report` 权限校验）、`http.rs` 测试（10 条路由正常流 + 405 `Allow` + 413 体积上限 + 415 Content-Type + 400 非法 JSON/字段 + `Cache-Control: no-store`）、`rust/tests/e2e_stdio.rs` 真实子进程测试（拉起 `CARGO_BIN_EXE_dsh-task-manager-core`，走完 ping → tool.specs → http.handle → host_req 回调 → resume.event → EOF WAL checkpoint）。
- [ ] **TDD 绿灯**：实现 `tools.rs`、`http.rs`、精简 `rpc.rs` + `main.rs` + `lib.rs`。
- [ ] 运行 `cargo test --manifest-path rust/Cargo.toml`、`cargo clippy --all-targets -- -D warnings`、`cargo build --release --manifest-path rust/Cargo.toml` 全绿零警告。

## Task 4: 薄 TypeScript 宿主边界（可与 Task 3 收尾并行，待契约锁定后执行）

**Files:** `package.json`, `src/service.ts`, `src/core.ts`, `src/host-bridge.ts`, `src/tools.ts`, `src/tools-entry.ts`, `src/index.ts`, `tests/host.test.ts`, `tests/core-integration.test.ts`

- [ ] **TDD 红灯**：编写 `tests/host.test.ts`（8 回调正确映射到 Cordis 服务、10 路由透传与 512 KiB 体积截断、`tools-entry` 按 `config.role` 注册对应子集、`session/event` 的 `turn/start` & `turn/end` 转发 Rust、`appReady` 串行冷恢复及 writer-held/abort/dispose 守卫）与 `tests/core-integration.test.ts`（真实 Rust 二进制联调）。
- [ ] **TDD 绿灯**：重写精简 `host-bridge.ts`、`core.ts`、`tools.ts`、`tools-entry.ts`、`index.ts`，更新 `package.json`（补全 `dsh.client.inject` 7 个依赖服务、`build` 脚本同步编 TS + Rust）。
- [ ] 运行 `nub run typecheck` 与 `nub run test` 确认宿主侧全绿。

## Task 5: 统一前端客户端（侧边栏实时栏 + 单一主面板，可与 Task 4 并行）

**Files:** `src/client/model.ts`, `src/client/styles.ts`, `src/client/SidebarBar.tsx`, `src/client/sidebar-mount.tsx`, `src/client/TaskPanel.tsx`, `src/client/index.tsx`, `tests/client-model.test.ts`, `tests/client-ui.test.tsx`

- [ ] **TDD 红灯**：编写 `tests/client-model.test.ts`（侧边栏三组分类、子 agent 折叠进父会话、运行结束自动入列与 ✕ 持久化消掉、筛选/搜索/进度统计、安全 Markdown 解析防 XSS）与 `tests/client-ui.test.tsx`（SidebarBar 渲染/点击跳转/关闭消掉/侧栏折叠隐藏；TaskPanel 快速派发、新建弹窗 ESC/焦点恢复、子步骤显示、问答回复与采纳推荐、一键打开三类会话、Markdown 汇报、确认消绿点、执行中禁止删除提示）。
- [ ] **TDD 绿灯**：实现 6 个精简客户端文件（零硬编码色值、Dracula 变量对齐、`@container` 响应式无横向溢出、单主面板无 6 列看板与设置弹窗）。
- [ ] 运行 `nub run typecheck`、`nub run test`、`nub run build` 确认全绿零错。

## Task 6: Dev Profile 预设修复、旧任务清理与单插件替代接线（`:3081`）

**Files:** `~/.dsh-dev/profiles/web/cordis.patch.toml`, `~/.dsh-dev/profiles/web/package.json`, `dsh-extensions-dev/plugins/dsh-task-manager/README.md`

- [ ] 备份 `~/.dsh-dev/task-manager/` 旧库到 `~/.dsh/tmp/task-manager-dev-bak-20261205/` 并清空旧库（使新库干净起步）。
- [ ] 修改 `~/.dsh-dev/profiles/web/cordis.patch.toml`：
  - 修复 `preset-task-exec`：补齐与 `preset-all` 完整等价的全套工具 + 执行 persona + `dsh-task-manager/tools`（`role = "exec"`）；
  - `preset-all` 追加 `dsh-task-manager/tools`（`role = "general"`）；
  - 更新 `preset-task-console-global`（`role = "global"`）与 `preset-task-console-project`（`role = "project"`）的精简 persona；
  - 停用 `dsh-sidebar-taskbar`、`dsh-resume-sessions`、`dsh-super-agent`（并在 dev `package.json` `bundles` 中移出这三项，保留源码不动）。
- [ ] 在 `~/.dsh-dev/profiles/web` 执行 `nub install --prefer-offline` 并重启 `dsh-web-dev.service`。
- [ ] 检查 `journalctl --user -u dsh-web-dev` 确认 `dsh-task-manager-core` 零报错启动且无旧插件加载冲突。
- [ ] 更新 `dsh-extensions-dev/plugins/dsh-task-manager/README.md`。

## Task 7: 全量门禁、代码审查/极简优化与 `:3081` 真实端到端验收

- [ ] 跑全量编译与测试门禁：`cargo clippy --all-targets -- -D warnings`、`cargo test`、`nub run typecheck`、`nub run test`、`nub run build`（零错零警）。
- [ ] 执行阶段 8–11（`review-feature-code` 双轴审查 → `optimize-feature-code` ponytail 极简减重 → 复测复审）。
- [ ] 产出阶段 12 人工测试文档 `docs/manual-tests/task-manager-redesign.md`。
- [ ] 在活的 `:3081` 上执行**完整实机端到端验收**：
  - 认证 HTTP 全路由测试（含 405/415/400/UTF-8）；
  - 真实浏览器（`ego`）多视口检查（`1440×900`、`1280×620`、`667×375`）确认 0 重叠/裁切/溢出、侧边栏实时栏正常挂载与折叠隐藏；
  - **真实两层 AI 闭环实测**：在 `:3081` 发起一次真实派发 → 大管理器调 `task_dispatch` → 项目管理器调 `task_steps` + `task_start` → 执行会话（`task-exec`）真实执行文件读取/命令并调 `task_report` 结单 + 侧栏绿点出现并可点 ✕ 持久消掉；
  - 实测非阻塞提问与卡片答复转递、外部 `POST /trigger` 与本地 `inbox/` 文件自动触发、服务重启后中断续跑恢复。
- [ ] 如有任何实机发现的问题，按阶段 13–14 现场闭环修复并更新测试文档，最后交付用户复验（阶段 15 ⏸️）。
