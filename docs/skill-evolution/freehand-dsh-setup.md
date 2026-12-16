# FreeHand 的 DSH 接入准备（subagent-acp）

- 日期：2026-12-16（task-17 只装用户级 CLI + 写文档；E3 审计与文档修正见文末，**没有改 `~/.dsh/profile`、没有重启 dsh-web**）
- 目标：把 `freehand acp` 作为 DSH 的 out-of-process ACP 子 agent 接上，给出可直接照抄的配置与验证命令。
- 依据：`repos/skill-evolution/FreeHand/`（commit `5f69ac9`，版本 0.1.5）、`deepseek-harness/packages/subagent/subagent-acp/`（`@deepseek-ai/dsh-subagent-acp` 0.3.0-rc.1）的 README/config-catalog/src，以及本机 `~/.dsh/profiles/web/` 的实际 profile 结构。

## 结论与当前状态

- **FreeHand 已装到用户级**：`uv tool install --python 3.12 .` 成功，命令 `freehand` 在 `/home/sx/.local/bin/freehand`（软链到 uv tool 的 venv），版本 0.1.5。只装本地仓库源码，未动 `~/.freehand`（不存在），仓库保持干净。
- **离线/协议冒烟都通过**：`freehand --help`、`freehand acp --help`、`freehand doctor`、`freehand status`、`freehand skills` 正常；用隔离 `FREEHAND_HOME=/home/sx/.dsh/tmp/freehand-home` 起了 `freehand acp`，`initialize` 与 `session/new` 均正常应答，stdin 关闭后进程 exit 0、stderr 为空。**没有发任何真实 LLM 请求**。
- **DSH 侧接缝存在，但本机 profile 目前还解析不到该包**：`@deepseek-ai/dsh-subagent-acp` 已在 `deepseek-harness/packages/subagent/subagent-acp` 构建好（`package.json` 版本 `0.3.0-rc.1`，与本机 `dsh --version` `0.3.0-rc.1` 一致；`lib/index.js` 可被 Node import，导出 `Config/apply/inject/name`，编译后的 `Config` 与 `src/index.ts` 一致；运行依赖 `@agentclientprotocol/sdk 1.4.0`/`zod 4.6.6` 可从 harness 根 `node_modules` 解析），但不在 `~/.dsh/profiles/web/node_modules`，也不在 `~/.dsh/profiles/node_modules`；`require.resolve('@deepseek-ai/dsh-subagent-acp', { paths: ['/home/sx/.dsh/profiles/web','/home/sx/.dsh/profiles'] })` 实测返回 `MODULE_NOT_FOUND`。`apps/cli/package.json` 与 base bundle 均未包含该包。接入前需按下方「先决条件」把它加进 profile 依赖（本轮未做）。
- **默认 preset 里还没有 FreeHand 委派工具**：本机默认 preset 是 `all`（`agent-preset-registry.config.default = all`，来自 `cordis.patch.toml` 插入的 `preset-all`），它的 `delegation` 组只有 `tool-subagent`（spawn）、`tool-subagent-fork`、`workflow-ptc`、`tool-workflow`、`tool-ralph`。要在会话里看到 `subagent_freehand` 工具，需要在这个组的插件列表里追加一个 `tool-subagent` 实例。
- **安全边界**：FreeHand 无沙箱、无审批，`freehand acp` 也不使用 ACP 的 permission 机制（`docs/acp.md` 明说没有 permission-request 机制），所以 DSH 侧 `permission: reject|allow` 对 FreeHand 的命令执行没有约束力；接成子 agent 等于把无审批 bash 交给它。必须用隔离 `FREEHAND_HOME`，只在临时目录/容器里跑，不要让它读 DSH home/凭据。
- **E3 复核（2026-12-16）**：DSH `0.3.0-rc.1` / 包 `0.3.0-rc.1`；`Config`/README/`docs/config-catalog.zh.md` 与本文件字段表逐项一致；两条 TOML 示例经临时 overlay / 临时 profile 副本 `--dump-config` 验证通过（`tool-subagent-freehand` 正确落在 `preset-all → delegation` 组）；YAML 示例的 overlay 形态有误，已在 §3 修正。当前 profile 仍未接包、未改、未重启；**启用前必须先把 `FREEHAND_HOME` 迁出 `~/.dsh/tmp`**（详见文末「E3 审计结论与启用前清单」）。

## 已实测的安装与 CLI 结果（2026-12-16）

### 安装

```bash
mkdir -p ~/.dsh/tmp
cd /mnt/Storage/projects-legacy/MyAI/repos/skill-evolution/FreeHand
UV_TOOL_BIN_DIR=$HOME/.local/bin uv tool install --python 3.12 .
```

实测结果（日志留在 `~/.dsh/tmp/freehand-install.log`）：exit 0；`Resolved 24 packages`、`Built freehand-ai @ file:///mnt/Storage/projects-legacy/MyAI/repos/skill-evolution/FreeHand`、`Installed 1 executable: freehand`。装出的关键包：`freehand-ai==0.1.5`、`anthropic==1.17.0`、`pillow==13.0.0`、`rich==15.0.0`、`prompt-toolkit==3.0.53`。

安装属性（2026-12-16 C6 审计复测）：tool venv 里 24 个包、`uv pip check` 报 `All installed packages are compatible`、**没有 pip**；`freehand_ai-0.1.5.dist-info/INSTALLER` 为 `uv`，`direct_url.json` 为 `{"url":"file:///mnt/Storage/projects-legacy/MyAI/repos/skill-evolution/FreeHand","dir_info":{}}`（**普通目录安装，不是 editable**，改源码要重装才生效）；`uv-receipt.toml` 记 `requirements = [{ name = "freehand-ai", directory = "/mnt/…/FreeHand" }]`、`python = "3.12"`、入口 `freehand`。可选 extras（`dev`/`copilot`/`vertex`）都没装。

- `freehand --version` → `freehand 0.1.5`
- `uv tool list` → `freehand-ai v0.1.5` / `- freehand`
- `readlink -f /home/sx/.local/bin/freehand` → `/home/sx/.local/share/uv/tools/freehand-ai/bin/freehand`
- 官方 `install.sh` 未执行；PyPI 的 `freehand-ai` 也未验证（FreeHand.md 提到 README 与 install.sh 对 PyPI 发布状态说法矛盾，本轮直接用本地源码安装绕开）。

**安装与 repo 一致性（2026-12-16 E1 审计）**：

