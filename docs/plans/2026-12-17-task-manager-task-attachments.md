# 任务台任务内容支持图片/视频附件：调研结论与实现方案

> 调研任务：`t1-survey`（分支 `task/t1survey`，只做调研与文档，不改功能代码）。
> 首版 2026-12-17 提交在 `5cd6eed`；**2026-12-26 按当前生产代码复核并更新**（MyAI `74547aa` / dsh-extensions `f615e88` / deepseek-harness `39f63eec`），因为 worktree 被重建、上游已合入部分附件实现并演化。文中行号以该版本为准；后续若行号漂移，用同节给出的函数/符号名定位。
> 代码路径均为主检出 `/mnt/Storage/projects/MyAI`（本 worktree 未初始化 submodule）；配置层路径在 `~/.dsh`。

## 0. 本轮复核结论（2026-12-26）

**附件链路在 main 上是半落地状态：存储/上传/读取/GUI 预览/GC 已合入，但“任务附件随派发与生命周期消息下发到会话”这一层没有合入 main。**

| 能力 | main 现状 | 证据（当前 main） |
|---|---|---|
| `TaskRecord.attachments` 数据模型与校验 | 已落地 | `rust/src/models.rs:179`（`TaskAttachment`）、`:256`（校验/去重/上限 20）、`:320`（合并）、`:438`（`TaskRecord.attachments`） |
| 任务卡片持久化 | 已落地（整条 JSON 进 `tasks.body`，无需迁移） | `rust/src/store.rs:47`、`:276`、`:337` |
| 上传/读取 TS 流式路由 | 已落地 | `src/attachments.ts`、`src/index.ts:671-686`、README「任务附件」节 |
| `POST /tasks`、`task_create`、`task_refactor` 携带附件 | 已落地 | `rust/src/http.rs:176-182,439`、`rust/src/tools.rs:91,205`、`rust/src/orchestrator.rs:1649,3363` |
| GUI 新建/派发选择器与详情预览 | 已落地 | `src/client/attachments.tsx:71,142,377`、`TaskPanel.tsx:222,328,1179` |
| 附件孤儿 GC 兼容任务台库 | 已落地并已推送 `origin/main` | `~/.dsh/bin/dsh-disk-gc.mjs:148-186`（commit `ec1fcfe`，`git branch -r --contains` 命中 `origin/main`） |
| **附件随派发/执行/测试/验收消息下发** | **未合入 main** | `rust/src/bridge.rs:38-42` 的 `DeliverMessageRequest` 没有 `attachments`；`src/host-bridge.ts:136` 只生成一个 `text` block；`rust/src/briefs.rs` 无附件清单段；`rust/src/store.rs` 无 `dispatch_bundles` 表；`rust/src/http.rs:166` 的 `DispatchBody` 无 `attachments`；`rust/src/orchestrator.rs:1445/1485` 的派发路径无 bundle 逻辑 |

- **缺失代码在 `dsh-extensions` 的 `task/t3dispat` 分支上**（`4fd1e9a` 功能 + `ea60b85` 测试，merge-base `6c949ec`），`git branch --contains 4fd1e9a` 只有该分支；当前 main 比该基线多 46+ 提交，且新增了 `v3_engine.rs`/`V3Workbench.tsx` 等波次改造，**不能直接盲 cherry-pick**，需按第 8 节移植到当前函数结构。
- **直接后果**：`TaskPanel.tsx:500-512` 的快速派发会把 `attachments` 放进 `POST /dispatch` JSON，但 `http.rs:166` 的 `DispatchBody` 没有该字段（serde 默认忽略未知字段），附件被静默丢弃；即使通过 `POST /tasks` 建卡时带上了附件，`briefs.rs`/`host-bridge.ts` 也不会把附件送进大管理器、项目管理器、执行、测试或验收会话。
- 前端 `/state` 能看到附件、详情能预览/播放，但端到端验收项「附件派发与接收」在 main 上不成立；验收圈 `gate-attach-final` 的人工打回记录为 `并不能调用会报错scoped-input (dsh-scoped-input): never started`（`task-manager.db` 的 `project_graphs` 中 `gate-attach-final`），其中 `scoped-input` 报错属于插件/预设环境问题，与附件链路是两件独立事项；修复附件链路后仍需重新拉起实例做人工验收。
- 其他漂移（实现时顺带修）：插件 `README.md:15/36` 仍写 13 条 Rust 路由 / 12 条 HTTP 路由、实际 `http.rs:18` 的 `ROUTES` 已是 26 条；`rust/Cargo.toml:6` 描述仍写 7 tools/14 routes。

## 1. 代码位置地图

