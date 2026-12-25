# 卡住任务主动提醒调研与设计（t-notify-survey）

- 任务 ID：`t-notify-survey`（goal：`goal-stuck-task-notify`）；工作区：`/home/sx/.dsh/task-manager/worktrees/tnotifys`（分支 `task/tnotifys`，严禁自动 merge）
- 日期：2026-12-17；性质：**只调研与设计**（未改功能代码、未改配置、未重启服务、未发送测试通知）
- 数据快照：`~/.dsh/task-manager/task-manager.db` 及 WAL 在 16:01 复制到 `~/.dsh/tmp/notify-survey/` 后分析；时间为 UTC+8
- 原始证据：同目录 `evidence/`（`survey.txt`、`counts-and-sound.txt`、`gates.txt`、`desktop-probes.txt`、`code-and-version-probes.txt`、`dsh-web-env.txt`）

## 0. 结论摘要

1. **当前卡住面**：164 张任务卡里 `waiting 1 / paused 2 / failed 0 / queued 92 / running 47 / done 22`；另有 20 张已完成但用户未确认、1 张 `needsReview`；92 张排队中 79 张直接依赖未完成（隐性阻塞）。81 个验收圈中 `ready-for-human 3 / running 4 / idle 74`，其中只有 1 个 `ready-for-human` 圈仍有未通过目标决策（另 2 个决策已 accepted，状态残留），4 个 `running` 外环正在跑验收会话。
2. **机制阻塞点**：任务台 Rust 调度层已有完整的阻塞/暂停状态，但**没有任何主动通知出口**——`task_question`、开发↔测试熔断（3 轮）、验收会话未提交裁决（nudge 1 次后 Blocked）、验收外环熔断（2 轮）、最高档重试失败、`reconcile` 自动续跑失败、阻塞/暂停/失败/硬验收门导致的下游依赖阻塞，都只落在 DB 与页面卡片上；页面只能靠人打开任务台或看绿点。
3. **现有通知渠道**：唯一在用的任务外通知是 `dsh-guard` 的 `notify-send -a dsh-guard -u critical`（只覆盖会话越界规则，不感知任务台）。通知守护进程 swaync 0.12.7 在跑，但**当前 DND 开着（`swaync-client -D` = true）且积压 29 条**，配置里三档 timeout 都只有 3 秒——直接加 `notify-send` 很可能只进通知中心、看不到弹窗。
4. **现成不抢焦点渠道**：ps-tool 的 `pstool-desktop --notice <文本> [--position] [--margin] [--seconds]` 已是 380×96 轻量通知卡：`app-id=pstool-notice`、`focus:false`、niri 规则 `open-floating true` + `open-focused false`（`~/.config/niri/config.kdl:195-199`）、点击关闭、定时自退，**不依赖 swaync/DND**。它可作为“需要人介入”的弱打断提醒，再配 GUI 持久 Alert Center + 侧栏未读形成闭环。
5. **关键环境坑**：当前 `dsh-web.service`（PID 3131685，13:46 启动，早于 16:56 更新的 `prod-desktop-env.sh`）进程环境里 `WAYLAND_DISPLAY=wayland-5`、`NIRI_SOCKET=/run/user/1000/niri.wayland-5.2723542.sock` 指向已不存在的 agent 桌面 socket；生产桌面实际是 `wayland-1`（`niri.wayland-1.3797.sock` 活着）。**从 dsh-web/core 继承环境直接 spawn Wayland 浮窗会落到错误/死桌面**；外发必须显式钉生产桌面（`PROD_*` 或解析存活的 `niri.wayland-1.*.sock`），走 D-Bus 的 `notify-send` 不受影响。
6. **方案核心**：Rust 核心新增**状态谓词派生的 Alert**（重启/重放幂等），稳定 `key` 去重、持久化投递/已读状态；分 `urgent / attention / info` 三级，只对 `attention+` 发非抢焦点桌面提示；依赖阻塞按项目+根因聚合；已读或底层条件消失自动关闭；与 `goal-paused-task-cause` 共享自动暂停来源语义、与 `goal-task-auto-full` 保持谓词兼容。

## 1. 卡住任务与阻塞点现状

### 1.1 快照总量

| 维度 | 数量 | 说明 |
|---|---:|---|
| 任务总数 | 164 | 31 个项目编排图 |
| queued | 92 | 其中 85 张有 `dependsOn`，79 张直接依赖未 done |
| running | 47 | 全部 `updated_at` 超过 30 分钟；但 `updated_at` 不是心跳（只在状态变更时写），不能据此判定卡住，见 §1.3/§1.4 |
| waiting | 1 | 见下 |
| paused | 2 | 见下 |
| failed | 0 | 机制存在（reconcile 重试上限/测试熔断等可走到 Failed/Paused），当前无 |
| done | 22 | 其中 20 张 `acknowledged=false`（待确认），1 张 `needsReview=true`（`t-inventory`） |
| 验收圈 | 81 | `idle 74 / running 4 / ready-for-human 3`；`blocking=true` 44 个；带 `manualGuide` 3 个；带非空 `deviceNotes` 0 个 |
| 暂停的目标圈 | 0 | `GoalNode.paused` 当前为空，但机制存在 |
| 未答问题 | 1 | 同时是 `blocking=true`（挂在 waiting 任务上） |

### 1.2 当前真实卡住/待介入实例（快照）

- **唯一 `waiting`（阻塞问题）**：`02f7edfb-d8e9-4ca6-ac0a-4f8808e4ec02`（ps-showcase-new，Rust 桌面端与网页端体检）——`task_report(status=done)` 被模型升级阶梯配置拦截（需 ≥2 档模型才能给测试会话分配更高一档模型），执行会话挂出阻塞问题并写 `pause_reason`；下游 `04b9d147-…`（契约核对汇总）因此不能开跑。典型“配置缺口卡任务”，用户不翻任务台就不知道。
- **`paused` ×2**：
  - `787f9624-c9d5-4dfb-a0d5-0ebb438c0fc1`（System，盘点项目结构/性能）——`pause_reason=盘点成果已交付两轮（第二轮回执确认无变化），停止重复重试`，`auto_retries=1`。系统自动暂停/静默暂停类，正是 `goal-paused-task-cause` 在查的问题。
  - `q-wx-names`（聊天记录回填微信群名）——`pause_reason=用户回复指向先修复并扩展 agentdesk…待 agentdesk 修复后再继续`，外部前置依赖/人工回复指示的暂停。