- 源 repo：`HEAD=5f69ac9`，`main` 与 `origin/main` 同点，浅克隆（grafted 单提交）且稀疏检出仅 `docs`/`src`；`git status` 干净，忽略文件只有 `build/` 与 `src/freehand_ai.egg-info/`（`uv tool install .` 时 setuptools 生成）。`build/lib/freehand`、`src/freehand`、已装 `site-packages/freehand` 三者 78 个文件逐文件一致（`diff -rq -x __pycache__ -x '*.pyc'` 无差异），当前不会把旧构建装进去。
- 版本与入口：`src/freehand/__init__.py` 的 `__version__` 与 `src/freehand/runtime/agent.py` 的 `VERSION` 均为 `0.1.5`（`pyproject.toml` 用 `dynamic = ["version"]` 取 `freehand.__version__`）；已装 `freehand_ai-0.1.5.dist-info` 元数据同 0.1.5、`direct_url.json` 指本 repo 且 `dir_info={}`（非 editable）；`uv-receipt.toml` 记 `directory="/mnt/Storage/projects-legacy/MyAI/repos/skill-evolution/FreeHand"`（该前缀现在是指向 `/mnt/Storage/projects` 的软链，realpath 同一仓库）、`python="3.12"`、入口 `freehand`，与上面 `UV_TOOL_BIN_DIR=$HOME/.local/bin uv tool install --python 3.12 .` 一致。
- 任意 cwd：在 `/`、`/tmp`、repo 根与 `env -i HOME=$HOME PATH=/usr/bin:/bin FREEHAND_HOME=…` 最小环境运行 `/home/sx/.local/bin/freehand --version` 均输出 `freehand 0.1.5`、exit 0（隔离 home 无新增文件）；`cd /tmp` 用 venv python `import freehand` 解析到 `…/lib/python3.12/site-packages/freehand/__init__.py`，不走当前目录。
- 升级/重装/卸载（本轮均未执行）：非 editable，改 repo 源码后必须重装；跟随本地 repo 用 `uv tool install --force --python 3.12 /mnt/Storage/projects-legacy/MyAI/repos/skill-evolution/FreeHand`（`uv tool install --help` 确认有 `--force` 选项，uv 0.12.5）；`freehand update` 在源码里检测 `sys.prefix/uv-receipt.toml` 后实际执行 `uv tool upgrade freehand-ai`（`cli.py:1169-1192`，实测该函数返回 `['uv','tool','upgrade','freehand-ai']`），不是 `git pull`，本地目录变更时 uv 是否重读/重建未实测，且依赖 `uv` 在 PATH（本机 `~/.local/bin/uv`，最小 PATH 下没有）；官方 `install.sh` 默认安装 spec 为 `git+https://github.com/microsoft/FreeHand`，重跑会指向上游而非本机 fork，不要当升级入口；卸载用 `uv tool uninstall freehand-ai`；重装前可删 repo 内被忽略的 `build/`、`src/freehand_ai.egg-info/` 防旧构建残留。

### 隔离 home 的 FreeHand 配置（已写入并验证解析）

路径：`/home/sx/.dsh/tmp/freehand-home/config.json`（`FREEHAND_HOME` 指向该目录；`~/.freehand` 不存在，没碰过）。

```json
{
  "provider": "openai-chat",
  "model": "auto",
  "reasoning_effort": "high",
  "api_base": "http://127.0.0.1:10003/v1",
  "auth": "none"
}
```

说明（来源：FreeHand `docs/config.md` 与源码 `src/freehand/runtime/providers.py`、auto-router 源码 `~/.dsh/bin/auto-router.mjs`）：

- auto-router 监听本机 `127.0.0.1:10003`，`GET /v1/models` 实测返回 `["auto", "auto-bg"]`；入站 `/chat/completions` 不校验 `Authorization`（路由到池内 member 时才用池内 key），所以 `auth: "none"`、不设 `api_key_env` 即可。
- `provider: openai-chat` 会向 `api_base + /chat/completions` 发 OpenAI Chat Completions 请求，正好对上 auto-router 的入口。`model: "auto"` 只是 router 的路由入口名（实际 member model 由 router 替换）。
- `reasoning_effort` 在本配置下实际不会出现在请求体：`_chat_effort()` 对 `127.0.0.1` + 未知 slug（`auto`）返回 `{}`，只有 `slug` 是 `deepseek-*`/`gpt-5` 等才会加字段。保留该键不影响；若改成别的模型 id，请重新核对上游是否接受这些字段。
- 该配置**只验证了能被 FreeHand 读取**（见下）；没有向 auto-router 发 prompt，端到端生成未验证。

### E2 审计：schema 核对、权限、doctor 复测与 disk-gc 风险（2026-12-16）

- **配置无需改动**：原 `~/.dsh/tmp/freehand-home/config.json` 本轮未改（md5 `a019edeb4f3eba782342da513f7eda2e`、mtime 仍 `2026-12-16 12:25:39`，`sessions/` 仍为空）；`~/.freehand` 仍不存在。JSON 合法（5 键对象），无缺项、无过期键。
- **字段逐项（依据 FreeHand 0.1.5 `docs/config.md` + 源码；repo `src/freehand` 与 tool venv 安装包的 `session.py`/`cli.py`/`runtime/{providers,auth,agent,compaction}.py` 逐文件 `cmp` 一致）**：
  - `provider: "openai-chat"`：合法；`runtime/providers.py` 的 `PROVIDERS` 为 `openai-responses`/`openai-chat`/`anthropic`/`copilot`。`Chat.api_base = ""` 无默认地址，`Chat.send()` 会拼 `api_base.rstrip("/") + "/chat/completions"`，缺 `api_base` 直接报 400——这里都给了。
  - `model: "auto"`：合法字符串。`docs/config.md` 与源码一致：`openai-chat` 无默认模型（`session.DEFAULT_MODELS[CHAT] = None`），必须显式写，已写；auto-router 配置 `models=["auto","auto-bg"]`，`auto` 有路由。
  - `reasoning_effort: "high"`：枚举 `low/medium/high/xhigh/max`（默认 `high`）；`session.model_efforts(cfg)` 返回全部 5 档，`fit_effort()` 保持 `high`；`providers._chat_effort("high", "127.0.0.1", "auto")` 返回 `{}`，不进请求体。
  - `api_base: "http://127.0.0.1:10003/v1"`：合法 URL；实际请求地址 `http://127.0.0.1:10003/v1/chat/completions`。
  - `auth: "none"`：枚举 `auto/chatgpt/api_key/none`；`Agent.credentials()` 在 mode=none 且非 google 时走到底返回 `(None, "none")`，`providers.key_env()` 因自定义地址且未设 `api_key_env` 返回 `None` → 不带 `Authorization`，也不读环境里的 `OPENAI_API_KEY`。`session.credentials_problem(cfg)` 对 `auth=none` 或 `openai-chat` 均返回 `None`，所以 doctor 的 credentials 检查通过。
  - **必填项/校验**：`docs/config.md` 明说「Every key is optional」；`session.read_settings()` 只校验文件是 JSON object（另校验 `compaction`），坏 JSON 会以 `SettingsError` 阻止启动（`cli.main` 退出 2）。离线合并 `session.new_config()`：`provider=openai-chat`、`model=auto`、`reasoning_effort=high`、`api_base` 如上、`auth=none`、`api_key_env=None`、`credentials_problem=None`。
  - 小观察：`model: "auto"` 命中内置模型元数据（`modelmetadata.lookup("auto")` → `context_window: 32000`、`max_output_tokens: 16384`、`reasoning: False`），`new_config()` 因此把新会话 `context_window` 填成 `32000`。它只影响状态栏/上下文估算与「最后兜底摘要」阈值，`compaction.enabled` 默认 `False`，不改请求体；E3 若路由到更大上下文成员，可在 config 里显式设 `context_window` 覆盖。
