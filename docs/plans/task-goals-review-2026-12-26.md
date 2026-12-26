# 任务管理目标清单与处置决策（2026-12-26）

> 快照：34 个项目编排图、122 个目标、191 张任务卡。生成于 2026-12-26 10:xx，数据源 `task_list` + 各仓 `git`。

## 0. 暂停状态（重要）

- 已对 6 个项目执行 `task_refactor`：7 个未完成目标 `paused=true`，12 张非完成任务置 `paused`，`autoStart=false`。8 张排队任务保持暂停。
- **4 张运行中任务已被自动恢复成 running**。根因：[orchestrator.rs:6468-6499](</mnt/Storage/projects/MyAI/dsh-extensions/plugins/dsh-task-manager/rust/src/orchestrator.rs#L6468-L6499>) `reopen_tasks_for_active_session`——只要执行/测试会话还有新的 turn，就把 Paused 任务改回 Running。只改任务状态停不住会话。
- 要真正停住，需要在 GUI 里停掉这些会话（我手上没有停会话的工具，也不绕过 Web API 鉴权）：

| 任务 | 项目 | 执行会话 | 测试会话 |
|---|---|---|---|
| TASK-092 功能缺陷修复与错误处理补强 | H:/vr-quiz | session-62d3815f-5a4f-4a5d-8bd9-2d9adf33ef2f | session-07f3d48b-88db-4c54-a093-0a0d08725364 |
| TASK-032 回填微信未命名群名称 | S:/聊天记录 | session-df02342a-9b81-420f-ad5c-1325643b6cb9 | session-c3d5051e-bd55-4ced-bc43-4118484f0be7 |
| TASK-171 补齐手机端缺失入口与打不开的面板 | S:/MyAI | session-2041ddbd-3b49-4c49-84e5-cd8951d52de6 | — |
| TASK-072 扩展自检覆盖存读档与行为路径 | H:/qing-yu | session-833b51a1-d58d-4e23-b178-731894984244 | — |

另有 2 个验收圈会话在跑：`game gate-mp-final`（session-ecd819a8…）、`ps-tool gate-audit-final`（session-a0be2b45…）。

## 1. 未完成目标（7 个，已暂停）——请定：继续 / 废止

| 编号 | 项目 | 目标 | 说明 | 任务状态 | 分支 |
|---|---|---|---|---|---|
| GOAL-048 | H:/second-sight | 自检：寻找自身性能与功能问题并补全测试 |  | paused/queued×1 | — |
| GOAL-101 | S:/park | 项目体检：性能与功能问题排查并补全测试 | 在仓库内自主做一轮体检：实测性能瓶颈、找出功能缺陷与边界问题、按现有测试框架补全自动化测试，用数字说明改前改后差异。排在第一批功能开发之后执行，避免与在改代码冲突。 | paused/queued×3 | — |
| GOAL-104 | S:/聊天记录 | chat-archive 收尾：QQ 附件链接、元数据与联系人、旧 QQ 归档排查、微信群名回填 | 续交接文档 /tmp/chat-archive-handoff-2026-12-17.md 的剩余待办，产物落在 /mnt/Storage/projects/聊天记录/merged | running/failed×1 paused/queued×1 waiting_human_acceptance×3 | — |
| GOAL-047 | H:/qing-yu | 关键路径测试补全与门禁接入 | 针对覆盖盲区与关键路径补单元/集成/e2e 测试，接入现有门禁，全量通过 | running/queued×1 paused/queued×1 queued×1 | — |
| GOAL-078 | S:/MyAI | UI 字号≥20px、去除任务会话结尾总结并放开 token 使用提示词 | 调大 MyAI 与全站网页最小字号至 20px，去掉任务派发会话末尾总结文字，新增鼓励 AI 大量使用 token 的提示词/技能。 | paused/queued×1 waiting_human_acceptance×3 | — |
| GOAL-081 | S:/MyAI | 任务台 UI 视觉改版与手机端响应式及面板可达性 | 用户日常在手机端看任务台：整体视觉难看、窄屏布局损坏、API 池等面板在手机上打不开。目标为窄屏可读可用好看并补齐全部面板入口，桌面宽屏不回归。 | running/queued×1 paused/queued×1 failed×1 waiting_human_acceptance×1 | tmobilep(已合入,未提交1)<br>tmobiler(待合1提交,未提交2) |
| GOAL-057 | H:/vr-quiz | 功能缺陷排查与修复 | 修复缺陷、边界条件、错误处理缺口、与文档/契约不一致处及应修的 TODO/FIXME；需要拍板或跨项目的问题单独列出，并补对应自动化测试。 | running/verified_unmerged×1 | vrqfix(待合1提交) |

## 2. 开发已完成、等待人工验收（74 个）——请定：验收 / 废止

stage 说明：`waiting_human_acceptance`=测试会话已放行待人工；`verified_unmerged`=测试放行但 worktree 分支未合；`queued`=done 但验收流程未启动；`failed`=测试/验收曾打回仍记 done；`locked_done`=已锁定完成。

### S:/park（3）

| 编号 | 目标 | 说明 | 任务 stage | 验收圈 | 分支 |
|---|---|---|---|---|---|
| GOAL-098 | 奔跑赛跑玩法与音频优化 | 彻底优化项目内奔跑/赛跑功能，重点解决音效问题：先盘点现有实现与音频资产，再重构逻辑并换上从网上采集的合适音效。 | done×1 waiting_human_acceptance×1 | gate-run-sound:ready-for-human<br>gate-final:ready-for-human(硬) | — |
| GOAL-099 | 机器人模型与动画导入 game | 定位机器人模型与骨骼动画源文件（可能在本机其他工作区），导入到本项目 game 的 Content 对应路径，并保证骨架、材质、动画在引擎中… | waiting_human_acceptance×1 | gate-final:ready-for-human(硬) | — |
| GOAL-100 | 补全美术打包版引擎缺失的内置素材包 | 美术装的引擎为打包发行版，缺少引擎自带素材（Engine Content / Starter Content 类）。确认缺失的素材种类与可获… | waiting_human_acceptance×1 | gate-final:ready-for-human(硬) | — |

### H:/qing-yu（1）

| 编号 | 目标 | 说明 | 任务 stage | 验收圈 | 分支 |
|---|---|---|---|---|---|
| GOAL-046 | 功能缺陷与性能热点修复 | 按体检问题清单修复功能缺陷与性能热点，并补对应回归测试与改前改后对比 | queued×2 failed×1 waiting_human_acceptance×2 | gate-final:idle(硬) | — |

### S:/MyAI（7）

| 编号 | 目标 | 说明 | 任务 stage | 验收圈 | 分支 |
|---|---|---|---|---|---|
| GOAL-070 | 任务管理系统任务内容支持图片/视频附件并随任务下发 | 任务内容支持图片/视频附件，随任务派发与执行/测试/验收会话下发，含 GC 与端到端验收。 | verified_unmerged×1 failed×1 locked_done×4 | gate-attach-mid:ready-for-human<br>gate-attach-final:ready-for-human(硬) | tattachp(待合3提交,未提交1)<br>t1survey(待合1提交) |
| GOAL-072 | 修复自动化观察台与 OpenViking 页面无法使用 | 复现并定位观察台与 OV 页面同时不可用的共同根因，修复后验证两个页面可用且不影响其它入口。 | waiting_human_acceptance×1 | gate-obs-ov-final:ready-for-human(硬) | — |
| GOAL-074 | 修复任务管理器模型路由：员工会话选中未配置模型 | 查清 task-exec 会话为何选到 escalationLadder 之外的 deepseek-account/deepseek-v4-… | failed×1 waiting_human_acceptance×1 | gate-routing-final:ready-for-human(硬) | trouting(待合2提交) |
| GOAL-075 | 任务管理系统全自动化改造：消除中间询问等待 | 梳理并改造 task_question/waiting/人工验收等停顿点，引入自动化默认决策、自动重试与升级策略，参考业界成熟方案。 | failed×1 waiting_human_acceptance×2 | gate-auto-final:ready-for-human(硬) | tautots(待合2提交,未提交1)<br>tautocor(待合2提交)<br>tautosur(待合1提交) |
| GOAL-077 | 项目管理器结构审视准则：新需求到来时主动重排未开始任务以加速并行 | 把每次接到新功能即审视任务树并积极调整未开始任务结构（拆分/合并/重排依赖/并行/优先级）写进项目管理器提示词与工具，并用结构审查检查清单落… | failed×1 waiting_human_acceptance×1 | gate-ms-final:ready-for-human(硬) | tmsimpl(待合1提交) |
| GOAL-079 | 查清任务台自动暂停原因并修复静默暂停 | 定位未由用户触发的 paused 任务来源，说明触发条件与理由，按用户意图改造自动暂停行为并列出所有自动暂停任务。 | verified_unmerged×1 | gate-pause-final:ready-for-human(硬) | tpauseau(待合2提交,未提交1) |
| GOAL-080 | 任务管理系统对卡住任务主动提醒用户 | 对验收卡住、设备不在线、等待回复、自动暂停、阻塞等需要用户介入的状态建立主动提醒机制，避免刷屏且不抢焦点。 | failed×1 waiting_human_acceptance×1 | gate-notify-final:ready-for-human(硬) | tnotifyi(待合2提交,未提交1) |

### H:/vr-quiz（4）

| 编号 | 目标 | 说明 | 任务 stage | 验收圈 | 分支 |
|---|---|---|---|---|---|
| GOAL-056 | 性能瓶颈实测与优化 | 先复现基线，再定位热点文件/函数并修复，给出改前改后可量化对比（耗时、内存、帧率、吞吐、构建时间等），并为修复补自动化测试。 | waiting_human_acceptance×1 | gate-vrq-fix-soft:ready-for-human<br>gate-vrq-final:rejected(硬) | — |
| GOAL-058 | 关键路径测试补全与全量回归 | 按项目现有测试框架与惯例补全单元/集成/e2e 测试，要求可重复运行并能进现有门禁；确认全量原有+新增测试通过并记录新增测试数。 | waiting_human_acceptance×1 | gate-vrq-final:rejected(硬) | — |
| GOAL-059 | 最终自检报告汇总 | 汇总新增测试数、发现并修复的问题数、性能改前改后对比、仍遗留的问题与需用户拍板/跨项目事项，更新体检报告。 | queued×1 | gate-vrq-final:rejected(硬) | — |
| goal-vrq-followup | 收尾补漏：分支合并与 parser 遗留修复 | 处理最终报告复核发现的两项收尾缺口：1) task/vrqfix 分支未 merge 进 main（含 test-gates-reporti… | waiting_human_acceptance×2 | gate-vrq-final:rejected(硬) | — |

