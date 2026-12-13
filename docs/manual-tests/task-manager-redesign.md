---
tags: [DSH, 任务台, 人工测试, 验收指南]
status: 待用户复验
---

# 任务台统一重设计人工测试指南

> [!IMPORTANT]
> 本指南用于验证全新极简版任务台（v0.8.0）在 dev 实例 `:3081` 上已能单插件彻底替代 `dsh-sidebar-taskbar`、`dsh-resume-sessions` 与 `dsh-super-agent`，并与官方 `@deepseek-ai/dsh-timeline` 清晰分工（任务台只管任务清单，步骤管理由官方 Timeline 负责）。所有步骤均可直接在界面中逐步复现。

## 注意事项

- **测试实例**：打开 dev 实例 `http://127.0.0.1:3081/`（需带本次重启生成的 `?token=`；不影响生产 `:3080`）。
- **前提确认**：dev 实例已停用 `dsh-sidebar-taskbar`、`dsh-resume-sessions`、`dsh-super-agent`，启用统一新版 `dsh-task-manager` 并恢复官方 `@deepseek-ai/dsh-timeline`；旧版残留任务已清空（旧库已备份至 `~/.dsh/tmp/task-manager-dev-bak-20261205/`）。
- **安全边界**：本版本禁止自动 `git merge`，选择独立隔离工作目录的任务完成后需人工确认或由执行会话按指示处理分支；不会触碰生产配置与生产库。

## 测试功能清单

- 侧边栏实时栏（三组状态展示、跳转、绿点确认消掉与刷新持久化、侧栏折叠隐藏）
- 主面板快速派发（多行弹窗）与两层路由（大管理器 → 项目管理器 → 全功能执行会话真实干活与汇报）
- 直接新建任务卡片（含 `cwd` 与 `worktree` 模式校验、ESC 关闭与焦点归位）
- 纯净任务清单视图（无冗余子步骤区块；会话内步骤交由官方 `@deepseek-ai/dsh-timeline`）
- 非阻塞提问与卡片内回复框（含一键采纳推荐与自动转递）
- 执行汇报 Markdown 渲染、确认完成与侧栏绿点联动消除、执行中删除拦截
- 外部事件触发（本地 `inbox/` 目录投递与坏文件隔离、HTTP 触发入口）
- 服务重启中断续跑（主对话冷恢复、跳过归档/取消/子对话）
- 多视口与窄屏响应式布局（无重叠、无裁切、无横向溢出）

## 测试流程与预期结果

### 侧边栏实时栏

**操作步骤**：
1. 打开 `:3081` 首页，保持左侧边栏展开，发起任意一个主对话让其跑完一轮。
2. 观察工作区列表正上方的实时栏分组变化。
3. 点击该条目跳转；再点击绿色「运行结束」条目右侧的 `✕` 关闭按钮。
4. 刷新浏览器页面。
5. 点击折叠侧边栏为窄条，再展开侧边栏。

**预期结果**：
- 工作区上方仅出现一套实时栏，不会出现双任务栏叠加。
- 对话运行中显示在红色「运行中」组，跑完一轮自动进入绿色「运行结束」组（即使当前正停在该对话视图也不会漏掉）。
- 若该对话归属某张任务卡片，行内同时显示关联任务标题；点击立即切到对应对话。
- 点击 `✕` 后绿点条目立即消失，刷新页面后不复活。
- 侧边栏折叠时实时栏完全隐藏，展开后立即恢复。

### 快速派发与两层管理器全功能执行闭环

**操作步骤**：
1. 点击左侧边栏图标行中的「任务管理」打开主面板。
2. 在顶部快速派发栏输入一项真实可验证的小任务（指明目标项目目录，如读取文件并生成结果文件），点击「派发」。
3. 观察顶部提示并等待任务卡片自动流转。
4. 在左侧列表选中该卡片，在右侧详情页依次查看任务正文、关联会话入口与最终汇报（确认不再出现「子步骤」区块）。
5. 分别点击「大管理器」「项目管理器」「执行会话」跳转按钮，并在执行会话中确认官方 `@deepseek-ai/dsh-timeline` 可用。
6. 点击详情页「确认完成」按钮。

