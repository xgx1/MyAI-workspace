# MyAI 工作区

本工作区是若干独立仓库的宿主与编排层：既定义统一任务编排、前缀缓存与技能进化语境，也定义这些仓库之间固定的拓扑与全源码交付纪律。

## Language

### 任务编排（Schema v3 · 唯一事实源）

**任务台 (Task Manager)**:
`dsh-extensions/plugins/dsh-task-manager`（Schema v3）是彻底吸收 `workflow-default` 后的唯一任务编排引擎与事实源（`task-manager.db`），通过统一 3 视图（层级任务表 / 地铁编排图+timeline / 验收面板）承接需求、开发、批量 AI 验收、人工勾选与合入闭环（见 ADR-0017、ADR-0021）。
_Avoid_: 任务看板、工单插件、多插件拼盘、双轨 workflow-default

**项目主会话 (Owner Session)**:
每项目在左侧栏唯一常驻的编排主会话；工具白名单禁写代码与 shell、放开检索与 `subagent`，由状态指纹事件唤醒推进（废除 60s 空轮询），上下文临近阈值且在途子代理为 0 时经 `rollover-brief.md` 静默换代。跨项目需求仍可经大管理器快捷入口路由至对应项目主会话。
_Avoid_: 队长、Router、每卡开新根会话

**开发子代理 (Dev Subagent / `dev-tk`)**:
与任务卡 1:1 绑定的可续跑执行子代理，统一走单档 `auto-router/auto`；完卡前必须跑通 0-Token 本地确定性自检门（编译/类型检查/单测/lint 全部 `exit 0`）并向只追加证据表提交证据，通过后推入 `待AI验收`。
_Avoid_: 独立每卡测试会话、无自检直接放行

**层级任务表 (`REQ → GOAL → TASK`)**:
任务台 Schema v3 的三级单调递增结构（需求组 → 目标组 → 任务卡，历史项目无损迁入 `REQ-000`）；默认到达 `待AI验收` 即解锁下游加速并行（高危依赖可显式标 `strict: on-done`），人工勾选批准后终态物理锁死，后续返工一律以 `reworkOf` 建新卡。
_Avoid_: 扁平待办、子步骤树（会话内步骤归官方 `@deepseek-ai/dsh-timeline`）

**混合并发隔离与一键合入 (Hybrid Isolation & UI Merge)**:
互不相交的轻改动走共享 cwd + `writeScopes`；同仓并发写或涉及构建/跨模块改动自动建 Git worktree。验收通过后显式标 `verified-unmerged`，在人工验收页提供 Diff 预览、`git merge-tree` 冲突预检与一键合入清分支/worktree（严守零自动 `git merge` 红线）。
_Avoid_: 自动 git merge、长期积压孤岛 worktree

**双时段三态切换 (Dual-Schedule & Tri-State Mode)**:
08:00–20:00 默认人工时段、20:00–08:00 默认自动时段；通过 niri 物理快捷键（`flock` + Cookie Jar 调 `POST /plugins/dsh-task-manager/mode` + swaync + waybar 常驻药丸）在「按时段自动 / 锁定人工 / 锁定自动」间原子切换。
_Avoid_: 纯手动开关、无状态回显的后台脚本

**待审决策表 (Pending Decisions Table)**:
自动推进期间收集的未决问题集中表，每行固定 4 栏（问题正文 / 回答目的 / AI 已采用推荐答案 / 人类最终选择）；人类确认或修改后精准回推原项目主会话重评是否改目标、触发返工或重排依赖。仅遇重大方向歧义/架构死锁/外部凭据缺失时触发 4 段式阻断告警。
_Avoid_: 琐碎弹窗打断、单向静态日志

**四档批量 AI 验收与人工勾选 (4-Slot Batched AI Acceptance & Human Checklist)**:
每日 07:00 / 11:00 / 14:00 / 19:00 四档自动汇总 `待AI验收` 任务组成批量 AI 验收板，按模块并行派出新鲜验收子代理集中核验；单卡独立判定（通过进人工勾选验收单；不通过经 `send_message` 打回原 `dev-tk` 并原子暂停下游）。
_Avoid_: 每卡单独起测试会话、整批连坐失败