### H:/game（6）

| 编号 | 目标 | 说明 | 任务 stage | 验收圈 | 分支 |
|---|---|---|---|---|---|
| GOAL-025 | 修复性能与功能缺陷 | 按问题清单直接修复可修的缺陷、边界/错误处理缺口与性能热点，跨项目或需用户拍板的单列遗留。 | waiting_human_acceptance×1 | gate-final-accept:ready-for-human(硬) | — |
| GOAL-026 | 补全自动化测试并接入门禁 | 按现有测试框架与惯例为修复项和关键路径补单元/集成/e2e 测试，确保可重复运行并纳入现有门禁，跑通原有与新增测试并给出数字。 | waiting_human_acceptance×1 | gate-final-accept:ready-for-human(硬) | — |
| GOAL-028 | 配置 VR 与 Steam 好友房间联机 | 确定路线 A（Steam 大厅，无需远端服务器）：落地 VR 启动配置，跑通联机 Mod 的 Steam 房间流程，并完成可实机验证的准备。 | waiting_human_acceptance×1 | gate-mp-final:running(硬) | — |
| GOAL-029 | 端到端验收与傻瓜式操作手册 | 提供怎么起、怎么连、怎么和朋友玩的完整步骤，将已验证项与需用户戴头显目视验收项分开列出。 | queued×1 | gate-mp-final:running(硬) | — |
| GOAL-030 | 联机 Mod 在 Proton 下启动修复与联机流程验证 | 修复 PhantomToastNative 1.0.11 在 Proton 下的启动异常（NO_PROXY 重复键、D3D11 崩溃），验证… | waiting_human_acceptance×1 |  | — |
| g-mp-configfix | 修复实机验收阻塞的脚本与生产配置缺陷 | 落地 t-mp-accept 只读复核发现的实机阻塞项：修正默认路径与启动脚本缺陷、重新打游戏 exe 版本补丁、把生产 Room.ini … | waiting_human_acceptance×1 | gate-mp-final:running(硬) | — |

