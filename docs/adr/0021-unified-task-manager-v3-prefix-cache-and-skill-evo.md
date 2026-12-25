# ADR-0021 · 统一任务管理器 v3、前缀缓存零重载、18 细粒度分组与夜间技能进化总定版

- 日期：2026-12-25
- 状态：已由用户拍板定版（蓝图依据：`ai-blueprint-20261225`）
- 修订：[ADR-0005](0005-submodule-layering.md)、[ADR-0007](0007-delete-npm-delivered-plugins.md)、[ADR-0016](0016-turso-session-store.md)、[ADR-0017](0017-task-manager-unified-redesign.md)、[ADR-0018](0018-task-manager-dev-test-acceptance-pipeline.md)、[ADR-0020](0020-context-groups-for-skills-and-mcp.md)
- 废止：[ADR-0019](0019-rust-run-crate.md)（彻底移除 `dsh-tool-rust-ptc` 与 `~/.dsh/rust_run`）

> _Contradicts ADR-0017/0018 (three-preset `task-console-*`/`task-exec` split, per-card test session, and multi-tier escalation ladder), ADR-0019 (`rust_run` blank crate), and ADR-0020 v1 (in-memory-only `loadedGroups` and 12 coarse groups), superseding them to unify task execution, protect KV prompt cache, eliminate conflicting workflow skills, and run overnight skill evolution end-to-end._

## 背景

长期演进后，MyAI 工作区暴露出四类结构性痛点：
1. `workflow-default` 与 `dsh-task-manager` 形成两套分裂的任务体系，旧 3 套 `task-console-*` / `task-exec` 预设易漂移、每卡另起测试会话消耗过高、worktree 验收后易留孤岛分支；
2. 首轮上下文固定税高达 ~64.1K tok（冷工具全量暴露）、`compaction/prune` 原地剪枝频繁炸毁前缀缓存、压缩后反复重注已加载技能/分组且 PTC `tools:sdk` 在 `load_group` 时整表重排；
3. 88 条外部流程技能与任务引擎互相打架、12 个粗粒度分组混杂无关域（如 3D 与 GIS 同组）且项目技能泄露到全局；
4. 7 套技能进化工具已挂载但因缺少 Turso 无锁读桥接、`skills.mjs:173` 同名跳过去重 Bug 与 `_auto/` 孤岛，夜间流水线未真正形成高质量闭环。

## 四大核心决议

### 决议一：`workflow-default` 彻底并入 `dsh-task-manager` Schema v3

- **唯一事实源与 Schema v3**：全部任务编排业务收口在 `dsh-extensions/plugins/dsh-task-manager` 单插件与 `task-manager.db` Schema v3（新增 `requirements`、`task_evidence`、`doc_fingerprints`、`pending_decisions`、`system_mode`、`decisions_audit`、`acceptance_batches`、`owner_sessions` 8 张扩展表）。层级结构升级为 `REQ → GOAL → TASK` 单调递增编号，历史 33 项目 / 179 任务整库备份后无损迁入可折叠 `REQ-000`；证据表只追加不截断；人工勾选批准后终态物理锁死，后续返工一律建带 `reworkOf` 的新卡。
- **单主会话 + 单开发子代理 + 0-Token 自检门**：每项目在左侧栏只保留 1 个 Owner 主会话（工具白名单禁写代码/shell，放开检索与 `subagent`，支持上下文临近阈值且在途子代理为 0 时经 `rollover-brief.md` 静默换代；状态指纹变化事件驱动唤醒，取消 60s 空轮询）。每张任务卡只配 1 个可续跑开发子代理（`dev-tk`），完卡前必须跑通 0-Token 本地确定性自检门（编译/类型检查/单测/lint 全部 `exit 0`），提交证据后置 `待AI验收` 并默认解锁下游（高危依赖可显式标 `strict: on-done`）。
- **混合并发隔离 + UI 一键合入**：互不相交的轻改动走共享 cwd + `writeScopes`；同仓并发写或涉及构建/跨模块改动自动建 Git worktree。验收通过后显式标 `verified-unmerged`，在人工验收页提供 Diff 预览、`git merge-tree` 冲突预检与「合入主干并清理分支/worktree」一键按钮（坚守零自动 `git merge` 红线，同时根治孤岛分支）。
- **废除旧 3 套预设与单档路由**：彻底废除 `task-console-global` / `task-console-project` / `task-exec` 专用预设，改为在标准预设上按会话角色动态挂工具白名单；统一单档 `auto-router/auto` 模型路由；统一 3 视图 UI（层级任务表 / 地铁编排图+timeline / 验收面板含新版 7 字段 `ManualAcceptanceGuide`：`launch`、`device_notes`、`features`、`reading_list`、`pass_criteria`、`changed_files`、`not_done`）。
- **双时段三态、物理键切换、待审决策表与四段阻断告警**：08:00–20:00 默认人工时段、20:00–08:00 默认自动时段；通过 niri 物理快捷键（`flock` 防连按 + Cookie Jar 调 `POST 127.0.0.1:10001/plugins/dsh-task-manager/mode` + swaync 原地播报 + waybar 常驻药丸）在「按时段自动 / 锁定人工 / 锁定自动」间原子切换。自动时段未决问题统一归集到 4 栏「待审决策表」（问题正文 / 回答目的 / AI 已采用推荐答案 / 人类最终选择），人类提交后精准回推原项目主会话重评是否改目标/返工/重排；仅遇方向歧义、架构死锁或外部凭据缺失等重大卡死才发 4 段式阻断告警（原因 / 目的 / 选项利弊 / 首推项）。
- **每日四档批量 AI 验收与人工勾选**：每日 **07:00 / 11:00 / 14:00 / 19:00** 四档自动汇总各项目 `待AI验收` 任务组成批量 AI 验收板，按模块并行派出新鲜无历史包袱的 AI 验收子代理集中核验（单卡独立判定：通过即生成人工勾选验收单；不通过经 `send_message` 带复现单打回原 `dev-tk` 并原子暂停未完成下游）。