- **已完成待确认 20 张**：`t-sa-secrets`、`0cd7f8fd-…`、`t-sa-docs`、`b7b8c1c0-…`、`c76d2533-…`、`t-inventory`（needsReview）、`38d35f30-…`、`43717eb7-…`（report_status=reply 而非正式 report）、`audit-perf`、`5b0f4053-…`、`t-audit-survey`、`7b8f73cb-…`、`t-ad-survey`、`2221d310-…`、`46678dfc-…`、`3099949b-…`、`audit-func`、`q-oldqq-recon`、`t1-survey`、`t-obs-explain`。目前仅绿点/未读，无任何离线提醒。
- **验收卡住面**：`ready-for-human` 共 3 个——
  - `/home/sx/projects/qing-yu` 的 `gate-audit`（体检报告与问题清单评审，非硬门，有 `manualGuide`，无决策）→ **真正在等人工验收**；
  - `/mnt/Storage/归档/docs-moved-合并-20261129/boundless-immortal-path` 的 `gate-audit-soft`、`/mnt/Storage/归档/min/资料` 的 `gate-final-hard`：`ready-for-human` 但对应目标决策已 `accepted`（后者 skip=true 硬门），`is_goal_ready_for_gate` 判定无需再提醒——**提醒规则必须用“done 且未 accepted 的目标”而非只看 `acceptanceState`**，否则假提醒。
  - 另有 4 个 `running` 验收圈（法律、vr-quiz、hoja、gitserver）在外环验收中；若卡死/长时间不出裁决会走 nudge→Blocked，应被“未响应/无裁决”规则覆盖。
- **排队阻塞**：79 张 queued 未满足直接依赖（例：`t-notify-impl` 等 `t-notify-survey`、`t-auto-core` 等 `t-auto-survey`、`t-sa-verify` 等 3 张 running、`t-final-report` 等）。多数是正常等待上游，不应逐条打扰；只有根因可行动时才聚合提醒（§3.3）。
- **设备/头显**：当前没有任何任务有结构化设备/头显等待字段；`manualGuide.deviceNotes` 全为空。相关仅有 `~/.dsh/bin/vr-headset-probe.sh`（手动 `adb connect 192.168.1.5:5555` 只读抓 PICO 设置，不判在线状态、未接调度）与任务标题/正文文本（如 `46678dfc-…` “需头显目视清单”）。

### 1.3 dsh-task-manager 可触发阻塞点（代码证据）

状态机：`queued → running → waiting → paused → done / failed`（`rust/src/models.rs:18-46`）。

| # | 阻塞点 | 触发条件/状态 | 代码位置 | 目前是否有提醒 |
|---|---|---|---|---|
| 1 | `task_question`（非阻塞/阻塞） | `add_question` 总置 `waiting`；`blocking=true` 同时写 `pause_reason=问题文本`；`has_open_questions/has_open_blocking_questions` 判未答 | `orchestrator.rs:1541-1576`、`models.rs:220-230` | 无（仅卡片/筛选/侧栏待回复） |
| 2 | 回复后恢复 | 所有问题答完且执行会话在 → `running`；从 done 唤醒也重开 | `orchestrator.rs:1578-1645` | — |
| 3 | 开发↔测试驳回熔断 | 测试会话 `task_report(verdict=reject)` 且 `test_round >= MAX_TEST_ROUNDS(3)` → `paused` + blocking question | `orchestrator.rs:1930-1956`、`models.rs:144` | 无 |
| 4 | 测试/验收会话结束未提交裁决 | 回复未调 `task_report(verdict)`/`task_acceptance_submit`：先 nudge `MAX_VERDICT_NUDGES(1)` 次，仍无 → 任务 `paused`，或验收圈 `Blocked` + 任务 `paused` + blocking question | `orchestrator.rs:4970-5084`、`models.rs:144-146` | 无 |
| 5 | 验收圈就绪待人工验收 | `submit_acceptance(pass)` 校验人工测试文档 → `AcceptanceState::ReadyForHuman`，通知项目管理器（会话内） | `orchestrator.rs:3393-3503`、`graph.rs:476-489` | 仅会话/面板 |
| 6 | 验收外环熔断 | `reject` 且 `acceptance_round >= MAX_ACCEPTANCE_ROUNDS(2)` → `Blocked` + 关联任务 `paused` + blocking question | `orchestrator.rs:3593-3669`、`models.rs:145` | 无 |
| 7 | 最高档模型仍失败 | 验收会话 reconcile 在最高档连续失败 `MAX_AUTO_RETRIES(3)` 次 → 任务 `paused` + blocking question（`GateReconcileAction::BlockAtTop`）；普通执行类似会重试/升级/失败 | `orchestrator.rs:4728-4777`、`4930-4996` | 无 |
| 8 | 暂停/依赖阻塞传播 | `goal_own_issue` 识别目标 paused、任务 failed/paused、waiting 且有 blocking 问题 → 上游阻塞；`select_ready_tasks` 跳过 `dependsOn` 未全 done / 目标未 ready / 硬门未满足的 queued；目标 `paused` 也跳过 | `graph.rs:429-453`、`492-554`、`559-582`、`586-638`、`458-473` | 无（79 张 queued 静默等待） |
| 9 | 自动暂停/静默暂停 | 多处 `Status::Paused` + `pause_reason`：测试熔断、验收熔断、无裁决、最高档失败、重复重试停止、重构暂缓等；**没有 pause_origin（人工/系统）字段** | `orchestrator.rs:1930-1956, 3650-3661, 4762-4774, 4996-4998, 7582` 等；`t-pause-audit` 正在查 | 无 |
| 10 | 巡检停摆重试上限 | `reconcile` 由 TS 每 60s 触发（`src/index.ts:31,498-509`）；Rust 默认 `idle=180_000ms`、`limit=50`，probe 会话；无活动续跑/重试，`MAX_AUTO_RETRIES=3` 后 failed 或被上面规则暂停；空目标 nudge 用内存冷却（重启丢失） | `orchestrator.rs:38-42, 4412-4438`、`models.rs:15`、`index.ts:31,494-512` | 无 |
| 11 | 已完成待确认 / needsReview | `status=done && !acknowledged`（`is_awaiting_acceptance`）；`needs_review` 独立标记；`acknowledged` 在 `POST /status` 确认后置 true | `models.rs:207-234` | 仅 UI 绿点/未读 |
| 12 | 验收圈待办残留 | 决策已 accepted 的 gate 仍可能停在 `ready-for-human`（快照 2 例） | `graph.rs:481-489` | — |
| 13 | 设备/头显等待 | **无结构化字段**；仅 `ManualAcceptanceGuide.deviceNotes` 自由文本（当前全空）、任务文本、`vr-headset-probe.sh` | `models.rs:330-358`、`~/.dsh/bin/vr-headset-probe.sh:5-27` | 无 |
| 14 | 外部触发/收件箱 | `POST /trigger` 与 `inbox/` 扫描，经 `processed_triggers` 去重后交大管理器路由 | `http.rs`、`store.rs:mark_trigger_seen` | 无 |