**预期结果**：
- 顶部显示派发成功提示及大管理器快捷入口。
- 清单出现对应项目下的新任务卡片，状态依次从「已派发」→「执行中」→「已完成」。
- 执行会话真实调用了文件读写/命令执行工具并产出目标文件（证明 `task-exec` 预设工具链已彻底修通）。
- 详情页仅展示任务清单核心信息（需求正文、问答与带证据路径的 Markdown 执行汇报，无原始 HTML 注入风险），无冗余子步骤。
- 三个会话入口按钮均可直接跳转到对应对话。
- 完成后卡片带绿点未读提醒，点击「确认完成」后卡片绿点与侧边栏对应绿点同步消除。

### 直接新建任务与弹窗无障碍交互

**操作步骤**：
1. 点击主面板顶栏「新建任务」按钮。
2. 按 `ESC` 键关闭弹窗，检查焦点位置。
3. 再次打开弹窗，选择非版本仓库目录（如 `/tmp`）并选「独立隔离目录」，点击创建并立即启动。
4. 改选「当前目录」并填写标题与内容，点击创建。
5. 点击「开始执行」，在任务处于「执行中」时点击「删除」。
6. 先点击「标记失败」，再点击「删除」。

**预期结果**：
- 按 `ESC` 关闭弹窗后，键盘焦点自动回到「新建任务」按钮。
- 非仓库目录选隔离模式会被明确提示拒绝，且清单不留下空壳卡片。
- 「当前目录」创建成功并进入「已派发」；启动后进入「执行中」。
- 「执行中」状态下点击「删除」会被明确拦截并提示先停止/标记失败；标记失败后可正常删除，且静置跨轮询周期后不复活。

### 非阻塞提问与卡片回复框

**操作步骤**：
1. 让项目管理器或执行会话对某张卡片提出一个待确认问题（带推荐方案）。
2. 在主面板筛选「等待回复」，打开该卡片详情。
3. 点击问题下的「采纳推荐」或在回复框填写答复并提交。

**预期结果**：
- 提问后卡片与侧边栏均显示待回复提醒，但不会弹窗抢焦点。
- 回复框提交后，问题标记为「已答复」并保留记录，答复自动转发给对应会话继续推进；全部问题答完后卡片恢复为「执行中」或「已派发」。
- 已答复的问题不可重复覆盖提交。

### 外部事件触发与本地收件目录

**操作步骤**：
1. 往 `~/.dsh-dev/task-manager/inbox/` 放入一个损坏的 `.json` 文件和一个合法的任务 `.json` 文件（含 `text`、`project`、`source`）。
2. 等待一分钟自动巡检（或触发一次巡检）。

**预期结果**：
- 损坏文件被安全移至 `inbox/failed/`，不阻塞后续处理。
- 合法文件被送入大管理器路由并移至 `inbox/processed/`，卡片上显示对应外部来源标记，重启服务后不重复刷卡。

### 服务重启中断续跑

**操作步骤**：
1. 在 `:3081` 发起一个耗时稍长的普通主对话，在其仍在运行中时重启 `dsh-web-dev.service`。
2. 等待服务重启完成后观察该主对话。

**预期结果**：
- 服务恢复后自动冷恢复该被打断的主对话并追加一条续跑提示，继续完成未尽工作。
- 已归档对话、已正常结束对话与内部子对话不会被误唤醒。

### 响应式布局核查

**操作步骤**：
1. 将浏览器窗口依次调整到宽屏（`1440×900`）、中等屏（`1280×620`）与窄屏（`667×375`）。
2. 在窄屏下点击左侧列表中的一张卡片进入详情，再点击详情顶部返回按钮。

**预期结果**：
- 各尺寸下均无按钮裁切、元素重叠或横向滚动条。
- 窄屏自动切为单栏视图，详情页顶部显示返回按钮可顺畅返回列表。

## 修复清单与实机验收记录

本轮在 `:3081` 实机端到端验收中现场捕获并修复了两项真实缺陷，修复后全部回归复测通过：