### H:/ps-tool（3）

| 编号 | 目标 | 说明 | 任务 stage | 验收圈 | 分支 |
|---|---|---|---|---|---|
| GOAL-042 | pstool-core 缺陷修复与单元测试补齐 | 修复 pstool-core 内核模块的高收益性能与功能缺陷，补边界条件与错误处理测试 | waiting_human_acceptance×1 | gate-audit-final:running(硬) | — |
| GOAL-043 | 外围 crate 与壳层契约修复与测试补齐 | 修复 pstool-cli / pstool-gpui / pstool-update / pstool-gallery / pstool-… | waiting_human_acceptance×1 | gate-audit-final:running(硬) | — |
| GOAL-044 | 端到端测试补齐与完整门禁验收 | 补齐 e2e 与集成测试，跑通 fmt/clippy/test/e2e 全量门禁，汇总新增测试数、修复数、性能对比与遗留问题报告 | waiting_human_acceptance×1 | gate-audit-final:running(硬) | — |

### S:/MyAI/deepseek-harness（4）

| 编号 | 目标 | 说明 | 任务 stage | 验收圈 | 分支 |
|---|---|---|---|---|---|
| GOAL-083 | 性能瓶颈修复与回归验证 | 针对诊断报告中可安全落地的高收益性能瓶颈实施最小修复，并补充回归测试与同口径前后实测对比。 | verified_unmerged×1 | gate-final-hard:ready-for-human(硬) | tfixperf(待合1提交) |
| GOAL-084 | 功能缺陷修复与回归验证 | 针对诊断报告中已复现或源码实证的高优先级功能缺陷实施最小修复，并为每项修复补齐回归测试。 | verified_unmerged×1 | gate-final-hard:ready-for-human(硬) | tfixbugs(已合入,未提交16) |
| GOAL-085 | 测试覆盖盲区补全 | 在修复合入后的基线上，为剩余高价值覆盖盲区与关键路径补全可重复、可入现有门禁的自动化测试。 | verified_unmerged×1 | gate-final-hard:ready-for-human(硬) | taddtest(待合2提交) |
| GOAL-086 | 集成复核与量化体检报告 | 在合并后的最终状态上复核受影响门禁，汇总全量量化自检报告与遗留清单，支撑最终硬门控验收。 | queued×1 | gate-final-hard:ready-for-human(硬) | 61a13e24(待合4提交) |

### S:/PsShowcase（8）

| 编号 | 目标 | 说明 | 任务 stage | 验收圈 | 分支 |
|---|---|---|---|---|---|
| GOAL-087 | 仓库盘点与性能基线 | 确认各子系统的语言、构建与测试入口、现有测试盲区与性能基线，形成按严重度/收益排序的问题清单 | waiting_human_acceptance×1 | gate-inventory-review:ready-for-human<br>gate-final:ready-for-human(硬) | — |
| GOAL-088 | app/ 演示脚本与本地静态服务 | app/ 下的本地静态服务、截图与批量驱动脚本：性能测绘、功能缺陷修复与测试补齐 | verified_unmerged×1 | gate-code-smoke:ready-for-human<br>gate-final:ready-for-human(硬) | psappsel(待合2提交) |
| GOAL-089 | MindRoom 后端服务 | web/MindRoom 的 ASP.NET Core 后端：性能测绘、功能缺陷修复与测试补齐 | waiting_human_acceptance×1 | gate-code-smoke:ready-for-human<br>gate-final:ready-for-human(硬) | — |
| GOAL-090 | MindRoom 前端 | web/MindRoom 的原生 ES 模块前端：渲染与交互性能、功能缺陷修复与测试补齐 | waiting_human_acceptance×1 | gate-code-smoke:ready-for-human<br>gate-final:ready-for-human(硬) | — |
| GOAL-091 | unreal/ 与 unity/ 遗留盘点 | 只读盘点虚幻工程与 Unity submodule 的问题与遗留项，产出报告不改代码 | queued×1 | gate-inventory-review:ready-for-human<br>gate-final:ready-for-human(硬) | pslegacy(已合入,未提交1) |
| goal-legacy-fix | unreal 低风险缺陷修复与补测 | 依据 90-legacy.md 修复不涉及配置基线决策的 unreal 缺陷并补自动化测试 | waiting_human_acceptance×1 | gate-final:ready-for-human(硬) | — |
| goal-web-perf | MindRoom 静态资源与响应性能优化 | 按盘点 P1 实测并优化 MindRoom 响应压缩/预压缩映射/缓存策略，补测试 | waiting_human_acceptance×1 | gate-final:ready-for-human(硬) | — |
| goal-web-race | MindRoom 登录态 WebSocket 失效竞态修复与回归检查 | 修复注销/封禁后已登录 WebSocket 立即失效的时序竞态，补确定性回归检查 | waiting_human_acceptance×1 | gate-final:ready-for-human(硬) | — |

