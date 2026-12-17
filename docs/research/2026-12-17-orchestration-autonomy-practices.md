---
tags: [DSH, 任务台, 自动化编排, 调研, 参考来源]
date: 2026-12-17
task: t-auto-survey
---

# 无人审批任务编排的业界做法与参考来源

> 说明：每条都经 2026-12-17 本机联网抓取原文核验（HTTP 200 + 关键词摘录）。抓取文本在 `~/.dsh/tmp/tautosur-research/pages/`，核验脚本 `verify.py` / `snippets.py` 与结果 `snippets.txt` 同目录。本文件只记录公开资料的事实与对任务台的映射，不含代码改动。

## 1. 超时默认动作（无回应时按默认/跳过）

- **Azure DevOps – Pipeline deployment approvals**（<https://learn.microsoft.com/en-us/azure/devops/pipelines/process/approvals?view=azure-devops>）
  - 原文：「If approvals aren't completed within the specified Timeout, the stage is marked as skipped.」
  - 原文：「If your check doesn't succeed within the configured Timeout, the associated stage is skipped. Stages depending on it are skipped as well.」
  - 借鉴：审批超时不是永远等，也不是失败，而是跳过（默认不推进）。对应任务台：超时按默认答复/默认接受，记录 `source=timeout-default` 并通知用户。
- **GitHub Actions – Deployments and environments**（<https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments>）
  - required reviewers（最多 6 个 reviewer，任一批准即可审批通过）、wait timer（1–43200 分钟）、prevent self-review、管理员可 bypass。
  - 借鉴：等待窗口和放行人都是显式配置；任务台也应有 grace window 与人工覆盖。

## 2. 有界重试 + 指数退避 + 抖动

- **Temporal – Retry policies**（<https://docs.temporal.io/encyclopedia/retry-policies>）
  - 默认值：Initial Interval = 1 second；Backoff Coefficient = 2.0；Maximum Interval = 100 × Initial Interval；Maximum Attempts = ∞；Non-Retryable Errors = []。
  - 借鉴：退避参数显式化、区分可重试/不可重试错误。
- **AWS Step Functions – Handling errors**（<https://docs.aws.amazon.com/step-functions/latest/dg/concepts-error-handling.html>）
  - Retry 字段：`IntervalSeconds`（默认 1）、`MaxAttempts`（默认 3）、`BackoffRate`（默认 2.0）、`MaxDelaySeconds`、`JitterStrategy`；`Catch` 兜底。
  - 原文：「A positive integer that represents the maximum number of retry attempts (3 by default).」「BackoffRate … By default, the BackoffRate value increases by 2.0.」
  - 超时：`TimeoutSeconds` / `HeartbeatSeconds` 超时 → `States.Timeout`（可被 Catch 按默认路径接走）。
  - 借鉴：默认 3 次与任务台 `MAX_AUTO_RETRIES = 3` 一致；补齐 MaxDelay 与 Jitter；超时要能被 Catch 接住走默认。
- **AWS Architecture Blog – Exponential Backoff And Jitter**（<https://aws.amazon.com/blogs/architecture/exponential-backoff-and-jitter/>）
  - full jitter 等策略降低并发同步重试风暴（原文见页面）。
  - 借鉴：reconcile 的固定 15s 冷却改抖动退避，避免所有任务同刻重试。
- **Kubernetes Job**（<https://kubernetes.io/docs/concepts/workloads/controllers/job/>）
  - `backoffLimit`（重试次数）、`activeDeadlineSeconds`（总时长上限，达到即 Failed: DeadlineExceeded）、`podFailurePolicy` 的 `FailJob` / `Ignore` 动作区分「该失败」与「不计入重试」。
  - 借鉴：给任务总重试加 deadline，并明确哪些失败不计入重试预算。
- **Argo Workflows – Retries**（<https://argo-workflows.readthedocs.io/en/latest/retries/>）
  - `retryStrategy.limit`、`retryPolicy`（OnFailure / OnError / Always）、`expression` 条件重试、`backoff`、`Retry-After`；retryPolicy 与 expression 在每次尝试后重新求值。
  - 借鉴：按错误类型决定重不重试（条件重试）。