### 决议二：DSH 主仓 4 处极薄接缝与四位一体前缀缓存 / 零重载体系

- **DSH 主仓仅保留 4 处极薄通用接缝**（零重业务侵入 `deepseek-harness`，保证后续追上游几乎零冲突）：
  1. 工具白名单扩展：`ToolRestriction.includeScoped`（`packages/core/tools`）；
  2. 团队任务隐藏门控：Owner 树隐藏 `team_task_*` 的轻量 suppress gate（`packages/team/agent-team`、`tool-agent-team`）；
  3. 状态变化唤醒钩子：`agent` 行动项/指纹变更唤醒 `wakeOnChange`（`packages/core/agent`）；
  4. 前缀缓存保护线与按需重建：`compaction-basic`（`region.ts` / `pinned-skills.ts` / `config.ts`）+ `system-prompt`（`projection.ts`）+ PTC `tools:sdk` `base`/`delta` 拆分。
- **严格守住 500K×80%=400K 压线并停原地剪枝**：保留 `thresholdRatio = 0.8`（auto 500K→400K，omni 1M→800K），默认关闭压缩前原地剪枝（停止 `compaction/prune` 修改旧消息炸毁 KV Cache），开启 `retainTail = true` 保留近期现场。
- **四位一体前缀缓存与零重载**：
  - **Layer 0（跨会话静态前缀·永不压）**：System + `tools:sdk:base` + 静态 `ponytail`（退出 compact hook）+ 基线 `AGENTS.md` / `runtime_context` / `skill-catalog`；
  - **Layer 1（会话持久区·120K 软上限 + LRU·永不再压）**：已加载分组 + `tools:sdk:delta` 新增工具 + 压缩前已加载的 `<skill_content>`（在 400K 压线下留足 280K 动态工作区）；
  - 保护线后移（`region.ts` 跳过 Layer 0+1、`projection.ts` 仅在真替换时重建），配合 `dsh-context-groups` 的 Session 持久化 `loadedGroups` 与 `<available_skills>` 纯增量 Delta；
  - 按零 npm 铁律源码接入 `dsh-context`（`0.100.0`）透视上下文构成与前缀缓存；配套 `auto-router` 显式 `X-DSH-Session-Id`、解绑 `sns` 窒息、OpenViking 动态记忆后置及 `profileTokenBudget = 1500`。

### 决议三：88 条冲突流程技能清零、18 高内聚全局分组与项目级 `.dsh/context-groups.toml`（Q28/Q29）