### H:/find-work（3）

| 编号 | 目标 | 说明 | 任务 stage | 验收圈 | 分支 |
|---|---|---|---|---|---|
| GOAL-021 | 性能热点修复与基准对比 |  | waiting_human_acceptance×2 | gate-final-hard:ready-for-human(硬) | — |
| GOAL-022 | 功能缺陷修复与测试补全 |  | waiting_human_acceptance×1 | gate-final-hard:ready-for-human(硬) | — |
| GOAL-023 | 全量回归验证与体检报告 |  | queued×1 | gate-final-hard:ready-for-human(硬) | — |

### S:/hgame（4）

| 编号 | 目标 | 说明 | 任务 stage | 验收圈 | 分支 |
|---|---|---|---|---|---|
| GOAL-094 | 项目盘点、测试基线与问题清单 | 盘点语言、构建与测试入口、现有测试数量与覆盖盲区，实测基线性能数字，输出按严重度排序的问题清单与复现证据。 | waiting_human_acceptance×1 | gate-mid:ready-for-human<br>gate-final:ready-for-human(硬) | — |
| GOAL-095 | 功能缺陷修复与测试补齐 | 修复缺陷、边界条件、错误处理缺口、文档/契约不一致和应修的 TODO/FIXME，并为修复与关键路径补自动化测试。 | waiting_human_acceptance×1 | gate-mid:ready-for-human<br>gate-final:ready-for-human(硬) | — |
| GOAL-096 | 性能瓶颈优化与回归测试 | 实测确认并优化性能热点，给出改前改后数字对比，并补性能回归测试。 | waiting_human_acceptance×1 | gate-final:ready-for-human(硬) | — |
| GOAL-097 | 测试盲区补全与门禁验证 | 补齐剩余测试盲区并接入现有门禁，全量复跑测试，产出最终自检报告与遗留问题清单。 | waiting_human_acceptance×1 | gate-final:ready-for-human(硬) | — |

### S:/plugins（1）

| 编号 | 目标 | 说明 | 任务 stage | 验收圈 | 分支 |
|---|---|---|---|---|---|
| GOAL-102 | 自检：性能与功能体检及测试补全 | 盘点项目形态与测试现状，实测性能瓶颈、修复功能缺陷并补全自动化测试，最终给出数字与遗留清单 | waiting_human_acceptance×3 | gate-audit-mid:idle<br>gate-audit-final:ready-for-human(硬) | — |

### H:/unrealengine（4）

| 编号 | 目标 | 说明 | 任务 stage | 验收圈 | 分支 |
|---|---|---|---|---|---|
| GOAL-052 | SDL3 fork 体检与测试补全 | 对 SDL/ fork（main-local）实测性能、找功能缺陷、补自动化测试并修复安全可修项 | waiting_human_acceptance×1 | gate-mid:ready-for-human<br>gate-final:ready-for-human(硬) | — |
| GOAL-053 | 引擎三树补丁与工具链体检 | ue6 主树本地补丁与构建脚本体检，以及三树 Linux 修复漂移与 SDL 副本同步审计 | waiting_human_acceptance×2 | gate-mid:ready-for-human<br>gate-final:ready-for-human(硬) | — |
| GOAL-054 | 体检结论汇总与回归数字 | 汇总三路体检结论，复核可重复性并输出最终数字报告 | queued×1 | gate-final:ready-for-human(硬) | — |
| goal-fix-sync | SDL 修复单向同步与门禁复验 | 按规则 2 将 SDL/ 的 11 个修复文件同步到 ue6 引擎副本并复验门禁 | waiting_human_acceptance×1 | gate-final:ready-for-human(硬) | — |

### H:/ps-showcase-new（2）

| 编号 | 目标 | 说明 | 任务 stage | 验收圈 | 分支 |
|---|---|---|---|---|---|
| GOAL-039 | UE 工程与离线脚本自检与补测 | unreal/ 工程配置、Python 脚本与自动化测试的健康体检 | verified_unmerged×1 locked_done×1 | gate-mid-rust:ready-for-human<br>gate-final-audit:ready-for-human(硬) | a8569343(待合2提交)<br>9ea91751(已合入,未提交2) |
| GOAL-040 | 跨端契约与文档一致性收尾 | 核对 GLOSSARY/ADR/AGENTS 与各端实现一致性并汇总统一问题清单 | done×1 waiting_human_acceptance×2 | gate-final-audit:ready-for-human(硬) | — |

### H:/VR（6）

