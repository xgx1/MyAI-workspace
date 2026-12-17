---
tags: [DSH, 任务台, 自动化编排, 调研, 改造方案]
status: 调研与设计（未改功能代码）
date: 2026-12-17
task: t-auto-survey
---

# 任务台停顿点盘点与自动化编排改造方案

> 范围：`dsh-extensions/plugins/dsh-task-manager`（Rust 调度层 `rust/src/`、TS 宿主 `src/`、React 任务台 GUI `src/client/`，`VERSION = "0.8.0"`）。
> 方法：逐文件读源码 + 取 live `~/.dsh/task-manager/task-manager.db` 数据快照 + 公开资料检索。
> 配套调研笔记：[orchestration-autonomy-practices](../research/2026-12-17-orchestration-autonomy-practices.md)。
> 本次**只做调研与设计**，未改任何功能代码。

## 1. 结论摘要

- 任务台里会让任务「停下来等用户」的点位共 **13 处**（S1–S13，见 §2）：**8 处强制停住等人**（S1–S8：1 处 agent 提问、1 处验收圈人工验收、4 处系统自动挂阻塞问题、2 处打满模型阶梯）；**3 处默认不自动走**（S9–S11：已完成待确认、草稿目标未定型、手动建单不自动开始）；**2 处提示词层面的「去问用户」**（S12–S13）。
- **最常把任务卡住的是三类**：
  1. `task_question` → `add_question` **无论 blocking 否都把任务置 `waiting`**（`rust/src/orchestrator.rs:1553`），用户不答复任务就不动；blocking 时还会阻塞下游（`rust/src/graph.rs:448-450`）。
  2. 硬验收圈的**人工验收点击**：`graph.rs:458-475 is_gate_satisfied` 要求每个关联目标都有 `Accepted` 决定，AI 验收通过后进 `ready-for-human` 等人点（`orchestrator.rs:3472`）。当前 80 个验收圈里 43 个硬门控。
  3. **未定型目标**（`goal.finalized=false`）：`graph.rs:533-535 is_goal_ready_to_run` 直接不调度；快照里 110 个目标有 48 个未定型，压着 87 张任务。
- 数据快照（2026-12-17T15:31:21，156 张任务 / 31 张编排图）：`queued 89 / running 57 / done 8 / paused 2`；8 张 done 全部 `acknowledged=false`（挂在「等待验收」）；当天 5 次真实提问全部被用户回答（等了 0.7–16.6 分钟，其中 1 次是点「采纳推荐」）。
- 系统**已有相当多的自愈**（60s reconcile 看门狗、3 次自动重试 + 模型阶梯升级、配额自动切换交接、验收会话自动拉起、中断会话续跑），缺的是**默认决策**：会重试，但不会替用户作答、不会替用户验收、不会替草稿定型。
- 改造方向：把「停下等用户」改成「**带默认值与时限的自动决策 + 可追溯记录 + 事后可覆盖**」；真正**不可逆**的操作单列为安全门，保留人工确认（fail-closed）。行业依据见 §4 与配套调研笔记（超时→默认/跳过、有界重试+指数退避+抖动、熔断半开试探、低置信才送人、高影响动作须批准、错误预算冻结）。
- 建议分四阶段落地（§9）：A 先做不改变安全语义的自动默认；B 做验收自动接受与熔断改「风险标记继续」；C 做退避/预算/异步待办/审计/GUI；D 做安全门与回归。

## 2. 盘点：所有停下等用户的环节

### 2.1 强制停下（不点不动）