补充：HTTP 路由有 `state/context/dispatch/tasks/start/answer/status/graph/action/routing/sidebar-done/trigger/reconcile`；`TaskPanel` 5s 轮询 `/state`（`src/client/TaskPanel.tsx:47`）。`README.md` 8 个 LLM 工具已含 `task_question`/`task_report`/`task_acceptance_submit`。

### 1.4 现状缺口小结

- **没有离页提醒**：页面关闭/最小化/用户在别的工作区时，`waiting/paused/验收就绪/Failed/待确认` 全部静默。
- **`updated_at` 不能当心跳**：running 任务只在状态变更时写 `updated_at`，47 张全部“超过 30 分钟”不代表卡住；判活要沿用 `reconcile` 的 `bridge.probe_session` / `get_goal_phase` / 活跃轮次。
- **状态字段不足区分人工/系统暂停**：`pause_reason` 是自由文本，需要与 `goal-paused-task-cause` 协作补 `pause_origin`。
- **验收 STATE 假象**：`ReadyForHuman` 不一定还要人动作，要用 `is_goal_ready_for_gate` 逐目标筛；`Blocked/Rejected` 才是明确介入信号。
- **DND 与超时问题**：swaync DND 开着、timeout 3s，靠 `notify-send` 不可靠；需要非抢焦点自绘浮窗或 GUI 持久层兜底。
- **环境错位**：dsh-web 当前 Wayland 变量指到死 socket，外发 GUI 通知必须显式钉生产桌面环境（§2.2）。

## 2. 本机现有通知渠道盘点与不抢焦点规矩

### 2.1 渠道清单

| 渠道 | 现状/证据 | 可达性 | 不抢焦点 | 局限 |
|---|---|---|---|---|
| 任务台 GUI（Alert Center/横幅/未读点） | `TaskPanel.tsx:47` 5s 轮询；`styles.ts:77-100` 有 banner/badge/unread-dot；`sidebar-done` 持久化绿点；`Toast.tsx` 只是页内组件；web 包内**没有** `new Notification`/`Audio` 用法（仅 Electron 桌面壳 `apps/desktop/src/update-attention.ts:43` 用 Notification） | 页面开着才看得到；不依赖 DND | 是（页内） | 关页/最小化不可达 |
| `dsh-guard` 桌面通知 | `~/.dsh/bin/dsh-guard.py:294-308` 调 `notify-send -a dsh-guard -u critical`；`deploy/systemd-user/dsh-guard.timer` 每分钟 | 与任务台无关，只处理自身规则命中 | 是（swaync 弹窗） | 不感知任务；DND 下被压；记 `~/.dsh/guard/findings.jsonl` |
| swaync 0.12.7 / freedesktop Notifications | PID 3941，D-Bus `org.freedesktop.Notifications`；waybar `custom/notification` 订阅 `swaync-client --subscribe-waybar`（`~/.config/waybar/config-niri:122-127`） | 系统通知中心 + waybar 计数 | 是 | **当前 `swaync-client -D` = true（DND 开），`-c` = 29 条积压**；`~/.config/swaync/config.json` 三档 timeout 均 3s，太短；`notify-send` 不会醒目 |
| `notify-send` 0.8.9 | 支持 `-u`、`-a`、`-p/--print-id`、`-r/--replace-id`、`-A/--action`（配 `-w`）、`-h`、`--id-fd`；`gdbus` 可用 | 走 swaync；`-p` 记 id 后可 `CloseNotification` | 是 | 受 DND/3s timeout 影响；需 D-Bus 会话总线（dsh-web 当前有 `DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus`） |
| `pstool-desktop --notice` 浮窗 | `pstool-gpui/src/main.rs:5-8,32-62,190-238`：`--notice <text> --position <九宫格> --margin <px> --seconds <s>`；380×96 卡；`app_id=pstool-notice`；`focus:false`；点击关闭；`seconds>0` 定时自退；默认右上/margin 20 | 直接开自有 Wayland 窗口，**不依赖 swaync、不受 DND 影响** | 是（niri `open-floating true` + `open-focused false`，`~/.config/niri/config.kdl:195-199`） | 每次调用起短命进程/窗口，不能原地更新/带按钮；跨仓依赖 ps-tool；必须指到生产桌面 socket；无历史 |
| 声音 | `canberra-gtk-play`、`pw-play`、`paplay`、`ffplay`、`mpv`、`gst-launch-1.0` 均已装；`/usr/share/sounds/freedesktop/stereo/*.oga`（含 `message-new-instant.oga`、`bell.oga`、`dialog-warning.oga`） | 本机可播 | 不改变焦点 | 目前全仓没有通知/脚本用声音；扰人风险高，默认应关闭、可配置 |
| niri 原生弹窗 | 无内建 notify 协议；niri 负责窗口规则，通知走 swaync 或自定义 app-id 窗口 | — | — | 不能依赖 niri 自己弹窗 |
| `dsh-view`/desktop 面板（10005）等 | 仅观察台，无通知语义 | — | — | 不采用 |

### 2.2 环境与 DND 细节（实现前必须处理）

- **生产桌面**：`~/.dsh/bin/prod-desktop-env.sh:14-15,64-72` 固定 `PROD_WAYLAND_DISPLAY=wayland-1`、`PROD_DISPLAY=:0`、`PROD_NIRI_SOCKET=/run/user/1000/niri.wayland-1.3797.sock`；`dsh-web-launch.sh:3-23` 修好后以 `env -u BASH_ENV` + `dsh_prod_env_pin` 启动 `dsh-web`。
- **当前例外**：运行中的 PID 3131685（13:46 启动）环境是 `WAYLAND_DISPLAY=wayland-5`、`DISPLAY=:4`、`NIRI_SOCKET=/run/user/1000/niri.wayland-5.2723542.sock`（该 socket 已不在 `ls` 列表，死了）。**外发代码不能假定继承 env 正确**：spawn `pstool-desktop --notice` 时显式设置 `WAYLAND_DISPLAY=wayland-1`（或 `PROD_WAYLAND_DISPLAY`）、`DISPLAY=:0`、`NIRI_SOCKET` 为活着的 `niri.wayland-1.<pid>.sock`；`notify-send`/`swaync-client` 走 `DBUS_SESSION_BUS_ADDRESS`，不受影响。注意 `pstool-desktop` wrapper（`~/.local/bin/pstool-desktop`）把 stdout/stderr 重定向到 `~/.local/state/pstool/psvoice.log`，失败要查该日志。
- **DND**：`swaync-client -D` 当前 true、`-c` 29。DND 开启时 `notify-send` 弹窗被隐藏但仍进通知中心与 waybar 计数——只能当“历史/角标”，不能当“可达主通道”。
- **GUI URL**：DSH Web GUI `http://127.0.0.1:10001`（`dsh-web.service`），任务台面板在其中；目前没有从通知直链某张任务卡的现成路由（Alert Center 内点开对应卡片即可）。