| 职责 | 位置（当前 main） | 说明 |
|---|---|---|
| 任务台插件根目录 | `/mnt/Storage/projects/MyAI/dsh-extensions/plugins/dsh-task-manager` | `package.json:3` 版本 0.8.0（README 标题写 v0.9.0，版本号漂移） |
| TS 宿主入口 / HTTP 转发 | `src/index.ts` | `MAX_BODY_BYTES = 512 KiB`（`:34`，`:185`）；`lease.hostRequest`（`:637`）；附件路由注册 `registerAttachmentRoutes`（`:671-686`） |
| TS 宿主 ↔ DSH 会话桥 | `src/host-bridge.ts` | `outboundMessage`（`:136`，只发 `text` block）；`deliver` live/resumed 两条路径（`:147-175`）；`case 'deliverMessage'`（`:195`） |
| TS 附件流式路由 | `src/attachments.ts` | 上传/读取路由与 Range 流式实现（见第 5、7 节） |
| TS 宿主 ↔ Rust RPC | `src/core.ts`、`src/service.ts`、`src/tools-entry.ts`、`src/tools.ts` | `core.call(method, params)` NDJSON；工具入口也建了 host bridge（`src/tools-entry.ts:147`） |
| 前端主面板 | `src/client/TaskPanel.tsx` | `DispatchModal`（`:152`）、`CreateTaskModal`（`:250`）、详情内容 `<p>`（`:1176`）、`TaskAttachments`（`:1179`） |
| 前端附件组件 | `src/client/attachments.tsx` | `uploadTaskAttachment`（`:71`）、`TaskAttachmentPicker`（`:142`）、`TaskAttachments`（`:377`） |
| 前端数据/API 层 | `src/client/model.ts` | `API_BASE`（`:7`）、`TaskAttachment`（`:28`）、`TaskRecord.attachments`（`:117`）、`ATTACHMENT_UPLOAD_PATH`（`:882`）、`apiJson`（`:940`） |
| 项目编排图/工作台视图 | `src/client/ProjectGraphView.tsx`、`src/client/V3Workbench.tsx`、`AcceptancePanel.tsx` | `V3Workbench` 是 schema v3 工作台（需求组、待决策、批量验收、worktree 合并等），不编辑任务内容 |
| Rust 领域模型 | `rust/src/models.rs` | `TaskAttachment`（`:179`）、`validate_task_attachments`（`:256`）、`merge_task_attachments`（`:320`）、`TaskRecord`（`:427`）、`GoalNode`（`:609`）、`AcceptanceGate`（`:808`）、`ProjectGraph`（`:843`）、`auto_title`（`:1768`） |
| Rust 存储 | `rust/src/store.rs` | SQLite WAL STRICT，schema v3；`tasks`（`:47`）、`project_graphs`（`:76`）、`DDL_V3_EXTENSIONS`（`:83`）、`upsert_task`（`:276`）、`mutate_task`（`:337`）、`init_v3_schema`（`:1397`） |
| Rust 简报生成 | `rust/src/briefs.rs` | `global_manager_brief`（`:18`）、`project_manager_brief`（`:49`）、`execution_brief`（`:79`）、`test_session_brief`（`:245`）、`acceptance_session_brief`（`:365`）等 |
| Rust 编排引擎 | `rust/src/orchestrator.rs`、`rust/src/v3_engine.rs`、`rust/src/graph.rs` | `assign_to_console`（`:1445`）、`dispatch_to_project`（`:1485`）、`attachment_ref`（`:1630`）、`create_task`（`:1649`）、`start_execution`（`:1763`）、`start_execution_inner_locked`（`:1789`）、`launch_or_wake_test_session_inner_locked`（`:2234`）、`start_gate_acceptance_inner`（`:4080`）、`refactor_project_plan`（`:3363`）；v3 调度内核在 `v3_engine.rs` |
| Rust LLM 工具 | `rust/src/tools.rs` | `task_dispatch`（`:51`）、`task_create`（`:76`）、`task_refactor`（`:115`）、`task_start`（`:255`）、`task_list`（`:398`）；附件参数 `:91`、`:205`；列表附件计数 `:844-847` |
| Rust HTTP 路由 | `rust/src/http.rs` | `ROUTES` 26 条（`:18`）；`MAX_BODY_BYTES`（`:16`，检查在 `:387`）；`DispatchBody`（`:166`）；`CreateTaskBody`（`:176`）；`/dispatch` 处理 `:415-427`；`/tasks` 处理 `:428-460` |
| Rust 主机回调契约 | `rust/src/bridge.rs` | `DeliverMessageRequest`（`:38-42`）、`HostBridge`（`:88` 起）、`host_err` |
| Rust RPC | `rust/src/rpc.rs` | `http.routes`（`:658`）、`http.handle`（`:659`）、`task.attachment_ref`（`:664`） |
| 任务台预设（管理器/执行角色） | `~/.dsh/profiles/web/cordis.patch.toml` | `preset-task-console-global`（`:581`，工具 `:623` role global `:626`）；`preset-task-console-project`（`:635`，工具 `:677` role project `:680`）；`preset-task-exec`（`:689`，工具 `:834` role exec `:837`） |
| DSH 附件服务接口 | `deepseek-harness/packages/attachment/attachment/src/index.ts` | `AttachmentStore`（`:77`）、`imageLimits`（`:83`）、`saveImages`（`:116`）、`saveImage`（`:186`）、`readImage`（`:195`）、`saveFileStream`（`:231`）、`fileHostPath`（`:265`）、`readImageRequest`（`:277`） |
| DSH 附件本地后端 | `deepseek-harness/packages/attachment/attachment-local/src/*` | 默认限制 `index.ts:36-48,163-167,195-200`；对象路径 `store.ts:52`、`file-store.ts:84`；请求图缓存 `index.ts:193`（`request-images`） |
| 会话附件/请求图片路由 | `deepseek-harness/packages/api/session-controller/src/media-references.ts` | `GET/HEAD /api/file`（`:76-82`，上限取 `imageLimits.maxImageBytes`，无 Range，整文件 `readBytes`） |
| 浏览器上传 staging | `deepseek-harness/packages/client/file-upload/src/index.ts` | `upload`（`:134` 附近 `saveFileStream`）、`uploadImageStream`（`:154`）、图片上限 `readAtMost`（`:173,310,320`） |
| 消息块与投影 | `deepseek-harness/packages/llm/llm/src/types.ts`、`content.ts` | `ImageBlock`（`types.ts:88`）、`FileBlock`（`types.ts:107`）；`image omitted`（`content.ts:81,115`）、`fileHandleText`（`content.ts:154`）、`projectFilesToText`（`:172` 附近） |
| DSH 聊天附件 UI | `deepseek-harness/packages/client/ui-attachment/*`、`ui-conversation/.../InputBar.tsx:527` | 草稿栏、图片画廊/灯箱、文件卡片；continuable 输入栏 `accept` 仅图片 |
| 磁盘 GC | `~/.dsh/bin/dsh-disk-gc.mjs` | 任务台库扫描 `:148-186`（`tasks` + `project_graphs`，读库失败 fail closed） |

## 2. 任务卡片 / 任务图数据模型与持久化