- **权限与密钥（实测）**：home 目录 `700 sx:sx`；`config.json` `644 sx:sx`（`getfacl` 无额外 ACL：`user::rw-`/`group::r--`/`other::r--`）；`sessions/` `755 sx:sx` 且为空；无 `auth.json`/`web.json`。FreeHand 0.1.5 的 `auth.home()` 会以 `0700` 创建并收紧 home（`docs/releases/0.1.5.md`、`runtime/auth.py`），home 下会话/日志是明文，靠目录权限挡住其它本地账号；`config.json` 只有 5 个非密钥字段（无 key/token），凭据只会在 `auth.json` 且 FreeHand 以 `0600` 写。doctor 仅检查 `auth.json`/`web.json` 是否过宽，不检查 `config.json`。
- **doctor 隔离复测（不动原 home）**：`cp -a` 原 config 到 `~/.dsh/tmp/e2-freehand-*` 副本，`FREEHAND_HOME=<副本> freehand doctor` → **exit 0**：`Freehand 0.1.5 doctor (linux, Python 3.12.14)`、`✓ git git version 2.56.1`、`✓ shell /usr/bin/bash`、`✓ credentials configured`、`✓ proxy NO_PROXY=localhost,127.0.0.1,::1,[::1]`、`✓ tools editor=helix, clipboard=/usr/bin/wl-paste, node=yes`、`✓ disk 0 B (empty)`。副本前后 `find` 清单与 md5 完全一致（doctor/status/new_config 均未落新文件）。空 home 对照：`✗ credentials not configured — run freehand login or set an API key`，exit 1（证实是上面 config 让 credentials 检查通过，不是环境里的 key）。`freehand status`（副本）exit 1：`Not signed in with ChatGPT`、`No API keys`、`Provider of new sessions: openai-chat`、`Credentials: <副本>/auth.json`（未登录预期）。临时副本与空 home 目录均已清理。
- **auto-router 组合核对（只读，0 LLM 请求）**：活体 `GET http://127.0.0.1:10003/healthz` 200、`GET /v1/models` 200 → `["auto","auto-bg"]`；`auto-router.json` 非密钥字段 `host=127.0.0.1, port=10003, models=["auto","auto-bg"]`。源码 `~/.dsh/bin/auto-router.mjs`：`GET /v1/models` 返回 `{object:"list", data:[{id, object:"model", owned_by:"auto-router"}]}`（FreeHand `refresh_models()` 读 `data.get("data")` 正好兼容）；`POST /(^|/)chat/completions$` 匹配 `/v1/chat/completions`，不校验入站 `Authorization`，转发时删掉入站 `authorization` 换成池内 member key，body 原样转发只替换 `model: member.model`。FreeHand `Chat.body()` 会带 `stream: true`、`stream_options: {include_usage: true}`、`tools`、`messages`，effort 字段为空 `{}`；上游是否全部接受仍未实测（本轮 0 LLM 请求）。
- **disk-gc 风险（仅建议，未迁移/未启用）**：`~/.dsh/bin/dsh-disk-gc.mjs` 的 tmp 清理（第 170-188 行）对 `~/.dsh/tmp` 的**顶层条目**按自身 `statSync().mtime` 判断，超过 `--tmp-days`（默认 7 天）就 `rmSync(p, {recursive:true, force:true})`；`dsh-disk-gc.timer` 每周日 04:30 触发，`dsh-disk-gc.service` 以 `--apply` 执行。当前 `freehand-home` 目录 mtime `2026-12-16 12:30:15`：下一轮 `2026-12-20 04:38` 时 3.67 天（保留），再下一轮 `2026-12-27 04:38` 时 10.67 天（**会被整目录递归删除**；`sessions/` 内部写文件不更新 home 顶层 mtime，ACP 正常用法也不保证在 home 顶层落新文件）。**若后续 E3 启用 FreeHand，必须先迁走这个隔离 home**——建议持久路径 `~/.dsh/freehand-home`（或仓库外 `~/.local/state/freehand-home`），同步改 profile `env.FREEHAND_HOME` 与本文件所有命令；若放 `~/.dsh` 内，顺手把该目录加进 `~/.dsh/.gitignore`（当前只忽略 `tmp/` 等，不忽略 `freehand-home/`），避免纯文本会话被提交。不要退回默认 `~/.freehand`（违背隔离要求）。本轮按任务约束没有迁移、没有改 profile、没有启动 ACP 会话。

### 离线命令输出（摘要）

| 命令（`FREEHAND_HOME=/home/sx/.dsh/tmp/freehand-home`） | 实测结果 |
|---|---|
| `freehand --help` | exit 0；列出 `login/status/models/sessions/skills/mcp/acp/web/stats/doctor/gc/update/check` 与 `--provider/--api-base/--api-key-env/--model/--effort` 等选项 |
| `freehand acp --help` | exit 0；先打 `usage: freehand acp [-h]`，再跟一个 `-h, --help` 选项块（没有别的参数） |
| `freehand doctor`（无 config 时） | **exit 1**；`git/shell/proxy/tools/disk ✓`，`✗ credentials not configured`（缺凭据即失败退出） |
| `freehand doctor`（带上面 config） | exit 0；`✓ credentials configured`，其余 ✓ |
| `freehand status` | **exit 1**（未登录时）；`Not signed in with ChatGPT`、`No API keys`、`Provider of new sessions: openai-chat`、`Credentials: /home/sx/.dsh/tmp/freehand-home/auth.json` |
| `freehand skills`（在 `/tmp/fh-probe` 未信任目录） | `No skills. ... This folder is not trusted, so its own skills are left out.`；说明项目技能要受信任目录才加载 |

### ACP over stdio 握手实测

用 Python 直接和 `~/.local/bin/freehand acp` 走换行分隔 JSON-RPC（隔离 `FREEHAND_HOME`），发送 `initialize`（`protocolVersion: 1`）与 `session/new`（`cwd: /mnt/Storage/projects-legacy/MyAI`，`mcpServers: []`）：