- **修复执行会话预设单实例冲突**：`preset-task-exec` 此前一同挂载了宿主级单实例 `cua-driver-native` 插件，导致并发拉起执行会话时报 `computer use provider "cua-driver-native" is already registered`。已将 `cua` 仅保留在 `preset-all`、`preset-task-exec` 保留其余全套编码/文件/终端/技能/子代理/MCP 工具，实测 `task-exec` 顺利启动并完成真实读写与验证。
- **修复子步骤改写遗留幽灵步骤**：当会话传入全新 ID 集合（如 `1/2/3`）重写原有 `step-1/step-2/step-3` 清单时，旧逻辑按 ID 追加导致旧 `pending` 步骤残留。已改为「传入 ID 与现有集合零交集时整表替换、命中现有 ID 时增量更新」，并补充单元测试与实机复测确认零幽灵步骤。
- **已实测通过项**：
  - 自动化门禁：Rust `cargo clippy --all-targets -- -D warnings` 0 警告、`cargo test` **31/31 通过**（含真实 stdio 子进程 E2E）；TS `tsc --noEmit` 0 错误、`vitest` **65/65 通过**（含真实 Rust 二进制集成测试）；`tsdown` + `cargo build --release` 零错构建；生产 Rust 零 `.unwrap()`/`.expect()`。
  - `:3081` 认证 HTTP 与收件目录：`tools/tm-e2e.ts` 全通过，405(`Allow`)/415/400/409(`NOT_GIT_REPO` 原子回滚)/`Cache-Control: no-store` 全通过，`inbox/` 损坏 JSON 自动隔离至 `inbox/failed/`。
  - `:3081` 真三层 AI 闭环：`POST /dispatch` → 大管理器（`task-console-global`，工具面精确为 `task_dispatch`/`task_list`/`task_question`，无 bash/fs）→ 项目管理器（`task-console-project` 拆出 4 步骤并调 `task_start`）→ 执行会话（`task-exec` 真实读 `hello.txt`、写 `result.txt=RESULT=42`、校验并调 `task_report` 结单）全链一次跑通。
  - `:3081` 真实浏览器 UI 与多视口：工作区上方仅 1 套侧边栏实时栏并实时关联任务标题、侧栏折叠隐藏（`display: none`）与恢复正常、新建弹窗 `ESC` 关闭且焦点归位、`确认完成` 消除未读提示；`1440×900` / `1280×620` / `667×375` 三视口全部 0 按钮裁切、0 横向溢出（截图存于 `/tmp/tm-v08-e2e/`）。

- **新增多行派发完整面板并修复弹窗控件拉伸缺陷（响应用户第 1 项反馈）**：点击顶栏单行派发输入框立刻弹出宽幅多行「派发任务需求」弹窗（720px 宽、36px 紧凑工作区下拉、280px 高 12 行编辑区、`Ctrl+Enter` 快捷派发、`ESC` 保草稿并恢复焦点）；同步修复纵向 `.dsh-taskm-field` 内 `<select>`/`<input>` 被 `flex-basis:180px` 拉成 180px 超高黑块及底栏左右分栏被 CSS 顺序覆盖的问题（派发弹窗与新建弹窗均已修好）。
- **彻底移除任务台子步骤并恢复官方 `@deepseek-ai/dsh-timeline`（响应用户第 2 项反馈）**：从 Rust 核心、工具面（7 工具减为 6 工具，删除 `task_steps` 与 `TaskStep`）、前端卡片/详情 UI 及管理器/执行会话 persona 中彻底移除子步骤功能；`~/.dsh-dev/profiles/web/package.json` 已重新启用官方 `@deepseek-ai/dsh-timeline`；已验证 `:3081` 现存任务（含 `second-sight`）无感兼容加载、零「子步骤」DOM 与计数，且 `dsh-timeline` 与 `dsh-task-manager` 同步正常加载。

