# AGENTS.md — MyAI 工作区本地约定

提交/推送与 submodule 纪律、浏览器、后台窗口与桌面规则见用户级 ~/.dsh/AGENTS.md。本文件只放本工作区特有路径与仓库事实。

## 仓库布局

- `deepseek-harness/` 是生产检出（分支 master），生产实例（3080）就跑在它上面（~/.local/bin/dsh → 该检出 apps/cli/lib/bin.js，dsh-web.service 托管）。允许编辑与 nub install；改动要重建 + 重启才生效。
- deepseek-harness-dev/、dsh-extensions-dev/ 已于 2026-12-13 删除（开发/desktop 实例 :3081/:3082、~/.dsh-dev、~/.dsh-desktop 一并停用）；要隔离开发用临时 git worktree，用完删。
- 依赖装不上先换源：nub install --registry=https://registry.npmmirror.com --prefer-offline。
- cua：宿主 computer-use-cua-native 保持 disabled=true；preset-all 挂 cua；task-exec / task-console-* 挂 dsh-scoped-input。不要恢复宿主层启用，也不要把 cua 拷进任务台预设。
- `dsh-extensions/` 是单检出（main）：plugins/ 自研、skills/ 分组；vendor/ 与 skills/ 是 git submodule（vendor 5、skills 14）。vendor 是生产 link: 目标（权威是 ~/.dsh/profiles/*/package.json）；dsh-ops 已卸载。submodule 各自提交推送，再回上级更新指针。
- 位置纪律见 ~/.dsh/AGENTS.md；先例复盘 docs/plans/manager-task-orchestration.md「经验教训」。

## DSH 改动落点

- 生产检出允许：编辑任何文件、nub install、读代码/文档、git 只读、systemctl --user status、查端口日志。
- 禁止：git 写历史（add/commit/checkout/branch/worktree）；构建写产物（nub run build / build:lib:* / build:web）需当次点名。
- 影响运行实例的改动（~/.dsh 生产 composition 或 unit、dsh-extensions 被 link 的目录）先问用户；重启不用问。
- 功能开发用临时 worktree 做，做完删掉。

## DSH home 仓库（~/.dsh = xgx1/dsh-home）

~/.dsh 是公开 git 仓库，只跟踪配置层。不要另建 .dsh 或空 home；<项目根>/.dsh/ 只放项目专用技能。只有 main 一条线（windows 分支已退役，平台文件都在 main）；改完直接 commit + push，不建平台分支；细节见 ~/.dsh/README.md「多机：单线 main」。

## DSH 开发红线

- 不删 packages/llm/llm/src/index.ts 的 assertNever 兼容导出（turtle-ui TUI 还在 import）。
- 新增插件包五件套：包内 tsconfig.json（extends 根 tsconfig.base.json、rootDir src、outDir lib/types、references）→ 根 tsconfig.host.json references → nub run gen-tsconfig-paths → apps/cli/package.json 依赖 + nub install → 全量 nub run build:lib:host 通过且测试通过。preset 引用未构建的包 = 新会话起不来。
- 包装 provider 时，候选技能的 provider 必须等于外层注册名。
- 更新 codebase-memory-mcp 后必须 systemctl --user restart codebase-memory.service。
- 改完 profiles/ 先确认能加载，再重启 dsh-web.service；.agent-presets/ 已不加载，预设只在 profiles/web/cordis.patch.toml。

## 技能

- ~/.dsh/skills/ 里受管技能全是软链，不要手工拷副本；按上游仓库分组 <技能源仓>/skills/<上游仓库名>/，组树 = 上游树 + 本地移植，不拍平；分组 README 叫 README.dsh-local.md；本地改名只写 frontmatter name。
- 项目专用技能放 <项目根>/.dsh/skills/。
- 命令按平台分节：Linux bash / Windows PowerShell，不混写；只给 PowerShell 的要补 bash 等价或写明无方案+原因。

## 模型目录

模型一律放 `~/.model/<工具或项目名>/`（原位置只留软链）；细节见 ~/.dsh/README.md「模型目录」。

## 技能部署

安装/更新统一用 `dsh-extensions/install-skill.sh`（--dry-run 预演、--force 覆盖真实目录先备份、--help 看跳过规则与清单文件）。

## 本工作区

不设暂存区：技能指向的项目不存在就删（正文在 git 历史里）；update-app（CLI + update-all 技能）在 ~/projects/update-app。

## Agent 技能

### 问题跟踪（Issue tracker）

问题以本地 Markdown 文件落在 .scratch/<feature>/（无远端跟踪器）。见 docs/agents/issue-tracker.md。

### 分诊标签（Triage labels）

五个规范分诊角色：triage、info-needed、agent-ready、human-ready、wontfix。见 docs/agents/triage-labels.md。

### 领域文档（Domain docs）

单上下文布局：根目录一份 CONTEXT.md + docs/adr/。见 docs/agents/domain.md。