```json
{"jsonrpc":"2.0","id":1,"result":{"protocolVersion":1,"agentInfo":{"name":"freehand","version":"0.1.5"},"agentCapabilities":{"loadSession":true,"promptCapabilities":{"image":true,"embeddedContext":true},"mcpCapabilities":{"http":true,"sse":false}},"authMethods":[]}}
{"jsonrpc":"2.0","id":2,"result":{"sessionId":"20261216-122335-298684"}}
```

- 结束后关闭 stdin：进程 exit 0、stderr 为空。`session/new` 会在 `$FREEHAND_HOME/sessions/<id>/` 落一个会话目录（探针产生的这个目录已清理，只留 `config.json`）。
- 也测了带 CLI 覆盖参数的启动：`freehand --provider openai-chat --api-base http://127.0.0.1:10003/v1 --model auto acp`（覆盖参数必须在 `acp` 之前），`initialize` 同样正常返回、exit 0。
- 与 DSH `subagent-acp` 的实际调用对照（源码 `deepseek-harness/packages/subagent/subagent-acp/src/run.ts`）：它发的就是 `initialize`（`clientCapabilities: {}`）→ `session/new`（`{ cwd, mcpServers: [] }`）→ `session/prompt`。`mcpServers: []` 意味着 DSH 的 MCP 工具不会传给 FreeHand。

## DSH 侧：`@deepseek-ai/dsh-subagent-acp` 配置字段

以下来自 `packages/subagent/subagent-acp/src/index.ts` 的 `Config` 与 `docs/config-catalog.zh.md`（穷尽式真源）：

| 字段 | 类型 / 默认 | 含义 |
|---|---|---|
| `providerName` | string，默认 `acp` | 注册到 `ctx.subagents` 的提供方名称；`tool-subagent` 的 `provider` 要引用它 |
| `command` | string，必填 | 每次运行 spawn 的可执行文件（FreeHand 用绝对路径 `/home/sx/.local/bin/freehand`） |
| `args` | string[]，默认 `[]` | 命令参数（FreeHand 用 `["acp"]`；若要覆盖 provider/model，`--provider` 等必须写在 `acp` 前面） |
| `permission` | `"allow" \| "reject"`，默认 `"reject"` | 自动应答子进程的 `session/request_permission`。**对 FreeHand 无实际作用**（它不发 permission 请求，命令直接执行） |
| `env` | Record<string,string>，默认 `{}` | 显式子环境，叠加在“清理过凭据的父环境”之上。清理规则（`packages/subprocess/subprocess/src/index.ts`）：丢弃名称匹配 `/KEY\|PASSWORD\|SECRET\|TOKEN/i` 与 `DSH_*`（均大小写不敏感）的父变量，保留 `PATH`/`HOME`/locale/代理；显式 `env` 在清理后合并，所以 `FREEHAND_HOME` 放这里正好 |
| `disposeEofGraceMs` | number，默认 `6000` | stdin EOF 后等子进程自行停稳的宽限；Config schema 只查 number，`apply()` 才校验必须为不超过 `MAX_TIMER_DELAY_MS`（2,147,483,647）的正数（设 0 会挂载报错） |
| `disposeGraceMs` | number，默认 `3000` | 失败后观察进程事实的时限；POSIX 下也是 SIGTERM→SIGKILL 的宽限；约束同上 |

实现/限制要点（README.zh.md 与服务端源码）：

- `inject = ['subagents', 'subprocess']`；`command` 不展开 `~`，必须写绝对路径（`/home/sx/.local/bin/freehand`）。基础服务由 base bundle 提供，无需另加。
- 每次运行 spawn 全新进程，没有进程池；只支持本地工作区（子进程 `cwd` 继承父会话当前工作目录）。
- 不声明可选启动时能力：`capabilities` 四项全 false（`agentOptions:false`、`agentPreset:false`、`outputSchema:false`、`depthLimit:false`）。运行期 seam 会拒绝带 `agentOptions`/`agentPreset`/`outputSchema`/数字 `maxDepth` 的请求；`tool-subagent` 的 `modelSelection` 开关依赖 `agentOptions` 能力，配置为 `true` 时在挂载阶段即报错。对 ACP 提供方，`tool-subagent` 必须写 `maxDepth = "provider-managed"`（或由 Host 设置改成不限制），否则挂载时报 `cannot enforce maxDepth`。
- 只收集已提交的 `agent_message_chunk` 文本作为最终答案；推理/工具过程不进父会话。停止原因映射：`end_turn→completed`、`max_tokens→max-tokens`、`refusal→refusal`、`cancelled→aborted`、其余→`error`。
- 失败诊断只给固定安全事实（`Subagent failure (provider: ACP; stage: ...; category: ...)`）；子进程 stderr 继承到父级流。

### 先决条件：把包装进 profile 依赖（E3 复核，仍未执行）

E3 复核（2026-12-16）：本机 `dsh --version` 为 `0.3.0-rc.1`；包 `package.json` 版本同为 `0.3.0-rc.1`，`lib/index.js` 存在且 `node --input-type=module` 导入成功（导出 `Config/apply/inject/name`，导入输出 `IMPORT_OK [ 'Config', 'apply', 'inject', 'name' ] true`）；`Config({providerName,command,args,permission,env})` 校验通过、缺 `command` 报错、非法 `permission` 报错。包不在 `apps/cli/package.json`，也不在 `@deepseek-ai/dsh-base` / 当前 profile dump 中（全仓仅 `python/sdk-runtime/package.json` 有 workspace 依赖）；当前 profile 解析路径实测 `MODULE_NOT_FOUND`。需要时按现有外部插件惯例手工加 link 依赖：

1. 先备份 `~/.dsh/profiles/web/package.json` 与 `nub.lock`。在 `package.json` 的 `dependencies` 增加一行（保持与其它 link 依赖相同的 `/mnt/Storage/projects-legacy/MyAI` 前缀；该前缀现为指向 `/mnt/Storage/projects` 的软链）：

```json
"@deepseek-ai/dsh-subagent-acp": "link:/mnt/Storage/projects-legacy/MyAI/deepseek-harness/packages/subagent/subagent-acp"
```

2. 在 `~/.dsh/profiles/web` 里执行 `nub install`（依赖都已在本地，理论上离线即可；需要时按工作区约定加 `--registry=https://registry.npmmirror.com --prefer-offline`）。它会更新 `nub.lock` 并生成 `~/.dsh/profiles/web/node_modules/@deepseek-ai/dsh-subagent-acp` 软链；不跑 install 只改 package.json 不会生效（当前 `nub --version` 为 `v0.11.3`，profile 的 `devEngines` 要求 `^0.11.3`）。
3. 用 `node -e "console.log(require.resolve('@deepseek-ai/dsh-subagent-acp', { paths: ['/home/sx/.dsh/profiles/web'] }))"` 确认能解析到该包（当前是抛 `MODULE_NOT_FOUND`；装好后应指向 `.../packages/subagent/subagent-acp/lib/index.js`）。E3 已用临时目录模拟 link 布局，`import('@deepseek-ai/dsh-subagent-acp')` 返回 `Config,apply,inject,name`，运行依赖（`@agentclientprotocol/sdk`、`zod`）可从 harness 根 `node_modules` 解析。