| 编号 | 环节 | 触发代码位置 | 现状行为 | 卡住谁 | 用户入口 |
| --- | --- | --- | --- | --- | --- |
| S1 | agent 提问 `task_question` | `rust/src/tools.rs:222-240`；`orchestrator.rs:1525-1560 add_question`（`1553` 置 `Status::Waiting`；`1550-1556` 仅 blocking 写 `pause_reason`）；答复 `orchestrator.rs:1562-1690 answer_question`（`1603-1626` 恢复 Running/Queued） | 任务变 `waiting`（**非 blocking 也变**）；答复只能经 GUI/HTTP `POST /plugins/dsh-task-manager/answer`（`rust/src/http.rs:13-25`） | 本任务；blocking 时下游（`graph.rs:448-450`、`graph.rs:492 upstream_blocking_reason`） | `TaskPanel.tsx:950`（发送回复）、`952`（采纳推荐） |
| S2 | 验收圈人工验收 | `orchestrator.rs:3393 submit_acceptance` pass → `3472` 置 `AcceptanceState::ReadyForHuman`；`graph.rs:458-475 is_gate_satisfied`（硬门控要求 Accepted）；accept `orchestrator.rs:3867-3970`；reject `3972-4117` | 硬门控下游必须等每个目标被用户点「接受」；软门控只看目标 done（`graph.rs:470-471`） | 硬门控下游目标 | `ProjectGraphView.tsx:1027`（全部接受）、`1097`（逐目标接受）、`1138`（打回）；`AcceptancePanel` 展示人工测试文档 |
| S3 | 开发↔测试内环熔断 | `orchestrator.rs:1914-1940`（`test_round >= MAX_TEST_ROUNDS`，`models.rs:144` = 3）→ `Paused` + `TaskQuestion{blocking:true}` | 等用户点「继续再跑 1 轮」或「跳过测试直接放行」 | 本任务 + 下游 | `TaskPanel.tsx:874/877` → `update_status continue_test/skip_test`（`orchestrator.rs:2157/2192`） |
| S4 | 验收外环熔断 | `orchestrator.rs:3630-3647`（`MAX_ACCEPTANCE_ROUNDS`，`models.rs:145` = 2）→ `Paused` + blocking 问题 | 等用户点「重跑验收」或「跳过自动验收」 | 本目标 + 下游硬门控 | `ProjectGraphView.tsx:1046/1056` → `rerun_acceptance/skip_acceptance` |
| S5 | 测试会话未提交裁决 | `MAX_VERDICT_NUDGES`（`models.rs:146` = 1）次提醒后仍无 verdict：`orchestrator.rs:4978-4994` → `Paused` + blocking 问题「系统拒绝静默放行」 | 等用户开测试会话确认或点继续/跳过 | 本任务 + 下游 | 同 S3 |
| S6 | 验收会话未提交裁决 | `orchestrator.rs:5071-5085` → 给某关联任务 `questions.push(blocking)`（不置 Paused，但阻塞问题卡下游） | 等用户确认 | 目标下游 | `ProjectGraphView` 重跑/跳过 |
| S7 | 执行会话打满模型阶梯 | `orchestrator.rs:4565-4589`（`MAX_AUTO_RETRIES=3`，`models.rs:12`）→ `Status::Failed` + 报告「请人工检查后重试」 | 等用户点「重试」（`update_status retry`，`orchestrator.rs:2281-2294`） | 本任务 + 下游 | `TaskPanel.tsx:883` retry |
| S8 | 验收会话打满模型阶梯 | `orchestrator.rs:4658-4762`（`BlockAtTop`）→ gate `Blocked` + 任务 `Paused` + blocking 问题（`4745-4758`） | 等用户「重跑验收」/「跳过自动验收」 | 目标下游 | `ProjectGraphView` |

### 2.2 系统自动挂出的阻塞问题

- 出问题的位置共 5 处业务代码：`orchestrator.rs:1914-1940`（S3）、`3630-3647`（S4）、`4745-4758`（S8）、`4978-4994`（S5）、`5071-5085`（S6）；加用户/agent 主动的 `1525`（S1）。其余 `TaskQuestion {` 构造在测试/样例（`briefs.rs:465`、`graph.rs:776`、`orchestrator.rs:7568`）。
- 这些问题只能被「用户回答」或「用户在 GUI 点逃生按钮」清掉：`continue_test`/`skip_test` 会顺手把未答的 blocking 问题填成 `用户操作：…`（`orchestrator.rs:2164-2171`、`2201-2208`）；`answer_question` 是唯一其它入口。

### 2.3 默认不自动走的入口（不点就不动，但不算「问题」）

| 编号 | 环节 | 代码位置 | 现状 | 快照数据 |
| --- | --- | --- | --- | --- |
| S9 | 已完成待确认 `acknowledged=false` | `models.rs:232-234 is_awaiting_acceptance` = done && !acknowledged；完成路径都写 `acknowledged=false`（`orchestrator.rs:1903/2010/2033`），只有 accept/acknowledge/done 置 true（`3949`、`2123-2143`）；GUI「等待验收」`TaskPanel.tsx:796-797, 846-848` | 每张完成任务都显示「待你确认」 | 8 张 done 全部未确认 |
| S10 | 草稿目标未定型 | `GoalNode.finalized`（`models.rs:268-269`，默认 true）；`sync_graph_with_tasks`（`graph.rs:30`）给纯 `queued` 任务建的目标保持 `finalized=false`（`graph.rs:23-29` 注释）；`graph.rs:533-535 is_goal_ready_to_run` 要求 `finalized && !paused`；GUI 定型/开始目标 `ProjectGraphView.tsx:932-943` | 用户不点「定型/开始目标」就不调度 | 48/110 个目标未定型，其中 87 张任务（49 queued、29 running、7 done、2 paused） |
| S11 | 手动建单 `start_now=false` 不自动开始 | `orchestrator.rs:101`（CreateTaskInput.start_now）；`1199 create_task` 只在 `1286 start_now` 时启动；无 goal 的卡片进草稿自动目标 | 用户不点开始就不跑 | 89 张 queued 中 49 在未定型目标、约 35–39 等依赖、5 张就绪可调度（受 `MAX_CONCURRENT_PER_PROJECT=3`，`models.rs:13` 限制） |

### 2.4 提示词层面的「去问用户」