- **任务卡片 `TaskRecord`**（`rust/src/models.rs:427`）：核心字段包含 `id/title/content/attachments/status/workflow_stage/project/directory/run_mode/worktree_* / write_scopes / verified_unmerged / global_session_id / project_session_id / exec_session_id / phase / test_session_id / test_model / test_round / skip_test / source / goal_id / batch / depends_on / pause_reason / pause_source / model / escalation_index / model_history / needs_review / acknowledged / auto_retries / questions / report / reports / created_at / updated_at` 等。任务正文是单个 `content: String`；附件是 `#[serde(default, skip_serializing_if = "Vec::is_empty")] pub attachments: Vec<TaskAttachment>`（`:438`）。`auto_title`（`:1768`）取 `content` 首个非空行截断。
- **附件结构**：`TaskAttachment`（`:179`，`#[serde(tag = "kind", rename_all = "camelCase", rename_all_fields = "camelCase")]`）两态：`Image { attachment: ImageAttachmentRef, addedAt }` / `File { attachment: FileAttachmentRef, addedAt }`；`ImageAttachmentRef`（`:153`）为 `{attachmentId, mediaType, bytes, width, height, name?}`，`FileAttachmentRef`（`:166`）为 `{attachmentId, name, bytes}`；`MAX_TASK_ATTACHMENTS = 20`（`:17`）；`validate_task_attachments`（`:256`）校验 `sha256:<64 hex>`、大小/宽高/媒体类型/名称控制字符与长度、按 `attachmentId` 去重、总数上限；`merge_task_attachments`（`:320`）按 base 在前并集去重再校验。
- **项目编排图 `ProjectGraph`**（`:843`）：包含 `project/goals: Vec<GoalNode>`（`:609`）、`gates: Vec<AcceptanceGate>`（`:808`）、v3 的 `requirements/owner_session/pending_decisions/system_mode` 等扩展；**不复制任务内容或附件**，附件只落在 `tasks` 行。
- **SQLite 存储**：`~/.dsh/task-manager/task-manager.db`（状态目录解析 `rust/src/main.rs:24-40`：`--state-dir` > `DSH_TASK_MANAGER_STATE_DIR` > `$DSH_HOME/task-manager`）。`tasks(id, project, status, updated_at, body)` 中 `body` 是整条 `TaskRecord` JSON（serde），新增 serde-default 字段对旧行透明，无需改 DDL 或 `schema_version`（当前 v3，`store.rs:32`）；`project_graphs(project, body, updated_at)`；v3 追加 `requirements/task_evidence/doc_fingerprints/pending_decisions/system_mode/decisions_audit/acceptance_batches/owner_sessions` 等表（`store.rs:83-175`）。`GET /state` 返回 `StateSnapshot`（含全部任务及附件元数据），前端 `model.ts:117` 直接消费。
- **写路径**：`POST /tasks` → `CreateTaskInput`（`orchestrator.rs:90-104`，含 `attachments`）→ `create_task`（`:1649`）；`task_refactor` → `refactor_project_plan`（`:3363`，`upsertTasks[].attachments` 提供则替换、不传保留；`mergeTasks` 按并集去重）；`dispatch_to_project`（`:1485`）当前新建任务固定写 `attachments: Vec::new()`（`:1554`），复用已有任务也不合并附件——这正是第 8 节要改的点。

## 3. 任务内容编辑组件入口（GUI）

1. **新建任务 `CreateTaskModal`**（`src/client/TaskPanel.tsx:250`）：标题 input、内容 textarea、项目目录 select/自定义、运行方式、需人工确认、`TaskAttachmentPicker`（`:328`）；提交 `POST /tasks` JSON（`:286-297`，附件数组仅非空时携带）→ Rust `create_task` 已支持并持久化。
2. **快速派发 `DispatchModal`**（`TaskPanel.tsx:152`）：工作区 select + 大文本域 + `TaskAttachmentPicker`（`:222`，已支持上传、拖拽、粘贴、进度/重试/移除）；提交 `POST /dispatch` JSON（`:500-512`，`submitDispatch` 带 `attachments`）——**但 Rust `DispatchBody`（`http.rs:166`）没有 `attachments` 字段，当前被 serde 静默丢弃**，属于未合入的 t3 层。顶部输入条（`data-dispatch-input`）点击即打开该弹窗。
3. **任务详情**（`TaskPanel.tsx:1176-1179`）：正文以纯文本 `<p className="dsh-taskm-content">{selectedTask.content}</p>` 展示；其下 `<TaskAttachments task={selectedTask} localeId={localeId} />` 只读渲染图片/视频/文件；问答、打回草稿、汇报为另外的区域。**任务创建后没有 GUI 内容编辑（增删附件/改正文）入口**；改任务内容/附件只有 LLM 工具 `task_refactor` 的 `upsertTasks[].content` / `.attachments`（`tools.rs:115-220`，`orchestrator.rs:3363`）。
4. **项目编排图视图**（`ProjectGraphView.tsx` / `V3Workbench.tsx`）：显示目标、验收圈、请求重构文本域、批量验收与 worktree 操作，不编辑任务内容。

## 4. 下发链路：任务内容如何被携带与转述（当前 main）

**统一出口**：所有给会话的消息由 Rust `HostBridge::deliver_message`（`bridge.rs:88` 起）发出：`DeliverMessageRequest { session_id, text, source: user|task-manager }`（`bridge.rs:38-42`）→ `src/host-bridge.ts` `deliver`/`outboundMessage`（`:136`，`content: [{ type: 'text', text }]`）→ `agent.followup(message)`。**当前只有纯文本，没有任何附件/第二个内容块**（`HostBridge` 其他实现方 `tools-entry.ts:147` 复用同一个 `createHostBridge`）。

