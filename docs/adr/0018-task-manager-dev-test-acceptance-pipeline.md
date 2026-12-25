# ADR-0018: 任务台「开发 ↔ 测试 → 验收 → 人工验收」三会话闭环与人工测试文档

- 状态：已由 [ADR-0021](0021-unified-task-manager-v3-prefix-cache-and-skill-evo.md) 演进校准（2026-12-25；原三会话独立测试与多档阶梯方案已被 Schema v3 单开发子代理+四档批量验收与单档路由替代）
- 修订：[ADR-0017](0017-task-manager-unified-redesign.md)（从单执行会话直通下游升级为三阶段分离会话；恢复面向用户的人工测试文档，但内嵌验收圈面板而非旧版独立弹窗）
- 沿用：[ADR-0004](0004-dual-entry-host-service-and-tools-subpath.md)（双入口）、[ADR-0012](0012-non-blocking-questions.md)（非阻塞提问）、[ADR-0013](0013-questions-live-on-the-task-card.md)（问题留卡片）、[ADR-0017](0017-task-manager-unified-redesign.md)（薄 TS 边界 + 全 Rust 核心 + 零自动 `git merge`）

## 背景

ADR-0017 落地后，每张任务卡片仅绑定单个执行会话（`exec_session_id`），提交 `task_report(done)` 即放行下游任务并直接进入人工验收圈，缺少独立于开发的测试验证与面向用户路径的冒烟验收，导致缺陷流入下游与人工验收成本过高。

## 决策

> _Contradicts ADR-0017 (single execution session advancing directly to downstream & retiring test docs), revising it because developer self-reporting let defects slip downstream and human acceptance requires a clean, user-only Manual Acceptance Guide with apps pre-launched on the user's desktop._

1. **两层粒度与适用范围**：
   - **测试会话（1:1 绑定任务卡片）**：所有代码任务默认开启（项目管理器可在拆单时对纯文档/配置类任务标 `skipTest`）。开发会话报完成后卡片保持 `running`（子阶段 `phase: testing`），**不放行下游**，在同一工作目录/worktree 拉起（或唤醒复用）独立测试会话：先跑既有测试，再补写缺漏测试并复测；发现问题自动打回原开发会话修复，双会话循环往返直至零问题才置 `done` 并放行下游。
   - **验收会话（1:1 绑定验收圈）**：挂在开启人工验收的验收圈（`AcceptanceGate`）上。待该圈关联的全部目标通过测试后，拉起（或唤醒复用）独立验收会话；不跑单元测试，只按用户视角在隔离 agent 桌面逐模块做简单冒烟（有 GUI 点击交互、纯后端/CLI 做黑盒命令冒烟）。发现问题打回测试会话，**测试会话须先补写复现用例/定位测漏点，再带复现证据打回开发会话**，修完重走测试 → 验收。
2. **严格升档模型路由**：
   - 沿用 `ModelRoutingConfig.escalationLadder`，**开发会话初始选模封顶在阶梯倒数第二档**（阶梯不足 2 档时报错拒启），确保测试会话模型**严格高于开发会话一档**。
   - 验收会话默认与测试会话同档（路由配置新增可选字段 `acceptanceModel` 可独立覆写）。
   - 测试自动打回开发时，第 1 次先用原开发模型原地修复；连续被打回或人工验收打回时再原地沿阶梯升档（若开发升档追平测试，测试同步上移一档至阶梯顶）。
3. **人工测试文档与生产桌面静默预启动**：
   - 验收会话通过后，将需人工验收的程序/服务**静默启动到用户生产桌面后台（不抢焦点；已有 dev 服务如 `:3081` 仅确保运行，绝不擅动生产 `:3080`）**，并调用新增工具 `task_acceptance_submit` 提交结构化 **6 项必填**人工测试文档：`startup`（启动验收方式）、`runningServices`（已在桌面预启动的项）、`restartGuide`（意外关闭后的重启方法）、`userSteps`（纯用户视角的验收操作步骤，剔除编译/测试等 AI 内部动作）、`changedFiles`（改动文件清单）、`notDone`（未做项清单）。Rust 硬校验缺项拒收。
   - 人工测试文档持久化在 SQLite 并直接作为验收圈面板主区展示（原始开发/测试汇报折叠溯源），不往业务代码仓写临时 `.md` 污染工作区；验收通过后进入 `ready_for_human` 并通知项目管理器与侧边栏提醒（不再打扰开发会话）。
   - 人工验收打回直达开发会话（沿阶梯原地升档），修完后自动重走测试 → 验收 → 更新人工测试文档。