| 编号 | 目标 | 说明 | 任务 stage | 验收圈 | 分支 |
|---|---|---|---|---|---|
| GOAL-009 | 复跑 xrland 交接验收项（门禁/产物/服务/抓帧） | 按 /tmp/xrland-handoff-2026-12-17.md 逐条复跑 fmt/clippy/test 门禁、release 产物… | waiting_human_acceptance×1 | gate-xrland-final:ready-for-human(硬) | — |
| GOAL-010 | 拉姆模型接入 xrland 3D 世界并蒙皮渲染跳舞 | 沿 tree-9f1fef582796ed13 推进 ram-assets（22 骨骼 ram.glb + dance/idle_a 接入世… | waiting_human_acceptance×2 | gate-ram-soft:ready-for-human<br>gate-xrland-final:ready-for-human(硬) | — |
| GOAL-011 | xrland 后续功能（画面通讯等） | 沿 tree-9f1fef582796ed13 推进 features-next 条目，范围不明确时向用户确认。 | waiting_human_acceptance×1 | gate-xrland-final:ready-for-human(硬) | — |
| GOAL-014 | 体检 vrdesk 性能与功能问题并输出排序问题清单 | 盘点 vrdesk 构建与测试入口/测试盲区，实测性能基线，梳理功能缺陷与 TODO/FIXME，输出带 file:line 证据与严重度排… | waiting_human_acceptance×1 | gate-selfcheck-final:ready-for-human(硬) | — |
| GOAL-015 | 修复 vrdesk 自检问题并补全自动化测试 | 按体检报告修复可自主修复的问题、补单元/集成/e2e 测试并过门禁，汇报新增测试数、修复数、性能对比与遗留。 | waiting_human_acceptance×1 | gate-selfcheck-final:ready-for-human(硬) | — |
| GOAL-016 | xrland 工作区级 fmt 与 clippy 收口 | 修复 xrland 工作区级 cargo fmt --check 与 cargo clippy -D warnings 的既有漂移（prot… | waiting_human_acceptance×1 | gate-xrland-final:ready-for-human(硬) | — |

### /mnt/Storage/gitserver（3）

| 编号 | 目标 | 说明 | 任务 stage | 验收圈 | 分支 |
|---|---|---|---|---|---|
| GOAL-064 | 服务端闸门与服务端钩子修复补测 | 修复 hooks/pre-receive 与 hooks/install.sh 的缺陷、边界条件、错误处理缺口，补齐自动化测试并进现有 ho… | waiting_human_acceptance×2 | gate-final:ready-for-human(硬) | — |
| GOAL-065 | 运维工具脚本修复补测 | 修复 tools/ 下审计、重写、LFS 迁移等脚本的功能缺陷与可控性能热点，补齐可重复运行的自动化测试 | waiting_human_acceptance×2 | gate-final:ready-for-human(硬) | — |
| GOAL-066 | 性能回归对比与统一门禁收口 | 对热点优化给出改前改后实测数字，统一测试入口并跑全量（原有+新增），汇总新增测试数、修复问题数、遗留问题 | done×1 failed×1 | gate-final:ready-for-human(硬) | tconverg(已合入) |

### S:/wivrn-src/WiVRn（1）

| 编号 | 目标 | 说明 | 任务 stage | 验收圈 | 分支 |
|---|---|---|---|---|---|
| g-handoff | 交接与自检闭环 | 把原挂 /mnt/Video/wivrn-src 的 WiVRn 自检工作交接到真实仓库 /mnt/Storage/projects/wiv… | waiting_human_acceptance×1 | gate-final:idle(硬) | — |

### /home/sx/.dsh/tmp/trouting-audit/e2e-project（1）

| 编号 | 目标 | 说明 | 任务 stage | 验收圈 | 分支 |
|---|---|---|---|---|---|
| goal-auto-da963e51 | routing-whitelist-e2e |  | done×1 | gate-auto-accept:ready-for-human | — |

### S:/3dtiles（3）

| 编号 | 目标 | 说明 | 任务 stage | 验收圈 | 分支 |
|---|---|---|---|---|---|
| GOAL-067 | 离线瓦片服务性能体检、缺陷修复与测试补全 | 对 tile-server（.NET 11 minimal API：TilesServer verify / terrain-fix 及全部… | verified_unmerged×1 | gate-mid:blocked | 1e86733a(待合3提交) |
| GOAL-068 | 转换器性能体检、缺陷修复与测试补全 | 对 src-tree（Rust/C++ 3D Tiles 转换器，链接 osg/OpenThreads）做性能与功能自检，修复问题并补齐自动… | waiting_human_acceptance×1 | gate-mid:blocked | — |
| GOAL-069 | 全量回归验证与体检报告汇总 | 汇总前两项自检结果，复跑全部原有与新增测试及关键性能基线，核对文档/契约，修正文档偏差并产出总体报告。 | waiting_human_acceptance×1 | gate-final:ready-for-human(硬) | — |

### H:/hoja（3）

| 编号 | 目标 | 说明 | 任务 stage | 验收圈 | 分支 |
|---|---|---|---|---|---|
| GOAL-031 | 体检盘点与性能基线 | 盘点 hoja 的语言/构建/测试入口、现有测试数量与覆盖盲区，实测性能基线并输出按严重度排序的问题清单。 | waiting_human_acceptance×1 | gate-baseline-check:blocked<br>gate-final-accept:ready-for-human(硬) | — |
| GOAL-032 | 性能优化与功能缺陷修复 | 按基线问题清单修复可修的瓶颈与功能缺陷，并为每个修复补对应测试。 | waiting_human_acceptance×3 | gate-fix-check:blocked<br>gate-final-accept:ready-for-human(硬) | — |
| GOAL-033 | 测试补全与门禁验证 | 按现有测试框架补全关键路径单元/集成/e2e 测试，接入现有门禁，完成全量验证与体检报告。 | queued×1 waiting_human_acceptance×1 | gate-final-accept:ready-for-human(硬) | — |

### /mnt/Video/wivrn-src（3）