| 入口 | 函数（当前行） | 简报 / 内容转述 |
|---|---|---|
| 快速派发 `POST /dispatch` | `assign_to_console`（`orchestrator.rs:1445`） | `global_manager_brief`（`briefs.rs:18`）把 `text` 原样放入 `## 任务需求`；deliver 在 `:1473`；当前不收附件 |
| 大管理器 `task_dispatch` | `dispatch_to_project`（`:1485`） | 按 `content.trim() ==` 复用/建卡（`:1559-1608`）；`project_manager_brief`（`:49`）含 `## 任务内容
{task.content}`；deliver 在 `:1612`；当前不带附件 |
| `task_create` | `create_task`（`:1649`） | 建卡（支持 `attachments`），`start_now` 时拉起执行；不直接发 PM 简报 |
| `task_start` / 自动拉起 | `start_execution`（`:1763`）→ `start_execution_inner_locked`（`:1789`） | `execution_brief`（`briefs.rs:79`）含 `## 任务需求
{task.content}`；复用会话与新建会话两处 deliver（`:1810`、`:1932`），当前只文本 |
| 开发完成 → 独立测试会话 | `submit_report`（`:2420`）→ `launch_or_wake_test_session_inner_locked`（`:2234`） | `test_session_brief`（`briefs.rs:245`）含 `## 任务需求
{task.content}`；deliver `:2332`，当前只文本 |
| 测试通过/人工验收 → 验收会话 | `start_gate_acceptance_inner`（`:4080`） | `acceptance_session_brief`（`briefs.rs:365`）汇总目标下任务摘要；deliver `:4253`，当前只文本 |
| 问答/打回/汇报提醒/交接 | `answer_question`（`:2078`，deliver `:2190`）、`submit_report`（`:2603,2713,2734`）、`update_status`（`:2756`，deliver `:3040`）、`submit_acceptance`（`:4409`，deliver `:4527,4760`）、`handle_graph_action`（`:4786`，deliver `:4811,4947,5192`）、`nudge_stalled_empty_goals`（`:6089`）、`handle_missing_verdict_on_turn_end`（`:6232,6333`）、v3 引擎 `v3_engine.rs:410,552,664,995`、`rpc.rs:1053` | 拼接文本简报；这些同一会话上下文的提醒按设计可不带附件，但新增 `attachments` 字段后 **全部 24 处 `DeliverMessageRequest` 构造点都要补齐字段** |
| `task_list` 工具 | `tools.rs:398`，格式化 `format_task_list_text`（附件计数 `:844-847`） | 任务行只输出 `[status] title (id) — project`（有附件追加 ` [附件:N]`），**不含 content 全文与 ref**，避免 token 膨胀 |
| `task_refactor` | `refactor_project_plan`（`:3363`） | 改写字段后按需自动拉起就绪任务；合并任务时附件并集已在当前 main 实现 |

**结论**：下发链路的自然注入点仍是 `DeliverMessageRequest.attachments` + `host-bridge.ts` 把 `image`/`file` 转成 DSH content blocks，同时在 `briefs.rs` 增加附件清单（文件名/类型/大小/宽高/派发批次 ID），让纯文本/非视觉模型也能靠句柄文本拿到只读路径。当前这些代码在 `task/t3dispat` 分支，需移植（第 8 节）。

## 5. 现有附件机制盘点

### 5.1 服务与引用形状

- 服务键 `ctx.attachments`（`packages/attachment/attachment/src/index.ts:77` `AttachmentStore extends Service`）：`imageLimits`（`:83`）、`saveImage`/`saveImages`（`:186`/`:116`）、`readImage`（`:195`）、`imageHostPath`（`:203` 附近）、`readImageRequest`（`:277`）、`saveFileStream`（`:231`）、`fileHostPath`（`:265`）、`isAttachmentError`（`:174`）。文件通道**没有大小/类型/数量准入上限**，逐字节流式、必须背压；图片通道只接受 `image/png|jpeg|webp|gif`（`attachment-local/src/index.ts:200`）。
- 引用类型（`attachment/src/types.ts`）：`ImageAttachmentRef { attachmentId, mediaType, bytes, width, height, name?, originalDimensions? }`；`FileAttachmentRef { attachmentId, name, bytes }`；`attachmentId` 是 `sha256:<64 hex>` 的不透明表示。
- 落盘布局（本机 `~/.dsh/attachments/v1/`）：`objects/<2>/<sha256>`（归一化图片，`store.ts:52`）、`file-objects/<2>/<sha256>`（原样文件对象本体，`file-store.ts:84`）、`files/<2>/<sha256>/<name>`（原样文件可读叶名）、`request-images/`（按模型路由的裁剪缓存）；运行目录实际还有 `tmp/`。缓存目录 `~/.dsh/cache/attachments/request-images`。
- 默认尺度（`attachment-local/src/index.ts:36-48,163-167,195-200`）：`maxImageBytes = 50 MiB`、`maxImagesPerMessage = 20`、`maxMessageImageBytes = 200 MiB`、`maxImagePixels = 64,000,000`、`maxImageDimension = 65,535`；归一化目标 2048×2048 像素 / 8192 长边 / 4 MiB 编码体积。

### 5.2 上传通道（聊天已有；任务台已自建）

- 聊天浏览器 `file-upload`：`upload`（`packages/client/file-upload/src/index.ts:134` 附近 `saveFileStream`）与 `uploadImageStream`（`:154`，先按 `min(maxImageBytes, maxMessageImageBytes)` 截断 `:173,310,320`）→ `saveImages`；receiptId 绑定接收的 Agent/Session。
- 聊天输入栏 `InputBar.tsx:527`：普通会话 file input 不设 `accept`（任意文件含视频走通用 file）；continuable 子会话 `accept` 仅图片。
- 任务台不能直接复用会话 receipt（任务卡片先于会话存在、跨会话）；已用 `src/attachments.ts` 自建两条直连 `webServer` 的 exact 路由（见第 7 节）。

### 5.3 模型与工具如何看见附件

- 消息块（`packages/llm/llm/src/types.ts:88,107`）：`ImageBlock { type:'image', attachment: ImageAttachmentRef, offloaded? }`、`FileBlock { type:'file', attachment: FileAttachmentRef }`。
- 图片：视觉模型经 `readImageRequest` 生成按路由裁剪的变体；文本模型或超限时投影成占位文本 `[image omitted because this model accepts text only; attachment sha256:…]`（`content.ts:81`；超限占位 `:115`）。
- 文件/视频：任何 provider 都拿不到字节；请求装配把 `FileBlock` 投影成 `fileHandleText`（`content.ts:154`）：`[File <name> (N bytes, sha256:…): verbatim read-only copy saved at <执行世界路径>…]`，路径来自 `attachments.fileHostPath(ref)` + `fs.processPathFromHostPath`。本机 local fs 下即 `~/.dsh/attachments/v1/files/...` 宿主绝对路径，执行会话的 `bash`/文件工具可直接读。DSH **没有视频多模态输入**。
- 会话日志只存 durable ref（不存 base64/blob URL）；图片字节可用 `session.attachment`（`packages/api/session-controller/src/commands.ts:464` `readImage`）或 `/api/file` 读。

