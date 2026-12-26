# DSH 更新流程（更新描述文档）

更新本机 DSH 时按本文件执行：`deepseek-harness` 生产检出、`dsh-extensions`（含 submodule）、`~/.dsh` 配置层与 MyAI 工作区。路径与仓库事实以 `AGENTS.md`、`~/.dsh/README.md`、`docs/notes/deepseek-harness-fork-divergence.md` 为准。

## 四条规定（硬门槛，缺一不算更新完成）

1. **必须检查和上游同步**：每个仓库都 `git fetch` 并对齐上游 —— `deepseek-harness`（`origin`=deepseek-ai 上游、`fork`=xgx1）、`dsh-extensions` 及其全部 submodule、`~/.dsh`（`origin`=`dsh-home`）、MyAI 工作区。
2. **必须修复所有问题**：同步/合并引起的构建、类型检查、测试、lint、配置 dump 警告、失效软链、预设/bundle 加载错误全部修到零；不许“先跳过”“留到下次”，不许带病提交。修不动就停下报用户，写清卡点与证据。
3. **必须更新 `.dsh` 目录所有内容**：`~/.dsh` 跟踪的配置层全部与新版对齐（`AGENTS.md`、`README.md`、`profiles/*`、`deploy/`、`context-groups.toml`、home 层 `cordis.patch.toml` 等），并重建依赖、技能软链与 systemd 单元，使新版需要的配置项一项不漏；排除清单里的本机数据仍不入库。
4. **全部完成后必须提交**：自底向上 commit + push，所有仓库工作树干净（仅剩 README 明确排除的本机运行时文件）才算完成。
每次提交都要包含 `~/.dsh`（有改动就同批提交推送，不能只推别的仓）。

> `AGENTS.md` 里对生产检出「git 写历史 / 构建写产物需当次点名」的限制：仅在用户明确要求执行本次更新时视为当次放行；未获放行不得开始。

## 执行顺序

### 1. 同步并重建 `deepseek-harness`（生产检出）

```bash
cd /mnt/Storage/projects/MyAI/deepseek-harness
git fetch origin master && git fetch fork
git rev-list --left-right --count origin/master...HEAD   # 左=落后，右=本地领先
```

- 合并前先读 `docs/notes/deepseek-harness-fork-divergence.md`：本地 net diff 与预期冲突点（`packages/boot/app-boot/src/profile.ts`；`pnpm-lock.yaml` 冲突时以上游为准 + 重装依赖）。
- 本地 fork 改动必须保留（`share-inspect providers`、`dsh-web-search-exa`、`agent.cordis.yml`、`cua-windows` net11/R2R 本地改动等）；其中未提交的本地改动上游一更新就会被覆盖，先备份/提交，合并后重做（细节见 `~/.dsh/README.md` Windows 已知坑）。
- 红线：不删 `packages/llm/llm/src/index.ts` 的 `assertNever` 兼容导出；新增插件包走五件套（包内 tsconfig → 根 `tsconfig.host.json` references → `nub run gen-tsconfig-paths` → `apps/cli/package.json` 依赖 + `nub install` → `nub run build:lib:host` 通过且测试通过）。
- 门禁：`nub install`（装不上换源 `--registry=https://registry.npmmirror.com --prefer-offline`）→ `nub run build:lib:host` → `nub run build:web` → `nub run typecheck` → 受改动影响的测试；全部 `exit 0`。
- 更新 `docs/notes/deepseek-harness-fork-divergence.md` 的同步状态与净差异。

### 2. 同步 `dsh-extensions` 与 submodule

```bash
cd /mnt/Storage/projects/MyAI/dsh-extensions
git fetch origin && git status
git submodule status --recursive
```

- 每个 `vendor/*`、`skills/*`、`templates/*` submodule 各自 fetch 对齐上游，保留本机 fork 改动；`vendor/` 是 `~/.dsh/profiles/*/package.json` 的 `link:` 目标（权威在 `~/.dsh`）。
- 自研插件 `plugins/*` 跑本插件测试/构建门禁；零 npm 插件铁律：不因更新重新引入 npm 交付插件，新插件走 `vendor/` 源码 + `link:`。

### 3. 更新 `~/.dsh` 全部内容

```bash
cd ~/.dsh && git fetch origin && git pull --ff-only origin main
```

- 对照新版补齐/修正所有跟踪层文件：`AGENTS.md`、`README.md`、`profiles/{web,headless,sdk}/`（`cordis.toml`、`cordis.patch.toml`、`package.json`、`nub.lock`）、`deploy/systemd-user/`、`context-groups.toml`、home 层 patch（真启动只认 `~/.dsh/cordis.patch.toml`，`cordis.patch.yml` 不生效）。
- Windows 专属差异只放 `profiles/web/cordis.patch.windows.toml`；`profiles/web/{package.json,nub.lock}` 的 `link:` 绝对路径两台机器不能共用，按本机实际路径保留，别用另一台的文件覆盖。
- 重建依赖与链接：`cd ~/.dsh/profiles/web && nub install`；`find ~/.dsh/profiles/node_modules -xtype l` 应为空；`/mnt/Storage/projects/MyAI/dsh-extensions/install-skill.sh --dry-run` 后再实跑（技能只留软链）；`~/.dsh/bin/dsh-cwd-relink.py --scan` 查旧路径软链。
- 部署单元：`~/.dsh/deploy/install-systemd-units.sh --dry-run` 后再执行。
- 配置门禁：`dsh web --dump-config` 零退出、无 warning / 未激活条目。
- 永不入库：`.credentials.yaml*`、`.env`、`sessions/`、`attachments/`、`cache/`、`storages/`、`task-manager/`、`sessions.db*`、`resume.db*`、`session-search.db*`、`auto-router-usage.json*`、`guard/`、`api-pool/`、`watch/`、`agent-desktops/`、`llm-deepseek/`、`skills/`、`bin/*`（仅白名单反选）、`profiles/*/node_modules/`。
- 若更新影响运行实例的配置或 unit，改动前先问用户；重启不用问。

### 4. 重启与验收

```bash
~/.dsh/bin/dsh-all-restart.sh              # 会断当前会话：改用 systemd-run --user --on-active=25s 延时触发
tail -5 ~/.dsh/logs/dsh-all-restart.log    # 内部退出码 0 = 全部就绪
```

- 服务/端口：`dsh-web` 10001、总入口 10000、auto-router 10003/10004、dsh-view 10005、OpenViking 10006、CBM 10010、XERJ 9200；journal 无激活错误；MCP 子进程（cbm/ue/playwright）常驻。
- 开空白模式会话自测，核对 `~/.dsh/sessions.db` 的 request/header 与 system/message。
- 更新到 `codebase-memory-mcp` 后必须重启 `codebase-memory.service`。
- Windows：用 `~/.dsh/bin/build-and-restart-web.ps1`，判据是「宿主代次 == 磁盘产物」，不是「3080 有响应」。

### 5. 提交推送（自底向上）

1. submodule 各自 commit + push（先 submodule）；
2. `dsh-extensions` commit + push `origin main`；
3. `deepseek-harness` commit + push `fork master`（**不推 `origin`**，上游只走 PR；PR 提不提由用户定）；
4. `~/.dsh` 确认无密钥/运行时后 commit + push `origin main`；
5. MyAI 工作区更新 submodule 指针与本文件，commit + push `origin main`。

收尾核对：四个仓库 `git status` 干净、`git log -1` 与远端一致，在最终答复里按清单列明：同步范围、修复的问题、`.dsh` 更新项、验收证据、跳过/剩余风险。