注意这是 link 到生产检出 `deepseek-harness/` 的包，其 `lib/index.js` 必须保持已构建状态；`@deepseek-ai/dsh-subagent`（`subagent` 服务）与 `@deepseek-ai/dsh-subprocess-local`（`subprocess` 服务）已在 base bundle 中（当前 dump 可见），无需另加。

## 配置文件示例

本机 web profile 的补丁文件是 **TOML**（`~/.dsh/profiles/web/cordis.patch.toml`），不是上游 README 示例里的 YAML；包级 README 的 YAML 字段语义相同，下面两种格式都给。

### 1) DSH profile TOML：根级 provider 条目（追加到 `cordis.patch.toml` 末尾即可）

空白 `[[entry]]` 开一条只有 insert 的补丁（profile 里已有注释说明「insert 必须挂在无 id 的 patch 上才落根列表」）：

```toml
# 启用前先按文末清单把隔离 home 迁到持久路径（不要留在 ~/.dsh/tmp）
# FreeHand ACP 子 agent 提供方（不改现有条目）
[[entry]]
[[entry.insert]]
id = "subagent-acp-freehand"
name = "@deepseek-ai/dsh-subagent-acp"

[entry.insert.config]
providerName = "freehand"
command = "/home/sx/.local/bin/freehand"
args = ["acp"]
permission = "reject"
env = { FREEHAND_HOME = "/home/sx/.local/state/freehand-home" }
```

这段已用等价的临时 overlay 文件经 `dsh --profile web --patch <overlay.toml> --dump-config` 验证：exit 0，组合结果里出现 `id: subagent-acp-freehand`、`config.providerName: freehand`、`command: /home/sx/.local/bin/freehand`、`args: [acp]`、`permission: reject`、`env.FREEHAND_HOME` 等。E3 复测（2026-12-16，用迁移后的持久路径示例重跑临时 overlay）同样 exit 0，dump 根列表出现 `- id: subagent-acp-freehand` / `name: '@deepseek-ai/dsh-subagent-acp'`，`stderr` 仍只有 Linux 下 `dsh-cua-bundle` 平台跳过提示；本轮临时文件已清理。

### 2) DSH profile TOML：把 `subagent_freehand` 暴露给默认 preset `all`

必须插在 `preset-all` 那一段的 `delegation` 组里，位置是 `tool-ralph` 配置块之后、`[[entry.insert.config.plugins]] id = "tool-ask-user"` 之前（同段内 TOML 路径 `entry.insert.config.plugins.config` 会追加到当前 group `delegation` 的 config 数组）。**注意不要全局替换 `maxRounds = 64` 或按固定行号定位：`preset-task-exec` 段里也有相同的 `tool-ralph` 片段**，要用 `preset-all` 段上下文锚定：

```toml
[[entry.insert.config.plugins.config]]
id = "tool-subagent-freehand"
name = "@deepseek-ai/dsh-tool-subagent"

[entry.insert.config.plugins.config.config]
provider = "freehand"
toolName = "subagent_freehand"
maxDepth = "provider-managed"
```

E3 复测（2026-12-16）：把上面这段插进临时 profile 副本的 `preset-all` 段（`tool-ralph` 之后、`tool-ask-user` 之前）后跑 `dsh --profile web --dump-config`，exit 0；`tool-subagent-freehand` 成为 `preset-all → delegation` 组 config 数组的第 6 个子项，字段为 `provider: freehand`、`toolName: subagent_freehand`、`maxDepth: provider-managed`（临时 DSH_HOME/副本已清理，真实 profile 未改）。

要点：

- `maxDepth = "provider-managed"` 是 ACP 提供方的硬要求（它没有 `depthLimit` 能力）；漏写会按 Host 默认数值 `1` 处理并导致挂载报错。
- 不要给这个实例开 `modelSelection`、`agentOptions`、`agentPreset`/`allowedAgentPresets`：ACP 提供方 `capabilities` 全为 false，`modelSelection`（依赖 `agentOptions` 能力）与 `agentPreset`/`allowedAgentPresets` 在挂载阶段即报错；`outputSchema` 是运行时请求能力，会被 `ctx.subagents` 拒绝。`modelDiscovery` 不检查提供方能力、不会在挂载时报错，但它只是注册共享的 `list_subagent_models` 工具（同作用域只能开一个），对 ACP 无意义，保持默认 `false`。
- `toolName` 必须与同作用域已有的 `subagent`、`subagent_fork` 不同；这里用 `subagent_freehand`。
- 只加在 `preset-all`（config id `all`，显示名「基础模式」，是 `agent-preset-registry` 的默认 preset）里就只对选了这个 preset 的会话可见；其他 preset 中，`standard`/`ptc`/`cordis`/`task-exec` 有 `delegation` 组可同样加进去；`chat`/`minimal`/`task-console-global`/`task-console-project` 当前没有 `delegation` 组，要支持得自行加组或新建专用 preset。
- 改动 profile 后需重启 `dsh-web` 才生效（按工作区规则用 `~/.dsh/bin/dsh-all-restart.sh`）；本轮按任务要求**没有改 profile、没有重启**。

### 3) YAML 示例（字段形状参考；本机实际改动仍用 TOML）

字段名与 TOML 相同；但**包 README 里裸露的 `- id: ...` 列表不是当前 DSH loader 的 profile patch 形态**——E3 实测把它直接当 `--patch` overlay 会报 `patch: entry "subagent-acp-freehand" not found`（带 `id` 的条目是「按 id 覆盖已有条目」，不是新增）。新增根条目要写成 `insert:`：

```yaml
- insert:
    - id: subagent-acp-freehand
      name: '@deepseek-ai/dsh-subagent-acp'
      config:
        providerName: freehand
        command: /home/sx/.local/bin/freehand
        args: ['acp']
        permission: reject
        env:
          FREEHAND_HOME: /home/sx/.local/state/freehand-home
```

上面这段经 `dsh --profile web --patch <overlay.yml> --dump-config` 实测 exit 0，结果与 TOML 等价。`tool-subagent-freehand` 不是根条目：它要作为嵌套项放进 `preset-all` 的 `delegation` 组 config 数组（TOML 见上一节；YAML 里它是 `preset-all → config.plugins[delegation].config` 下的一个 `- id: tool-subagent-freehand` 对象，字段为 `name: '@deepseek-ai/dsh-tool-subagent'` 和 `config: {provider: freehand, toolName: subagent_freehand, maxDepth: provider-managed}`）；单独在根列表写 `- id: tool-subagent-freehand` 既不生效也不是等价配置。