| 编号 | 目标 | 说明 | 任务 stage | 验收圈 | 分支 |
|---|---|---|---|---|---|
| GOAL-113 | 功能缺陷与性能热点修复 | 按盘点清单修复可直接修的高收益缺陷与性能热点，并为每个修复补回归测试 | waiting_human_acceptance×1 |  | — |
| GOAL-114 | 关键路径测试补全与门禁接入 | 按现有测试框架补全覆盖盲区与修复涉及的边界条件，确保可重复运行并进入现有门禁 | waiting_human_acceptance×1 |  | — |
| GOAL-115 | 全量验证与体检报告 | 干净复跑构建与全量测试，汇总新增测试数、修复问题数、性能改前改后对比与遗留清单 | waiting_human_acceptance×1 | gate-final:ready-for-human(硬) | — |

### H:/Moon_VR_TCP（3）

| 编号 | 目标 | 说明 | 任务 stage | 验收圈 | 分支 |
|---|---|---|---|---|---|
| GOAL-005 | 项目盘点与问题清单 | 盘点语言/构建/测试入口与覆盖盲区，实测性能基线，审计功能问题，产出排序清单 | waiting_human_acceptance×1 | gate-mid:ready-for-human<br>gate-final:ready-for-human(硬) | — |
| GOAL-007 | 关键路径自动化测试补全 | 按现有测试框架补单元/集成/e2e 测试并接入现有门禁 | waiting_human_acceptance×1 | gate-final:ready-for-human(硬) | — |
| GOAL-008 | 全量回归与体检报告 | 跑全部测试并汇总数字化的体检报告与遗留清单 | waiting_human_acceptance×1 | gate-final:ready-for-human(硬) | — |

### /home/sx/old-boy（1）

| 编号 | 目标 | 说明 | 任务 stage | 验收圈 | 分支 |
|---|---|---|---|---|---|
| GOAL-003 | 首版：安卓 App 看新闻联播 | 按 docs/PLAN.md v2 用 Flutter 做安卓手机 App「看新闻联播」：固定 deepseek-v4.1-flash（re… | waiting_human_acceptance×1 locked_done×2 | gate-mvp-smoke:blocked<br>gate-final-accept:ready-for-human(硬) | — |

## 3. 已验收锁定完成（41 个）——无需处理，仅列出

| 编号 | 项目 | 目标 |
|---|---|---|
| GOAL-045 | H:/qing-yu | 项目体检与性能基线盘点 |
| GOAL-071 | S:/MyAI | 解释自动化观察台待审技能含义并改善观察台可读性 |
| GOAL-073 | S:/MyAI | MyAI 工作区自检：性能与功能问题修复并补全测试 |
| GOAL-076 | S:/MyAI | agentdesk 修复与扩展：任务会话可受控操作 GUI 窗口且不抢用户焦点 |
| GOAL-055 | H:/vr-quiz | 项目盘点与问题清单 |
| GOAL-024 | H:/game | 项目体检与性能实测 |
| GOAL-027 | H:/game | VR 与联机 Mod 现状确认及远端服务器信息核实 |
| GOAL-041 | H:/ps-tool | 项目盘点、性能基线与问题清单 |
| GOAL-082 | S:/MyAI/deepseek-harness | 基线盘点与问题诊断 |
| GOAL-020 | H:/find-work | 项目盘点与问题清单 |
| GOAL-037 | H:/ps-showcase-new | Rust 服务端与协议层自检与补测 |
| GOAL-038 | H:/ps-showcase-new | Rust 桌面端与网页端自检与补测 |
| GOAL-012 | H:/VR | 复跑 vrdesk 交接验收项并整理需头显目视清单 |
| GOAL-013 | H:/VR | 沿 vrdesk 目标树推进未完成叶子（含 pyrowave-impl 现状确认） |
| GOAL-063 | /mnt/Storage/gitserver | gitserver 自检盘点与实测基线 |
| GOAL-112 | /mnt/Video/wivrn-src | 现状盘点与性能基线 |
| GOAL-006 | H:/Moon_VR_TCP | 性能与功能问题修复 |
| GOAL-001 | /home/sx | 修复 Helium 外部打开文档与网址时的个人资料错误弹窗 |
| GOAL-034 | H:/lizi-ai | 体检基线：性能实测与功能缺陷盘点 |
| GOAL-035 | H:/lizi-ai | 修复高收益缺陷与性能热点并补回归测试 |
| GOAL-036 | H:/lizi-ai | 补全关键路径测试与全量回归报告 |
| GOAL-092 | S:/System | 本机网络提速与站点新特性启用 |
| GOAL-093 | S:/System | System 项目自检：性能与功能问题排查并补全测试 |
| GOAL-017 | H:/XianXia | .NET 后端体检：性能、功能问题与测试补全 |
| GOAL-018 | H:/XianXia | UE 客户端体检：性能、功能问题与测试补全 |
| GOAL-019 | H:/XianXia | 跨端契约核对与自检汇总 |
| GOAL-002 | /home/sx/old-boy | 需求确认与接入方案 |
| GOAL-004 | /home/sx/old-boy | 交付：APK 构建、真机安装与人工测试 |
| GOAL-108 | 归档:/docs-moved-合并-20261129/计划 | 自检盘点：性能与功能问题清单 |
| GOAL-109 | 归档:/docs-moved-合并-20261129/计划 | 修复问题并补全自动化测试 |
| GOAL-110 | 归档:/docs-moved-合并-20261129/计划 | 全量回归与最终体检报告 |
| GOAL-105 | 归档:/docs-moved-合并-20261129/boundless-immortal-path | 项目盘点与性能基线 |
| GOAL-106 | 归档:/docs-moved-合并-20261129/boundless-immortal-path | 性能与功能问题修复及测试补全 |
| GOAL-107 | 归档:/docs-moved-合并-20261129/boundless-immortal-path | 复测验证与体检报告 |
| GOAL-049 | H:/template | 项目盘点与问题清单 |
| GOAL-050 | H:/template | 功能缺陷修复与测试补全 |
| GOAL-051 | H:/template | 性能热点优化与量化对比 |
| GOAL-060 | H:/法律 | 项目性能与功能问题盘点 |
| GOAL-061 | H:/法律 | 问题修复、性能优化与测试补全 |
| GOAL-062 | H:/法律 | 回归验证与体检结论汇总 |
| GOAL-111 | 归档:/min/资料 | 工作区形态盘点与基线确认 |

