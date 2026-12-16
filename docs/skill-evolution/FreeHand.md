# FreeHand

- 定位：微软 Freehand（fork `xgx1/FreeHand`，commit `5f69ac9`，2026-12-15；upstream `microsoft/Freehand`；AgentOpt 系列成员，arXiv 2612.02442）——**一个把决定权交给模型的 agent harness**，不是技能进化/评估工具。只给模型约 200 词系统提示 + 一个 `bash` 工具 + 可编辑的 transcript，由模型自己管上下文。MIT，Python（`requires-python >=3.10`；`src/freehand/runtime/` 是 stdlib-only、3.9 兼容，供 benchmark 容器复制），版本 0.1.5（Alpha），另有 Electron 桌面壳（Node 22.12）。
- 在 AgentOpt 系列里的角色：它是承载/对照用的 harness——README 声称在 5 基准 × 3 模型（GPT-6-astra / Claude Opus 5.5 / Gemini 4 Carbon）上全面超过 Codex、Claude Code、Gemini CLI、OpenCode、Pi 与 **DeepSeek Harness**；但同一 README 也写明弱模型上反过来（Terminal-Bench 4 对 DeepSeek V4.1 Flash：DSH 28.9% vs Freehand 23.8%）。

## 入口与用法

- 安装：`curl -LsSf https://raw.githubusercontent.com/microsoft/FreeHand/main/install.sh | sh`（脚本用 `uv tool install --python 3.12 git+https://github.com/microsoft/FreeHand`）；或 `pip install freehand-ai` / `uv tool install freehand-ai`（README 说 PyPI 已发布，`install.sh` 注释却写 "not published on PyPI yet"——两处矛盾，未实测）。
- CLI（`src/freehand/cli.py`，`[project.scripts] freehand = freehand.cli:main`）：
  - `freehand login`（ChatGPT Plus/Pro）| `freehand login openai` | `freehand login anthropic`；`freehand status`
  - `freehand`（交互会话）/ `freehand -c`（继续）/ `freehand -p "task"`（headless：活动走 stderr、最终总结走 stdout）/ `-p ... --json`（每行一个 JSON 事件）
  - `freehand --provider openai-chat --api-base https://<url>/v1 --model <id> --api-key-env <VAR>`（任意 OpenAI 兼容端点）
  - `freehand web`（浏览器界面）、`freehand acp`（ACP v1 over stdio，见 docs/acp.md）
  - `freehand mcp list|add|remove|tools|call`、`freehand skills`、`freehand sessions [list|export|rm]`、`freehand trace`、`freehand stats`、`freehand doctor`（离线自检）、`freehand gc`、`freehand update`、`freehand check`（小规模真实请求）
- 内部结构（源码）：`src/freehand/runtime/agent.py`（1928 行，极简 agent loop + providers）、`src/freehand/prompt.md`（7 行系统提示）、`session.py`（首条消息注入环境块：环境 + 用户/项目 `AGENTS.md`/`CLAUDE.md` + 一行一个技能 + MCP server 名）、`acp.py`、`web/`、`integrations/harbor.py`（Harbor 基准适配器，class `FreehandAgent`，`name()=="freehand"`）。
- 技能（Agent Skills 格式，`SKILL.md` 开头的 `name:`/`description:` frontmatter）：只从 `~/.freehand/skills/`，以及受信任目录的 `.agents/skills/` 与 `.freehand/skills/`（git root 与 cwd 各查一次，`session.skill_dirs`/`skills`）；每层只 glob `*/SKILL.md`；frontmatter `disable-model-invocation: true` 会让它只对人可用。模型只被告知名称+描述+路径，用到再自己读。
- MCP：server 不注册成模型工具，模型通过 bash 调 `freehand mcp tools NAME` / `freehand mcp call NAME TOOL '{...}'`；`freehand mcp add` 写 `~/.freehand/config.json` 的 `mcp_servers`，支持 stdio 与 `--url` HTTP。
- 开发自检（AGENTS.md）：`uv sync --extra dev`；`uv run pyflakes src tests .github/scripts`（须无输出）；`uv run pytest -q tests/test_runtime.py -k <name>`；全量：`uv run --no-sync python .github/scripts/ci.py parallel --shards 3 -- uv run --no-sync pytest -q --suite=core`。

