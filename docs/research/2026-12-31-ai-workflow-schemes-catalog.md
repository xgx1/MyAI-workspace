# AI 自动化工作流方案分类总览

> 2026-12-31 调研，面向「尽可能全自动、想法/审核/验收由人拍板」的工作流选型。
> 用途：用户按编号点单，再逐个写简报。外部方案来自 web_search 核实（个别项已标未核实），E 类为本机现状。

## A. 平台内建（托管在代码托管平台的 AI 自动化）

| # | 方案 | 一句话 | 人类卡点 | 可借鉴 |
|---|---|---|---|---|
| A1 | GitHub Agentic Workflows (gh-aw) | Markdown 写工作流，编译成 Actions，Agent 只读跑、safe-outputs 白名单写入 | safe-outputs 白名单 + PR review | 执行与写入分离、默认只读、完整性过滤 |
| A2 | GitHub Copilot cloud agent | issue 指派 → 云端沙箱跑测试 lint → 草稿 PR | 草稿 PR 必须人类 approve | issue 指派即入口、PR 评论纠正 |
| A3 | Claude Code GitHub Actions | @claude 触发，issue 转 PR | 事件白名单 + 人类合并 | tracking comment 进度、云凭据不落地 |
| A4 | OpenAI Codex cloud | @codex 派活到隔离沙箱出 PR | 合并前人类 review | 任务级沙箱并行、PR 内 @ 复审 |
| A5 | GitLab Duo Agent Platform / Agentic Flows | 多步交付 Flow，关键节点暂停等审批 | 合入/部署前审批；工具三档授权 | 审批节点可编排、工具治理三档 |
| A6 | Cursor Bugbot / cloud agents | PR 审查 + 云 VM 跑测试出 PR | 人类合并 | 远程副本里真跑测试而非读 diff |
| A7 | CodeRabbit 等 PR 审查机器人 | 自动审查给建议 | 人类采纳/合并 | 按量计费与额度核算 |
| A8 | Sweep（已停维护） | issue→PR 的早期形态 | — | 仅作历史参考 |

## B. 编排框架 / 工作流引擎（human-in-the-loop 原语）

| # | 方案 | 一句话 | 人类卡点机制 | 可借鉴 |
|---|---|---|---|---|
| B1 | LangGraph | 有状态图运行时 | `interrupt()` + checkpointer + 时间旅行重放 | 任意步挂起、状态落盘可续跑 |
| B2 | Temporal | 持久工作流引擎 | Signal / waitForCondition + 超时升级 | 崩溃恢复、审批超时兜底 |
| B3 | CrewAI Flows | 角色团队 + 事件流 | `@human_feedback(emit=[...])`，LLM 把自由反馈折叠成枚举 | 反馈→枚举分支 |
| B4 | OpenAI Agents SDK | 代码优先轻量 SDK | `needs_approval` 工具 + `RunResult.interruptions` / `RunState` 可序列化 | 无状态交接：待批清单交外部 UI 再带结果重入 |
| B5 | Pydantic AI | 类型安全 Agent 框架 | `requires_approval=True` → `DeferredToolRequests` | 无状态 deferred，不阻塞进程 |
| B6 | Google ADK | 多智能体框架（Py/Java/Go） | ToolConfirmation / LongRunningFunctionTool；2.0 任意节点可暂停持久等待 | 长审批单独原语 |
| B7 | Dify | 可视化 LLM 工作流 | v1.13 Human Input 节点：自定义表单/按钮、超时、改派 | 审批表单化 + 超时改派 |
| B8 | n8n | 低代码自动化 + AI 节点 | 工具级 human review（Slack 批准/改/拒 + 超时） | 卡点放在副作用工具上 |
| B9 | LlamaIndex Workflows | 事件驱动 | InputRequiredEvent / HumanResponseEvent | 退出事件循环稍后恢复 |
| B10 | Mastra | TS Agent/工作流 | `suspend({reason})` → `resume(resumeData)` + schema 校验 | 恢复数据带校验 |
| B11 | Inngest AgentKit | 事件驱动持久函数 | `step.waitForEvent` + 超时 | 每个审批门三种结局（批/拒/超时）都处理 |
| B12 | AWS Step Functions + Bedrock AgentCore | 云原生编排 | wait-for-callback task token + 超时/心跳 | 回调式恢复、超时升级 |
| B13 | AutoGen / AG2 | 对话式多智能体 | `human_input_mode` + 最大自动回复数 | 轮次上限 |
| B14 | Dagger | 容器化流水线 + LLM | 原生审批节点未核实 | 容器隔离跑 Agent |