**人工测试文档 (Manual Acceptance Guide)**:
AI 验收通过后写入验收面板的新版 7 字段结构化验收单：`launch`（一键启动命令）、`device_notes`（人工设备说明）、`features`（功能点与纯用户视角操作/预期）、`reading_list`（验收前置阅读清单）、`pass_criteria`（逐条可核对通过标准）、`changed_files`（改动文件清单）与 `not_done`（未做项）（见 ADR-0018、ADR-0021）。
_Avoid_: 旧版 6 段纯文本测试文档、独立测试文档弹窗、开发内部日志

**DSH 极薄接缝 (Thin Host Seams)**:
`deepseek-harness` 主仓仅维护 4 处极薄通用扩展点：`ToolRestriction.includeScoped`、`team_task_*` 隐藏门控、`agent` 的 `wakeOnChange` 事件唤醒，以及 Layer 0+1 前缀缓存保护线与按需重建（见 ADR-0021）。全部任务编排业务落在插件侧。
_Avoid_: 把重任务业务写进 deepseek-harness 主仓

**侧边栏实时栏与外部触发 (Sidebar Live Bar & Triggers)**:
任务台在左侧栏上方展示主会话实时状态（等待回复/运行中/已完成待确认，已读上限 500），并统一承接重启冷恢复续跑与本地 inbox/HTTP 外部触发。
_Avoid_: 独立任务栏插件（`dsh-sidebar-taskbar` 已删）、独立续跑插件（`dsh-resume-sessions` 已删）

### 已废止（历史架构术语）

以下术语仅存于历史记录中，已随 ADR-0017 / ADR-0019 / ADR-0021 彻底下线：
队长 (Captain) / 队长类别 / 类别章程 (Charter) / 形式核验 / Manager 纳管视图 / 旧版独立测试文档弹窗 / 情形模型路由 / 旧 3 套专用预设（`task-console-global`、`task-console-project`、`task-exec`） / 每卡独立测试会话与多档模型升级阶梯 / 空白模式 `rust_run` 与 `run_rust`（见 ADR-0019） / `_auto/` 自动技能沙箱目录 / 孤儿插件（`dsh-resume-sessions`、`dsh-sidebar-taskbar`、`dsh-tool-rust-ptc`、`dsh-our-free-model`、`opencode2dsh`）

### 模型访问、压缩与前缀缓存

**单档模型路由 (`auto-router/auto`)**:
任务台管理器与开发/验收子代理统一走本机 API 池单档 `auto-router/auto`，配显式 `X-DSH-Session-Id` 保 KV Cache 命中，不再维护多档升降梯。
_Avoid_: 多档升级阶梯、哈希碰撞分桶

**压缩权与 80% 压线 (Compression Ownership & 80% Threshold)**:
同一会话只有一个压缩所有者；严格守住 `thresholdRatio = 0.8`（auto 500K→400K，omni 1M→800K），默认停用压缩前原地剪枝（`compaction/prune`）以防自毁 KV Cache，并开启 `retainTail = true` 保留近期现场。
_Avoid_: 原地剪枝改旧消息、两层重复压缩

**四位一体前缀缓存（Layer 0 + Layer 1）**:
Layer 0 为跨会话静态前缀（System + `tools:sdk:base` + 静态 `ponytail` + 基线 `AGENTS.md`/`runtime_context`/`skill-catalog`，永不压）；Layer 1 为会话持久区（120K 软上限 + LRU，保存已加载分组、`tools:sdk:delta` 与压缩前已加载 `<skill_content>`，永不再压），在 400K 压线下留足 280K 动态工作区；配合源码插件 `dsh-context` 实时透视（见 ADR-0021）。
_Avoid_: 压缩后全量重注技能/规则、动态 `load_group` 重排全量工具声明

**Responses 接口面 (Responses API Surface)**:
上游以 OpenAI Responses 协议暴露的访问面；只有实现该协议的 provider 层能用它，声明不了就换不了。
_Avoid_: 新接口、v1/responses、兼容端点

**退化轮 (Degenerate Turn)**:
把一轮判成「模型没给出任何客户端可用输出」（零可见文本、零工具调用、零待执行项）的条件；只用于识别上游漏答，不得覆盖模型已交付有效输出的轮次。
_Avoid_: 空响应、无效轮次、失败轮