## 依赖与外部要求

- Python >=3.10（uv 路径装 3.12）。运行时依赖：`prompt_toolkit>=3.0.43`、`rich>=13.7`、`anthropic>=1.13,<2`、`pillow>=12.3`；可选组 `dev`（pytest/pyflakes）、`copilot`（`microsoft-copilot-sdk==2.0.6`，py>=3.11）、`vertex`（`google-auth>=2,<3`）。
- 平台：macOS / Linux（WSL2 的 Linux 侧可用）；**原生 Windows 未支持**（"coming soon"）。
- 模型/凭据三种：① `openai-responses`（默认，ChatGPT 登录或 `OPENAI_API_KEY`）；② `anthropic`（`ANTHROPIC_API_KEY`，Claude 订阅不可用）；③ `openai-chat`（任意兼容端点，`--api-base` + `--api-key-env`，或 config 的 `api_base`/`api_key_env`/`auth: none` 无鉴权本地服务）；网关见 `docs/gateway.md`（Responses + Messages + Chat Completions 按模型名分流）。web/桌面在设置页里管理命名连接。
- 配置：全部在 `~/.freehand/`（或 `FREEHAND_HOME`）：`config.json`（`provider`/`model`/`reasoning_effort`/`api_base`/`api_key_env`/`auth`/`request_extra`/`mcp_servers`/`hooks`/`projects` 信任表/自动压缩开关…）、`auth.json`（0600）、`AGENTS.md`、`skills/`、`sessions/`、`workspaces/`。
- **无沙箱、无审批**：命令以你的权限跑；安全边界靠容器/虚拟机（`docs/container.md`）；受信任目录才加载 `AGENTS.md` 与项目技能；hooks（`on_session_start`/`pre_bash`/`post_bash`/`post_turn`）可拦截命令。
- 无 Docker 硬依赖；跑 Harbor 基准需自行装 `harbor` 与容器环境。

## 和 DSH 的关系

- 它解决的：不是技能优化/评估/检索/基准，而是「**harness 怎么做才不挡模型**」——对照 DSH 的「多工具 + 自动压缩 + 固定策略」，验证极简 harness（1 个 bash + 可编辑上下文）在前沿模型上的收益。
- 对 DSH 的具体用处：
  1. **外部对照/基线**：README 直接把 DeepSeek Harness 列为被比较的 harness；`docs/benchmarks.md` 的 Harbor 适配器（`freehand.integrations.harbor:FreehandAgent`，`harbor run -p tasks/<task> -a freehand.integrations.harbor:FreehandAgent -m <model> --ak reasoning_effort=high --ak api_base=http://<proxy>/v1`）可用来做同题对照。
  2. **设计参考**：`prompt.md` 全文 7 行、runtime 循环 1928 行、每轮附用量行、模型自己改写 transcript——可作为 DSH 压缩策略/上下文管理的对照实验素材。
  3. **第二个技能消费者**：它能读 Agent Skills 格式 `SKILL.md`，可把同一份 DSH 技能文本放到 Freehand 里做 A/B 验证。
- 需要什么适配：
  - **DSH 已有现成接缝**：`deepseek-harness/packages/subagent/subagent-acp`（`@deepseek-ai/dsh-subagent-acp`）能把任意 ACP agent 当 out-of-process 子 agent 用；配 `command: freehand`, `args: ["acp"]` 即可。注意 `docs/acp.md` 写明：ACP 不做交互登录（要先在终端 `freehand login`）、不使用 ACP permission 提示（所以 DSH 侧 `permission: reject|allow` 对它没约束）、项目信任仍由 Freehand 自己的记录决定。
  - **模型端点**：DSH 本机 auto-router 是 OpenAI 兼容 `http://127.0.0.1:10003/v1`，Freehand 走 `--provider openai-chat --api-base ... --model ... --api-key-env ...`（或 config `auth: none`）可接；默认 reasoning/Responses 假设需按实际模型调。
  - **技能目录不通用**：DSH `~/.dsh/skills/` 是软链集合（可能按组嵌套），Freehand 每层只 glob 一层 `*/SKILL.md`；要做 A/B 得单独建摊平目录。
  - **安全边界**：接成子 agent 等于把无审批 bash 交给它，必须配隔离 `FREEHAND_HOME` 并只在临时目录/容器里跑。

