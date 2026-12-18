# 字号 ≥20px、结尾总结与 token 提示词改造方案（t-ui-survey）

> 盘点日期：2026-12-18。字号逐行证据见同目录 `2026-12-17-font-size-20px-checklist.md` 与 `2026-12-17-font-size-inventory.tsv`。本文面向后续任务 `t-no-summary`、`t-token-prompts`、`t-ui-font20`。

## 0. 结论摘要

1. **字号 ≥20px**：逐行命中 1359 行 / 249 个文件；其中 1265 行（243 文件）当前字号 <20px 必须抬高，46 行是 em/0/inherit/PDF 缩放/画布艺术字等需逐项复核的写法。绝大部分在 DSH web 的 TypeScript 客户端源码里（dsh-client 743 行、dsh-experimental 314 行），插件与自建页面 175 行，darwin 技能模板 17 行。推荐按「令牌层 → 硬编码声明 → 插件/自建页面」三阶段推进，最后用真实浏览器 computed style + 残量 grep 双验收。
2. **结尾「结论/总结」来源**：**没有任何提示词硬性要求执行会话在结尾写「结论/总结」**。它是模型默认的收尾习惯被四处间接引导共同放大出来的：执行简报要求用 `task_report` 交结构化 Markdown 汇报（`briefs.rs:71-113`）；task-exec 预设前缀写有「把最新答复与结论同步展示」（`cordis.patch.toml:975`）；全局 AGENTS.md 要求「结论先行」（`~/.dsh/AGENTS.md:131`）；DSH 共享提示词要求「在最终答复里优先直接展示主要结果，并配一句简要说明」（`deliverable-file-references/src/index.ts:12`）。测试/验收会话还有「纯文本回复不算裁决」的提醒（`briefs.rs:394-408`），进一步诱导模型补写结尾文字。
3. **Token 鼓励落点**：技能目录只展示技能名与 description，正文只有模型主动调用 `skill` 才加载，因此**不能只靠新增技能**实现常驻。推荐三层：① 全局 `~/.dsh/AGENTS.md`（每次会话自动注入，常驻）；② preset persona 前缀（按角色常驻，`cordis.patch.toml` 四处）；③ 新增 `token-generous` 技能（在 `dsh-extensions/skills/self-dsh/` 子模块里，作为按需详读的规范与示例）。同时必须改写现有省 token 段（`~/.dsh/AGENTS.md:14-20`）与「结论先行」的边界（L131），否则新旧规则互相打架。
4. **并行冲突**：`t-mobile-revamp`、`t-auto-ts`、`t-pause-audit` 正在运行并分别改任务台 UI、任务台插件/GUI、编排器；`t-ui-font20` 与它们有大面积文件重叠（任务台 client 50 行 CSS、GUI 组件），应等合并或串行。`t-no-summary` 与 `t-token-prompts` 共用 `~/.dsh/profiles/web/cordis.patch.toml` 与 `~/.dsh/AGENTS.md`，必须按 `t-no-summary` → `t-token-prompts` 顺序执行、每次改前重读。详见第 5 节。

## 1. 字号 ≥20px 改造方案（给 t-ui-font20）

### 1.1 盘点基线

| 区域 | 文件数 | 命中行 | 需改行(<20px) | 位置与处理要点 |
| --- | ---: | ---: | ---: | --- |
| dsh-client | 183 | 777 | 743（178 文件） | `deepseek-harness/packages/client/*` 源码（web 壳、通用组件、各内置面板）；优先改主题/字号令牌再改组件 CSS |
| dsh-desktop | 4 | 20 | 15（4 文件） | `deepseek-harness/apps/desktop` Electron 壳 renderer CSS |
| dsh-experimental | 54 | 354 | 314（53 文件） | `deepseek-harness/packages/experimental/*` 客户端包源码 |
| ops-page | 2 | 17 | 17（2 文件） | `~/.dsh/bin/dsh-view.py`、`~/.dsh/bin/auto-router.mjs`（自建页内联 CSS） |
| plugin:dsh-auto-evolution | 1 | 52 | 50 | 仅 `lib` 产物（`t-obs-ui` 已改版）；必须基于当前 lib 改，不能拿旧版覆盖 |
| plugin:dsh-evolution-status | 1 | 19 | 18 | 仅 `lib` 产物 |
| plugin:dsh-key-pool | 1 | 38 | 37 | 仅 `lib` 产物 |
| plugin:dsh-sidebar-taskbar | 1 | 4 | 4 | 有 `src`，改后 `npm run build` 重建 `lib` |
| plugin:dsh-task-manager | 1 | 50 | 50 | `src` 源码，改后 `npm run build`（tsdown + Rust release） |
| skill-template | 1 | 28 | 17 | `darwin-skill` 结果卡片模板，P2 可选 |