- **S12 大管理器简报**：`briefs.rs:33-36`「若无法从需求中确定目标项目，请直接向用户确认，不要猜测目录」——不在卡片、无 `waiting` 状态，用户不回就永远悬着。
- **S13 项目管理器 / 执行会话简报**：`briefs.rs:60-66` 第 5 条「仅当需求本身存在歧义或冲突时，调用 `task_question`（阻塞问题传 `blocking: true`）」；`briefs.rs:98-112` 第 2 条「遇需用户决策的问题调用 `task_question` 挂在卡片上；若问题导致当前及后续依赖无法继续，传 `blocking: true`」。
- `tools.rs:222-240` 工具描述写「向用户发起非阻塞提问并挂在任务卡片上，任务进入 waiting 状态」——**描述与实现矛盾**（实现无论如何都 waiting）。
- 本任务（`t-auto-survey`）的执行简报就是 `briefs.rs:98-112` 的产物——本任务自己也被要求「遇需用户决策的问题调用 `task_question`」，说明该提示词对每一步都在施加「遇事就问」的倾向。

### 2.5 人工动作入口总表（改造后应保留为「事后覆盖」）

- 任务动作 `update_status`（`orchestrator.rs:2111-2394`）：`acknowledge`、`done`、`continue_test`、`skip_test`、`pause`、`resume`、`fail`、`retry`、`rework`、`delete`。
- 编排图动作 `handle_graph_action`（`orchestrator.rs:3703` 起）：`request-refactor`（3710）、`finalize`/`unfinalize`/`pause`/`resume`/`start-goal`（3738）、`accept`（3867）、`reject`（3972）、`rerun_acceptance`（4118）、`skip_acceptance`（4180）。
- HTTP 路由 13 条（`rust/src/http.rs:13-25`）；GUI 按钮见 `TaskPanel.tsx:869-952`、`ProjectGraphView.tsx:932-1138`。
- 改造后这些能力**全部保留**，只是从「必经流程」降级为「事后覆盖/校正」。

### 2.6 现有自愈/自动化能力（改造要复用的地基）

- 60 秒 `reconcile` 看门狗：`src/index.ts:31 RECONCILE_INTERVAL_MS = 60_000`；`orchestrator.rs:4412 reconcile`。
- 会话错误重试：`ERROR_RETRY_COOLDOWN_MS = 15_000`（`orchestrator.rs:39`）、`MAX_AUTO_RETRIES = 3`（`models.rs:12`）、`resolve_next_model_after_error`（`880-914`）、`is_quota_error_text`（`852-863`）。
- 验收圈自动拉起验收会话：`maybe_start_gate_acceptance`（`3081-3123`）；`submit_acceptance` 的 pass 必须带完整 `manualGuide`（`3415-3446`）。
- 测试会话自动拉起/打回/升档（`orchestrator.rs:1941-2010` 及 `launch_or_wake_test_session_locked`）。
- 配额切换交接：本任务 `modelHistory`（2026-12-17：`agy-acp/claude-opus-5-5` → `auto-router/auto`，即本会话）就是这条自愈路径的实证；验收/测试也有 `switch_test_session_if_quota_locked`。
- 中断会话续跑：`rust/src/resume.rs` + `src/index.ts` 的 `session/event` 钩子与启动扫描。

## 3. 数据证据

**快照时间 2026-12-17T15:31:21**，库：`~/.dsh/task-manager/task-manager.db`（WAL，只读连接）；快照 JSON 存于 `~/.dsh/tmp/tautosur-research/db-snapshot.json`。

> 注意：这是**活库**，调查期间任务还在被并发创建/推进。15:0x 初查是 141 张任务、3 张 `waiting`（其中 1 张是 blocking 问题）；15:08–15:10 用户回复后开放问题归零；15:31 快照为 156 张任务；15:4x 复查已 11 张 done（全部未确认）。DB 只有当前任务表、无历史表，所以拿不出一周/一月的累计停顿统计，只有下面这一个截面。

### 3.1 任务状态

| 指标 | 值 |
| --- | --- |
| 任务总数 | 156 |
| queued | 89 |
| running | 57（phase: dev 43 / testing 8 / done 5） |
| done | 8（**8 张全部 `acknowledged=false`**） |
| paused | 2 |
| failed | 0 |

`paused` 的两张：`787f9624-…`（`pause_reason`：盘点成果已交付两轮，停止重复重试——agent 自己暂停）；`q-wx-names`（用户回复要求先修 agentdesk，人工暂停）。

### 3.2 问答（`task_question`）

| 任务 | blocking | 提问时间 | 回答时间 | 等待 | 回答来源 |
| --- | --- | --- | --- | --- | --- |
| `q-wx-names` | true | 14:27:52 | 14:33:28 | 5.6 分 | 用户自定义 |
| `feca127f…` | false | 14:52:13 | 15:08:52 | 16.6 分 | 用户自定义 |
| `t-sa-port` | true | 14:58:41 | 15:08:41 | 10.0 分 | 与推荐一致（点了「采纳推荐」） |
| `t-sa-secrets` | false | 14:59:22 | 15:08:24 | 9.0 分 | 用户自定义 |
| `c76d2533…` | false | 15:09:59 | 15:10:43 | 0.7 分 | 用户自定义 |