### 5.4 GUI 现有渲染与预览能力

- **DSH 聊天**：`ui-attachment` 渲染草稿附件轨（草稿栏）、全屏拖放、聊天/轨迹持久图片画廊与原始图灯箱；`FileCard` 只显示通用文件卡片（无内联音视频播放）。`/api/file?path=` 仅 `GET/HEAD`、上限 `maxImageBytes`（50 MiB）、忽略 Range、整文件读入内存（`media-references.ts:26-82`）。
- **任务台**：`src/client/attachments.tsx` 已实现：XHR 上传进度（`uploadTaskAttachment:71`）；`TaskAttachmentPicker`（`:142`）多选/拖拽/粘贴（`:242,355`）、图片 `URL.createObjectURL` 预览与失败重试、大视频提示（≥50 MiB 标 `attachLargeVideoHint`）；`TaskAttachments`（`:377`）图片网格+灯箱（`:467-479`，切任务清空）、视频 `<video controls preload="metadata">`（`:431-443`）、文件卡片与下载（`:440,461`）。样式在 `styles.ts:376+`。
- **缺口**：任务台后端 `/dispatch` 收不到附件、下发链不送附件；创建后无附件增删编辑 UI。

## 6. 大体积视频的既有约束（汇总）

1. **不进入图片通道**：仅 4 种栅格图；50 MiB/张、20 张/消息、200 MiB/消息；视频作为 image 会被拒（`UNSUPPORTED_IMAGE_TYPE`/`IMAGE_TOO_LARGE`）。
2. **作为通用 file 可任意大**：`saveFileStream` 流式落盘、无大小与类型上限；但模型只能得到句柄文本 + 只读路径，理解内容需 `ffmpeg`/抽帧/脚本；DSH 无视频多模态输入。
3. **`/api/file` 不能播放大视频**：上限 50 MiB、无 Range、整文件读入内存；浏览器 `<video>` 拖动进度依赖 206。
4. **任务台 JSON 路由不能传二进制**：`src/index.ts:34,185` 的 512 KiB 上限 + `http.rs:16,387` 再次检查，且响应 body 为字符串；所以上传/读取必须走 `attachments.ts` 的 TS 流式路由（已实现）。
5. **GC**：上游附件无 GC，本机 `~/.dsh/bin/dsh-disk-gc.mjs` 按 `sessions.db` + `task-manager.db` 引用集合回收未被引用的 64 位 hex（mtime 早于 2h）；任务台扫描 `:148-186` 已合入并推送。
6. **浏览器编解码**：`<video>` 对 mp4(H.264)/webm 可用；mkv/mov/hevc 视浏览器实现；失败时保留文件卡+下载链接即可，服务端不转码/不抽首帧封面（`preload="metadata"` 自取首帧）。
7. **上传体验**：`fetch` 无上传进度事件，任务台已用 XHR `upload.onprogress`（`attachments.tsx:71-100`）。

## 7. 已实现部分说明（main 当前行为，供实现任务对照）

- **数据模型**：`TaskRecord.attachments` + `TaskAttachment`/校验/合并已合入（`models.rs:179-327,438`）；单任务最多 20 个、按 `attachmentId` 去重、校验失败 `INVALID_INPUT`。
- **上传路由** `POST /plugins/dsh-task-manager/attachments/upload?name=<encoded>&kind=image|file`（`src/attachments.ts:19,351-383`，注册在 `src/index.ts:671-686`）：`kind=image` 走 `saveImages`（上限 `min(maxImageBytes, maxMessageImageBytes)` 默认 50 MiB，415/413 错误映射）；`kind=file` 把 `IncomingMessage` 包装成 `AsyncIterable` 走 `saveFileStream`（不缓冲、无上限、AbortController 中断）；未挂任务的上传对象由 GC 2h 后回收。
- **读取路由** `GET|HEAD /plugins/dsh-task-manager/attachment?taskId=&id=`（`attachments.ts:20,465-600`）：先调用 Rust `task.attachment_ref`（`rpc.rs:664`，`orchestrator.rs:1630`）校验归属；图片 `readImage` 返回字节（immutable cache、nosniff、CSP sandbox）；文件 `fileHostPath` + `stat` 校验大小 + `parseRangeHeader`（`:394`）206 流式 + MIME 映射（`:26-58`）+ HEAD/405/404/416/503；不用 `/api/file`。
- **GUI**：`CreateTaskModal`/`DispatchModal` 共用 `TaskAttachmentPicker`，详情 `TaskAttachments`（见 3、5.4）；`model.ts:28,117,882,940` 已定义类型与 URL 构造。
- **GC**：`~/.dsh/bin/dsh-disk-gc.mjs:148-186` 只读扫 `tasks`/`project_graphs` body 的 64 hex 摘要并入引用集合；读库失败 fail closed。
- **测试现状**：`tests/attachments.test.ts`、`tests/client-ui.test.tsx`、`tests/client-model.test.ts`、`tests/host.test.ts`、`rust/src/{models,http,tools,orchestrator}.rs` 中已有附件校验/路由/UI/合并回归；t3 分支另有派发下发测试（见 8.7）。

## 8. 剩余实现方案：把附件下发链路（t3）移植到当前 main

> 参考实现：`task/t3dispat` 分支 `4fd1e9a`（功能）+ `ea60b85`（测试）。取差异用 `git -C /mnt/Storage/projects/MyAI/dsh-extensions diff 6c949ec task/t3dispat -- plugins/dsh-task-manager/...`（注意该 diff 含大量 rustfmt 噪音，按下面条目取语义）。因为 main 已新增 `v3_engine.rs`/v3 工作台/新路由，**按当前函数名与锚点逐项移植，不直接 cherry-pick**。