**思考残渣 (Thinking Residue)**:
厂商在正文中混出的未闭合思考标记、段尾漏出的闭标签或伪造的 marker 行。过滤层「按内容保全」释放的探看前缀（本来就不是 markup 的散文）不算残渣。
_Avoid_: 垃圾数据、脏数据、被过滤内容

### 后台窗口控制

**通用窗口控制**:
以获得授权的应用窗口为操作对象，不以应用名称名单决定是否属于控制范围。
_Avoid_: 应用专用接口集合、浏览器自动化替代全部窗口控制

**原数据实时共用**:
人与 AI 使用同一份原始应用数据，操作在原应用中生效，不以资料副本、定期同步或另一套同账号资料替代。
_Avoid_: 相同账号、资料克隆、数据镜像

**后台输入**:
目标窗口收到操作，但人的前台窗口、浏览器当前标签、真实指针和键盘输入目标不被转移。
_Avoid_: 抢焦点后恢复、切到后台工作区再全局输入

### 仓库拓扑与零 npm 插件铁律

**两层子模块拓扑 (Two-Layer Submodule Topology)**:
MyAI 用 git submodule 管理顶层子仓（`dsh-extensions`、`deepseek-harness`、`repos/{niri,smithay,agent-desktop,agent-seat-probe}`、`repos/skill-evolution/*`），`dsh-extensions` 管其 36 个子模块（`vendor/` 7 个、`skills/` 28 个、`templates/` 1 个），不下探第三层（见 ADR-0005）。
_Avoid_: 忽略式嵌套、三级递归子模块

**零 npm 插件铁律 (Zero-npm Plugin Iron Law)**:
所有 DSH 第三方插件必须源码入库 `dsh-extensions/vendor/<名字>/` 并以 `link:/mnt/Storage/projects-legacy/...` 挂载，现网保持 0 个 npm 交付插件（含 `dsh-ego-browser` 0.18.0、`dsh-openviking-enhance` 0.3.2、`dsh-openviking-manager` 1.0.1、`dsh-context` 0.100.0、`OpenViking` 1.0.13、`dsh-blender-plugin` 3.1.0-alpha.2.1、`dsh-agy-native` 0.2.3）（见 ADR-0007）。
_Avoid_: npm registry 直接装插件、外部依赖插件

**自研插件 (Own Plugin)**:
`dsh-extensions/plugins/<名字>/` 下、受 `dsh-extensions` 版本控制的自研插件（已清理 5 个零引用孤儿插件/vendor）。
_Avoid_: 本地插件、自制插件

**技能分组仓与受管技能 (Skill Group Repo & Managed Skill)**:
`dsh-extensions/skills/<上游仓库名>/` 为技能源仓（含自研技能组 `self-*`），由 `install-skill.sh` 软链进 `~/.dsh/skills/`，运行时只读软链目标无副本；上游只作祖先与对照，不作覆盖源（见 ADR-0006）。
_Avoid_: 手工拷贝副本、技能包

### 会话存储

**会话后端 (Session Backend)**:
提供 `ctx.sessionPersistence` 的 Turso 单库后端（`~/.dsh/sessions.db`，见 ADR-0016）；产品侧一律经 seam 读写，夜间进化通过无锁只读桥接 `dsh-evo-bridge` 消费，不破坏单写者所有权。
_Avoid_: 多份 dev 会话库、并发写库

**代文件与旁路副本 (Generation File & Sidecar Copy)**:
历史 JSONL 代文件（`session.v4.jsonl.zstd`）原地留作回滚副本；`*.bak` 旁路副本不参与迁移。
_Avoid_: 在线混合读写 JSONL 与 Turso

### 技能、工具与 MCP 分组（v0.2.0）

**全局 18 高内聚分组 (18 Global Context Groups)**:
`~/.dsh/context-groups.toml` 定义的 18 个高内聚组（`base`、`code-search`、`software-dev`、`dotnet`、`git-release`、`rust`、`unreal`、`unity`、`3d`、`gis`、`ui-design`、`docs-notes`、`dsh-dev`、`desktop-ops`、`media`、`browser`、`reverse-eng`、`skill-evolution`），同时门控组内技能、MCP 与冷工具（`tools = [...]`，收纳 69 个冷工具）；88 条冲突外部流程技能已清零（见 ADR-0020、ADR-0021）。
_Avoid_: 粗粒度混合组、`projects` 全局项目组、冲突外部流程技能

