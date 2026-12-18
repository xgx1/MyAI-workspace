# AGENTS.md — MyAI 工作区本地约定

提交/推送与 submodule 纪律、浏览器、后台窗口与桌面相关规则见用户级 `~/.dsh/AGENTS.md`。本文件只放**这个工作区特有**的路径与仓库事实。

## 仓库布局

- **`deepseek-harness/`** —— **生产检出**（分支 `master`）。**生产实例（3080）就跑在它上**（`~/.local/bin/dsh` → 该检出的 `apps/cli/lib/bin.js`，由 `dsh-web.service` 托管）——改它就是改生产，**允许编辑与 `nub install`**，但改动要重建 + 重启才生效（见下节「DSH 改动落点」）。
- **`deepseek-harness-dev/`、`dsh-extensions-dev/` 已删除（2026-12-13）**：开发实例（`:3081`，`DSH_HOME=~/.dsh-dev`）与 desktop 实例（`:3082`，`~/.dsh-desktop`）随「分支收敛成一条线」一起停用删除，只剩生产检出 + 3080。要隔离开发就临时 `git worktree add ../deepseek-harness-<用途> dev`，用完 `git worktree remove`，别再建常驻的第二套 home。
- 依赖装不上时先看 registry：本机 `registry.npmjs.org` 时通时不通，`nub install --registry=https://registry.npmmirror.com --prefer-offline`。
- **`@deepseek-ai/dsh-experimental-computer-use-cua-driver-native` 只在 `preset-all` 按会话挂载，任务台预设立案是 `dsh-scoped-input`**（2026-12-17 更新）：宿主层 `computer-use-cua-native` 保持 `disabled = true`（避免所有会话都吃 Chromium/CUA 启动成本、以及同插件双实例）；`preset-all` 的插件列表挂 `cua`，`task-exec` / `task-console-global` / `task-console-project` 挂 `dsh-scoped-input`（不依赖 computerUse 单例注册，走 niri scoped-input fork + agent-seat-probe，工具：`desktop_list` / `window_list` / `window_info` / `window_shot` / `window_pin` / `window_unpin` / `seat_input`）。旧 `~/.dsh/type-presets.yaml`（2026-11-13 已删）/ `disable_host` / `ops` 预设的说法已过期。后来者不要「恢复」宿主层启用，也不要把 `cua` 直接拷进任务台预设（会 already registered）。
- **`dsh-extensions/`** —— 单检出（分支 `main`）：`plugins/`（自研，受本仓版本控制）与 `skills/` 是生产 `link:` 的目标。
- **`dsh-extensions/vendor/` 与 `dsh-extensions/skills/` 都是 git submodule**（vendor 5 个、skills 14 个，共 19 个；clawic-marketplace 与 caveman 两组已于 2026-10-26 删除，vendor/dsh-genui 于 2026-11-01 移除）：
  - `vendor/` = 第三方插件源码，均为生产 `link:` 目标（权威是 `~/.dsh/profiles/*/package.json`）。`OpenViking`（xgx1 fork）供 `@openviking/dsh-memory-plugin`，dev 与生产 profile 都已 `link:`。**`dsh-ops` 已于 2026-11-10 按用户要求彻底卸载**（依赖、bundle 行、`cordis.patch.yml` 行、pnpm-lock 与 1.3G 本地 checkout 全删，子模块同步从 `.gitmodules` 移除）；fork `xgx1/dsh-ops` 仍在 GitHub（upstream T-Auto/dsh-ops，`LOCAL-PATCHES.md` 记着 Linux 移植改动），要回来的话 `git clone` 后重新加子模块与 profile 行。
  - `skills/` = 技能分组仓，一个上游仓库一组。组树 = 上游树 + 本地改动移植。详见 `docs/adr/0006`。
  - 改它们要在**各自目录里**提交、推送，再回 `dsh-extensions` 更新指针；本仓只保存指针。两者都不被 `.gitignore` 忽略（见 `docs/adr/0005`）。
- 位置纪律与动手前确认流程见用户级 `~/.dsh/AGENTS.md`「修改位置」节；本工作区先例复盘：`docs/plans/manager-task-orchestration.md`「经验教训」节。

## DSH 改动落点

**`deepseek-harness/`（生产检出）上允许编辑任何文件、允许 `nub install`。**（2026-12-04 用户指示，撤销 2026-09-26 的「只读」限制）功能开发用临时 worktree（`git worktree add`）做，做完删掉；别在生产检出上直接重建产物。