- 这 5 个问题是库里**全部**历史问题（5/5 都在 15 分钟–1 小时前问出并回答）。
- 初次快照（15:0x）时有 3 张任务因开放问题处于 `waiting`（其中 1 个 blocking：`t-sa-port`）；另一张 `q-wx-names` 是 `paused`（blocking 问题已答，用户要求先修 agentdesk）。用户在 15:08–15:10 一次性回了 4 个（「批处理式回答」）。
- 5 次里只有 1 次是直接采纳推荐；**4/5 用户写了自己的、更具体的指令**（例如 `t-sa-secrets` 的推荐是保守建议，用户答「敏感数据我们放到 ～/机密 其他引用和脱敏 大文件看看具体有什么 提交未跟踪的」）。说明「自动采默认」会有偏差，必须「记录并继续 + 可事后覆盖」。
- 其中 `q-wx-names` 的答复是「这证明 agentdesk 这套没有达到目的，我需要你进行修复和扩展」——用户借问题把任务改向，体现「问题」也是需求沟通渠道，自动默认后仍需保留「可改向」入口。

### 3.3 验收圈（gate）

| 指标 | 值 |
| --- | --- |
| 验收圈总数 | 80 |
| 硬门控 `blocking=true` | 43 |
| `skipAcceptance=true` | 6 |
| `acceptanceState=idle` | 77 |
| `acceptanceState=running` | 0 |
| `acceptanceState=rejected` | 1 |
| `acceptanceState=ready-for-human` | 2 |
| 已有 `decisions` | 1 |

`ready-for-human` 的 2 个：
- `/mnt/Storage/归档/min/资料` 的 `gate-final-hard`（**硬门控**，goals `goal-inventory`，已有 manualGuide）；
- `/mnt/Storage/归档/docs-moved-合并-20261129/boundless-immortal-path` 的 `gate-audit-soft`（软门控）。

即：当前正有 1 个硬门控停在等人点「接受」，它下游的目标（如 `goal-fix-verify` / 后续批次）会一直等。

### 3.4 目标与队列

| 指标 | 值 |
| --- | --- |
| 目标总数 | 110 |
| 未定型 `finalized=false` | 48 |
| 未定型目标里的任务 | 87（queued 49 / running 29 / done 7 / paused 2） |
| queued 的构成（15:4x 复查） | 未定型目标 49、等依赖 35–39、已就绪可调度 5 |

### 3.5 快照里没量到的（限制）

- 无历史归档表：问不出「一周进过多少次 waiting / 多少次 ready-for-human」。要统计需后续加审计表（见 §8）。
- 当前 running 57 张里，无法从 DB 直接区分「正在跑」与「卡在某个动作」：`phase` 只有 dev/testing/done。

## 4. 业界成熟做法（摘要，细节与原文摘录见配套调研笔记）

| 主题 | 成熟做法 | 出处 | 用到任务台 |
| --- | --- | --- | --- |
| 超时默认/跳过 | Azure DevOps 审批/检查超时后 stage 标 skipped；GitHub environments wait timer + required reviewers | Azure DevOps 文档；GitHub 文档 | 问题/验收 gate 超时按默认执行，记录 `timeout-default` |
| 有界重试 + 指数退避 + 抖动 | Temporal 默认 1s、系数 2.0、最大间隔 100×；AWS Step Functions 默认 MaxAttempts 3、BackoffRate 2.0、JitterStrategy；AWS 博客 full jitter；K8s backoffLimit + activeDeadlineSeconds；Argo 条件重试 | Temporal、AWS、K8s、Argo 文档 | reconcile 重试改指数退避+抖动；可重试/不可重试分类；总预算 deadline |
| 熔断与半开试探 | Fowler CircuitBreaker：closed→open→half-open 试一次 | Fowler bliki | 内环/外环熔断改成半开试探 → 风险标记放行，不再 Paused 等人 |
| 低置信才送人 | Amazon A2I 低置信度/随机抽样送人工；learning-to-defer（arXiv 2006.01862） | AWS A2I 文档；arXiv | 仅安全门/不可逆才 blocking；其余自动默认 |
| 可恢复的等待 | LangGraph `interrupt()` / `Command(resume=...)`；Temporal Signals；Step Functions callback + heartbeat timeout | LangGraph、Temporal、AWS 文档 | 问题=可恢复中间态，缺省由系统补答；超时计时器 |
| 高影响动作须人工批准 | OWASP LLM06:2025 mitigation #6「Require user approval」 | OWASP GenAI | 安全门清单（§5.7） |
| 错误预算冻结 | Google SRE workbook error budget policy：超预算 halt changes，升级 | SRE workbook | 重试/自动接受预算；超限冻结自动推进并通知 |
| 逐级升级 | PagerDuty escalation policy：有序 levels 逐级通知直到 acknowledge | PagerDuty 文档 | 保留模型阶梯升级；到顶转异步待办（needsAttention） |
| 稳定窗口后自动合并 | Renovate automerge + minimumReleaseAge | Renovate 文档 | 自动接受后的打回窗口 |

## 5. 改造方案：逐处怎么改

### 5.0 总原则与「自主等级」