注意：本机 web profile 的补丁文件是 TOML，新增条目和 preset 改动按上面 1)/2) 节；YAML 只适合其它 profile/overlay 的根级条目或字段参考。

### 4) FreeHand 配置 JSON 与可选项目信任

当前在 `~/.dsh/tmp/freehand-home/config.json`（启用前按清单迁到 `~/.local/state/freehand-home/config.json`，内容不变）。若要让 FreeHand 加载某个项目的 `AGENTS.md` 与项目技能，还需信任该项目（ACP 文档：打开 ACP 会话不会自动信任项目；要么在项目里交互跑一次 `freehand` 做信任决定，要么在config 里写信任表）：

```json
{
  "provider": "openai-chat",
  "model": "auto",
  "reasoning_effort": "high",
  "api_base": "http://127.0.0.1:10003/v1",
  "auth": "none",
  "projects": {
    "/path/to/trusted-project": "trusted"
  }
}
```

（`projects` 键格式来自 FreeHand `docs/config.md` 配置表；本轮未实测信任一个真实项目。技能查找只扫 `~/.freehand/skills/` 与受信任目录的 `.agents/skills/`、`.freehand/skills/` 一层 `*/SKILL.md`，不认 DSH `~/.dsh/skills/` 的软链/嵌套结构，做 A/B 需另建摊平目录。）

## 验证命令

### A. FreeHand 离线自检（不发 LLM 请求）

```bash
export FREEHAND_HOME=$HOME/.local/state/freehand-home   # 迁移后的持久路径；旧 tmp home 仅作历史记录
freehand --version                 # 期望 freehand 0.1.5
freehand --help
freehand acp --help                # usage: freehand acp [-h]
freehand status                    # 期望 Provider of new sessions: openai-chat
freehand doctor                    # 期望 credentials configured，其余 ✓
freehand skills                    # 打印技能目录；未信任目录会提示 left out
```

### B. ACP stdio 握手（离线，不触达模型）

```bash
export FREEHAND_HOME=$HOME/.local/state/freehand-home   # 先在「启用前清单」完成迁移
python3 - <<'PY'
import json, subprocess, os
exe = os.path.expanduser('~/.local/bin/freehand')
p = subprocess.Popen([exe, 'acp'], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
for req in [
    {'jsonrpc':'2.0','id':1,'method':'initialize','params':{'protocolVersion':1,'clientCapabilities':{},'clientInfo':{'name':'dsh-probe','version':'0'}}},
    {'jsonrpc':'2.0','id':2,'method':'session/new','params':{'cwd':'/mnt/Storage/projects-legacy/MyAI','mcpServers':[]}},
]:
    p.stdin.write(json.dumps(req)+'\n'); p.stdin.flush()
    print(p.stdout.readline().strip())
p.stdin.close()
p.wait(timeout=5)
print('exit', p.returncode, 'stderr', p.stderr.read().strip())
PY
```

期望：第一行 `result.protocolVersion` 为 1、`agentInfo.name` 为 `freehand`；第二行 `result.sessionId` 非空；`exit 0 stderr` 为空。（探针会在 `$FREEHAND_HOME/sessions/` 留下会话目录，用完可删。）

- **复测（2026-12-16，C6 审计；隔离 home 换成 `~/.dsh/tmp/c6-freehand-home`，没碰 `~/.dsh/tmp/freehand-home/config.json`——前后 md5 一致、`sessions/` 仍为空）**：结果与上面逐字一致——`initialize` 回 `protocolVersion:1`、`agentInfo {name: freehand, version: 0.1.5}`、`agentCapabilities {loadSession:true, promptCapabilities:{image:true, embeddedContext:true}, mcpCapabilities:{http:true, sse:false}}`、`authMethods:[]`；`session/new` 回 `sessionId`；关 stdin 后 exit 0、stderr 空、整轮约 0.4s。带 CLI 覆盖的变体（`--provider openai-chat --api-base http://127.0.0.1:10003/v1 --model auto` 写在 `acp` 之前）同样通过。每次 `session/new` 只在隔离 home 下建一个会话目录（`prompt.md`、`config.json`、`session.json`、`log/`、`.state/acp.lock`、`.state/acp-mcp.json`），已随临时 home 删除。全程没有 LLM 请求。

### C. DSH 侧包解析与组合验证（只读；当前 profile 未改）

```bash
# 1. 包是否能从 profile 解析（当前预期：MODULE_NOT_FOUND，加依赖并 nub install 后应打印路径）
node -e "console.log(require.resolve('@deepseek-ai/dsh-subagent-acp', { paths: ['/home/sx/.dsh/profiles/web'] }))"

# 2. 组合当前 web profile 并打印（只读，不挂载/不重启）
cd /tmp && ~/.local/bin/dsh --profile web --dump-config > ~/.dsh/tmp/profile-dump.txt 2>~/.dsh/tmp/profile-dump.err
grep -n 'subagent-acp-freehand\|tool-subagent-freehand' ~/.dsh/tmp/profile-dump.txt
```

说明：未改 profile 前，当前 dump 只有 2067 行（2026-12-16 C6 复测；原始 2058 是同日早些时候的快照，行数会随 profile 其它改动浮动，结论不变）、上述 grep 无命中，`stderr` 有一条与本次无关的 `skipping profile bundle "@deepseek-ai/dsh-cua-bundle"`（Linux 平台）。E3 复测（2026-12-16）结果相同（exit 0 / 2067 行 / 无命中）；另用临时 `~/.dsh/tmp/e3-*` profile 副本插入上面两段 TOML 后重跑，dump exit 0，根条目与 `preset-all → delegation` 下的 `tool-subagent-freehand` 均出现（临时产物已清理）。改完 profile（先决条件 + 两段 TOML）后重跑上面第 2 步，应能看到同样两个条目。

### D. 真正启用后的端到端验收（本轮未做；会发真实 LLM 请求）

1. 重启（按工作区规则，配置层改动由 `~/.dsh/bin/dsh-all-restart.sh` 负责；本轮任务要求不重启）：

```bash
~/.dsh/bin/dsh-all-restart.sh
tail -n 40 ~/.dsh/logs/dsh-all-restart.log
```

2. 在默认 preset（`all`）的新会话里确认工具列表出现 `subagent_freehand`，并派一个只读任务（例如「读 `CONTEXT.md` 并总结要点」）。注意 FreeHand 没有读文件工具以外的 DSH 能力，只有 bash；预期父会话收到完成通知与最终文本；`~/.local/state/freehand-home/sessions/` 新增一个会话目录（`prompt.md`/`config.json`/`session.json`/`log/`/`.state/acp.lock` 等），旧 `~/.dsh/tmp/freehand-home` 不再新增文件；失败时留意 `Subagent failure (provider: ACP; stage: ...; category: ...)` 安全诊断行。
3. 观察子进程与清理：