4. **最小增量契约与防线**：
   - **零新预设**：开发 / 测试 / 验收三类会话全部复用 `task-exec` 预设，由 Rust 核心按 `session_id` 硬分流权限与简报；工具面仅增 1 个（7 → 8：`task_report` 对测试会话增可选 `verdict: "pass" | "reject"`，新增 `task_acceptance_submit`）。
   - **交接上下文**：交接简报自动拼接任务需求 + 上游最新汇报 + `git diff --stat`/改动文件清单 + 过往打回记录；多未合并 worktree 验收圈严守零自动 `git merge`，验收会话落项目根逐 worktree 验证并显式标注未合并。
   - **熔断与兜底**：内环（开发↔测试）上限 3 轮、外环（验收打回）上限 2 轮，超限暂停并挂 `blocking` 问题；测试/验收 `turn/end` 忘调裁决工具时**绝不静默放行**，自动追问 1 次，仍未调则暂停挂 `blocking` 问题；面板提供人工逃生口（再跑 1 轮 / 跳过放行）。

## 备选方案

- 为测试/验收各建独立 `cordis.patch.toml` 预设：需双向同步 `~/.dsh` 与 `~/.dsh-dev` 且工具集合与 `task-exec` 完全相同，增加维护漂移，不采用。
- 每张任务卡独立走验收会话并各自产出测试文档：多卡并发时会同时拉起多个桌面程序并产生碎片文档，不采用。
- 将 `testing` / `accepting` 升格为顶层 `TaskRecord.status` 枚举：改动全链路状态筛选与侧边栏聚合逻辑，收益不及轻量 `phase` + `acceptanceState` 子状态，不采用。

## 后果

- 所有代码任务将至少经历「开发 + 更高一档模型测试」两会话，token 与等待时间上升，换取下游无脏代码与人工验收零测试杂音。
- 复用的 `task-exec` 预设不含宿主单实例 `cua-driver-native`，验收会话的界面冒烟依赖 `ego-browser`（网页）与 `agent-seat-probe` / `scoped-shot`（agent 桌面窗口）。
- 验收验证仍在 `dsh-extensions-dev` + `~/.dsh-dev`（`:3081`）完整跑通后再经用户确认切换生产 `:3080`。

## 2026-12-25 校准（统一任务管理器 Schema v3 现实）

随 `workflow-default` 彻底并入 `dsh-task-manager` Schema v3（详见 [ADR-0021](0021-unified-task-manager-v3-prefix-cache-and-skill-evo.md)），本 ADR 的四项实现口径校准如下：

1. **执行与验收闭环收敛**：不再为每张任务卡 1:1 另起独立测试会话；改为**每项目单主会话（Owner）+ 每卡单开发子代理（`dev-tk`）自带 0-Token 确定性自检门**（编译/类型检查/单测/lint 全部 `exit 0` 后置 `待AI验收`），再由每日 **07:00 / 11:00 / 14:00 / 19:00 四档批量 AI 验收板**并行派出新鲜验收子代理集中核验，通过后进入人工勾选验收单。
2. **单档模型路由**：废除「开发封顶倒数第二档 + 测试严格高一档」的多档 `escalationLadder`，管理器与开发/验收会话统一走单档 `auto-router/auto`。
3. **新版 `ManualAcceptanceGuide`（7 字段结构化）**：替代旧版 6 段纯文本字段（`startup` / `running_services` / `restart_guide` 仅保留可选反序列化以兼容旧记录，新文档不再写入），正式结构为：`launch`（一键启动命令列表）、`device_notes`（人工设备说明）、`features`（功能点清单：`name` / `howToTest` / `expected`）、`reading_list`（验收前置阅读清单：`title` / `location` / `focus`）、`pass_criteria`（逐条可核对通过标准）、`changed_files`（改动文件清单）、`not_done`（未做/遗留项）。
4. **废除旧 3 套专用预设与退役 dev 实例**：废除 `task-console-global`、`task-console-project`、`task-exec` 三套易漂移的 `task-console-*` / `task-exec` 预设，统一收口到标准预设 + `dsh-task-manager` 结合 DSH 薄接缝 `ToolRestriction.includeScoped` 按会话角色动态挂工具白名单；`dsh-extensions-dev` 与 `~/.dsh-dev`（`:3081`）已于 2026-12-13 退役。