需复核的 46 行：`font-size:0`（隐藏图标/辅助文本可豁免）、`em`/`inherit`/动态值（按计算后的 px 判定）、PDF/画布缩放文字（按实际显示尺寸判定），实现时逐行在 TSV 里勾掉并写判定。文件级行号全部在清单里，直接照单施工。

### 1.2 实施顺序

1. **重新盘点**：本轮 TSV 是 2026-12-17 对主检出（`571ed55` 附近）生成的；`t-ui-font20` 开工时先等 `t-mobile-revamp`/`t-auto-ts` 合并后重跑一次扫描，刷新 `docs/plans/2026-12-17-font-size-inventory.tsv` 与清单，避免改到已被改版的代码。
2. **令牌层先行**：找到 DSH web 的全局主题/字号 token（root CSS variables、Typography/TypographyTokens、组件库默认字号、`.base` 基础字号等；见 TSV 的 dsh-client 行），先把正文字号、辅助字号、表格/按钮/徽章、标题层级的 token 下限抬到 ≥20px。只改 token 能覆盖大部分继承链，减少逐文件改硬编码的数量。
3. **硬编码声明**：按清单逐文件把 `font-size: 10/11/12/13/14/16/18px` 提到 ≥20px；`rem`/`em` 保持相对关系并确保计算值 ≥20px（根字号或基准随之调整）。标题/大字号按比例同步放大，避免层级倒挂。禁止用一刀切 `* { font-size: 20px !important }`：会破坏标题、图标字号与 em 缩放，只允许用分层 token / 定向覆盖。
4. **插件与自建页面**：`dsh-task-manager`、`dsh-sidebar-taskbar` 改 `src` 后 `npm run build`；三个仅 `lib` 的插件（auto-evolution / evolution-status / key-pool）先确认是否有上游源仓可用，没有就最小化改当前 bundle 并保留 diff 说明，严禁整文件重写；`~/.dsh/bin/dsh-view.py` 与 `auto-router.mjs` 同步改内联样式。
5. **全局兜底与可访问性**：在 web 壳提供一个可关闭的兜底样式（对正文元素设定最小字号或基于 token 的下限），检查窄屏（390×844）不溢出、不裁切；配合 `t-mobile-revamp` 的响应式结果。
6. **P2**：darwin 技能结果卡片模板最后处理。

### 1.3 构建、重启与验收

- DSH 包（`deepseek-harness/`）改动按工作区 AGENTS 走临时 worktree 开发、合并后在主检出构建；构建产物与重启按当次任务授权执行（`~/.dsh/bin/dsh-all-restart.sh`），构建前先确认 preset 能加载；不要在 `/mnt/Storage/projects/MyAI/deepseek-harness` 直接做开发改动。
- 插件构建：`dsh-task-manager` / `dsh-sidebar-taskbar` 用 `npm run build`（tsdown + `cargo build --release`），跑各自 `npm run rust:test`、`npm run typecheck`、`npm run test`；改完重启 `dsh-web`（`~/.dsh/bin/dsh-all-restart.sh`）。
- **验收（必须实测 computed style）**：用 ego 在 `http://127.0.0.1:10001` 打开任务台、各设置/面板页，桌面 1440 宽 + 手机 390×844 两套视口，执行脚本遍历可见文本节点的 `getComputedStyle().fontSize`，确认 ≥20px（隐藏/装饰例外有白名单记录）；同时截图存 `~/.dsh/tmp/font20/`。对 `~/.dsh/bin` 自建页（10005/10003 端口）与插件面板同样抽查。
- 回归门禁：重跑 `rg` 字号扫描确认剩余 <20px 为 0 或全是复核项；更新受影响的 CSS 快照/前端单测；确认没有横向溢出与被裁切文字；重跑 `t-obs-ui` 的观察台视觉验收（自动进化页被本轮字号改动覆盖）。