### 2.3 不抢焦点的桌面规矩（现状依据）

- niri 窗口规则：`UnrealEditor`、`zenity`、嵌套 `niri`、`pin`、`pstool-voice`、`pstool-notice` 全部 `open-focused false`；仅文件选择器 `hoja-picker` 为“点了没反应”用 `open-focused true`（`~/.config/niri/config.kdl:134-199`）。通知类窗口应归 `open-floating true` + `open-focused false`。
- 用户级 AGENTS：浏览器/ego 不许抢前台（`Target.activateTarget` 已丢弃、新 tab `background: true`）；后台窗口控制只走 agent 座位、禁 `wtype`、不读剪贴板；通知更不应调 `niri msg action focus-window`、不切 workspace/tab、不移动指针。
- 已有例外：`orchestrator.rs:360-392` 的 `reveal_launched_window` 在“一键启动人工验收”时对新建窗口执行 `niri msg action focus-window`（用户主动点击触发，可接受）；主动提醒完全不走这套。
- Agent 桌面钩子 `agent-shell-env.sh` 当前会清空显示变量（本次命令都提示“agent 桌面未就绪”）；后台任务 spawn GUI 程序不能依赖 shell 继承的 `$WAYLAND_DISPLAY`。

### 2.4 通道选型（选项光谱：保守 → 常规 → 激进 → 极端）

| 档位 | 做法 | 优点 | 翻车点 | 可逆性/止损 |
|---|---|---|---|---|
| 保守（只做 GUI 内 Alert Center/侧栏未读） | 不加任何 OS 弹窗 | 零打扰、最简单 | 用户不看页面就永远不知道 20 张 done 待确认和验收卡住；“主动提醒”名不副实 | 随时可删；但没达成目标 |
| 常规（GUI + `notify-send` 走 swaync） | 复用 dsh-guard 同款 `notify-send -u normal/critical` | 零新组件，通知历史/waybar 自然融入 | **本机 DND 开着 + timeout 3s = 基本静默**；用户不关 DND 看不到 | 改配置/关 DND 即恢复；仍不满足“可达” |
| **激进（推荐）**：GUI 持久 Alert Center + `pstool-notice` 非抢焦点浮窗（仅 attention/urgent、聚合、无声默认）+ `notify-send -p` 存档/waybar 计数 | 三条通道互补，DND 也能看见关键提醒，焦点不变 | 跨仓依赖 ps-tool 二进制与生产 Wayland socket 环境；浮窗无按钮/不能原地更新（靠单飞+聚合规避） | 配置可开关；浮窗进程超时退出；出问题退回 GUI + notify-send 不影响调度 |
| 极端（不用） | 反复弹窗、循环声音、自动切 workspace/聚焦任务台、不入队直接顶屏 | “一定看见” | 打断输入、违反不抢焦点红线、容易反感 | 不可取 |

**推荐激进档，但设护栏**：`urgent/attention` 才出浮窗；窗口停留约 8s、不抢焦点、不置顶抢占输入；同一时刻最多 1 个浮窗；每 30s 至多 1 个、每小时至多 4 个；`info` 只进 Alert Center/waybar；声音默认关闭、开启后仅 `urgent` 且非静默时段且 DND 关时播放。

## 3. 主动提醒方案设计

### 3.1 目标与非目标

- 目标：任何“流程会卡住、需要用户介入或明确注意”的状态，在 1 个巡检周期（≤60s，状态写操作可即时）被发现、去重、按严重度走渠道，不抢焦点、不刷屏；用户看过/处理后可消警；底层条件解除自动消失；重启/多实例不重复轰炸。
- 非目标：本轮不改功能代码；不自动处理/恢复卡住任务（属 `goal-task-auto-full`）；不重写调度状态机；不做跨机器/手机推送；不抢前台、不接管键鼠。

### 3.2 Alert 数据模型与稳定 key

Rust 核心（dsh-task-manager-core）新增派生层：输入 `tasks[] + graphs[] + device probe 结果 + now`，输出活动 Alert；再叠加持久化的投递/已读状态。

```ts
interface Alert {
  key: string            // 稳定身份；同一 key 只提醒一次（+节流重复）
  kind: 'acceptance_ready' | 'acceptance_blocked' | 'waiting_question' | 'auto_paused'
      | 'failed' | 'retry_cap' | 'no_verdict' | 'done_needs_review' | 'device_offline'
      | 'dependency_digest' | 'stalled_retry'
  severity: 'urgent' | 'attention' | 'info'
  project: string; taskId?: string; gateId?: string; goalId?: string
  title: string          // 短标题（任务/验收圈名）
  detail: string         // 卡在哪 + 下一步（≤160 字）
  firstSeenAt: number; updatedAt: number
  ackedAt?: number; snoozedUntil?: number; resolvedAt?: number
  notifyCount: number; lastNotifiedAt?: number; nextRemindAt?: number
}
```

**稳定 key 规则**（同一问题不因 60s 巡检重复弹；内容变化才算新问题）：

- 验收待人工：`gate-ready:<project>:<gateId>`（同一 gate 内新增待验目标不重复弹；`acceptanceRound` 或 `manualGuide.updatedAt` 变化视为新一轮）
- 验收圈 Blocked/熔断：`gate-blocked:<project>:<gateId>:<acceptanceRound>`
- 测试/开发熔断或无裁决暂停：`paused:<taskId>:<pauseReason摘要或testRound>`（若 `pause_origin` 落地则带上 round）
- 阻塞问题：`question:<taskId>:<questionId>`；多个未答阻塞问题合并为该 task 一条，按最早问题计
- 最高档重试失败/自动续跑上限：`retry-cap:<taskId>:<phase>:<epoch>`（epoch 用首次进入该暂停的 pausedAt 或 updatedAt 分桶，防抖动重复）；若最终状态已由 paused 覆盖则合并为同一条，不重复通知
- 失败：`failed:<taskId>:<report.at>`
- 已完成待确认：`done-needs-review:<taskId>`（仅 `needsReview=true` 或报告 status 非 done；“普通 done 未确认”只进 UI 计数，不弹）
- 依赖阻塞：`dep-root:<project>:<rootCauseKind>:<rootId>`（按根因聚合，不按 79 张下游逐条）；纯等待正常 running 上游时不生成 Alert
- 设备离线：`device:<taskId>:<deviceId>:<waitSince>`；同一设备整个项目离线可再聚合为 `device-proj:<project>:<deviceId>:<since>`
- 自动暂停：`auto-paused:<taskId>:<reasonHash>`（若 `pause_origin=user` 则**不生成**）