## 建议的 DSH 接入形态

- 优先级：**中低**——不作为技能进化工具、不做 host 工具插件、不做 MCP 包装（它不把 MCP 当模型工具）；定位是「外部 harness 基线 / ACP 子 agent」。
- 形态一（推荐，零改代码）：**ACP 子 agent**——在 profile 里挂第二个 `subagent-acp` provider（如 `providerName: freehand`），`command: freehand`、`args: ["acp"]`、`env` 给隔离 `FREEHAND_HOME` 与模型 key 变量，用来在同一 DSH 会话里把任务交给另一 harness 跑对照/复核。
- 形态二：**基准/参考库**——需要量化对比时按 `docs/benchmarks.md` 跑 Harbor（容器），日常只引 `prompt.md` 与 runtime 设计做参考。
- 形态三（可选）：**技能 A/B 消费者**——建摊平的 `~/.freehand/skills/` 放 DSH 技能，`freehand -p` 跑同一任务，看技能文本在另一 harness 下的表现；注意它没有 DSH 的工具/委托/记忆能力。
- 高风险项先别做：把 Freehand 当 DSH 内部默认执行器，或让它直接读 DSH 的 home/凭据。

## 配置项与验收方式

- 本机未安装（本轮只读）。建议隔离 home：`export FREEHAND_HOME=~/.dsh/tmp/freehand-home`（不碰 `~/.freehand`）。
- 安装候选（未执行）：`cd repos/skill-evolution/FreeHand && uv tool install --python 3.12 .`，或用官方 `install.sh`（走 GitHub 网络，偶发 TLS 失败要重试）。仓库保持只读。
- 最小验收：
  1. `freehand doctor`（离线环境与安全自检，不发 API 请求）；`freehand status`（看凭据）。
  2. `freehand skills`：应打印它搜寻的技能目录；在受信任目录应列出 `SKILL.md` 技能名（不信任则提示左掉）。
  3. 配好端点（如 `~/.dsh/tmp/freehand-home/config.json` 写 `provider: openai-chat` + `api_base` + `model` + `auth: none`）后跑 `freehand check`（少量真实请求确认端到端），再 `freehand -p "reply OK"` 看 stdout 最终总结。
  4. ACP 接 DSH 验收：在 DSH 里用该 acp provider 派一个只读任务（如「读 CONTEXT.md 并总结要点」），拿回最终文本；确认子进程退出、超时/取消不留孤儿进程。
  5. 若要跑仓库自测（开发态）：`uv sync --extra dev` → `uv run pyflakes src tests .github/scripts`（应无输出）→ `uv run pytest -q tests/test_runtime.py -k <name>`。
- 关键配置项：`provider`/`model`/`reasoning_effort`/`api_base`/`api_key_env`/`auth`/`request_extra`/`gateway`/`mcp_servers`/`hooks`/`projects`（信任表）/`bash_timeout_s`（默认 120s）。

## 未验证与风险

- **全部未安装未实跑**：以上基于 README/README.zh-CN、pyproject.toml、install.sh、docs/usage.md、docs/config.md、docs/acp.md、docs/security.md、docs/gateway.md、docs/benchmarks.md、AGENTS.md 与 src 源码（`cli.py`/`session.py`/`hooks.py`/`integrations/harbor.py`）。
- Alpha（0.x，CHANGELOG 24KB 变动频繁）；README 与 install.sh 对 PyPI 发布状态说法不一致，安装前先确认。
- **无沙箱无审批**：作为 ACP 子 agent 接入时，DSH 的权限控制不覆盖它执行的命令（acp.md 明说 ACP 是集成不是沙箱/审批层）；必须靠隔离 home + 容器/临时目录兜底。
- README 自述面向前沿模型，弱模型上第一方 harness 更好；本机可选模型跑 Freehand 未必复现其宣传分数。
- 基准对比（含对 DeepSeek Harness 的分数）是上游自报，本轮未复现；Harbor 跑批要容器镜像与外网。
- 原生 Windows 不支持；DSH 双机里 Windows 侧只能走 WSL2。