- 新增按项目可配的 `autonomyLevel`（默认 **L2**）：
  - `L0 strict`：现状（全部停下等用户，兼容回退）。
  - `L1 default-on-timeout`：所有问题/验收都给默认值，但只在超时（grace）后才自动执行。
  - `L2 auto-default`（默认）：有推荐/默认的问题立刻按默认答复并继续；验收 AI 通过即自动接受（保留复议窗口）；熔断转风险标记继续；**安全门除外**。
  - `L3 full-auto`：同 L2，但不设复议窗口（立即生效）。
- 每次自动决策落审计：`{ at, actor: auto-recommendation | auto-safe-default | auto-timeout | auto-accept | auto-escalate, subject: questionId/gateId/goalId, choice, reason }`。GUI 标「自动决策（可复议）」。
- **无把握分支的默认优先级**：① 问题带 `recommendation` 或 `defaultAnswer` → 用它；② 没有 → 取**最保守可逆**的默认（只读盘点、不改代码、不删东西、不对外发送、产出方案/报告、留待人工）；③ 仍拿不准（缺凭据/设备/外部系统）→ 不是停整个任务，而是标 `needsAttention` 并**跳过该子项继续其余部分**（record & continue）；④ 默认必须写进报告 `assumptions[]`。
- **超时降级**：所有自动等待带 `deadline`；到点按默认执行，`source=timeout-default`，并通知用户/项目管理器，不静默。
- **记录并继续**：自动答案与用户后续答案都保留（后答覆盖并重新唤醒会话补做）；审计不可删。

### 5.1 S1 / S12 问答自动化

| 现状 | 改法 | 默认规则 |
| --- | --- | --- |
| `add_question`（`orchestrator.rs:1525-1560`）无条件 `status=Waiting`（`1553`） | 只有 `blocking && safety` 才置 `Waiting`+`pause_reason`；非 blocking 保持 `Running`，只用 `questions` 开放项表达（`models.rs:220-226 has_open_questions` / `has_open_blocking_questions` 已支持） | 非 blocking 不再停任务 |
| `QuestionAnswer` 只有 `text/at`（`models.rs:112-117`） | 加 `source: user \| recommendation \| default \| timeout-default` | 自动来源必填 |
| `answer_question`（`1562`）只能被 GUI/HTTP 调 | 新增内部 `auto_answer_question(taskId, qid, answer, source)` 复用同一路径（清 blocking、恢复状态、投递 `question_answer_brief`） | 复用现有恢复逻辑 |
| `blocking` 无安全类别 | `TaskQuestion` 加 `safety: Option<String>`（见 §5.7）；`blocking=true` 且 `safety` 有值 → 永不超时；`blocking=true` 无 `safety` → 走超时默认 | 只有安全门能永久停 |
| 没有任何超时（`rg timeout` 全仓只有进程/启动超时，无问题超时） | reconcile 里扫描过期开放问题（或 tokio 定时）：超过 `questionGraceMs`（默认 600000）按默认答复 | 超时降级并通知 |
| `briefs.rs:33-36` 大管理器「向用户确认，不要猜测目录」 | 改为「按工作区列表路径/标题匹配选最可能项目；拿不准选最近活跃工作区并标注假设；只有新仓库/外部系统才回问」 | 默认选最可能项 + 标注 |
| `briefs.rs:60-66` 第 5 条、`briefs.rs:98-112` 第 2 条让 agent「遇事就 task_question」 | 改为「先按最保守默认推进并记录假设；仅安全门/不可逆动作调用 `task_question(blocking:true, safety:…)`」 | 从源头少提问 |
| `tools.rs:222-240` 描述与实现矛盾 | 描述改为「非阻塞问题不改变任务状态；blocking 仅用于安全门」；schema 加 `safety`、`defaultAnswer`、`options[].isDefault` | 文档与代码一致 |

### 5.2 S2 验收圈自动化

- `submit_acceptance` pass（`orchestrator.rs:3472`）仍置 `ReadyForHuman`，但默认**自动接受**：写 `decisions[goal]=Accepted{note:'auto-accept: AI 验收通过 + manualGuide 完整', source:'auto'}`，关联任务 `acknowledged=true`，立即 `schedule_ready_tasks` 放行下游（复用 `accept` 动作 `3867-3970` 的后半段逻辑）。
- `manual_guide` 仍生成、仍在验收面板展示（只是不再是「必须人点」的门槛）；`hard/soft` 区分保留（`graph.rs:458-475` 逻辑不变，只是 decisions 由系统写）。
- **复议窗口**：`acceptanceReviewWindowMs`（默认 30 分钟或直到下游开始）。窗口内用户可 `reject`（走 `3972-4117` 现有路径）覆盖自动接受；记录原自动决策被覆写。
- **安全门例外**：若被验目标的改动触及安全敏感面（凭据、生产配置、数据删除、对外发布）→ gate 保持 `ReadyForHuman` 等人（`needsAttention` + 通知），不自动接受。
- `skip_acceptance`（`4180` 起，`4197` 置 ReadyForHuman）含义改成「跳过自动验收直接自动接受」；建议新 gate 默认 `autoAccept=true`。

### 5.3 S3–S6 熔断与未裁决（改为「风险标记继续」）