## C. 本地 CLI / IDE 编码代理的无人值守模式

| # | 方案 | 一句话 | 审批卡点 | 可借鉴 |
|---|---|---|---|---|
| C1 | Claude Code | `-p` 无头 + hooks + `/loop` 定时 | 权限模式；`PreToolUse` 返回 allow/deny/ask/defer，**deny 不可绕过**；无交互端时默认拒 | 底线与放开模式正交；无头默认拒绝 |
| C2 | OpenAI Codex CLI | `codex exec` 非交互 | `approval_policy` 与 `sandbox_mode` 两维独立；`.git`/`.codex` 只读 | 沙箱管边界、审批管跨边界；保护代理自身配置 |
| C3 | Gemini CLI | `-p` 非交互 + hooks | `--approval-mode default/auto_edit/yolo/plan`；hook 可把 allow 升级为 ask | plan 只读档当无人值守默认 |
| C4 | Aider | `-m` 一次性 + lint/test 自动修复 + auto-commit | `--yes-always` / `--dry-run` / 一次 commit 为审批单元 | 测试回路 + commit 即人工审阅单位 |
| C5 | OpenHands | headless + Docker 沙箱 | `--always-approve`，容器即信任边界（CLI 已标 legacy） | 沙箱即审批边界 |
| C6 | SWE-agent / mini-swe-agent | 评测回路 | confirm/yolo/human + action 白名单 | 失败→通过测试集直接定义完成条件 |
| C7 | Cline / Roo Code / Kilo Code | IDE 内自主循环 + 自动批准矩阵 | 逐动作开关 + **最大自动批准请求数**熔断 + 企业全局锁 | 成本熔断、权限矩阵、管理员锁 |
| C8 | Goose | recipe 参数化 + 定时 | `GOOSE_MODE`（auto/approve/smart_approve，无头需 auto） | recipe 即可复用自动化包（调度器不可靠） |
| C9 | Amp | `-x` 非交互 | 仅 `--dangerously-allow-all`，隔离外包给沙箱 | 极简 + 外部沙箱假设 |

## D. 方法论 / 回路模式（工具无关）

| # | 模式 | 解决什么 | 人类介入 | 坑 |
|---|---|---|---|---|
| D1 | Plan-and-Execute | 长任务跑偏 | 批准计划 | 计划过期不自纠 |
| D2 | ReAct | 推理与工具脱节 | 事后看轨迹 | 无收敛条件会空转 |
| D3 | Reflexion | 同一错反复犯 | 看反思日志 | 反思需外部信号 |
| D4 | Self-Refine | 一次产出不够好 | 抽检终稿 | 自评同质化，不能替代外部验证 |
| D5 | Evaluator-optimizer（Critic 双模型） | 自评失真 | 定验收标准 | 评审要有可执行判据 |
| D6 | LLM-as-judge / eval-driven | 改完不知好坏 | 定指标通过线、审基准 | 基准过拟合，需人抽样校准 |
| D7 | Spec-driven（Kiro / spec-kit / Tessl） | 需求含糊返工 | 批准规格与任务清单 | 规格错则全错 |
| D8 | TDD 式 agent 回路 | 缺客观验收信号 | 审测试 | agent 会改测试迁就实现 |
| D9 | 多智能体评审 / debate | 单点盲区 | 看分歧点 | 成本翻倍、易趋同 |
| D10 | HITL 三档审批 | 自主度与风险平衡 | approve-before-act / approve-after-draft / exception-only | 按不可逆性分档，不一刀切 |
| D11 | Checkpoint 与回滚 | 跑错无法撤 | 关键点 interrupt 或改状态 | 真实副作用不可回滚 |
| D12 | Guardrails | 越界与危险输出 | 定规则表 | 规则静默失效需拦截日志 |
| D13 | Ralph Wiggum loop | agent 提前自我满意 | 写完 prompt 与验收脚本后离场 | 必须有可判定完成条件与预算上限 |
| D14 | Autonomous research（AI Scientist / OpenHands 长任务） | 整段任务无人值守 | 选题立项 + 终点验收 | 评审不及同行评审 |