持久化：新建 SQLite 表 `alert_state`（STRICT，主键 `key`）：`key TEXT PK, alert_json TEXT, first_seen_at INTEGER, last_seen_at INTEGER, last_notified_at INTEGER, notify_count INTEGER, acked_at INTEGER, acked_by TEXT, snoozed_until INTEGER, resolved_at INTEGER, resolve_reason TEXT`；另有 `meta['notify_config']` JSON。活动 Alert 永远由当前 tasks/graphs 重新派生，`alert_state` 只存投递/已读/节流历史——重启、升级、状态重放都幂等。

HTTP/RPC（新增，保持面板 5s 轮询成本低）：`GET /alerts`（或并入 `GET /state` 的 `alerts` + `alertCounts`）、`POST /alerts/ack { key }`、`POST /alerts/ack-all`、`POST /alerts/snooze { key, minutes }`；内部 `notify_tick` 在 `reconcile` 末尾及状态写操作后调用。

### 3.3 覆盖范围与规则矩阵

| 规则 | 严重级 | 检测谓词（现有字段） | 首次/重复提醒 | 自动消除条件 | key |
|---|---|---|---|---|---|
| 验收圈待人工验收 | `urgent` | 存在 gate 且 `is_gate_ready_for_human(gate)` 且存在目标满足 `is_goal_ready_for_gate(gate,gid,tasks)`（done 且未 accepted；**不要只看 acceptanceState**） | 立刻（新 gate ready 即发）；未已读 +30min/+2h，最多 3 次 | 所有目标 gate.decisions accepted，或 gate skip/删除/项目清空 | `gate-ready:...` |
| 验收圈被阻塞（外环熔断） | `urgent` | `gate.acceptance_state == Blocked` 或关联任务 `paused` 且 pause_reason 提到验收圈/外环；blocking 门还会卡下游 | 立刻；+30min/+2h，最多 3 次 | 人工重跑验收/跳过自动验收/验收通过或 gate 删除 | `gate-blocked:...` |
| 验收打回上限 | `urgent` | `acceptance_round>=MAX_ACCEPTANCE_ROUNDS(2)` 后的 Blocked + 关联任务 paused + blocking question（与上一行合并为最紧一条） | 同上 | 同上 | 并入 `gate-blocked` |
| `waiting` / `task_question` | blocking：`urgent`；非阻塞：`attention` | `t.has_open_questions()`（`Status::Waiting` 或仍 running 有未答问题）；`has_open_blocking_questions` 定级别；含 needs_review 熔断问题 | 新问题立刻（10s 聚合窗）；未答 +15min/+2h，最多 3 次 | 问题 answer 非空；任务关闭/删除 | `question:<taskId>:<最早未答qid>` |
| 未响应超时 / 自动续跑 | `attention`（失败或暂停后升级 `urgent`） | `reconcile` 报告 idle≥180s 触发重试（`auto_retries>0`）先只记录；达到 `MAX_AUTO_RETRIES(3)` 转 failed/paused、或升级最高档、或暂停属于熔断类时提醒；不能拿 `updated_at` 判活 | 升级/触顶立刻；后续按暂停/失败规则 | 会话恢复活动/重试成功/人工继续 | `retry-cap:<taskId>:<phase>:<epoch>` |
| 自动暂停 | `urgent` | `status==Paused` 且 `pause_origin` 为 system（协调字段；未落字段前仅匹配已知自动原因特征：测试/验收熔断、未提交正式裁决、重试上限后仍失败、停止重复重试、重构暂缓，且排除用户刚点 pause） | 立刻；+30min/+2h 最多 3 次 | 恢复 running/queued/done；人工继续 | `auto-paused:<taskId>:<reasonHash>` |
| 失败 | `urgent` | `status==Failed`（含重试上限转 failed） | 立刻；+30min 一次，最多 2 次 | 重试成功/重新执行/删除 | `failed:<taskId>:<at>` |
| 已完成待确认（needsReview） | `attention` | `status==Done && (needsReview || report.status not in (done, test-pass))` | 立刻；+2h 一次，最多 2 次 | `acknowledged=true` 或删除 | `done-needs-review:<taskId>` |
| 普通已完成未确认 | `info`（不单发 OS） | `is_awaiting_acceptance()` 且非 needsReview（当前 20 张） | 只进 Alert Center 汇总“N 张已完成待确认”+ 侧栏计数；不 popup 不声音 | ack | `done-digest:<project>` |
| 依赖阻塞（下游 queued） | `attention`（根因 urgent 时继承） | queued 任务 `is_task_dependencies_met=false` 或目标 `is_goal_ready_to_run=false` 的**根因**是 blocking question / paused / failed / hard gate 未满足 / 验收打回；纯等 running 上游不算 | 根因首次出现立刻聚合一条：按 `project × rootCause` 汇总下游数量（例：“项目 X：3 个下游卡在阻塞问题「…」”）；+60min 一次、最多 2 次；**绝不逐任务刷 79 条** | 根因解除（恢复/答复/门通过）或下游自然开跑 | `dep-root:<project>:<kind>:<rootId>` |
| 依赖纯等待（无根因） | 无（只 UI 显示前置阻塞） | 下游 queued 但所有上游只是 queued/running 且无暂停/失败/阻塞问题/硬门未满足 | 不提醒 | — | — |
| 设备/头显不在线 | `attention`（任务明确等设备时 `urgent`） | 新增 `waitOn`/设备探针（§3.4）：`offline` 持续超过 grace（默认 5min）；或验收 `manualGuide.deviceNotes` 非空且 gate ready-for-human（附“需要设备：…”提示，随验收提醒合并） | 离线超 grace 立刻；+30min/+2h 最多 3 次；上线立即消警 | 探针 online 或任务/验收关闭 | `device:<taskId>:<deviceId>:<since>` |
| 自动决策摘要（对接 auto-full，可选） | `info` | 未来 `goal-task-auto-full` 自动决策/默认项/超时降级产生记录时 | 只进 Alert Center 摘要（按项目/日聚合），不 OS 弹窗 | 人工确认/过期 | `auto-decision-digest:<project>:<date>` |

冲突规则：同一任务同时命中多条时只保留最高级一条（如 gate-blocked + auto-paused + retry-cap 合并，detail 写清根因）；同一 gate 的 ready 与 blocked 互斥；下游 digest 不重复含已单列的上游原因。

### 3.4 设备/头显不在线检测设计