- **S3 内环熔断**（`orchestrator.rs:1914-1940`）：到 `MAX_TEST_ROUNDS` 不再 `Paused`/挂问题；默认 = 升一档模型做最后一轮（半开试探），仍打回 → 任务置 `Done` + `riskNotes`（未收敛测试意见）+ `needsAttention=true`，下游与验收继续（验收会话会再兜一层）。
- **S4 外环熔断**（`3630-3647`）：到 `MAX_ACCEPTANCE_ROUNDS` 不再 `Paused`/挂问题；gate 自动写 `Accepted` + `riskNotes`（保留的验收意见）+ `needsAttention=true`，下游放行；可事后打回。
- **S5 未裁决**（`4978-4994`）：先重试（新开测试会话/升档，最多 `MAX_AUTO_RETRIES`）；仍无 verdict → 默认「未裁决按风险标记继续」：`needsAttention` + report 记 `inconclusive`，不再 Paused。
- **S6 验收未裁决**（`5071-5085`）：同上（新开验收会话重试 → 仍无则 `riskNotes` 自动接受 + needsAttention）。
- 全部保留 `needsAttention` 异步待办：新增 GUI 筛选 tab「需关注」+ 现有 `report_notification_brief` 通知项目管理器；**不阻塞 DAG**。

### 5.4 S7 / S8 打满模型阶梯

- **S7 执行会话**（`4565-4589`）：`Failed` 前先做「阶梯顶重试 + 指数退避（带 jitter）+ `nextRetryAt` 队列」；配额错误（`is_quota_error_text` 852）**不烧阶梯**，安排到冷却/重置后再试；阶梯耗尽 → `needsAttention` 异步待办（不再要求用户点「重试」才动）。
- **S8 验收会话**（`4658-4762`）：`BlockAtTop` 不再挂阻塞问题；默认降级为「跳过自动验收、自动接受 + 风险标记」，下游继续；`needsAttention` 通知。

### 5.5 S9–S11 收尾自动化

- **S9 自动确认**：`done` 时（测试 pass 或 skipTest）自动 `acknowledged=true`；只有显式 `needsReview=true` 才显示「待你确认」。
- **S10 自动定型**：`sync_graph_with_tasks`（`graph.rs:30`）不再让「纯 queued 任务」的目标保持 unfinalized（或定时 `goalAutoFinalizeMs` 自动定型）；`task_refactor` 的 `autoStart` 默认开；用户仍可 `unfinalize` 回草稿。
- **S11 手动建单**：`create_task` 的 `start_now` 默认改 true（保留 `draft: true` 不启动）。

### 5.6 人工动作保留为事后覆盖

- 全部 `update_status` / `handle_graph_action` 动作原样保留（§2.5）；改的是「不再由它们推进流程」，而是「用户可随时插进来改主意」。
- GUI：自动决策旁给「覆盖」入口（回答/打回/重跑/恢复草稿）。

### 5.7 安全门例外（不可逆操作，保留人工确认，单列）

**清单（默认全 fail-closed）**

| 类别 | 例子（任务台语境） |
| --- | --- |
| git 历史/远端 | `git merge` 到保护分支、`git push --force`、改写历史、删分支/worktree（`update_status delete` `2371-2394` 会 `remove_worktree`） |
| 数据删除 | 删任务/验收圈/目标、删文件或数据库、覆盖归档、清备份 |
| 凭据与隐私 | 读/移动明文凭据、`~/.dsh/.credentials.yaml`、token、私钥 |
| 生产环境 | 重启/停生产服务、改 `~/.dsh` 生产 composition 或 systemd unit（既有白名单约定照旧） |
| 对外 | 发邮件/IM/评论、发布网页/包、开 PR/issue 对外 |
| 金钱与合同 | 下单、支付、订阅变更 |
| 系统级 | 重启 `niri.service`、卸载软件、改系统网络/代理、root 操作 |

**判定**：调用方显式声明（`task_question(safety: 'irreversible'|'external'|...)`）；引擎**默认 deny**（没声明也按不安全处理）；路径/关键词规则只做补充（防 agent 忘标）。

**行为**：`blocking=true` 且**无超时默认**；不自动答复、不自动继续；只卡该任务/该目标，不把不相关任务挂起来；`needsAttention` 标红；批准后记 `{approvedBy:'user', approvedAt, text}`。

**审计**：所有安全门批准 + 自动决策进审计表（who / when / why / what changed），可导出。

## 6. 无把握分支的默认规则（汇总）

1. 有推荐 → 用推荐（`recommendation` / `defaultAnswer`）。
2. 无推荐 → agent 必须给 `options[]` 与 `defaultIndex`；不给则引擎插入「最保守默认」：只读/不改/不删/延后 + 记假设。
3. 仍无解 → 不阻塞：拆 `needsAttention` 子项，跳过该项继续其余部分（部分交付优于全停）。
4. 超时 → 按默认执行，`source=timeout-default`，通知用户。
5. 一律记录：`assumptions[]` 进报告，自动决策进审计表；用户可事后覆盖（追加答案 + 重新唤醒会话补做）。
6. 安全门 → fail-closed：默认不做，等人。

## 7. 失败自动重试 / 升级 / 跳过 策略（汇总）