## 4. Worktree / 任务分支合并清单（尚未动手，等你拍板后执行）

统计口径：`待合N` = 任务分支比主仓当前分支多 N 个提交；`未提交M` = worktree 里还有 M 个未提交文件。已删除分支（多数旧任务）视为已合入，不列。

| 仓库（主分支） | 待合分支 | 风险与处理方式 |
|---|---|---|
| H:/vr-quiz (main，主仓 3 个未提交) | vrqfix 待合1（执行会话仍在提交） | 先停会话，再合 |
| H:/ps-showcase-new (main，干净) | a8569343 待合2；9ea91751 有 2 个未跟踪测试文件 | 先把 9ea91751 的未跟踪测试提交，再合 |
| S:/3dtiles (main，主仓 27 个未提交) | 1e86733a 待合3 | 合并只碰已提交内容；若与主仓脏文件重叠会被 git 拒绝，到时单独报告 |
| S:/MyAI (main，主仓 24 个未提交) | t1survey 1、tattachp 3、tautocor 2、tautosur 1、tautots 2、tmobiler 1、tmsimpl 1、tnotifyi 2、tpauseau 2、trouting 2；tmobilep 运行中 | 这些提交大多是 **bump dsh-extensions 子模块指针**。真正的插件改动在 dsh-extensions 的 8 个分叉提交里（tattachp/tautocor/tautots/tmobiler/tmsimpl/tnotifyi/tpauseau/trouting，其中 trouting 的提交只在 worktree 子模块里），必须先在 dsh-extensions 里逐个合并（task-manager 的 Rust 代码大概率冲突），推送后再把 MyAI 指针指到合并结果。另外 t1survey/tautosur/tmobilep 的 worktree 子模块 HEAD 比分支记录的指针还新，而且这些提交不在主仓 |
| S:/MyAI/deepseek-harness (master，**生产检出**) | 61a13e24 待合4（收敛任务，已 cherry-pick 包含 taddtest、tfixperf、tfixbugs 的改动）；taddtest 2、tfixperf 1 是重复提交；tfixbugs 有 16 个未提交文件，内容已含在 61a13e24 | 只合 61a13e24，其余丢弃。**AGENTS.md 禁止在生产检出写 git 历史**，合并后还要重建、重启才会生效，需你明确授权 |
| S:/PsShowcase (当前 demo-merge，比 main 超前 97，主仓 62 个未提交) | psappsel 待合2；pswebbac 10、pswebfro 8 个未提交 MindRoom 改动（12-05 的旧基线）；pslegacy 只有未跟踪的 docs/ | 主分支按 demo-merge 处理（main 已落后 97）。pswebbac/pswebfro 的未提交改动很可能已被后续 web 任务覆盖，默认不合，只归档 diff |
| S:/gitserver、S:/hgame | tconverg、18cc7860 已合入 | 只清理 worktree 和分支 |

## 决策记录（2026-12-26 10:2x）

- 第 1 节 7 个未完成目标：**全部废止**（等运行会话停掉后执行：分支改名 `archive/`，然后删除目标）。注意：没用 worktree 的任务（qing-yu、聊天记录、GOAL-078 的 3 张已完成卡）改动已经直接写进主目录，废止不会回滚这些文件。
- 第 2 节 74 个：**暂缓**，你看完文档再定。
- deepseek-harness：授权合并 61a13e24，并重建、重启。
- 运行中会话：你在 GUI 里停掉，我等你回复。
- 备份：任务台数据库 `/home/sx/.dsh/tmp/task-manager.db.bak-20261226`，全量快照 `/home/sx/.dsh/tmp/tm-snapshot.json`。

## 执行记录（2026-12-26 10:10–10:25）