## 2. 结尾「结论/总结」来源定位（给 t-no-summary）

### 2.1 检索范围与结论

检索了：`dsh-extensions/plugins/dsh-task-manager/rust/src/briefs.rs` 全文、`rust/src/tools.rs`、`~/.dsh/profiles/web/cordis.patch.toml` 全部 preset 与 persona 前缀、`~/.dsh/AGENTS.md`、工作区 `AGENTS.md`、`deepseek-harness` 的 system prompt/persona/deliverable 提示词与全部 `.ts` 提示段、`dsh-extensions` 插件内提示文案。**没有发现任何切面写着「执行会话结束时必须输出结论/总结」**；模型看到的是下列引导叠加。

### 2.2 证据表

| 位置 | 内容 | 作用 |
| --- | --- | --- |
| `/mnt/Storage/projects/MyAI/dsh-extensions/plugins/dsh-task-manager/rust/src/briefs.rs:71-113`（`execution_brief`，关键 L98-111） | 「全部完成后必须调用 `task_report`…提交 Markdown 汇报（含改动文件、实现要点、已做自检与未做项）」 | 要求产出结构化汇报，模型往往在聊天结尾镜像一份同样结构的「结论/总结」 |
| `/home/sx/.dsh/profiles/web/cordis.patch.toml:975`（preset-task-exec 的 persona prefix） | 「完成后必须调用 task_report…把最新答复与结论同步展示到任务管理面板」 | 出现「结论」措辞，模型倾向在最终答复收口一段结论 |
| `/home/sx/.dsh/AGENTS.md:131`（表达与决策默认规则 / speak-human） | 「结论先行、因果直说…」 | 全局 agent-instructions 注入，所有会话（含执行会话）都要求结论先行 |
| `/home/sx/.dsh/AGENTS.md:14-20` | 「并行与省 token 的默认做法」「只打印结论…」 | 间接强化短结论式收尾 |
| `/mnt/Storage/projects/MyAI/deepseek-harness/packages/deliverables/deliverable-file-references/src/index.ts:12` | `在最终答复里优先直接展示主要结果，并配一句简要说明。` | web/sdk 组合的共享系统提示词段 `ui:deliverable-file-references`，每次会话都有，推动最终答复再做一次总结 |
| `briefs.rs:394-408`（`verdict_nudge_brief`） | 「你刚结束本轮回复，但尚未调用 `task_report`/`task_acceptance_submit`…纯文本回复不算裁决」 | 测试/验收会话里的纯文本提醒，促使模型多写一段文字再补工具调用 |
| `briefs.rs:204-215`（`refactor_request_brief`） | 对项目管理器说「重构完成后简短汇报调整摘要」 | 仅项目管理器会话的汇总要求，不是执行会话尾部总结的来源 |
| `rust/src/tools.rs:269`（`task_report` 工具定义/描述） | 「提交或追加任务完成/失败的结构化 Markdown 汇报并通知项目管理器」 | 工具描述，无「结尾写总结」要求 |

### 2.3 归因结论

结尾的「结论/总结」= **模型默认行为**（收尾总结习惯）+ 执行简报的结构化汇报要求 + task-exec 预设「结论」措辞 + 全局「结论先行」+ 共享 deliverable 提示词的最终答复引导。它不是某一处写死的文本，因此只改一处未必能彻底消失，t-no-summary 需要**显式负向指令**，并保留任务管理面板需要的 `task_report` 结构化汇报。

### 2.4 t-no-summary 建议改法