- **分类**：网络/5xx/限流/超时 → 重试 + 指数退避 + full jitter（基数 15s、系数 2、上限 10 分钟、`MAX_AUTO_RETRIES=3` 同层后升档）；输入无效/越权/安全门拒绝/明确结论 → 不重试，直接默认或升级。
- **配额错误**（`is_quota_error_text` 852）→ 不消耗阶梯，安排到冷却/重置后再试；无可用模型时 park 成 `needsAttention`。
- **升级**：`escalation_ladder` 已实现（`880-914`）保留；到顶 → `needsAttention` 队列，不再永久 Paused。
- **熔断**：按项目/任务设重试预算（类比 error budget）；预算耗尽冻结自动重试、转人工待办（SRE：冻结「发布」而不是无限重试）。
- **跳过**：只跳软性步骤（软门控、非阻塞问题、可延期子项）；硬门控/安全门不跳；测试打不过 → 风险标记 + 人工复核队列，而不是无限重试。

## 8. 影响范围

**Rust 核心（`dsh-extensions/plugins/dsh-task-manager/rust/src/`）**

| 文件 | 改动 |
| --- | --- |
| `models.rs` | `QuestionAnswer` 加 `source`；`TaskQuestion` 加 `safety`/`defaultAnswer`/`options`；`TaskRecord` 加 `needsAttention`/`riskNotes`/`assumptions`/`nextRetryAt`；`AcceptanceGate` 加 `autoAccept`/`decisionSource`/`reviewWindowUntil`；新增 `AutonomyConfig`（routing 或 meta） |
| `orchestrator.rs` | `add_question`/`answer_question`（1525/1562）；`submit_acceptance`（3393，3472 附近）；`accept`（3867）/`reject`（3972）；`rerun_acceptance`（4118）/`skip_acceptance`（4180）；熔断点 1914/3630/4978/5071/4658/4565；`reconcile`（4412）加超时/退避；`update_status` 审计；`create_task` start_now 默认 |
| `graph.rs` | `is_goal_ready_to_run`（533）定型默认；`goal_own_issue`（429-450）blocking 语义；`is_gate_satisfied`（458）保持 |
| `briefs.rs` | 第 35、60-66、98-112 行文案改写；新增自动决策/默认说明 |
| `tools.rs` | `task_question` schema/描述（222-240）：加 `safety`、`defaultAnswer` |
| `http.rs` | 路由不变；`/routing` 或新 `/config` 暴露 `autonomyLevel` 等 |
| `store.rs` | 新增审计表（schema v3：`decisions(id, at, actor, subject, choice, reason)`）；Task/Graph 的 body 是 JSON，加字段不需迁移 |

**TS / GUI（`src/`、`src/client/`）**

- `src/client/model.ts`：i18n（`filterWaiting`、`needsReview` 等）+ 新增「需关注」tab。
- `src/client/TaskPanel.tsx`：问题卡显示自动答案 + 「覆盖」按钮；`acknowledged` 自动后 UI 文案。
- `src/client/ProjectGraphView.tsx` / `AcceptancePanel.tsx`：自动接受徽标、复议窗口倒计时、安全门提示。

**配置键（`config` / routing）**：`autonomyLevel`、`questionGraceMs`、`acceptanceReviewWindowMs`、`goalAutoFinalizeMs`、`retryBackoff{baseMs,factor,maxMs,jitter}`、`safetyGate{categories,allowlist}`。

**测试**：Rust 单测（新增约 15–20 条）+ `cargo test`、`cargo clippy --all-targets -- -D warnings`；TS `vitest`、`tsc --noEmit`。

## 9. 实施拆分（四阶段，每阶段单独提交/PR，不合 main）

### 阶段 A（不改变安全语义的自动默认）

- A1 `add_question` 非 blocking 不改 status；blocking 只对安全门生效。
- A2 `QuestionAnswer.source` + `auto_answer_question` + 超时扫描（reconcile 或 tokio timer）+ 默认优先级。
- A3 `briefs.rs` 文案 + `tools.rs` 描述。
- A4 自动 `acknowledged` / 自动定型 / `start_now` 默认 true。
- 验收：新增 Rust 单测；`cargo test` 全绿；`autonomyLevel=L0` 可回退。

### 阶段 B（验收与熔断）

- B1 验收自动接受 + 复议窗口 + 安全敏感面例外。
- B2 内环/外环熔断 → 风险标记继续（`riskNotes` + `needsAttention`）。
- B3 未裁决重试后默认继续。
- 验收：gate 全流程单测（pass→auto accept→下游 start；窗口内 reject 覆写）。

### 阶段 C（退避、预算、队列、审计、配置与 GUI）

- C1 指数退避 + full jitter + 配额感知 + 重试预算。
- C2 `needsAttention` 队列 + GUI「需关注」tab + 项目管理器通知。
- C3 审计表 + 自动决策展示 + 覆盖按钮。
- C4 `autonomyLevel` 配置与文档。

### 阶段 D（安全门落地与回归）

