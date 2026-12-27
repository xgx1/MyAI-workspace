# AGENTS.md — MyAI 工作区本地约定

全局行为规则见 ~/.dsh/AGENTS.md，其余运维细节见 ~/.dsh/README.md。本文件只放 MyAI 工作区路径、仓库事实与本机 DSH 部署。

## 仓库布局

- `deepseek-harness/` 是生产检出（分支 master），3080 实例就跑在它上面（~/.local/bin/dsh → 该检出 apps/cli/lib/bin.js，dsh-web.service 托管）；允许编辑与 `bun install`；改动要重建 + 重启才生效。旧 dev 检出（:3081/:3082）已删；隔离开发用临时 git worktree，用完删。
- 依赖装不上先换源：`BUN_CONFIG_REGISTRY=https://registry.npmmirror.com bun install --ignore-scripts`。
- cua：宿主 computer-use-cua-native 保持 disabled=true；preset-all 挂 cua；task-exec / task-console-* 挂 dsh-scoped-input。不要恢复宿主层启用，也不要把 cua 拷进任务台预设。
- `dsh-extensions/` 是单检出（main）：plugins/ 自研、skills/ 分组；vendor/ 与 skills/ 是 git submodule（vendor 5、skills 14）。vendor 是生产 link: 目标（权威是 ~/.dsh/profiles/*/package.json）。submodule 各自提交推送，再回上级更新指针。
- 先例复盘 docs/plans/manager-task-orchestration.md「经验教训」。

## 本机端口

DSH 10001 · auto-router 10003/10004 · dsh-view 10005 · OpenViking 10006 · CBM 10010 · XERJ 9200；总入口 http://127.0.0.1:10000/（Windows web 仍 3080）。

## 修改位置

- 改动默认提交并推送：~/.dsh、dsh-extensions 及 submodule（submodule 先推，再推上级）。
每次提交都要包含 ~/.dsh（有改动就同批提交推送，别只推别的仓）。
- ~/.dsh 是 git 仓库（main → xgx1/dsh-home）：只跟踪配置层，密钥与运行时数据永不入库（排除清单见 ~/.dsh/README.md）；只有 main 一条线，改完直接 commit + push；只有这一个 DSH home，隔离开发用临时 worktree。
- 两台机器共用 main：`profiles/web/package.json` 的 `link:/mnt/Storage/projects-legacy/...` 是唯一权威路径（Windows 用目录联接解析）；Windows 专属差异只放 `profiles/web/cordis.patch.windows.toml`，经 `dsh web --patch <file> --no-open`（--patch 必须在 app 参数前）。
- 失效软链用 `find ~/.dsh/profiles/node_modules -xtype l` 查。

## DSH 改动落点

- 生产检出允许：编辑任何文件、`bun install`、读代码/文档、git 只读、systemctl --user status、查端口日志。
- 禁止：git 写历史（add/commit/checkout/branch/worktree）；构建写产物（`bun run build` / build:lib:* / build:web）需当次点名。
- 影响运行实例的改动（~/.dsh 生产 composition 或 unit、dsh-extensions 被 link 的目录）先问用户；重启不用问。
- 功能开发用临时 worktree 做，做完删掉。

## DSH 开发红线

- 不删 packages/llm/llm/src/index.ts 的 assertNever 兼容导出（turtle-ui TUI 还在 import）。
- 新增插件包五件套：包内 tsconfig.json（extends 根 tsconfig.base.json、rootDir src、outDir lib/types、references）→ 根 tsconfig.host.json references → `bun run gen-tsconfig-paths` → apps/cli/package.json 依赖 + bun install → 全量 `bun run build:lib:host` 通过且测试通过。preset 引用未构建的包 = 新会话起不来。
- 包装 provider 时，候选技能的 provider 必须等于外层注册名。
- 更新 codebase-memory-mcp 后必须 `systemctl --user restart codebase-memory.service`。
- 改完 profiles/ 先确认能加载，再重启 dsh-web.service；.agent-presets/ 已不加载，预设只在 profiles/web/cordis.patch.toml。

## 重启与会话库运维

- 重启不用问：改完配置/插件直接 `~/.dsh/bin/dsh-all-restart.sh [unit]` 并验证；仍要先问的只有 niri.service 与 dsh-db-maintain.sh 真跑。
- 重启会断当前会话：用 `systemd-run --user --on-active=25s` 延时触发，回复先发；日志 `~/.dsh/logs/dsh-all-restart.log`。
- 改完配置自己开空白模式会话自测，核对 ~/.dsh/sessions.db 的 request/header 与 system/message。
- 会话库维护：`dsh-db-maintain.sh --dry-run` 先看统计；真跑停实例 → 按 `--keep-days`（默认 30）删旧会话 → VACUUM → session-search.db 轮换重建 → 拉起。
- 其余运维（Windows 服务与重建判据、dsh-guard、dsh-desktops/dsh-view、磁盘回收、模型目录）：见 ~/.dsh/README.md。

## 技能

- ~/.dsh/skills/ 里受管技能全是软链，不要手工拷副本；按上游仓库分组 `<技能源仓>/skills/<上游仓库名>/`（组树 = 上游树 + 本地移植，不拍平；分组 README 叫 README.dsh-local.md）；本地改名只写 frontmatter name。项目专用技能放 `<项目根>/.dsh/skills/`。
- 安装/更新统一用 `dsh-extensions/install-skill.sh`（--dry-run 预演、--force 覆盖真实目录先备份、--help 看跳过规则与清单文件）。
- 命令按平台分节：Linux bash / Windows PowerShell，不混写；只给 PowerShell 的要补 bash 等价或写明无方案+原因。

## 本工作区

- 不设暂存区：技能指向的项目不存在就删（正文在 git 历史里）；update-app（CLI + update-all 技能）在 ~/projects/update-app。
- 模型一律放 `~/.model/<工具或项目名>/`（原位置只留软链），见 ~/.dsh/README.md「模型目录」。

## 领域文档

单上下文布局：根目录一份 CONTEXT.md + docs/adr/；见 docs/agents/domain.md。