### 8.1 Rust 数据模型与存储（`models.rs` / `store.rs` / `Cargo.toml`）

1. `models.rs` 新增 `DispatchBundle { id, session_id: Option<String>, text_hash: String, attachments: Vec<TaskAttachment>, created_at: i64 }`（`#[serde(rename_all = "camelCase")]`，`attachments` `#[serde(default)]`）。
2. `rust/Cargo.toml` 增加 `sha2 = "0.10"`（当前 main 没有；t3 用它算 `text_hash`；`Cargo.lock` 同步）。
3. `store.rs` 在 `DDL_V3_EXTENSIONS`（`:83`）末尾追加（`CREATE TABLE IF NOT EXISTS`，**不改 schema_version，不动 v2→v3 迁移**）：
   ```sql
   CREATE TABLE IF NOT EXISTS dispatch_bundles (
     id TEXT PRIMARY KEY,
     session_id TEXT,
     text_hash TEXT,
     attachments TEXT NOT NULL,
     created_at INTEGER NOT NULL
   ) STRICT;
   CREATE INDEX IF NOT EXISTS idx_dispatch_bundles_match ON dispatch_bundles(session_id, text_hash, created_at DESC);
   ```
   现有 `init_v3_schema` 对 v3 库每次打开都会执行 `DDL_V3_EXTENSIONS`（`store.rs:1434-1439`），新表自动建好；新库/迁移路径也会执行（`:1469,:1493`）。
4. `store.rs` 加方法（照 t3 实现）：`insert_dispatch_bundle(&DispatchBundle)`、`take_dispatch_bundle(id)`（事务读+删，返回 `Option<DispatchBundle>`）、`take_matching_dispatch_bundle(session_id, text_hash, min_created_at)`（fallback：同 session+文本哈希且窗口内最近一条，事务取走）、`find_matching_dispatch_bundle(session_id, text_hash)`（不消费，仅用于告警）；JSON 解析坏数据要报 `InternalError`。

### 8.2 主机回调契约（`rust/src/bridge.rs` + `src/host-bridge.ts`）

1. `bridge.rs:38` `DeliverMessageRequest` 增加 `#[serde(default, skip_serializing_if = "Vec::is_empty")] pub attachments: Vec<TaskAttachment>`（import `TaskAttachment`）。
2. 补齐 **全部 24 处** `DeliverMessageRequest { ... }` 构造点（当前 main：`orchestrator.rs` 19 处 `:1473,1612,1810,1932,2190,2332,2603,2713,2734,3040,4253,4527,4760,4811,4947,5192,6089,6232,6333`；`v3_engine.rs:410,552,664,995`；`rpc.rs:1053` 测试桩；测试里模拟 host 的 duck 类型按需补 `..Default::default()` 或 `attachments: Vec::new()`）。只有「把任务本质需求交给会话」的点传附件（见 8.4），其余传空。
3. `src/host-bridge.ts`：`outboundMessage(text, source, attachments = [])` 生成 `content: [{type:'text',text}, ...{type:'image',attachment} / {type:'file',attachment}]`；`deliver()` 增加 `attachments` 参数并透传到 live/resumed 两条 `followup`；`case 'deliverMessage'` 读取 `params.attachments`（非数组当空）；未知 `kind` 忽略（兼容旧 core）。`src/tools-entry.ts:147` 复用同一 `createHostBridge`，自动生效。

### 8.3 简报（`rust/src/briefs.rs`）

1. 移植 `format_byte_count` 与 `push_attachment_section(out, attachments, dispatch_id)`（来自 t3 `t3-briefs.diff`）：无附件且无 dispatchId 时**完全不输出**（既有简报/测试零变化）；有附件时输出 `## 任务附件（N 个，已随本消息以附件块送达）`，逐项 `- [图片] name（W×H，N 字节）` / `- [文件] name（N 字节）`；有 dispatchId 时加 `- 派发批次 ID：`id`（附件 N 个；调用 task_dispatch 时原样传 dispatchId…）` 与「请勿再向用户索要附件」提示。
2. 签名更新（当前锚点）：`global_manager_brief`（`:18`）+ `attachments, dispatch_id`；`project_manager_brief`（`:49`）+ `attachments`；`execution_brief`（`:79`）+ `attachments`；`test_session_brief`（`:245`）+ `attachments`；`acceptance_session_brief`（`:365`）+ `attachments`。这些函数的所有调用点（`orchestrator.rs:1462,1601,1791,1897,2267,4170` 附近）与单元测试 sync 更新。
3. 保持「无附件时输出字节级不变」以便现有断言全部通过；新增测试覆盖有/无附件（参照 t3 `briefs.rs` 测试 `attachment_sections_render_global_project_exec_and_test_briefs`）。

### 8.4 编排器（`rust/src/orchestrator.rs`）