## E. 本机现状（DSH / MyAI，对照基线）

| # | 能力 | 落点 | 覆盖链条 | 缺口 |
|---|---|---|---|---|
| E1 | 统一任务台 Schema v3 | `dsh-extensions/plugins/dsh-task-manager` | REQ/GOAL/TASK → 派发 → 自检 → AI验收 → 人工勾选 → 一键合入 | 人工勾选是硬门控（fail-closed）；13 个停人等点未自动决策 |
| E2 | Agent Teams 共享任务板 | `team_task_*` + `writeScopes`/`blockedBy`/CAS | 并行子代理协作 | 子代理间无消息通道 |
| E3 | dsh-workflow 引擎 | `plugins/dsh-workflow` | 规划→派发→测试→双审→人复测放行 | 需管理员 checks；不外网 |
| E4 | 双时段三态 + systemd timers | 任务台四档 07/11/14/19 AI 验收、夜间技能进化 | 定时批量验收、时段切换 | 靠物理快捷键，非策略调度 |
| E5 | 夜间技能进化 + 10030 审批台 | `dsh-skill-evo-overnight.mjs` | 采集→门禁→评测→进化 | 07:00 人工批准归位 |
| E6 | 待审决策表（4 栏） | 任务台 | 自动推进期未决问题集中回填 | 需人工确认后回推 |
| E7 | 模型路由 / 自检门 | `auto-router`、0-Token 自检 | 单档路由、编译/类型/单测/lint exit 0 | Windows 无等价沙箱 |

## 横向结论（跨全部方案）

1. **四条硬骨架**：可执行判据（测试 / eval 通过线）· 结构化挂起与恢复的审批原语 · 不可逆副作用前的人门 · 每步可回滚的状态。
2. **审批要设不可绕过的底线**（deny 规则 / 只读挂载 / 沙箱），而不是靠「放开模式」的自觉。
3. **人类决策插在交付物上**（PR diff、commit、测试结果、验收单），不是每一步工具调用。
4. **执行与写入分域**：Agent 只读产出，写入由白名单 + 独立执行者应用（gh-aw safe-outputs）。
5. **审批门三结局**：批准 / 拒绝 / 超时，各有出口与升级路径（Inngest、Temporal、Step Functions）。
6. **成本熔断**：自动批准要有次数或预算上限（Roo 最大请求数、Ralph loop 完成判据）。

## 建议阅读顺序（针对本机缺口）

- 先补「人工拍板」缺口：D10 HITL 三档审批 → B7 Dify Human Input 节点（表单/超时/改派）→ B11 Inngest 三结局 → E6 待审决策表自动化。
- 再补「信任边界」：A1 gh-aw safe-outputs → C1 Claude Code deny 正交 → C2 Codex 沙箱/审批两维。
- 最后补「收敛与判据」：D6 eval-driven → D8 TDD 回路 → D13 Ralph loop 完成判据 → C7 成本熔断。

## 未核实 / 风险

- gh-aw stars 在不同快照间 4.9k–5.9k 波动；Codex Cloud (Legacy) 弃用说法来自第三方博客。
- OpenHands headless CLI 官方标注 legacy，路径可能在退场。
- Goose 调度器有 issue 报告不可靠（1.45.0）。
- Dagger 原生审批节点未核实。
- 以上均来自 web_search 摘要与官方文档片段，未逐篇读原文、未实测各 CLI。