1. **P0 预设（无需重建）**：在 `~/.dsh/profiles/web/cordis.patch.toml:975` 的 task-exec persona prefix 末尾追加明确规则，例如：「**最终答复一律不要写「结论」「总结」「回顾」「结尾语」之类的收尾段落或客套句；任务结果只通过 `task_report` 写回任务卡片，对话正文非必要不输出文字，需要时只作极简的一句说明。**」
2. **P0 执行简报（需要重建 Rust 插件）**：在 `briefs.rs` 的 `execution_brief` 约束（L100-111）追加第 5 条：「`task_report` 已承载面向任务的完整汇报；不要在对话正文重复输出结论或总结。」同样在 `test_session_brief`（L218 起）、`acceptance_session_brief`（L333 起）和 `verdict_nudge_brief`（L394-408）的收尾约束里加一句「裁决/汇报用工具提交，纯文本只作必要说明，不要写结尾总结」。
3. **P1 全局规则的边界**：在 `~/.dsh/AGENTS.md:131`「结论先行」后加括号例外：「（任务台执行会话除外：按 task-exec 预设，最终答复不输出结论/总结段）」。这只给执行会话开口子，不改变交互会话与 `speak-human` 的结论先行。该行与 `t-token-prompts` 的改动重叠，谁后改谁重读。
4. **不要改的**：`deepseek-harness/.../deliverable-file-references/src/index.ts:12` 的共享提示词（影响所有 web 会话、需重建宿主）；`task_report` 的结构化汇报要求与测试/验收的 verdict 门禁；项目管理器自己的「简短汇报调整摘要」。
5. **测试与验收**：给 `briefs.rs` 补单测断言 `execution_brief` 含禁止结尾总结文案（当前 `rust/tests/e2e_stdio.rs` 只覆盖 task_report 工具，无简报文案断言）；跑 `npm run rust:test`（`cargo test --manifest-path rust/Cargo.toml`）与插件 `npm run test`；`npm run build` 后重启 `dsh-web`。新建一个最小任务（或让测试会话跑一个任务）验证：①最后一条 assistant 正文没有「结论/总结」段；②`task_report` 仍正常写入并出现在卡片；③项目管理器收到通知；④原有未重启前创建的会话不受影响，新会话生效。会话记录可在 `~/.dsh/sessions.db` 的 assistant/message 事件里核对。

## 3. 提示词与技能定义位置盘点（给 t-token-prompts）

| 位置 | 加载方式 | 作用域/说明 |
| --- | --- | --- |
| `~/.dsh/profiles/web/cordis.patch.toml:602-623`（preset-all「基础模式」） | `dsh-agent-preset` 的 `persona`（prefix L615）+ `agent-instructions`（maxBytes 65536 L621-622） | 通用会话。当前 prefix 仅工具白名单说明 |
| 同文件 `876-900`（task-console-global，prefix L885） | 大管理器 persona | 只做路由 |
| 同文件 `921-950`（task-console-project，prefix L930） | 项目管理器 persona | 拆单/编排/验收，含「仅真实歧义才提问」 |
| 同文件 `966-1010`（task-exec，prefix L975） | 执行会话 persona | 与 `t-no-summary` 共享同一行，串行改 |
| 同文件 `941-949`（compaction-basic） | 自动压缩 `auto=true, thresholdRatio=0.8, retainRatio=0.05` | 更大量输出会更快触发压缩，见 4.2 |
| `~/.dsh/AGENTS.md`（全文件） | 全局 agent-instructions 自动注入（各 preset 均挂 `agent-instructions`，maxBytes 65536） | 所有会话必见的最高杠杆；含省 token 段 L14-20 与结论先行 L131 |
| 工作区 `AGENTS.md`（`/mnt/Storage/projects/MyAI/AGENTS.md`，各 worktree 同名文件） | agent-instructions 按工作区根读取 | MyAI 项目内会话；写项目约定与 DSH 开发红线，不放通用 token 规则 |
| `deepseek-harness` 系统提示词包（`packages/core/system-prompt`、`packages/preset/persona`、`packages/deliverables/deliverable-file-references/src/index.ts:12` 等） | 宿主写入 system prompt | 产品级共享提示；不为本次个人偏好改上游代码 |
| `~/.dsh/skills/`（355 个条目） | 技能运行时目录，全为 `install-skill.sh` 维护的软链 | **禁止手写/复制实体文件**；由安装脚本生成 |
| `dsh-extensions/skills/`（30 个技能分组子模块，如 `self-dsh`、`self-ops`、`self-desktop`） | `install-skill.sh` 源①；子模块各自独立仓库，改动须在子模块内提交推送再更新上层指针 | 新增技能应落这里（现有 `self-dsh` 组有 speak-human 等自研技能） |
| `~/projects/update-app/skills/` | `install-skill.sh` 源② | — |
| 项目 `<项目>/.dsh/skills/` | `install-skill.sh` 源③（除非列入 `skills.project-local`，否则 hoist 全局）；MyAI 目前**没有** `.dsh/skills`（只有 `.dsh/rsptc`） | 只适用单项目 |
| `dsh-extensions/skills.disabled`（191 行）、`dsh-extensions/skills.project-local`（10 行） | 停用清单 / 项目本地化清单 | 新增前检查不撞名、不被停用 |
| `dsh-extensions/install-skill.sh` | 唯一安装入口，`--dry-run` 预演 | 装完自检「新建 N」应为 0，并重启会话让技能目录刷新 |