- **落地项目管理器任务重构、项目编排图、多验收圈与下方进度图表（响应用户第 3 项反馈 `1C2A3A4A5A6A7A`）**：
  - Rust 核心新增 `graph.rs`、SQLite `project_graphs` 表（非破坏追加，零清空现有 `:3081` 任务）、`Status::Paused`、`task_refactor` 第 7 工具与 `POST /graph/action` 第 11 路由，支持跨批次原子重构、Kahn 环检测、DAG 自动链式调度（并发上限 3 + Git 并发自动升 `worktree`）、级联暂停与软/硬验收门禁；新增 `readTimelineProgress` 只读读取官方 `@deepseek-ai/dsh-timeline`。
  - 前端新增 `[ 任务清单 | 项目编排图 ]` 切换、`ProjectGraphView.tsx` + `graph-layout.ts`（SVG 功能目标圈 + 验收圈 + 下方实时进度图表 + 目标/验收/重构弹窗）。
- **落地模型路由 v1 与打回自动升级（响应用户第 4 项反馈）**：
  - Rust 核心与 `GET|PUT /routing`（第 12 路由）新增 `ModelRoutingConfig`（默认 `managerModel = sensenova/deepseek-flash`、`aiAutoSelect = true`、5 档可用升级阶梯 `sensenova/deepseek-flash` → `nvidia-nim/moonshotai/kimi-k3.1-pro` → `agy-acp/claude-sonnet-5-5` → `agy-acp/gemini-4-neon` → `agy-acp/claude-opus-5-5`）；TS 边界新增 `selectModel` / `listModelCatalog` 回调；`~/.dsh-dev/profiles/web` 接入 `dsh-agy-native` 并把子代理配置从不可用的 `open-design-go-2` 换为 `nvidia-nim/moonshotai/kimi-k3.1-pro`。
  - 验收打回（`graph/action reject` 与 `status rework`）自动沿阶梯升至下一档更强模型并在原执行会话原地切模保留历史。
- **v0.9 实测证据（`:3081`）**：
  - 自动化门禁：`cargo clippy --all-targets -- -D warnings` 0 警告、`cargo test` **35/35 通过**（含 `refactor_dedup_cutin_autochain_worktree_pause_and_acceptance_gates` 与 7 工具/12 路由 stdio E2E）；`tsc --noEmit` 0 错误、`vitest` **68/68 通过**；`tools/tm-e2e.ts` 全通过。
  - `:3081` 实机 API：`GET /routing` 返回 15 个实时模型（含 SenseNova、NVIDIA NIM Kimi 与 8 个 `agy-acp` 模型）及 5 档默认阶梯；`PUT /routing` 持久化、还原及非法路由 400 校验全通过。
  - `:3081` 真实浏览器多视口（`1440×900` & `667×375`）：「任务清单」无子步骤残留、3 条真实 `second-sight` 任务正常展示；「模型路由」弹窗列出全部 15 模型与 5 档阶梯且 `ESC` 关闭；「项目编排图」下方进度图表实时展示全部 3 条任务及百分比、「请求重构任务」弹窗正常开关；全部视图 0 控制台报错、0 横向溢出。

- **编排图改为全自动生成与实时同步（响应用户第 5 项反馈「这个编排图应该是自动生成的」）**：
  - Rust 核心新增 `graph::sync_graph_with_tasks` 与 `orchestrator::sync_project_graph`：任意项目只要存在任务（通过 `POST /tasks`、`task_create`、`task_dispatch` 或历史任务加载 `GET /state`），引擎自动生成并持久化功能目标圆圈（`goal-auto-*`，含任务依赖映射）与软验收圈（`gate-auto-accept`「阶段验收」）；已启动/进行中/已完成任务自动定稿、未启动 `queued` 卡片保持草稿态防止 `reconcile` 误自启；删任务自动清理空占位圆圈及空图；项目管理器调用 `task_refactor` 时自动清退被替换的占位节点，零残留幽灵节点。
  - 前端移除有任务时的「尚未生成编排图 / 点击按钮生成」阻断空屏；工具栏仅在当前为自动占位图时展示「已自动生成」标签与可选「AI 梳理依赖」快捷按钮。实测 `cargo test` **37/37**、`vitest` **68/68**、`:3081` 实机 `second-sight`（4 目标圈 + 3 验收圈 + 8 连线）与新建临时项目自动建图/删除自清理全通过。