- **现状**：无 `waitOn` 字段；`manualGuide.deviceNotes` 仅人工验收文档自由文本；`vr-headset-probe.sh` 只能手动跑、靠 `adb connect 192.168.1.5:5555`，不判在线/离线，也没接任务。
- **最小闭环建议**：
  1. 模型加可选 `waitOn`（`TaskRecord` 或新 `task_waits` 表，避开大改撞车）：`{ kind: 'device', deviceId, label, probe: {type:'tcp'|'adb'|'cmd', target}, since, graceMs, hint }`；设备型等待提供固定探针登记（`vr-headset` → `adb -s 192.168.1.5:5555 get-state` 或 TCP connect `192.168.1.5:5555`，超时 2s）。
  2. `reconcile` 在后台（spawn_blocking 或独立小任务，2s 超时 + 结果缓存 ≥60s）跑探针；离线超 `graceMs`（默认 5min）生成 `device_offline` Alert；上线即消警，并按既有语义恢复（若自动放行需与 auto-full 约定）。
  3. 人工验收：`gate ready-for-human` 且 `manualGuide.deviceNotes` 非空时，把 deviceNotes 摘要写进验收提醒 detail（“需先连接：PICO 头显…”），不假装能自动探测任意设备。
  4. 外部设备兜底：`POST /plugin/dsh-task-manager/device-status { project, taskId?, deviceId, online, note? }`（或复用 trigger 的 `processed_triggers` 去重），让现有脚本（VR/WiVRn/adb/串口）主动推状态；无推送时只做上述 `tcp:192.168.1.5:5555` 探针。
  5. 安全：探针只读、带超时、绝不改设备设置（`vr-headset-probe.sh` 仅 `adb connect` + `shell settings list`）；失败不阻塞巡检；区分 unknown 与 offline，unknown 连续 2 次才计 offline。
- **未决**：是否新增 `waitOn` 需与 `goal-task-auto-full`（可能改 TaskRecord/状态机）和 `goal-paused-task-cause` 协调；若冲突，先做“人工验收 deviceNotes 提示 + 外部 device-status 接口 + 固定 PICO 探针”，不碰状态机。

### 3.5 提醒形式与分级通道

| 级别 | 触发示例 | 任务台 Alert Center | `pstool-notice` 浮窗 | `notify-send`（swaync/waybar） | 声音（默认关，可开） |
|---|---|---|---|---|---|
| `urgent` | 验收待人工/Blocked、阻塞问题、自动暂停、失败、重试上限、等设备 | 持久置顶、未读数 + 卡片列表、查看/知道了 | **是**：聚合单卡（多条按优先级合并：标题+首条+“另有 N 项”），约 8s 自退、不抢焦点；DND 也显示（`bypassDnd` 可配，默认仅 urgent true） | `-a dsh-task-manager -u critical -p`，进历史并抬高 waybar 计数（DND 下不弹出也保留） | 可开：仅 DND 关 && 非静默时段 && 用户开启；`canberra-gtk-play -i message-new-instant` |
| `attention` | 非阻塞问题、needsReview、依赖根因阻塞、设备离线预警 | 持久列表 + 未读数 | 是（DND 开时按 `respectDnd` 默认不弹浮窗，仅 GUI+notify-send；与 urgent 共用 30s 节流队列） | `-u normal -p` | 不开 |
| `info` | 普通 done 待确认汇总、自动决策摘要 | 只进列表/计数，不弹出 | 否 | 否 | 否 |

文案模板（简短、带项目/任务名/下一步）：

- 验收就绪：标题 `任务台：验收等待你处理`，正文 `MyAI / 卡住任务主动提醒机制验收（gate-notify-final）已就绪，等待人工验收`。
- 阻塞问题：标题 `任务台：有任务卡住等你回复`，正文 `ps-showcase-new / Rust 桌面端与网页端体检：等待你的回复（阻塞 1 个下游）`。
- 自动暂停：标题 `任务台：任务被自动暂停`，正文 `System / 盘点项目结构：盘点成果已交付两轮，停止重复重试`。
- 设备离线：标题 `任务台：等待设备上线`，正文 `VR / xrland 验收：PICO 头显 192.168.1.5:5555 离线 8 分钟`。
- 聚合依赖：标题 `任务台：下游任务被阻塞`，正文 `find-work / 2 个下游任务卡在「功能缺陷修复」暂停，未逐条刷屏`。

不抢焦点硬约束（实现与测试都要验）：不得调 `niri msg action focus-window/activate-window`；不得改当前 workspace；不得聚焦任务台 tab；`pstool-notice` 保持 `focus:false` + `open-focused false`；`notify-send` 本身不抢焦点；不自动跳转（未来若做点击跳转，由用户显式点击 action 触发，且不进全屏抢占）。

### 3.6 去重与频次控制

1. **派生即真**：每次 `reconcile`（60s）或状态写操作后重新派生活动 Alert；`alert_state` 只按 key 记已读/节流，不存“是否还在卡住”的真相（重启幂等）。
2. **同 key 单活**：同 key 在 `acked_at` 未置或条件未变化时只更新 detail/updatedAt，不重新弹窗；`notify_count` 到上限只保留 UI。
3. **聚合窗口**：一次巡检产生多条新 Alert 合并成一个 `notify_batch`（10s 收集窗）；`urgent` ≥2 条时只出 1 个 `pstool-notice`（“共 N 项待处理：首条 + 另有 N-1 项”）和 1 条 `notify-send` 摘要，其余细节在 Alert Center。
4. **全局节流**：`pstool-notice` 同时最多 1 个，相邻至少 30s，每小时最多 4 个（超出仅 GUI + notify-send）；`notify-send` 每轮最多 1 条/新增 key 批；声音每分钟最多 1 次且仅 urgent。
5. **重复提醒**：仅对未 acked 且未 resolve 的 urgent/attention：初次（聚合窗后）→ urgent +30min、attention +2h → 再 urgent +2h、attention +4h → 最多 3 次后停，只在 UI 保留（不永不停歇）。`info` 永不重复。`nextRemindAt` 落库，重启不重置。
6. **项目注意力预算**：沿用仓库既有原则（`docs/superagent-manager-flow.html:259`：“一个项目同时最多 1 条需要你的提醒；同一张单没新进展就静默”）：同项目同时最多 1 条未已读 urgent 桌面提醒（其他降级为 Alert Center 计数），根因变化才替换。
7. **静默时段**：默认 `quietHours: 23:00-08:00` 只影响声音（若开启）；浮窗/notify-send 在静默时段仍对 urgent 生效（否则夜间卡住更没人知道），可配置 `mutePopups=true` 进一步静音弹窗。
8. **DND 处理**：读取 `swaync-client -D`（2s 超时，缓存 60s）决定 `notify-send` 是否可能弹出和声音；浮窗独立于 DND，默认只对 urgent 绕 DND（`bypassDnd: {urgent: true, attention: false}`），可在 `notify_config` 改；若用户明确开 DND 且 `bypassDnd.urgent=false`，则只剩 GUI+waybar 计数。
9. **风暴防护**：`dep-root` 聚合无逐任务 fan-out；同项目多个下游阻塞只算一条；auto-full 自动决策按日聚合；任何通道失败（二进制缺失/无 Wayland socket/DBus 失败）写一条日志（`~/.dsh/logs/` 或 core stderr），不重试、不阻塞调度。
10. **单飞**：调度器用一个 `notifier` 任务（mpsc），同一时刻只允许一个 `pstool-notice` 子进程；命令超时 5s；`notify-send` 用 `-p` 记录 id（需要时 `gdbus call --session --dest org.freedesktop.Notifications --object-path /org/freedesktop/Notifications --method org.freedesktop.Notifications.CloseNotification <id>` 关闭）。