技能加载要点：会话开头的 `<available_skills>` 只给每个技能的 name + description；正文要模型用 `skill` 工具点名才注入。因此**只看目录不能保证遵守**——常驻规则必须写在 AGENTS.md 或 preset prefix，技能用来放细则与示例。

## 4. Token 鼓励提示词与技能落点（给 t-token-prompts）

### 4.1 三层落点（推荐）

**层 A：全局 `~/.dsh/AGENTS.md`（P0，常驻，影响全部会话）**
- 改写现有「## 并行与省 token 的默认做法（2026-12-15 保守档）」（L14-20）：保留并发读/去重/大输出重定向这类**为了更快拿到完整信息**的工程做法，但删掉「省 token」的目标表述；L20「只打印结论、命中行、计数与产物路径」改为「先筛出关键结果再展示；需要完整证据时保留到文件/汇报」。
- 新增一节，建议文案（可在实现时润色）：
  > **Token 使用观（2026-12-18）**：鼓励大胆用足 token，不要为了省 token 缩手缩脚。复杂任务应广泛检索、多方案对照、充分推演、逐项自检、写足证据与文档，产出更多过程与努力而不是精简；上下文压缩由宿主处理，重要结论写入 timeline/task_report/文件，不因上下文预算跳过步骤或省略验证。但对用户的最终答复仍遵守既有表达规则（用户要求简洁时简洁；任务台执行会话按 t-no-summary 不写结尾总结）。
- L131「结论先行」保留（交互会话规则），加执行会话例外（见 2.4 第 3 条），并注明「大胆用 token」指分析/验证/实现过程，不等于编造或省略核对。

**层 B：preset persona 前缀（P0/P1，按角色常驻，`~/.dsh/profiles/web/cordis.patch.toml`）**
- task-exec（L975）：追加「执行任务时大胆用足推理与工具预算，充分探索、推演与验证，不要为省 token 偷工减料」。
- task-console-project（L930）、task-console-global（L885）、preset-all（L615）：各加一句适配角色的短语（如管理器「拆单与验收标准要写足，不因省 token 压缩」）。
- 与 `t-no-summary` 同文件同段：**严格串行**，`t-no-summary` 先改完后本任务再重读文件追加，避免行级冲突。

**层 C：新增技能（P1，按需详读，`dsh-extensions/skills/self-dsh/token-generous/SKILL.md`）**
- 子模块：`dsh-extensions/skills/self-dsh`（origin `xgx1/self-dsh`）；新增目录内写 `SKILL.md`，frontmatter 的 `name: token-generous`，description 写清触发场景（复杂任务、调研/实现/审查/排障、想省 token 的时候）。正文给：何时应花足 token（穷举候选、多轮验证、完整文档与证据）、具体做法、与最终答复简短的边界、禁止事项（不编造、不跳过验证、遵守明确篇幅要求）。
- 提交顺序遵循 AGENTS：`self-dsh` 提交并推 origin → `dsh-extensions` 更新指针提交推送 → MyAI-workspace 更新指针（按惯例）；然后 `dsh-extensions/install-skill.sh` 建软链（禁止手工复制），`--dry-run` 自检新建应为 0。
- 不放入 `~/.dsh/skills/` 实体文件；不改 `deepseek-harness` 上游提示词。

### 4.2 必须同步处理的现有文本与副作用