## 3. 熔断与半开试探

- **Martin Fowler – CircuitBreaker**（<https://martinfowler.com/bliki/CircuitBreaker.html>）
  - closed / open / half-open；失败计数达到 threshold 触发 open；reset timeout 后进入 half-open 试一次（成功 reset、失败重启 timeout）。
  - 原文：「Asked to call in the half-open state results in a trial call, which will either reset the breaker if successful or restart the timeout if not.」
  - 借鉴：内环/外环熔断不应直接把任务钉死为 Paused/挂阻塞问题，应改成「开断 → 升档半开试探 → 通过则恢复、不通过则风险标记放行」。

## 4. 人机分工与置信阈值

- **Amazon Augmented AI (A2I)**（<https://docs.aws.amazon.com/sagemaker/latest/dg/a2i-use-augmented-ai-a2i-human-review-loops.html>）
  - 原文：「use Amazon Augmented AI to get human review of low-confidence predictions or random prediction samples」。
  - 借鉴：只有低置信/高风险才路由到人，其余自动。
- **Learning to Defer**（<https://arxiv.org/abs/2006.01862>，Mozannar & Sontag 2020）
  - 模型可选择 defer to an expert 而不是硬预测。
  - 借鉴：agent 可显式 defer，但 defer 只是排入异步待办，不阻塞其余流程。
- **LangGraph – Interrupts**（<https://docs.langchain.com/oss/python/langgraph/interrupts>）
  - `interrupt()` 在任意节点保存状态等待外部输入，用 `Command(resume=...)` 恢复；支持 approve/reject 与 review/edit state。
  - 借鉴：把「等用户」建模成可恢复的中间态，恢复输入可来自用户/默认值/超时任意一种。
- **Anthropic – Building effective agents**（<https://www.anthropic.com/engineering/building-effective-agents>）
  - 原文：「Agents can then pause for human feedback at checkpoints or when encountering blockers.」「common to include stopping conditions (such as a maximum number of iterations)」。
  - 借鉴：checkpoint 式人工点 + 停止条件；默认由系统触发停止条件，而不是无限等。
- **Microsoft – AI Agent Orchestration Patterns**（<https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/ai-agent-design-patterns>）
  - human-in-the-loop 作为编排模式之一（agent 在关键点交回人类）。
  - 借鉴：HITL 是可选/例外路径，不是默认路径。

## 5. 异步等待与外部事件（把等待做成待办）

- **AWS Step Functions – Service integration patterns / callback**（<https://docs.aws.amazon.com/step-functions/latest/dg/connect-to-resource.html>）
  - `waitForTaskToken` 等外部回调；`HeartbeatSeconds` 超时抛 `States.Timeout`（见上 error handling 页）。
  - 借鉴：向用户提问可以挂成「带超时的待办」，超时走默认，任务不卡。
- **Temporal – Workflow message passing**（<https://docs.temporal.io/encyclopedia/workflow-message-passing>）
  - Signals / Queries / Updates 是异步外部输入；Timers 是持久延迟。
  - 借鉴：超时默认 = 持久计时器；用户回答 = Signal。

## 6. 不可逆操作、补偿与人工批准

- **microservices.io – Pattern: Saga**（<https://microservices.io/patterns/data/saga.html>）
  - 长事务拆成局部事务 + 补偿操作；区分可补偿步骤与 pivot transaction。
  - 借鉴：把不可逆步骤单独拎出来人工确认，其余步骤自动补偿/回滚。
- **OWASP Top 10 for LLM Apps – LLM06:2025 Excessive Agency**（<https://genai.owasp.org/llmrisk/llm062025-excessive-agency/>）
  - mitigation 原文：「6. Require user approval — Utilise human-in-the-loop control to require a human to approve high-impact actions before they are taken.」另有「7. Complete mediation」等。
  - 借鉴：安全门清单（高影响动作必须人工批准）来自 OWASP 的明确建议。