**项目级上下文分组 (Project Context Groups)**:
`<项目根>/.dsh/context-groups.toml`（Q29），按项目声明 `pin_global_groups`（如 MyAI 自动 pin `code-search`）、`hide_global_groups`、`inline_skills` 与项目私有组（禁与全局组重名）；项目专属技能归位 `<项目根>/.dsh/skills/`。
_Avoid_: 把单项目规范塞进全局组

**零重载持久化与增量目录 (Persisted `loadedGroups` & Catalog Delta)**:
`load_group` 状态持久化进会话存储（重启/恢复/压缩后自动保活已加载组与 MCP，不重复加载）；`<available_skills>` 只发 `+新增 / -移除 / ~变更` 增量 Delta；`base` 极简常驻并支持 `inline_skills` 内联静态前缀；`excluded_skills` 为硬排除（三层不可见）。
_Avoid_: 纯内存 WeakMap 失忆、整表重发技能目录

### 夜间技能进化

**夜间五阶段流水线 (Overnight 5-Stage Evolution Pipeline)**:
21:00–07:00 串行运行（并发 ≤2 走 `auto-bg`）：无锁采集（`dsh-evo-bridge` 只读 Turso + `task-manager.db` + OpenViking）→ 抽取挖掘（SkillOpt / SkillLens / `dsh-auto-evolution`，锁死 `publishMaxPerNight = 0`）→ 0-Token 静态门禁与全库语义去重（SkillEvaluator）→ 离线评测与进化（Darwin / Hermes / EvalOpt）→ 分类入 staging（见 ADR-0021）。
_Avoid_: 夜间无人值守直写正式技能、把产物放在会被周日 GC 删掉的 `~/.dsh/tmp/`

**统一 10030 审批台与一等公民归位 (Unified 10030 Deck & First-Class Skills)**:
原 10012（`dsh-evolution-status`）健康探针合入 10030 观察台（仅绑 `127.0.0.1`），07:00 提供「批准归位 / 驳回（写入 EvalOpt 负样本）/ 退役旧技能」；批准后按 AI 推荐（可微调）直接落盘正式仓与对应上下文分组并建软链，彻底退役 `_auto/`。
_Avoid_: 10012/10030 双面板、`_auto/` 二等技能目录

## 关键架构决策（ADR 索引）

- [ADR-0005](docs/adr/0005-submodule-layering.md)：两层子模块拓扑与 `dsh-extensions` 36 子模块布局（2026-12-25 校准）
- [ADR-0006](docs/adr/0006-skills-grouped-by-upstream-repo.md)：技能按上游仓库分组与软链受管
- [ADR-0007](docs/adr/0007-delete-npm-delivered-plugins.md)：零 npm 插件铁律（2026-12-25 强化，全源码 `vendor/` + `link:`）
- [ADR-0016](docs/adr/0016-turso-session-store.md)：Turso 单库会话存储与无锁进化读桥接（2026-12-25 校准）
- [ADR-0017](docs/adr/0017-task-manager-unified-redesign.md)：任务台统一重设计基线
- [ADR-0018](docs/adr/0018-task-manager-dev-test-acceptance-pipeline.md)：任务台闭环与新版 7 字段 `ManualAcceptanceGuide`（2026-12-25 校准）
- [ADR-0019](docs/adr/0019-rust-run-crate.md)：空白模式 `rust_run`（**已废止**，2026-12-25 彻底移除）
- [ADR-0020](docs/adr/0020-context-groups-for-skills-and-mcp.md)：技能/工具/MCP 按需分组 v0.2.0（18 全局分组 + 项目级分组 + 零重载持久化，2026-12-25 校准）
- [ADR-0021](docs/adr/0021-unified-task-manager-v3-prefix-cache-and-skill-evo.md)：统一任务管理器 v3、4 处薄接缝与前缀缓存零重载、88 冲突技能清零与夜间技能进化总定版