1. `DispatchProjectInput`（`:80-87`）增加 `dispatch_id: Option<String>`、`attachments: Vec<TaskAttachment>`；`ConsoleDispatchResult` 增加 `dispatch_id: Option<String>`；`ProjectDispatchResult` 增加 `attachment_warning: Option<String>`（serde skip none）。
2. `assign_to_console`（`:1445`）增加 `attachments: &[TaskAttachment]` 参数：先 `validate_task_attachments`；非空时生成 `dsp-<uuid>`，写入 `DispatchBundle { id, session_id: Some(manager.session_id), text_hash: sha256_hex(trimmed), attachments, created_at: now_ms() }`；`global_manager_brief(..., &attachments, dispatch_id.as_deref())`；`deliver_message` 带着 `attachments`；返回 `dispatch_id`。新增 `sha256_hex` 与 `DISPATCH_BUNDLE_FALLBACK_WINDOW_MS = 5*60*1000`。
3. `dispatch_to_project`（`:1485`）：解析 input 附件与 `text_hash`；若显式 `dispatchId`：`take_dispatch_bundle`，校验 bundle.session_id 属于 caller/全局会话（不匹配要 `Forbidden` 且把 bundle 放回），合并 `merge_task_attachments`；id 不存在/已用则 `attachment_warning`。未传 dispatchId 但 caller session 有：先 `take_matching_dispatch_bundle(session, text_hash, now - 5min)` 兜底；若只有窗口外未消费 bundle，`find_matching_dispatch_bundle` 生成告警文本「含 N 个附件但未传 dispatchId，附件未挂到任务卡片」。
4. `dispatch_to_project` 的建卡/复用：复用 `existing` 时 `mutate_task` 内 `if !attachments.is_empty() { t.attachments = merge_task_attachments(&t.attachments, &attachments)?; }`；新建任务 `attachments: attachments.clone()`（当前是 `Vec::new()`，`:1554`）；给 PM 的 `deliver_message` 传 `attachments: task.attachments.clone()`（`:1612`）。
5. `start_execution_inner_locked`（`:1789`）复用/新建两个 deliver（`:1810`、`:1932`）传 `attachments: task.attachments.clone()`，`execution_brief` 传 `&task.attachments`。
6. 测试会话 `launch_or_wake_test_session_inner_locked`（`:2234`，deliver `:2332`）：`test_session_brief(&prospective, ..., &prospective.attachments)`，deliver 传 `attachments: prospective.attachments.clone()`。
7. 验收会话 `start_gate_acceptance_inner`（`:4080`）：在组装 `gate_tasks` 后聚合目标下所有任务附件（按 `attachment_id` 去重、`truncate(MAX_TASK_ATTACHMENTS)`，参照 t3 的 `attachment_union`/`seen_attachments`）；`acceptance_session_brief(..., &acceptance_attachments)`；deliver（`:4253`）传 `attachments: acceptance_attachments`。
8. 其余 deliver 点（问答/汇报提醒/打回/交接/`nudge_*`、`v3_engine.rs`、`rpc.rs`）传 `attachments: Vec::new()` 即可；交接新会话若重发 `execution_brief`，按上述 execution 路径已带附件。

### 8.5 工具与 HTTP（`rust/src/tools.rs` / `rust/src/http.rs`）

1. `tools.rs`：`DispatchArgs`（`:455` 附近）加 `#[serde(default)] dispatch_id: Option<String>`；`task_dispatch` spec（`:51-68`）加 `dispatchId` 参数，output_schema 加 `attachmentWarning`；调用 `dispatch_to_project(DispatchProjectInput { ..., dispatch_id: a.dispatch_id, attachments: Vec::new() })`；返回文本在有 `res.attachment_warning` 时追加，并在 `data` 加 `attachmentWarning`。`task_create`/`task_refactor` 的 `attachments` 与 `task_list` 的 `[附件:N]` 已存在，无需改。
2. `http.rs`：`DispatchBody`（`:166-173`）加 `#[serde(default)] attachments: Vec<TaskAttachment>`；`/dispatch`（`:415`）调用 `assign_to_console(&body.text, body.project.as_deref(), body.source.as_deref(), &body.attachments)`；`/tasks` 已支持附件。
3. `POST /dispatch` 响应新增可选 `dispatchId`（`ConsoleDispatchResult`），前端可暂时忽略；`/dispatch` 512 KiB 限制不变（ref 很小）。

### 8.6 前端（已基本完成，仅需小改）

- `TaskPanel.tsx:500-512` 已经发送 `attachments`；后端修好后自然生效。
- 可选：`submitDispatch` 成功响应里带 `dispatchId` 时目前无需展示；若要做「派发带附件但未传 dispatchId」提示，工具返回已有 warning。
- 附件编辑增强（创建后增删附件、正文编辑）仍属后续可选，不在本次补齐范围（见第 11 节）。

### 8.7 测试与移植参考

- 直接参考/移植 t3 测试：`ea60b85` 的 `orchestrator::tests::task_attachments_follow_execution_test_and_acceptance_deliveries`（覆盖派发→执行、测试、验收三段收到附件与简报附件段）；`4fd1e9a` 里的 store `dispatch_bundles_take_by_id_match_window_and_find_without_consuming`、http `/dispatch` 附件测试、tools `attachmentWarning` 测试、host.test 的 `deliverMessage` 图片/文件块断言（`tests/host.test.ts` t3 diff 32 行）、briefs 测试。
- 因当前 main 的 `task/t3dispat` 基线较旧（缺 `v3_engine.rs`/新路由/新 schema），移植时以当前 `Store`/`TaskManagerEngine` 签名和 `DeliverMessageRequest` 构造点为准；新增测试至少覆盖：有附件/无附件简报差异、dispatchId 显式/窗口兜底/不存在告警/跨会话拒绝、复用任务附件并集、执行/测试/验收会话收到 `image`/`file` blocks、`task.attachment_ref` 仍正常。
- 门槛：`cargo clippy --manifest-path rust/Cargo.toml --all-targets -- -D warnings`、`cargo test --manifest-path rust/Cargo.toml`、`nub run typecheck`、`nub run test`、`nub run build`。

## 9. 实施拆分（供后续实现任务直接执行）

- [x] T-A Rust 数据模型/存储/校验/合并（已落地：`models.rs:179-327,438`、`store.rs:276,337`）
- [x] T-C TS 上传/读取流式路由（已落地：`src/attachments.ts`、`src/index.ts:671-686`）
- [x] T-D GUI 选择器/详情预览（已落地：`src/client/attachments.tsx`、`TaskPanel.tsx`）
- [x] T-E GC 扫描任务台库（已落地：`~/.dsh/bin/dsh-disk-gc.mjs:148-186`，commit `ec1fcfe` 已在 `origin/main`）
- [ ] **R-1 模型/存储**：`DispatchBundle` + `sha2` 依赖 + `dispatch_bundles` 表与四个方法（8.1）
- [ ] **R-2 契约/宿主**：`DeliverMessageRequest.attachments` + 24 处构造点 + `host-bridge.ts` blocks（8.2）
- [ ] **R-3 简报**：`briefs.rs` 附件清单段与五个函数签名/调用点（8.3）
- [ ] **R-4 编排**：`assign_to_console`/`dispatch_to_project`/exec/test/acceptance 的附件与 dispatch bundle（8.4）
- [ ] **R-5 工具/HTTP**：`task_dispatch.dispatchId`、`DispatchBody.attachments`、`task_dispatch` 告警输出（8.5）
- [ ] **R-6 测试/文档**：移植 t3 测试 + 补齐新场景；更新 `README.md` 路由数/附件下发说明与 `Cargo.toml` 描述（8.7）