- **GitHub Actions – environments**（同上）
  - prevent self-review / required reviewers / bypass 等权限边界。
  - 借鉴：审批边界显式化（任务台当前同一用户，可采用「安全门 + 审计记录」的最小等价物）。

## 7. 预算/冻结与升级

- **Google SRE Workbook – Error Budget Policy**（<https://sre.google/workbook/error-budget-policy/>）
  - 预算耗尽就停止变更与发布（除 P0 与安全修复），直到回到 SLO 内；并有 escalation policy。
  - 借鉴：自动重试/自动接受有预算，超预算冻结自动推进并升级给人。
- **Google SRE Book – Managing incidents**（<https://sre.google/sre-book/managing-incidents/>）
  - 事件升级与角色分工。
- **PagerDuty – Escalation Policy Basics**（<https://support.pagerduty.com/docs/escalation-policies>）
  - escalation policy 是有序规则（levels），逐级通知直到有人 acknowledge。
  - 借鉴：模型阶梯升级保留；到顶转异步待办（needsAttention），不是无限 Paused。

## 8. 自动合并与稳定性窗口

- **Renovate – Configuration Options**（<https://docs.renovatebot.com/configuration-options/>）
  - `automerge`、`minimumReleaseAge`（Await X time duration before Automerging）、`stabilityDays` 等。
  - 借鉴：自动接受前给稳定/复议窗口，窗口内可打回，窗口后自动放行。

## 9. 对任务台的映射清单

| 业界规则 | 任务台落点 |
| --- | --- |
| 审批超时 → 跳过/默认（Azure DevOps） | `task_question` 与验收 gate 的超时默认 |
| 有界重试 + 指数退避 + 抖动（Temporal / AWS Step Functions / AWS 博客 / K8s） | reconcile 重试与 `nextRetryAt` |
| 熔断半开试探（Fowler） | 开发↔测试内环、验收外环熔断 |
| 低置信才送人（A2I / learning-to-defer） | 只有安全门/不可逆才 blocking 等人 |
| interrupt / resume（LangGraph / Temporal Signal） | 问题缺省由系统自动补答并恢复；验收自动接受 |
| 高影响动作须人工批准（OWASP LLM06） | 安全门清单（git push/merge、删数据、凭据、对外发送、金钱） |
| error budget 冻结（SRE） | 重试预算 / 自动接受预算，超限冻结并通知 |
| escalation levels（PagerDuty） | 保留 `escalation_ladder`，到顶转异步待办 |
| stability window（Renovate / GitHub wait timer） | 自动接受后的打回窗口 |

## 10. 参考来源（2026-12-17 全部 HTTP 200 核验）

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
13. Amazon SageMaker AI – Using Amazon Augmented AI for Human Review：<https://docs.aws.amazon.com/sagemaker/latest/dg/a2i-use-augmented-ai-a2i-human-review-loops.html>
14. arXiv:2006.01862 – Consistent Estimators for Learning to Defer to an Expert：<https://arxiv.org/abs/2006.01862>
15. LangGraph – Interrupts：<https://docs.langchain.com/oss/python/langgraph/interrupts>
16. Anthropic – Building effective agents：<https://www.anthropic.com/engineering/building-effective-agents>
17. Microsoft Learn – AI Agent Orchestration Patterns：<https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/ai-agent-design-patterns>
18. OWASP – LLM06:2025 Excessive Agency：<https://genai.owasp.org/llmrisk/llm062025-excessive-agency/>
19. Google SRE Workbook – Error Budget Policy：<https://sre.google/workbook/error-budget-policy/>
20. Google SRE Book – Managing incidents：<https://sre.google/sre-book/managing-incidents/>
21. PagerDuty – Escalation Policy Basics：<https://support.pagerduty.com/docs/escalation-policies>
22. Renovate – Configuration Options：<https://docs.renovatebot.com/configuration-options/>