- 生产检出上**允许**：编辑任何文件、`nub install`、读代码与文档、`git log|status|diff|show`、`systemctl --user status dsh-web.service`、查端口与日志。
- 生产检出上**禁止**：`git add/commit/checkout/branch/worktree` 等写仓库历史的操作；写产物的构建（`nub run build`、`build:lib:*`、`build:web`……）需当次点名——重建只换掉磁盘产物、跑着的进程不受影响，但会让 3080 下次启动换代码。
- 「主动说明」= **当次对话**里点名；此前对话说过、别处文档写过、任务看起来「顺便也要」都不算。真正影响运行实例的改动（改 `~/.dsh` 的生产 composition 或 unit、动 `dsh-extensions` 里被生产 `link:` 的目录）**先问用户**。
- **重启不用问**（2026-12-11 用户指示：以后自动重启即可）：改完配置/插件就 `~/.dsh/bin/dsh-all-restart.sh [unit]` 重启（它自己再入独立 systemd unit，不会被会话回收；日志在 `~/.dsh/logs/dsh-all-restart.log`），重启后自己开会话验证，别再停车等授权；仍要先问的只有 `niri.service` 与 `dsh-db-maintain.sh` 真跑。
- 改完按上一条直接重启 3080 并自测——现在没有第二个实例可以先验。

## DSH home 仓库（`~/.dsh` = `xgx1/dsh-home`）

`~/.dsh` **本身就是 git 仓库**（公开：<https://github.com/xgx1/dsh-home>），只跟踪配置层。
**不要另建一份 `.dsh`**：新设备、新工作区、别的 agent 一律 clone 这份仓库（或把 `DSH_HOME` 指向
clone 出来的目录）；手工拷配置、自己建空 home、拿别的目录当 home 都会与主库漂移，合并时丢凭据引用与
session 布局。`<项目根>/.dsh/` 只放项目专用技能，**不是** home。

**只有一条线：`main`**。`windows` 分支已于 2026-12-13 退役，两台机器都跟 `main`——平台文件（`deploy/windows/`、
`dsh-web-launch.ps1`、`bin/restart-dsh-web.ps1`、`bin/zg-mcp.cmd`）本来就都在 `main` 上，`link:` 也是同样的相对路径。
改完直接 `git commit` + `git push`，不要另建平台分支；细节见 `~/.dsh/README.md`「多机：单线 main」。
## 本地 Laya 决策模型（dev 侧，2026-09-27 接入）

## DSH 开发红线

以下几条都是崩过生产换来的，别删、别绕：

- **不许删 `packages/llm/llm/src/index.ts` 里的 `assertNever` 兼容导出**（L54-57，注释写明了保留条件）：外部 turtle-ui TUI 还在从这个包 import；删掉再重建，`dsh tui` 的 import 必挂。等 turtle-ui 迁完再删。
- **新增插件包必须走完五件套**，漏一步 preset 就起不来：① 包内 `tsconfig.json`（extends 根 `tsconfig.base.json`、`rootDir: src`、`outDir: lib/types`、references 声明依赖）→ ② 根 `tsconfig.host.json` 的 `references` 加引用 → ③ `nub run gen-tsconfig-paths` 重生成包别名 → ④ `apps/cli/package.json` 加依赖 + `nub install` → ⑤ 全量 `nub run build:lib:host` 通过且该包测试通过。**preset 引用了未构建好的包 = 所有用该 preset 的新会话起不来**，而 `omni` 是默认 preset。
- **包装 provider 时，候选技能上的 `provider` 必须等于外层注册名**：别让内层 provider 顶着旧名字返回数据——名字不匹配会解析到错误的 provider。
- **更新 CBM（`codebase-memory-mcp`）二进制后必须重启 `codebase-memory.service`**，否则常驻 daemon 握着旧 inode，全线 MCP 请求超时。该 unit 是**用户级**：`systemctl --user restart codebase-memory.service`。
- **改完 `profiles/` 后，先确认能加载，再重启 `dsh-web.service`**：顺序反了就是先断了当前对话、再发现 preset 加载不了。（`~/.dsh/.agent-presets/` 自 2026-11-13 起不再被加载，改它无效——预设只有 `profiles/web/cordis.patch.yml` 里的 `preset-all` 一个。）

## 技能