## 10. 验收步骤（补齐 R-1..R-5 后冒烟）

1. **建卡带图+视频**：新建任务弹窗选一张 PNG（<50 MiB）与一个 >50 MiB mp4 → 提交 → 详情出现缩略图与 `<video>` 播放器，拖动进度返回 206；重启服务后仍在。
2. **快速派发**：派发弹窗附图片/视频 → 响应带 `dispatchId`，大管理器会话首条消息含 `## 任务附件` + 图片/文件 blocks（文本模型显示占位/句柄路径）；大管理器调 `task_dispatch` 传 `dispatchId`（或省略走 5 分钟文本哈希兜底）→ 新卡片带附件；未传且过期时返回 `attachmentWarning`。
3. **下发到执行/测试/验收**：`task_start`/测试会话/验收会话首条消息都能看到附件清单段与对应 blocks；执行会话 `bash` 能读到文件 `~/.dsh/attachments/v1/files/...` 只读路径。
4. **重构/合并**：`task_refactor.mergeTasks` 后目标卡附件为并集去重；`upsertTasks[].attachments` 替换语义；`POST /tasks`/`task_create` 附件校验失败返回 400/`INVALID_INPUT`。
5. **GC 不误删**：`node ~/.dsh/bin/dsh-disk-gc.mjs`（dry-run）确认任务附件对象不在孤儿列表；`--apply` 后仍可读。
6. **回归**：无附件任务的简报/工具/路由测试保持通过（`cargo test`、`nub run test`）；`task_list` 仍只多 `[附件:N]` 不泄露 ref 全文。

## 11. 待确认项 / 风险

- **鉴权口径**：两条附件 TS 路由与现有 `/plugins/dsh-task-manager/*` 用同一 webServer 监听与同一前置校验；部署是否有全局 token/cookie 中间件按现有 `apiJson` 同源相对路径+401 处理，未变。
- **创建后编辑附件/正文**：第一版仍只有新建/派发时附加 + 详情只读；后续若需编辑入口，另立任务增加 `/attachment/add|remove` 与详情编辑态。
- **视频首帧缩略图/转码**：不做；浏览器 `preload="metadata"` 自取首帧，失败则保留下载链接。
- **附件上限**：20 个/任务与 DSH 单消息图片上限对齐；改 `MAX_TASK_ATTACHMENTS` 常量即可。
- **跨仓库顺序**：GC 已经在 `~/.dsh` main 生效（`ec1fcfe`，已 push）；R-1..R-5 在 `dsh-extensions`（submodule 内提交并更新 `MyAI` 指针），**不要自动 merge 到主分支**（本任务 worktree 约束）。上线顺序建议先在隔离 worktree 验证 t3 移植，再合入并部署实例做人工验收（并另查 `scoped-input` 插件 never started 的环境问题）。
- **行号漂移**：当前 main 更新快（本轮复核基准 MyAI `74547aa` / dsh-extensions `f615e88`）；实现时优先按函数/符号名定位，差异大时重跑本节的 `grep` 锚点。
- **文档漂移**：`README.md` 路由数/工具数、`rust/Cargo.toml` description 为旧值，R-6 一并修正；`task-manager` DB 测试数据、运行中会话不被打断。

## 12. 关键证据索引（当前 main 行号）

- 任务模型/持久化：`dsh-extensions/plugins/dsh-task-manager/rust/src/models.rs:17,153,166,179,256,320,427,438,609,808,843,1768`；`rust/src/store.rs:32,43-167,276,337,1397-1493`。
- 附件 TS 边界：`src/attachments.ts:19-20,26-58,250,303,351,394,465,514,536,559-591`；`src/index.ts:34,185,637,671-686`；`src/host-bridge.ts:136,147-175,195`；`src/tools-entry.ts:147`。
- 简报/下发：`rust/src/briefs.rs:18,49,79,126,144,168,192,231,245,319,365,431,450,489,518,545`；`rust/src/bridge.rs:38-42,88`；`rust/src/orchestrator.rs:1445,1473,1485,1612,1630,1649,1763,1789,1810,1932,2078,2190,2234,2332,2420,2603,2713,2734,2756,3040,3363,4071,4080,4253,4409,4527,4760,4811,4947,5192,6089,6232,6333`；`rust/src/v3_engine.rs:410,552,664,995`；`rust/src/rpc.rs:658,659,664,1053`。
- 工具/HTTP：`rust/src/tools.rs:51,76,91,115,205,255,398,455,575-625,844-847`；`rust/src/http.rs:16,18,166,176,182,387,415-460`。
- GUI 入口/预览：`src/client/TaskPanel.tsx:152,222,250,328,500-512,1176,1179`；`src/client/attachments.tsx:71,142,242,355,377,431-443,467-479`；`src/client/model.ts:7,28,117,882,940`；`styles.ts:376+`。
- 预设：`~/.dsh/profiles/web/cordis.patch.toml:563,581,623,626,635,677,680,689,834,837`。
- DSH 附件子系统：`packages/attachment/attachment/src/index.ts:77,83,116,186,195,231,265,277`；`attachment-local/src/index.ts:36-48,163-167,195-200`；`attachment-local/src/store.ts:52`、`file-store.ts:84`；`packages/llm/llm/src/types.ts:88,107`、`content.ts:81,115,154,172`；`packages/api/session-controller/src/media-references.ts:26-82`；`packages/client/file-upload/src/index.ts:134,154,173,310,320`；`packages/client/ui-attachment/README.md`；`InputBar.tsx:527`。
- GC：`~/.dsh/bin/dsh-disk-gc.mjs:14-15,148-186`（`ec1fcfe` 在 `origin/main`）。
- 参考分支：`dsh-extensions` `task/t3dispat`（`4fd1e9a` 功能、`ea60b85` 测试；merge-base `6c949ec`，未合入 main）。