```bash
pgrep -af 'freehand.*acp'                     # 运行期间应有且仅有一次运行的子进程；完成后应消失
journalctl --user -u dsh-web -n 100 --no-pager | grep -i 'subagent-acp\|freehand'
```

4. 可选：先用 `FREEHAND_HOME=$HOME/.local/state/freehand-home freehand check` 或 `... freehand -p "reply OK"`（同一 `FREEHAND_HOME`）单独验证 auto-router 端到端（先确认 `curl -s http://127.0.0.1:10003/v1/models` 返回 `auto`/`auto-bg`）；这会真实消耗一次模型请求，不在本轮范围内。

## E3 审计结论与启用前清单（2026-12-16；本轮未执行）

### 审计结论

- **版本与 schema**：`dsh --version` = `0.3.0-rc.1`；`@deepseek-ai/dsh-subagent-acp` `package.json` = `0.3.0-rc.1`；`src/index.ts` 的 `Config` 与 `lib/index.js` 编译产物、`docs/config-catalog.zh.md` 一致：`providerName` 默认 `acp`、`command` 必填、`args=[]`、`permission=allow|reject`（默认 `reject`）、`env={}`、`disposeEofGraceMs=6000`、`disposeGraceMs=3000`；`inject=['subagents','subprocess']`。`Config` 用 node 直接校验通过，缺 `command`/非法 `permission` 报错。
- **示例 TOML 验证**：provider 根条目示例用临时 overlay 走 `dsh --profile web --patch ... --dump-config` 验证（exit 0，根列表出现条目）；preset 工具条目用临时 DSH_HOME 的 profile 副本插入 `preset-all` 的 `delegation` 组验证（dump exit 0，成为该组第 6 个子项，位于 `tool-ralph` 后、`tool-ask-user` 前）。临时文件已清理，真实 profile 未改。
- **当前 profile 预设**：`~/.dsh/profiles/web/cordis.patch.toml` 1289 行；`agent-preset-registry.config.default = all`；`preset-all`（`config.id=all`，显示名「基础模式」）的 `delegation` 组当前 5 项：`tool-subagent`、`tool-subagent-fork`、`workflow-ptc`、`tool-workflow`、`tool-ralph`。其他含 `delegation` 组的 preset：`standard`、`ptc`、`cordis`、`task-exec`；`chat`/`minimal`/`task-console-global`/`task-console-project` 没有该组。当前 dump 2067 行、grep 无 freehand 条目。
- **依赖与解析**：包不在 `~/.dsh/profiles/web/package.json`、不在 `~/.dsh/profiles/web/node_modules` / 共享 `~/.dsh/profiles/node_modules`、不在 `apps/cli/package.json` 与 base bundle；`require.resolve` 从 profile 路径实测 `MODULE_NOT_FOUND`。`lib/index.js` 已构建、可 import；包运行依赖可解析。需要 profile `link:` 依赖 + `nub install` 才会生成 `web/node_modules/@deepseek-ai/dsh-subagent-acp` 软链。
- **文档修正**：本次修正 YAML 示例的 patch 形态（`- insert:`，flat `- id:` 实测报 not found）、修正 `modelDiscovery` 说明、补充版本/依赖/校验证据与当前预设列表、把启用示例/命令的 `FREEHAND_HOME` 指向持久路径，并新增本清单。

### 启用前清单

按顺序执行；每步都有预期，任何一步失败先停。**本轮 E3 未执行任何一步。**

1. **迁移 `FREEHAND_HOME`（必须先做）**：当前隔离 home `~/.dsh/tmp/freehand-home` 位于 disk-gc 7 天清理范围（`dsh-disk-gc.timer` 当前 NEXT `2026-12-20 04:39:54 CST`；再下一轮 `2026-12-27 04:30–04:40 CST`，`RandomizedDelaySec=10min`，按当前排程推算 04:39:54；service 带 `--apply`；目录 mtime `2026-12-16 12:30:15`，12-27 时约 10.67 天会被整目录 `rmSync`）。推荐持久路径 `~/.local/state/freehand-home`（仓库外，不用改 `~/.dsh/.gitignore`）；若用 `~/.dsh/freehand-home`，须在 `~/.dsh/.gitignore` 加一行 `freehand-home/`（当前未忽略，`~/.dsh` 是公开 git 仓库）。
   ```bash
   mkdir -p ~/.local/state
   cp -a ~/.dsh/tmp/freehand-home ~/.local/state/freehand-home
   chmod 700 ~/.local/state/freehand-home
   md5sum ~/.local/state/freehand-home/config.json ~/.dsh/tmp/freehand-home/config.json   # 应一致（当前 a019edeb…）
   FREEHAND_HOME=$HOME/.local/state/freehand-home freehand doctor                       # 期望 exit 0、credentials configured
   ```
   确认无误后再删旧目录（避免两处漂移）：`rm -rf ~/.dsh/tmp/freehand-home`。之后所有配置/命令的 `FREEHAND_HOME` 都用新路径。

2. **备份**：`cp -a ~/.dsh/profiles/web/package.json ~/.dsh/profiles/web/package.json.bak-e3`、`cp -a ~/.dsh/profiles/web/nub.lock ~/.dsh/profiles/web/nub.lock.bak-e3`、`cp -a ~/.dsh/profiles/web/cordis.patch.toml ~/.dsh/profiles/web/cordis.patch.toml.bak-e3`（当前工作树已有无关改动，先看 `git -C ~/.dsh diff -- profiles/web/cordis.patch.toml`，不要覆盖别人的改动）。回滚直接恢复这三个备份或删除下面新增内容。

3. **加依赖并安装**：在 `~/.dsh/profiles/web/package.json` `dependencies` 加入 `"@deepseek-ai/dsh-subagent-acp": "link:/mnt/Storage/projects-legacy/MyAI/deepseek-harness/packages/subagent/subagent-acp"`，然后：
   ```bash
   cd ~/.dsh/profiles/web && nub install --prefer-offline
   node -e "console.log(require.resolve('@deepseek-ai/dsh-subagent-acp', { paths: ['/home/sx/.dsh/profiles/web'] }))"
   ```
   预期：install exit 0；resolve 打印 `.../deepseek-harness/packages/subagent/subagent-acp/lib/index.js`；`node_modules/@deepseek-ai/dsh-subagent-acp` 为指向该包的软链。若 registry 不可达按工作区约定加 `--registry=https://registry.npmmirror.com`。