### 3.7 已读与关闭

- **手动已读**：Alert Center 每条「知道了」；顶部「全部已读」；`POST /alerts/ack`、`/ack-all` 写 `acked_at`，同 key 后续不再弹窗/重复提醒；`snooze 30m` 写 `snoozed_until`，期间不弹，到点若仍未解决按重复规则提醒（可选）。
- **自动关闭**：每次派生对已消失的 key 写 `resolved_at/resolve_reason`：问题已答、验收圈已 accepted/skipped、任务恢复 running/queued/done 或被删、设备上线、依赖根因解除等；历史保留不删。
- **内容变更视为新问题**：新 question id、`acceptanceRound` 增加、`manualGuide.updatedAt` 更新、pause 原因 hash 变化、新一份 report.at → 新 key，可再次提醒（即使旧 key 已已读）。
- **跨通道关闭**：主闭环在 Alert Center 的 ack；用户点掉 swaync 通知不等价于 ack（避免误触丢提醒）。可选：ack 时用记录的通知 id 调 `CloseNotification` 关掉 swaync 历史。
- **已读 ≠ 解决**：已读但仍未处理的条目 UI 显示灰态，不改任务状态、不代答问题、不触发恢复；恢复/重试仍由原有按钮与 `goal-task-auto-full` 负责。

### 3.8 通知配置（`meta['notify_config']`，默认值建议，YAML 示意）

```yaml
enabled: true
channels:
  gui: true
  popupWindow: true
  notifySend: true
  sound: false
bypassDnd:
  urgent: true
  attention: false
quietHours:
  sound: [23:00, 08:00]
  mutePopups: false
thresholds:
  deviceGraceMinutes: 5
  pendingQuestionRemindMin: 15
  urgentRepeatMin: [30, 120]
  attentionRepeatMin: [120, 240]
  maxReminders: 3
  coalesceSeconds: 10
  popupMinGapSeconds: 30
  popupMaxPerHour: 4
doneUnackedPopup: false
```

配置写进 `meta` 表（同 `model_routing` 机制：store load/save），面板/HTTP 可读写；默认值写死在代码，配置损坏回落默认并写日志。

### 3.9 实现落点建议（给 t-notify-impl）

- **Rust 核心**：
  - 新文件 `rust/src/alerts.rs`：纯函数 `derive_alerts(tasks, graphs, probe_state, now) -> Vec<Alert>`、稳定 key、严重级、合并、去重/节流计划；单测覆盖每个 predicate 与假阳性（gate 已 accepted 残留、普通 done 未确认、纯依赖等待、用户手动暂停）。
  - 新文件 `rust/src/notifier.rs`：通道适配（GUI 只提供数据；`pstool-notice` 子进程；`notify-send -p`；sound），显式生产桌面 env，`Command` 参数化防注入，超时/失败静默日志；注入 `CommandRunner` 单测断言调用次数/参数/不重复。
  - `store.rs`：`alert_state` 表建表与读写（`load/upsert/ack/snooze`）、`notify_config` meta；`orchestrator.rs`：在 `reconcile` 末尾及 `add_question`/`answer_question`/`submit_report`/`submit_acceptance`/`update_status` 后调用 `notify_tick`（或统一 reconcile 一轮 + 状态写发事件，避免每条路径重复接）；`http.rs`：新增 `GET /alerts`、`POST /alerts/ack|ack-all|snooze`（前缀 `/plugins/dsh-task-manager`）；`models.rs`：`StateSnapshot` 加 `alerts`（或由 `/alerts` 单独返回）。
  - 设备探测：单独 `device_probe.rs` + 可选 `wait_on` 字段，不塞进主锁。
  - `reconcile` 结果加 `alerts_created/notified` 计数，便于测试与 `POST /reconcile` 断言。
- **TS 插件/前端**：
  - `TaskPanel.tsx`：新增 `<AlertCenter>`（banner + 列表 + 知道了/全部已读 + 计数）；数据来自轮询 `alerts`；不复用报错 `error` banner。
  - `SidebarBar.tsx` + `model.ts`：侧栏未读数/绿点之外显示“待处理 N”；保留 `sidebar-done` 现有语义。
  - `styles.ts`/locales：新增 urgent/attention/info 样式与文案；保持 MD3/Dracula 风格。
  - 可选：`document.title` 加 `(N)`（卸载恢复原标题，避免与其他插件冲突；不作为唯一渠道）。
  - 与 `t4-ui`（改 `TaskPanel.tsx`）和 `t-auto-ts`（改 `TaskPanel.tsx`/`model.ts`）有冲突风险：AlertCenter 独立组件文件，`TaskPanel` 只插一行；先互相知会再合并。
- **文档**：更新 `dsh-extensions/plugins/dsh-task-manager/README.md` 与 `docs/functional/task-manager-redesign.md`（把“不回复时不会弹窗”改为“GUI 持久提醒 + 非抢焦点桌面卡”，写明 DND 策略/默认声音关闭）；补 `docs/manual-tests` 验收步骤。
- **不要做**：不自动 merge；本轮不重启生产服务；不放宽 niri 焦点规则；不靠改 swaync 全局 DND 来绕过（仅自有浮窗的 `bypassDnd`）；不读剪贴板；不用 `pkill -f`。

### 3.10 与相关 goal 的协调

- **`goal-paused-task-cause`（`t-pause-audit`）**：
  - 他们修“静默暂停”，会改 `pause_reason`/暂停路径；本方案 `auto_paused` 依赖区分用户暂停与系统暂停。建议由他们在 `TaskRecord`/暂停入口加 `pause_origin: 'user' | 'system'`（或等价字段），本方案无字段时用原因特征临时判定并标注“待替换”。**不要双方各发一套桌面通知**——统一由本方案 `notifier` 出口发送，他们只补来源/原因与状态语义；若他们已发通知，合入时二选一。
  - 快照中 `787f9624-…`（停止重复重试）应被 `auto_paused` 捕获；`q-wx-names`（用户回复指示等 agentdesk）归“外部前置依赖/人工已有跟进”，默认可只 `info`/静默，避免打扰已安排事项。