- 运行时技能目录 `~/.dsh/skills/` 里**受管技能全是软链，不是副本**；**不要手工往里面复制技能**——副本会与仓库漂移。
- 技能按上游仓库分组：`<技能源仓>/skills/<上游仓库名>/`。**组内目录与上游一一对应**——组树 = 上游树 + 本地改动移植到对应文件，上游各层级（`skills/<名>/`、`.agents/skills/<名>/`、`plugins/<插件>/skills/<名>/`）原样保留，**不拍平到组根**；分组 README 叫 `README.dsh-local.md`。本地改名只写在 frontmatter 的 `name:` 上，所以技能名不随上游目录名变。
- **项目专用技能不放主库**：落在各项目自己的 `<项目根>/.dsh/skills/`。
- **命令的平台约定**：技能里的命令按平台分节——Linux（本机 Arch）用 `bash`、Windows 用 `PowerShell`，代码块语言标记即平台归属，两者不混写在同一段里。只给 PowerShell 的方案一律补 bash 等价（补不了就写明「Linux 上无对应方案＋原因＋可替代做法」，不许编造跑不通的命令）；只有 bash 的方案不必再写 PowerShell 版本。

## 模型目录

- 所有模型（任何项目/工具加载的）一律存放在 `~/.model/<工具或项目名>/`；工具或项目原本的位置只留软链接指回 `~/.model`，实体不入库、不重复拷贝；同一模型的不同量化/版本只保留实际在用的一份（以运行进程、`/proc/<pid>/cwd` 与配置里的引用为准，不靠猜）。
- 例外（迁不动）：zvec-grep 嵌入模型在 `~/.zvec-grep/models/`；fcitx vinput 的 sherpa-onnx ASR 在 `~/.local/share/vinput/models/`。
- 本机当前没有本地大模型（2026-10-15 弃用并清空配置）。要重用得先重下权重按上面约定落 `~/.model/`，再往 profile 的 `llm-pi-ai` provider 表加条目。

## 技能部署

- `dsh-extensions/install-skill.sh` 是安装/更新的唯一入口：递归扫描 `dsh-extensions/skills/`、`~/projects/update-app/skills/`、**任意深度项目下的** `<项目>/.dsh/skills/` 三源，把技能目录软链到 `~/.dsh/skills/`。覆盖真实目录需 `--force`（先备份到 `~/.dsh/skill-backups/`），`--dry-run` 预演。
- 源①的跳过规则：跳过 `tests/`/`fixtures/`/`examples/`/`sample*` 噪音并打印跳过清单；同名副本取路径最浅者，故 `skills/`、`.agents/skills/` 优先于分发副本。技能目录 = 含 `SKILL.md` 的目录，**不限深度**。
- 源③ 2026-10-12 起也是递归 `find`（旧版单层 `~/projects/*/.dsh/skills/` glob 会漏 `ps-tool/anim/.dsh/skills/` 这类嵌套项目，四个 anime 技能曾长期靠手工软链），并排除 `*/snapshots/*`（DSH 快照夹具里放的是测试用假技能）。
- **两个清单文件（都在 `dsh-extensions/` 根，改完重跑安装脚本即可，源仓内容不动）**：`skills.disabled`（纯名字行 = 停用 `skills/<组>` 整组；`skill:<frontmatter name>` 行 = 停用单个技能，跨源生效并按名字清扫运行时软链）、`skills.project-local`（每行一个 `~/projects` 下项目名；列入项目的 `<项目>/.dsh/skills/<技能>` 不再 hoist 到全局，改由 DSH 原生「项目根 .dsh/skills 发现」在该项目会话里装载）。
- 自检：`--dry-run` 输出里「新建 N」应为 0，否则有技能没被纳入受管源。装好重启会话，**模型立刻看得见全部技能**——2026-11-24 起已停掉按项目白名单治理（`agent-configs` / `ui-agent-config` 在 `profiles/web/cordis.patch.toml` 里 `disabled = true`，个人层 `skill-filter.yaml` 全禁层已移走），别再往 `~/.dsh/agent-configs.yaml` 加东西。

## 本工作区

- **不设暂存区**：技能指向的项目不存在了就删（正文在 git 历史里），不攒 `old/` 这类抽屉——`old/` 已于 2026-11-17 清空删除，5 个技能正文见 `git log --before=2026-11-17 -- old/`。
- `update-app`（CLI + `update-all` 技能）独立仓库位于 `~/projects/update-app`。

## Agent 技能

### 问题跟踪（Issue tracker）

问题以本地 Markdown 文件落在本工作区的 `.scratch/<feature>/` 下（无远端跟踪器）。见 `docs/agents/issue-tracker.md`。

### 分诊标签（Triage labels）

五个规范分诊角色：`triage`、`info-needed`、`agent-ready`、`human-ready`、`wontfix`。见 `docs/agents/triage-labels.md`。

### 领域文档（Domain docs）

单上下文布局：根目录一份 `CONTEXT.md` + `docs/adr/`。见 `docs/agents/domain.md`。