- `~/.dsh/AGENTS.md:14-20` 标题与内容都写着「省 token（保守档）」，不修改会与新规则直接矛盾。
- `dsh-extensions/skills/self-dsh/speak-human/SKILL.md:12`「结论先行，篇幅跟问题走」：保留，它管面向用户的答复长度，不管过程投入；token 规则里写清二者边界。
- deliverable 提示词 L12「在最终答复里优先直接展示主要结果，并配一句简要说明」：属于产品共享提示，不改；它与任务台执行会话「不写结尾总结」的冲突由 task-exec prefix 的更强负向指令解决。
- compaction-basic（`cordis.patch.toml:941-949`，阈值 0.8、保留 0.05）：鼓励多用 token 会更频繁压缩；要求把关键结论落 timeline/task_report/文件，不依赖对话记忆。不需要改阈值。
- 成本与配额：大量输出会提高费用/时延，自动任务（goal-task-auto-full）下无人等待，需保留现有配额与失败交接规则（`~/.dsh/AGENTS.md:23-27`），不在新提示里写入任何「省 token」的相反约束。

### 4.3 验收方式

1. 重启 `dsh-web` 后新开空白模式会话，检查系统提示词里出现新规则（可核对 `~/.dsh/sessions.db` 的 request/header 或 system/message 事件），并且 `~/.dsh/AGENTS.md` 的旧「省 token」标题消失。
2. 技能目录里能看到 `token-generous`；用 `skill` 工具调用能读回正文；`install-skill.sh --dry-run` 确认受管软链无缺失。
3. 同步检查 task-exec、task-console-project、preset-all 三个预设的新会话都带上对应前缀（开探测会话查 session 的 system/message）。

## 5. 与相关目标/并行任务的冲突协调

| 目标/任务 | 现状 | 与本方案的关系与协调 |
| --- | --- | --- |
| `goal-obs-readability`（t-obs-explain done、t-obs-ui done） | 自动化观察台待审技能解释与可读性改版已落地，改了 `dsh-auto-evolution` 的 lib | `t-ui-font20` 必须基于改版后的当前 lib 再改字号（清单已按 bafbc90+ 生成）；改完重跑观察台视觉验收；不覆盖其布局与摘要层级 |
| `goal-self-audit`（t-audit-survey done、t-audit-fix done、t-pause-audit running） | 自检与测试补全已落地；`t-pause-audit` 正在定位 paused 任务来源 | token 规则必须保留「如实区分已验证/仅读源码推断/未实跑」与自检纪律，不能鼓励编造或省略验证；字号和提示词改动后要重跑对应门禁；`t-pause-audit` 若动 orchestrator/briefs.rs，与 t-no-summary 的 briefs.rs 改动重排（同文件串行） |
| `goal-task-auto-full`（t-auto-survey done、t-auto-core done、t-auto-ts running、t-pause-audit running） | 去掉中间询问等待，自动决策/恢复已落地，`t-auto-ts` 正在改任务台插件与 GUI | ① `t-auto-ts` 与 `t-ui-font20` 都改任务台插件/GUI、与 `t-no-summary` 都可能碰插件 Rust/前端，必须等其合并或串行；② 全自动流程无人等待，token 鼓励会放大成本与时长，保留配额/失败交接规则，不额外加 token 上限（不违背用户目标）；③ 自动会话的最终正文同样遵守 no-summary |
| `t-mobile-revamp`（running） | 任务台 UI 视觉与响应式整体改造（含窄屏） | 与 `t-ui-font20` 在任务台 client 50 行 CSS 及组件样式上直接重叠；font20 应等其合并后重扫再改，并与它共用 390×844 视口验收；它如果已改字号则重扫时剔除已完成项 |
| `t-ms-impl`（running） | 落地项目管理器结构审视准则与主动重排 | 可能改项目管理器 prefix（`cordis.patch.toml:930`）与 orchestrator；`t-token-prompts` 若要动 L930 需等其完成或重读合并，不并发写同一 TOML |
| 共享文件 | `~/.dsh/profiles/web/cordis.patch.toml`、`~/.dsh/AGENTS.md`、任务台插件、`docs/plans/` | 约定串行顺序：`t-no-summary` → `t-token-prompts`；`t-ui-font20` 等 `t-mobile-revamp`/`t-auto-ts` 合并后开工；所有改动重启前先确认 preset 可加载 |