- **修复答复后仍标「已完成」的根因，并增加多次/再次汇报与最新答复自动回显（响应用户第 6 项反馈）**：
  - **根因**：(1) `answer_question` 仅在原状态为 `waiting` 时切回 `running`，导致已交过 `task_report(done)` 的任务在用户答复遗留问题并唤醒执行会话后仍卡在 `done`；(2) `record_session_event` 收到执行会话 `turn/start` 时未同步将任务翻回 `running`；(3) `TaskRecord.report` 仅存单条汇报且执行会话直接聊天答复未调 `task_report` 时不会同步回任务管理面板；(4) 项目管理器在标题中硬编码了「（已完成）」。
  - **修复**：(1) `answer_question`、`record_session_event(turn/start)` 与 `state_snapshot` 活跃轮次自愈统一把已唤醒执行会话的任务切回 `running`，清理侧边栏已完成标记、旧验收通过标记与标题尾部「（已完成）」字样；(2) `TaskRecord` 新增 `reports: Vec<TaskReport>`（兼容 `report` 始终指向最新一条），`task_report`、简报与执行会话 persona 明确支持**多次/再次汇报**；(3) `src/index.ts` 在 `session/event` 监听 `assistant/message` 并在 `turn/end` 随 `resume.event` 透传 `replyText`，若执行会话正常结束一轮却未调用 `task_report`，Rust 兜底将其最新答复自动记入 `reports`/`report`（标记为「会话最新答复」）并置未读提醒；(4) 前端详情区顶部突出展示最新汇报/答复，并在下方折叠保留全部「历史汇报（N）」。
  - **实测证据**：`cargo clippy --all-targets -- -D warnings` 0 警告、`cargo test` **39/39 通过**（含 `done_task_reopens_on_answer_and_turn_start_and_supports_multi_round_reports` 与 `strip_done_title_suffix_removes_status_tags_cleanly`）、`tsc --noEmit` 0 错误、`vitest` **69/69 通过**（含多轮汇报与折叠历史单测）、`tools/tm-e2e.ts` PASS、`:3081` 浏览器 `1440×900` & `667×375` 实测 `[data-report-section]` 0 报错/0 横向溢出。

### 重新测试清单（请用户复验）

- 打开任务管理面板确认左侧列表与右侧详情仅展示纯净任务清单（无「子步骤」区块与 `x/y` 计数），历史任务无报错加载
- 点击顶栏单行派发框 → 立即弹出完整多行派发面板 → 输入多行需求并选择工作区 → `ESC` 关闭确认草稿保留 → 重开点击「派发」验证送达大管理器
- 快速派发触发真实三层闭环（确认执行会话独立起动、无重复注册报错，且会话内步骤由官方 `@deepseek-ai/dsh-timeline` 管理）
- 侧边栏实时栏三组显示、跳转、绿点 `✕` 关闭及刷新持久化
- 服务重启中断续跑（在运行中主对话期间重启 `dsh-web-dev.service` 实测冷恢复）
- 点击顶栏「模型路由」：确认管理器默认 `sensenova/deepseek-flash`、AI 自动选模开启、5 档升级阶梯（SenseNova → Kimi → Sonnet → Gemini 4 Neon → Opus），修改并保存后刷新验证持久化
- 切到「项目编排图」：确认下方进度图表显示当前项目任务进度；点击「请求重构任务」让项目管理器调用 `task_refactor` 生成功能目标圈与软/硬验收圈，实测点击目标圈定稿/暂停/恢复与点击验收圈通过或打回升级返工
- 在已完成或待回复卡片上提交问题答复（或在关联执行会话继续追问）：确认任务卡片立刻切回「执行中」且不留「（已完成）」后缀；执行会话再次汇报或直接给出聊天答复后，确认任务管理面板详情顶部直接展示最新答复/汇报，并在下方折叠保留历史汇报

## 相关文档

- [[task-manager-redesign|任务台统一功能说明书]]
- [[0017-task-manager-unified-redesign|ADR-0017 任务台统一重设计]]