- **88 条冲突流程技能清零**：15 条核心方法论（调研拷问、文档先行、验证门禁、人工测试单、worktree 合入）内化为 `dsh-task-manager` v3 状态机内置约束；物理删除 `self-dsh` 18 条旧流程胶水、`_auto` 34 条重复流程与 `MyAI/docs/agents/{issue-tracker,triage-labels}.md`（清理 `AGENTS.md` 冲突段）；上游只读 Fork（`obra-superpowers` 12 条、`mattpocock-skills` 20 条）取消软链并写入 `excluded_skills` 双保险。
- **Q28 常驻 `base` 极简瘦身**：删除冗余 `speak-human`、`option-spectrum`、`token-generous` 技能文件，`thinking-*` 转为按需加载，支持 `inline_skills` 内联极短铁律到静态前缀。
- **18 个高内聚全局分组 + 按需工具门控**：撤销 `projects` 全局组，拆分为 `base`、`code-search`、`software-dev`、`dotnet`、`git-release`、`rust`、`unreal`、`unity`、`3d`、`gis`、`ui-design`、`docs-notes`、`dsh-dev`、`desktop-ops`、`media`、`browser`、`reverse-eng`、`skill-evolution` 共 18 组；通过 `tools = [...]` 门控 69 个冷工具（`ego_*` 30、`blender_*` 6、`desktop_*/window_*/seat_input` 7、技能演化 26 工具）。
- **Q29 项目级 `.dsh/context-groups.toml`**：特定项目技能回归各自 `<项目根>/.dsh/skills/`；支持项目级声明 `pin_global_groups`（如 MyAI 根目录自动 pin `["code-search"]`）、`hide_global_groups`、`inline_skills` 与项目私有组（禁止与全局组 id 重名）。

### 决议四：21:00–07:00 五阶段夜间技能进化流水线与一等公民归位

- **五阶段串行夜间调度（21:00–07:00，并发 ≤2 走 `auto-bg`）**：精准避让周一 00:00 OpenViking 合并与周日 04:30 磁盘 GC：
  1. **无锁采集**：`dsh-evo-bridge` 复用 `@tursodatabase/database` 只读 `sessions.db` + `task-manager.db` + OpenViking，生成 SkillOpt JSONL 镜像与 SkillLens 轨迹；
  2. **抽取挖掘**：SkillOpt / SkillLens / `dsh-auto-evolution` 运行（修复 `skills.mjs:173` 同名跳过去重 Bug，锁死 `publishMaxPerNight = 0` 禁夜间直写）；
  3. **0-Token 静态门禁与语义去重**：SkillEvaluator 对全库技能正文做静态校验与语义去重，拦截重复繁殖与违规内容；
  4. **离线评测与进化**：Darwin / Hermes / EvalOpt 评测打分（EvalOpt 平日先跑 `score`，累积 ≥60 对真实人类审批偏好后激活周末 `evolve`）；
  5. **分类入 staging**：产物迁出会被周日 GC 清理的 `~/.dsh/tmp/`，由 AI 自动推荐目标仓库与细粒度分组后入 staging 等待晨间审批。
- **统一 10030 晨间审批台**：合并原 10012（`dsh-evolution-status`）健康探针到 10030 观察台，严格仅绑 `127.0.0.1`，提供「批准归位 / 驳回（写入 EvalOpt 负样本）/ 退役旧技能」三操作，07:00 随晨间验收单联动提醒。
- **一等公民归位与退役 `_auto/`**：彻底废除 `~/projects/my-skills/_auto/`，存量技能去重转正；审批通过的新技能直接原子落盘至正式仓（`self-ops` / `self-ue` / `self-dsh` / `<项目>/.dsh/skills/`）与对应分组，经 `install-skill.sh` 建软链，与手写技能完全平权。

## 备选方案

- **继续在 `deepseek-harness` 主仓内堆叠任务台与流程包**：被否——每次同步上游均触发大规模合并冲突，违背薄接缝边界。
- **保留每卡独立测试会话 + 60s 轮询**：被否——Token 与空转开销高、队列滞后，且 90% 基础错误可由单 `dev-tk` 的 0-Token 本地确定性自检门当场拦截。
- **压缩时继续使用原地 `compaction/prune` 并靠全量重注恢复上下文**：被否——每次原地改写都会使前缀 KV Cache 失效，且导致已加载技能与工具反复重吐。
- **维持 `_auto/` 独立沙箱存放自动生成技能**：被否——形成二等技能孤岛，导致重复繁殖且难以纳入统一分组与维护体系。

## 后果与护栏

- **量化收益**：首轮上下文固定税由 ~64.1K tok 降至 ~28.7K tok，缓存命中率目标拉回 ≥94.5%，消除 88 条冲突外部流程技能并回收 ≥1.09 GB 孤儿与 `rust_run` 磁盘占用。
- **单写者与防丢护栏**：Turso `sessions.db` 夜间只读桥接严禁写入；worktree 合入始终保持「UI 一键触发、零自动 `git merge`」；夜间技能进化锁定 `publishMaxPerNight = 0`，必须经 10030 人工审批才能落盘正式仓。
- **跨仓联动成本**：DSH 主仓 4 处薄接缝与 `dsh-extensions` 插件（`dsh-task-manager`、`dsh-context-groups`、`dsh-auto-evolution`）需保持契约同步；`vendor/OpenViking`（`1.0.13`）与 `vendor/dsh-openviking-manager`（`1.0.1`）需按版本锁联动升级。