- **`goal-task-auto-full`（`t-auto-survey/core/ts`）**：
  - 其方向是去除中途 `task_question`/`waiting` 询问、自动决策/默认策略/失败重试升级跳过；本方案按**状态谓词派生**，状态机改了谓词自动适配；新增可选 `auto-decision-digest`（`info`，仅 Alert Center）承接“系统替你决定了 X，已记录继续”的透明展示，不弹窗。
  - 若保留不可逆操作安全门等阻塞问题，仍走 `urgent`；人工验收/等设备仍走本方案。`models.rs`/`orchestrator.rs` 修改请与 `t-auto-core` 协调或先只加新模块与独立表 + 只读派生；UI 用独立 `AlertCenter` 避开 `t-auto-ts` 对 `waiting` 展示的改动。
- **`t-notify-impl`**：按 §3.9 实施并验证；本设计不写功能代码。

### 3.11 验收与验证清单（供后续实现）

- 单测（Rust）：每个规则正/负例（只 ready-for-human 但已 accepted 不提醒；普通 done 未 ack 不弹；纯依赖等待不提醒；用户 pause 不提醒；阻塞问题、熔断、验收 Blocked、重试上限、设备离线各命中）；key 稳定性与内容变更新 key；节流/聚合/重复间隔/已读抑制；`alert_state` 重启幂等；notifier 注入 runner 断言只调一次、参数正确、超时/缺二进制不 panic。
- 集成：`POST /reconcile` 前后 `GET /alerts`；`POST /alerts/ack` 后不再提醒但状态未变；resolve 后自动消失；`cargo clippy --manifest-path rust/Cargo.toml --all-targets -- -D warnings`、`cargo test --manifest-path rust/Cargo.toml`、`nub run typecheck`、`nub run test`、`nub run build`。
- 真实可达性（实现后造场景并留证据）：
  1) 临时任务挂一条 blocking question（或让 gate ready-for-human）→ ≤60s 触发；观察 `pstool-notice` 出现在生产桌面右上、`niri msg focused-window` 前后窗口 id 不变；`swaync-client -c` 计数变化（DND on 也能在通知中心看到）；GUI Alert Center 出现未读。
  2) 测 DND 开/关、重启服务后不重复弹（同 key 记录存活）；连续巡检 2 分钟不重复弹；
  3) ack 后不再弹；问题答复/验收通过后自动消警；2 个 urgent 同时出现只出 1 张浮窗（含“另有 1 项”）；构造 10 张下游阻塞只产生 1 条聚合提醒；
  4) 无 `WAYLAND_DISPLAY=wayland-1`/无 `pstool-desktop` 时只写日志，不阻塞调度、不崩任务台。
- 未做项（本次）：未实现代码、未改配置/服务、未做真实弹窗演示（留给 t-notify-impl）；`deviceNotes` 当前全空，设备探针仅设计未实跑。

## 4. 风险与未决项

1. **dsh-web 环境错位**：当前进程 env 指到死 socket；实现时必须显式钉生产 env 或按既有规则重启使 `prod-desktop-env.sh` 生效（本轮不做）。不解决则 `pstool-notice` 会失败或显示到错误桌面。
2. **DND 语义**：本机 DND 长期开启；推荐仅 urgent 允许绕 DND 浮窗（且无声），开关放配置；若用户认为 DND 开就绝对不要任何浮窗，把 `bypassDnd.urgent` 设 false（仍保留 GUI/waybar 计数）。
3. **跨仓依赖 ps-tool**：`pstool-notice` 在 `~/.local/bin/pstool-desktop`，重装可能变；缺失时降级到 `notify-send` + GUI，不崩。浮窗无按钮/无深链，只承载短文案；点击关闭不算已读。
4. **`pause_origin` 依赖**：未与 `goal-paused-task-cause` 合入前只能文本特征识别自动暂停，可能误判；已设计“有字段用字段、无字段保守匹配 + 可配置静默”。
5. **通知与 auto-full 并行改动冲突**：`TaskPanel.tsx`/`model.ts`/`orchestrator.rs`/`models.rs` 都是热点；建议新模块 + 独立组件，合并前对齐 t-auto-core/ts 与 t4-ui。
6. **`notify-send -A` 交互 action 在 swaync 表现未实测**；首版不做带按钮通知，全部动作在 Alert Center。
7. **多实例/多 home**：只有一份 `~/.dsh`（单实例写 DB）；`alert_state` 同 DB 单实例 lease 运行，仍用 INSERT OR IGNORE/UPSERT 防重复；若未来多实例并发，投递同 key 需 DB 原子抢锁或租约。
8. **`reconcile` 60s 时效**：紧急提醒最坏 60s 才发；实现时在状态写接口内同步派生并立即 notify 更快，测试不要依赖固定 60s。

### 附：本次调查关键命令/证据

- DB 只读快照：`cp ~/.dsh/task-manager/task-manager.db* ~/.dsh/tmp/notify-survey/`，`python3 survey.py`（结果见 `evidence/survey.txt`、`evidence/gates.txt`、`evidence/counts-and-sound.txt`）。
- 通知守护状态：`swaync-client -D` → true，`swaync-client -c` → 29（16:43），`swaync --version` → 0.12.7；`~/.config/swaync/config.json` timeout 全 3s；`notify-send --version` → 0.8.9。
- 环境：`/proc/3131685/environ` → `WAYLAND_DISPLAY=wayland-5`、`NIRI_SOCKET=/run/user/1000/niri.wayland-5.2723542.sock`、`DISPLAY=:4`、`DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus`；活着生产 socket `niri.wayland-1.3797.sock`（`evidence/dsh-web-env.txt`）。
- niri 规则：`~/.config/niri/config.kdl:134-199`（UE/zenity/niri/pin/pstool-voice/pstool-notice 均 `open-focused false`；`hoja-picker` 为 true）。
- 通知卡实现：`/home/sx/projects/ps-tool/rust/crates/pstool-gpui/src/main.rs:5-8,32-62,110-150,186-239`；`~/.local/bin/pstool-desktop` 包装脚本（日志 `~/.local/state/pstool/psvoice.log`）。
- 任务台源码：`/mnt/Storage/projects/MyAI/dsh-extensions/plugins/dsh-task-manager/`（`rust/src/{models,orchestrator,graph,store,http}.rs`、`src/index.ts`、`src/client/{TaskPanel,SidebarBar,AcceptancePanel,model,styles}.ts*`）。