4. **改 profile 补丁 `~/.dsh/profiles/web/cordis.patch.toml`**：
   - 文件末尾追加「配置文件示例 1)」的根级 provider 条目（`id = "subagent-acp-freehand"`，`env.FREEHAND_HOME = "/home/sx/.local/state/freehand-home"`，`command` 保持绝对路径 `/home/sx/.local/bin/freehand`）。
   - 在 `preset-all` 段（`[[entry]]` → `[[entry.insert]] id = "preset-all"`，`[entry.insert.config] id = "all"`）的 `delegation` 组内，把「示例 2)」的 `tool-subagent-freehand` 块插在 `tool-ralph` 的 `maxRounds = 64` 之后、`[[entry.insert.config.plugins]] id = "tool-ask-user"` 之前；按上下文锚定，不要按行号/全局替换（`preset-task-exec` 也有相同 `tool-ralph` 片段）。
   - 若还要让其它 preset 使用该工具，在含 `delegation` 组的 `standard`/`ptc`/`cordis`/`task-exec` 同样插入；其它没有该组的 preset 需自行建组/新 preset。
   预期：保存后 TOML 合法，`maxDepth = "provider-managed"` 不能省略。

5. **重启前组合校验（只读）**：
   ```bash
   cd /tmp && ~/.local/bin/dsh --profile web --dump-config > ~/.dsh/tmp/e3-profile-after.txt 2> ~/.dsh/tmp/e3-profile-after.err
   grep -n 'subagent-acp-freehand\|tool-subagent-freehand' ~/.dsh/tmp/e3-profile-after.txt
   ```
   预期：exit 0；根列表出现 `- id: subagent-acp-freehand`，`preset-all` 的 `config.plugins` 中 `delegation` 组的 `config` 数组出现 `- id: tool-subagent-freehand`（`provider: freehand`、`toolName: subagent_freehand`、`maxDepth: provider-managed`）；`stderr` 只有 `dsh-cua-bundle` 平台跳过提示。

6. **重启并做端到端验收**（会真实调用 LLM）：`~/.dsh/bin/dsh-all-restart.sh dsh-web.service`；`tail -n 40 ~/.dsh/logs/dsh-all-restart.log`。新开默认 preset `all` 会话，工具表应出现 `subagent_freehand`；派只读任务（如让子 agent 读 `CONTEXT.md` 总结）。预期：父会话收到完成通知与最终文本；运行中 `pgrep -af 'freehand.*acp'` 有一个子进程、结束后消失；`~/.local/state/freehand-home/sessions/` 新增一个会话目录；`journalctl --user -u dsh-web -n 100 --no-pager | grep -i 'subagent-acp\|freehand'` 无异常；失败时出现 `Subagent failure (provider: ACP; stage: ...; category: ...)`。可选先跑 `FREEHAND_HOME=$HOME/.local/state/freehand-home freehand -p "reply OK"`（会消耗一次真实模型请求）。注意 FreeHand 无沙箱无审批，`permission` 对它无效，先在临时目录/容器里试，不要让它读 `~/.dsh` 凭据。

7. **回滚**：
   ```bash
   cp -a ~/.dsh/profiles/web/package.json.bak-e3 ~/.dsh/profiles/web/package.json
   cp -a ~/.dsh/profiles/web/nub.lock.bak-e3 ~/.dsh/profiles/web/nub.lock
   cp -a ~/.dsh/profiles/web/cordis.patch.toml.bak-e3 ~/.dsh/profiles/web/cordis.patch.toml
   cd ~/.dsh/profiles/web && nub install --prefer-offline   # 让 node_modules 与 lock 回到旧状态（若不需要可省略）
   ~/.dsh/bin/dsh-all-restart.sh dsh-web.service
   ```
   然后重跑第 5 步 grep，应无 freehand 命中；持久 `FREEHAND_HOME` 数据可保留也可自行归档。只改配置不删包的回滚也可只恢复 `cordis.patch.toml` 后重启（包留着不加载无副作用）。

## 未验证 / 风险 / 遗留

- **真实模型端到端未实测**：按任务约束没有任何真实 LLM 请求；FreeHand 的 `openai-chat` 请求（含 `stream_options`、工具调用字段）与 auto-router / 上游池的兼容性只做了源码层核对。
- **profile 未接入**：`@deepseek-ai/dsh-subagent-acp` 还没装进 `~/.dsh/profiles/web` 依赖，`preset-all` 也没加 `tool-subagent-freehand`；未重启，当前运行的 dsh-web 不知道 FreeHand 的存在。
- **安全**：`permission: reject` 不限制 FreeHand；它没有沙箱/审批，会继承 `HOME`/`PATH`/代理与用户的文件、网络、凭据访问权限。隔离只能靠单独 `FREEHAND_HOME` + 临时工作目录/容器；不要让它直接读 `~/.dsh` 或真实仓库凭据。`subagent-acp` 会清理父进程里匹配 `KEY|PASSWORD|SECRET|TOKEN` 和 `DSH_*` 的环境变量，但 `PATH`/`HOME` 等仍会传下去。
- **隔离 home 位于 tmp 下会被 disk-gc 清理**：`~/.dsh/tmp/freehand-home` 的目录 mtime `2026-12-16 12:30:15`；`dsh-disk-gc.timer`（`Sun 04:30` + `RandomizedDelaySec=10min`，当前 NEXT `2026-12-20 04:39:54 CST`，再下一轮 `2026-12-27 04:30–04:40 CST`）配合 `dsh-disk-gc.service --apply` 对 `~/.dsh/tmp` 顶层条目按 `statSync().mtime` 超过 7 天递归 `rmSync`（`dsh-disk-gc.mjs:170-188`）：12-27 时约 10.67 天会被整目录删除（`sessions/` 内部写文件不更新 home 顶层 mtime；ACP 正常用法也不保证在 home 顶层落新文件）。**E3 启用前必须先迁移 `FREEHAND_HOME`**：推荐 `~/.local/state/freehand-home`；若用 `~/.dsh/freehand-home`，须在 `~/.dsh/.gitignore` 增加 `freehand-home/`（当前未忽略；`~/.dsh` 是公开仓库）。详见「启用前清单」。
- **技能目录不通用**：DSH 的 `~/.dsh/skills/` 是软链/分组集合，FreeHand 每层只 glob 一层 `*/SKILL.md`；做技能 A/B 需要另建摊平目录或项目级 `.freehand/skills/`。
- **版本/维护风险**：FreeHand 0.1.5 是 Alpha，CHANGELOG 变动频繁；`@deepseek-ai/dsh-subagent-acp` 是 `link:` 到生产工作区检出，依赖 `deepseek-harness/packages/subagent/subagent-acp/lib/index.js` 保持已构建。原生 Windows 不支持（只能 WSL2）。
- 本轮只写了本文件；`~/.dsh/profile`、`~/.dsh/profiles/web/package.json`、systemd unit 均未修改，未重启任何服务。