## 6. 后续任务的实施清单与验收门禁

### 6.1 t-no-summary
1. 改 `~/.dsh/AGENTS.md:131` 加例外（可选但推荐，与 t-token-prompts 串行）。
2. 改 `~/.dsh/profiles/web/cordis.patch.toml:975` task-exec 前缀追加禁止结尾总结（与 t-token-prompts 串行）。
3. 改 `dsh-task-manager/rust/src/briefs.rs` 的 `execution_brief`（及 test/acceptance/nudge 简报）加负向要求；补简报文案单测；`npm run rust:test`、`npm run typecheck`、`npm run test`；`npm run build`。
4. 重启 `dsh-web`；开新任务验证：最终 assistant 正文无「结论/总结」段，`task_report` 正常、卡片与项目管理器通知正常；旧会话不受影响。

### 6.2 t-token-prompts
1. 改 `~/.dsh/AGENTS.md` L14-20 标题/内容与新增 token 使用观；给 L131 加执行会话例外（若 t-no-summary 未加）。
2. 改 `cordis.patch.toml` 四个 preset 前缀各加一句（在 t-no-summary 之后重读文件再改；若 t-ms-impl/t-auto-ts 正在改同段则等其完成）。
3. 在 `dsh-extensions/skills/self-dsh/` 新增 `token-generous/SKILL.md`（子模块提交+推送+上层指针更新），跑 `install-skill.sh`（可先 `--dry-run`），重启后按 4.3 验收。

### 6.3 t-ui-font20
1. 等 `t-mobile-revamp`、`t-auto-ts` 合并后重跑字号盘点；以新清单为准。
2. 按 1.2 的顺序改令牌/硬编码/插件/自建页；`deepseek-harness` 改动走临时 worktree；插件改 `src` 后重建 `lib`，仅 lib 插件最小化改并记录。
3. 重启 `dsh-web`（及自建页面进程），按 1.3 做桌面+手机视口 computed style 扫描、截图、残量 grep、既有单测与观察台视觉回归。验收通过标准：可见文本计算字号全部 ≥20px（复核白名单除外）、无溢出裁切、无 CSS 快照回归。

## 7. 风险与未决

- 字号改造面大（243 文件/1265 行）：令牌层先行可显著减少改动；若令牌体系不完整，剩余硬编码仍需逐文件处理，工作量按本清单估算。
- 三个仅 `lib` 插件没有源码：直接改 bundle 可维护性差；优先找源仓库（`dsh-extensions/vendor` 或各自 GitHub），找不到再最小补丁并记录在汇报。
- 全局兜底最小字号若用 `*` 选择器会破坏标题/图标/缩放，只能在壳层与正文容器上生效并可关闭。
- 共用配置并发写风险：cordis.patch.toml、AGENTS.md、task-manager 插件已有多个在跑任务；必须串行或等合并。
- no-summary 后若模型改为完全不回复正文，需确认任务台卡片与验收仍能读到 `task_report`（本来就是面板数据源）；保留「需要时极简一句」避免用户完全失去过程可见性。
- token 鼓励会推高成本/时延并更快触发压缩：重要结论必须落盘（timeline/task_report），配额与模型报错交接规则（429/402/额度）保持不变。

## 8. 证据文件

- 字号逐行清单：`docs/plans/2026-12-17-font-size-20px-checklist.md`（330 行，含逐个文件行号与复核标记）
- 字号逐行 TSV：`docs/plans/2026-12-17-font-size-inventory.tsv`（185879 字节，area/file/line/kind/property/value/note/suggest 列）
- 本方案：`docs/plans/2026-12-17-font20-summary-token-plan.md`

相关源码与配置证据（行号对应 2026-12-17 主检出）：`dsh-extensions/plugins/dsh-task-manager/rust/src/briefs.rs:71-113,204-215,218,333,394-408`；`rust/src/tools.rs:269`；`~/.dsh/profiles/web/cordis.patch.toml:602-623,876-900,921-950,941-949,966-1010,1198`；`~/.dsh/AGENTS.md:14-20,131`；`deepseek-harness/packages/deliverables/deliverable-file-references/src/index.ts:12`。