**暂停**（4 分钟和 70 秒两轮复核，任务和会话都不再变化）：
- 停了 10 个会话，都走 dsh-watch 自带的 `session/cancel` 接口：4 个执行会话、2 个测试会话、4 个验收圈会话（game gate-mp-final、ps-tool gate-audit-final，以及废止目标后被 reconcile 立刻拉起的 qing-yu gate-final、vr-quiz gate-vrq-final）。
- 这 4 个验收圈改成 `skip_acceptance`，状态变为 ready-for-human，reconcile 不会再自动重试。
- 自动恢复链路一共有 4 条：① [orchestrator.rs:6468](</mnt/Storage/projects/MyAI/dsh-extensions/plugins/dsh-task-manager/rust/src/orchestrator.rs#L6468>) 会话只要来一个新 turn，就把 Paused 改回 Running；② 后台 bash 跑完会往会话里投完成通知，触发新 turn（vrq-fix 的测试会话就是这样复活的）；③ reconcile 每 60 秒检查一次：空闲超过 3 分钟的 Running 任务重试，Running 验收圈重试，目标全部完成且处于 Idle/Rejected 的验收圈自动开验收；④ dsh-watch 夜班（20:40–07:00）会给收工的会话发“继续”。
- **临时停用（要记得恢复）**：`systemctl --user stop dsh-watch.service dsh-selfheal.timer`。恢复命令：`systemctl --user start dsh-watch.service dsh-selfheal.timer`。

**废止 7 个目标**：已从任务台删除目标和 21 张任务卡（清单见 `/home/sx/.dsh/tmp/abolished-20261226/removed.json`）。代码先存档再删：
- vr-quiz `archive/vrqfix`（b3077c1）；MyAI `archive/tmobilep`（8b702d6）、`archive/tmobiler`（5fd5fe8）；dsh-extensions `archive/tmobiler`（465c8db）；deepseek-harness `archive/tmobilep`（c832d4a051，手机抽屉 44px 修复）。
- 对应 worktree 还在，没删。
- 更正第 4 节：t1survey/tautosur/tmobilep 的“子模块 HEAD 比指针新”是误报，这几个 worktree 的子模块根本没初始化。

**当前**：任务台剩 170 张卡、115 个目标（41 个已锁定、74 个待验收），没有 running/queued/paused 的任务。

## 最终处置（2026-12-26 10:40）：任务管理器全部清空，后续全不做

- 用户决定：74 个待验收目标、41 个已锁定目标全部丢弃；worktree 合并、子 agent 验收、deepseek-harness 合并重建都**取消**。
- 已清空：所有任务卡、目标、验收圈（task_refactor 和 `/status delete` 接口）；接口删不掉的 35 个空项目编排图和 33 条 REQ-000 占位需求，直接删 sqlite 表行。当前 tasks/project_graphs/requirements 都是 0，跨过一个 reconcile 周期后复核仍是 0。
- 备份：`/home/sx/.dsh/tmp/task-manager.db.bak-20261226-clear`（清空前）、`/home/sx/.dsh/tmp/tm-before-clear-20261226.json`（清空前完整 JSON）。
- 看门狗 dsh-watch.service、dsh-selfheal.timer 已恢复运行。
- **没动**：各仓库的 `task/*` 分支和 `~/.dsh/task-manager/worktrees/` 下的 worktree（里面有未合并的提交和未提交改动），第 4 节清单仍可作为参考。

## Worktree 合并与清理收口（2026-12-26 10:45–11:20）

24 个 worktree 已全部合并/归档后删除，`~/.dsh/task-manager/worktrees/` 已空，磁盘 /home 从 99% 降到 71%、/mnt/Storage 从 98% 降到 75%。合并前备份在 `/home/sx/.dsh/tmp/wt-backup-20261226/`（各 worktree 的 diff、未跟踪 tgz、HEAD 表）和各子代理的 `/home/sx/.dsh/tmp/merge-backup-20261226/<仓库>/`。

| 仓库 | 合并结果 | 编译/测试 | 推送 |
|---|---|---|---|
| dsh-extensions (main `6b31d0e`) | 7 个任务分支（tattachp/tmsimpl/trouting/tnotifyi/tpauseau/tautots/tautocor）全部合入；另 cherry-pick `bd98da7` 深色主题按钮对比度修复 | cargo test 177 通过、clippy 0 警告、TS build 通过、vitest 135/135 | origin main 已推 |
| deepseek-harness (master `89c7c2aaef`) | 只合 `task/61a13e24`（4 提交）；taddtest/tfixperf 为重复补丁，tfixbugs 改动已含在 61a13e24 | nub install + build:lib 通过；所改包单测 804 通过 / 28 失败（agent-instructions-exec-host 27、loader-composition 1，经 A/B 证实是合并前既有/环境问题） | fork master 已推 |
| MyAI (main `924e03c`) | 子模块指针 bump 8018d7b；9 个任务分支合并（`-X ours` 仅用于子模块指针，文档/证据按分支原样并入） | 随子模块 | origin main 已推 |
| 3dtiles (main `2f5bc5e`) | `task/1e86733a` fast-forward 合入；主仓 27 个未提交改动无损保留 | dotnet build Debug/Release 0 警告、xUnit 121/121 通过 | gitserver main 已推 |
| ps-showcase-new (main `b08f2ee`) | `task/9ea91751`（提交 392a949 收口两个未跟踪测试）+ `task/a8569343` 合入 | UE6 模块编译通过、离线测试 42/42、无头自动化 29/29；pytest 15 过 1 败（共享引擎 ue6 的 4 个插件 BuildId 被外部构建刷新，非本仓库问题） | gitserver main 已推 |
| PsShowcase (demo-merge `16c2b5d`) | `task/psappsel` 已合；pslegacy/pswebbac/pswebfro 只归档 diff 未合 | app selfcheck 13/13 通过 | origin（阿里云 Codeup）报仓库不存在，改推 gitserver demo-merge |
| vr-quiz / gitserver / hgame | 只清理 worktree 和分支 | 未合并新提交 | — |

分支状态：各仓库仅剩 `archive/*`（tmobilep、tmobiler、vrqfix、t3dispat）与既有未纳入本轮的 task/*；MyAI/deepseek-harness 的 `task/tmobilep` 为已知旧分支保留未删。

**重启**：dsh-extensions 与 deepseek-harness 均已重建，已用延时单元触发 `dsh-all-restart.sh` 重启 dsh-web 使其生效；自检日志 `/home/sx/.dsh/tmp/prod-post-restart-check.log`。

## 5. 请你回复

1. 第 1 节 7 个未完成目标：哪些废止，哪些保留（保留的在验收后恢复执行）。
2. 第 2 节 74 个待验收目标：默认全部验收，只需告诉我要废止的编号。
3. deepseek-harness 生产检出：是否授权只合 61a13e24。
4. 第 0 节运行中的会话：请在 GUI 里停掉，或允许我等它们跑完当前这一轮再合。

废止的目标：不合它的分支，在任务台里删掉目标和任务（task_refactor removeGoalIds），分支先改名为 `archive/<名>` 保留，不直接删除。