- D1 `safety` 字段 + 引擎默认 deny + 规则补充。
- D2 安全门审批 UI（不复用普通答复）。
- D3 回归测试、e2e、ADR-0020 与功能文档更新。
- 每阶段完成跑 `cargo test`、`cargo clippy -- -D warnings`、`tsc --noEmit`、`vitest run`。

## 10. 风险与取舍（预演失败）

- **自动接受掩盖缺陷** → AI 验收会话仍照跑（`maybe_start_gate_acceptance`），`riskNotes` 保留，复议窗口可打回，`needsAttention` 审计可回溯。
- **超时默认选错** → 默认取最保守可逆项、写 `assumptions[]`、可事后覆盖；`L1` 档只在超时后才自动。
- **无限重试/死循环** → 预算 + 熔断 + 退避上限（`activeDeadlineSeconds` 式总 deadline）。
- **提示词改后 agent 仍问** → 三处同改（工具描述/简报/引擎），引擎对「blocking 但非安全门」的问题直接拒绝并回 `defaultAnswer` 提示让 agent 自答。
- **用户仍想手动把关** → `autonomyLevel` 可回 L0/L1；所有 GUI 人工动作保留。
- **不可逆动作被自动化** → 安全门清单显式声明 + 引擎默认 deny，永不自动。

## 11. 参考来源（2026-12-17 全部 HTTP 200 核验）

1. Azure DevOps – Pipeline deployment approvals：<https://learn.microsoft.com/en-us/azure/devops/pipelines/process/approvals?view=azure-devops>
2. GitHub Actions – Deployments and environments：<https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments>
3. Temporal – Retry policies：<https://docs.temporal.io/encyclopedia/retry-policies>
4. Temporal – Workflow message passing：<https://docs.temporal.io/encyclopedia/workflow-message-passing>
5. Temporal – Detecting Activity failures：<https://docs.temporal.io/encyclopedia/detecting-activity-failures>
6. AWS Step Functions – Handling errors：<https://docs.aws.amazon.com/step-functions/latest/dg/concepts-error-handling.html>
7. AWS Step Functions – Service integration patterns：<https://docs.aws.amazon.com/step-functions/latest/dg/connect-to-resource.html>
8. AWS Architecture Blog – Exponential Backoff And Jitter：<https://aws.amazon.com/blogs/architecture/exponential-backoff-and-jitter/>
9. Kubernetes – Jobs：<https://kubernetes.io/docs/concepts/workloads/controllers/job/>
10. Argo Workflows – Retries：<https://argo-workflows.readthedocs.io/en/latest/retries/>
11. Martin Fowler – CircuitBreaker：<https://martinfowler.com/bliki/CircuitBreaker.html>
12. microservices.io – Pattern: Saga：<https://microservices.io/patterns/data/saga.html>
13. Amazon SageMaker AI – Amazon Augmented AI human review：<https://docs.aws.amazon.com/sagemaker/latest/dg/a2i-use-augmented-ai-a2i-human-review-loops.html>
14. arXiv:2006.01862 – Consistent Estimators for Learning to Defer to an Expert：<https://arxiv.org/abs/2006.01862>
15. LangGraph – Interrupts：<https://docs.langchain.com/oss/python/langgraph/interrupts>
16. Anthropic – Building effective agents：<https://www.anthropic.com/engineering/building-effective-agents>
17. Microsoft Learn – AI Agent Orchestration Patterns：<https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/ai-agent-design-patterns>
18. OWASP – LLM06:2025 Excessive Agency：<https://genai.owasp.org/llmrisk/llm062025-excessive-agency/>
19. Google SRE Workbook – Error Budget Policy：<https://sre.google/workbook/error-budget-policy/>
20. Google SRE Book – Managing incidents：<https://sre.google/sre-book/managing-incidents/>
21. PagerDuty – Escalation Policy Basics：<https://support.pagerduty.com/docs/escalation-policies>
22. Renovate – Configuration Options：<https://docs.renovatebot.com/configuration-options/>

## 附录：数据快照摘录（2026-12-17T15:31:21，只读）

```json
{
  "takenAt": "2026-12-17T15:31:21",
  "dbPath": "~/.dsh/task-manager/task-manager.db",
  "taskCount": 156,
  "statusCounts": {"done": 8, "running": 57, "queued": 89, "paused": 2},
  "phaseCounts": {"dev": 43, "testing": 8, "done": 5},
  "tasksWithOpenQuestion": 0,
  "questions": "5 条全部已回答（见 §3.2）",
  "doneUnacked": 8,
  "graphs": 31,
  "goals": 110,
  "goalsUnfinalized": 48,
  "gates": 80,
  "gatesHard": 43,
  "gateAcceptanceStates": {"idle": 77, "rejected": 1, "ready-for-human": 2},
  "gatesSkippedAcceptance": 6,
  "gateDecisions": 1,
  "gatesReadyForHuman": [
    {"project": "/mnt/Storage/归档/min/资料", "id": "gate-final-hard", "blocking": true},
    {"project": "/mnt/Storage/归档/docs-moved-合并-20261129/boundless-immortal-path", "id": "gate-audit-soft", "blocking": false}
  ]
}
```

完整快照文件：`~/.dsh/tmp/tautosur-research/db-snapshot.json`（未入库）。
