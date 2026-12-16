# skillsbench

- **定位**：Apache 2.0，Python ≥3.12（uv 管理）。BenchFlow 团队的「agent 是否会用技能」基准：**87 个默认可跑任务**（`tasks/`）+ **14 个凭据依赖/不兼容任务**（`tasks-extra/`）。每个任务是原生 BenchFlow `task.md` 包：`task.md`（YAML frontmatter 元数据 + 人类写的题面）、`environment/Dockerfile` + `environment/skills/`（领域技能）、`oracle/solve.sh`（参考解，靠计算得出）、`verifier/test.sh` + `test_outputs.py`（产出 `reward.txt` 0/1）。**本仓不含执行引擎**——runner 是外部 BenchFlow CLI（`bench`，来自 `benchflow[sandbox-daytona]>=0.6.3,<0.7`）；本仓另有 AgentBeats 集成包 `skillsbench_agentbeats/`（A2A green agent / worker / purple agent-under-test）、实验配置与指标看板。fork：`xgx1/skillsbench`（upstream `benchflow-ai/skillsbench`，HEAD `c4fd665`，2026-12-09）。

## 入口与用法

- 安装（README / AGENTS.md）：`uv tool install benchflow`，仓库工具 `uv sync --locked`（会在仓库里建 `.venv`，只读检查时应在副本/scratch 做）；`bench` 命令来自外部 benchflow 包。
- 校验任务：`bench tasks check tasks/<task-id>`；CI 另有 `python3 .github/scripts/validate_tasks.py tasks tasks-extra`（需 PyYAML）与 `lint_skill_frontmatter.py`。
- 评估（README Quick Start）：

```bash
export MODAL_TOKEN_ID=... MODAL_TOKEN_SECRET=...     # Modal 是默认云沙箱；本地改 --sandbox docker
bench eval run --tasks-dir tasks/offer-letter-generator --agent oracle --sandbox modal
bench eval run --tasks-dir tasks/<id> --agent claude-agent-acp --model <model> \
  --skill-mode with-skill --skills-dir tasks/<id>/environment/skills/
bench eval run --tasks-dir tasks/<id> --agent claude-agent-acp --model <model> --skill-mode no-skill
bench skills list
bench skills eval <skill-dir>
```

- 批量实验：`experiments/scripts/run_benchflow_integration.py --mode oracle|gemini --backend daytona --env-file ... --concurrency 8`；YAML 配置在 `experiments/configs/`（含 claude-code / codex / gemini-cli / terminus 等 harness）；结果落 `jobs/<job>/<task>__<trial>/{result.json, agent/trajectory.json, verifier/reward.txt, ctrf.json}`。
- AgentBeats 链路：`python -m skillsbench_agentbeats.server --port 9009`（green A2A）、`python -m skillsbench_agentbeats.worker --port 9010`（本地 worker）、`python -m skillsbench_agentbeats.agent_under_test`（紫色被测 agent；`SUPPORTED_HARNESSES` 固定为 openhands/opencode/claude-code/codex/gemini-cli/terminus/pi，可用 `SKILLSBENCH_AGENT_HARNESS/MODEL/API_KEY/BASE_URL/COMMAND` 覆盖命令模板）。
- 当前稀疏检出：`.git/info/sparse-checkout` 是 `!/*/` + 只保留 `/.agents /docs /experiments /integrations /skillsbench_agentbeats /tests`，**`tasks/` 不在工作区**。取单个任务文件用 `git -C repos/skill-evolution/skillsbench show HEAD:tasks/<id>/task.md`（偶发 TLS 失败重试 1-2 次）；物化全部要 `git sparse-checkout add tasks`。

## 依赖与外部要求

- Python ≥3.12（`.python-version` 为 3.12；pyproject `requires-python >=3.12`）；主依赖 `a2a-sdk[http-server]==0.3.20`、`benchflow[sandbox-daytona]>=0.6.3,<0.7`、`fastapi`、`httpx`、`pyyaml`、`uvicorn`；dev 组有 `duckdb`、`mypy`、`pytest-asyncio`、`ruff`、`skills-ref`（git 依赖）。
- 外部要求：**沙箱**——默认 Modal（凭据 `MODAL_TOKEN_ID/SECRET`）或本地 Docker（每任务有 `environment/Dockerfile`，`--sandbox docker`）；**模型 API key**——按 harness 设 `ANTHROPIC_API_KEY` / `OPENAI_API_KEY` / `GEMINI_API_KEY` 等；部分任务 `sandbox.network_mode: public` 需要外网；`tasks-extra/` 任务额外要凭据（默认被排除，`--no-default-excludes` 才带上）。
- 本机现状：docker 可用（`docker info` OK）、`uv` 有、`python3` 是 3.14（uv 可拉 3.12）、无 `bench`/benchflow、无 Modal 凭据、无 ollama。

## 和 DSH 的关系

- 它解决：**端到端评估 agent 使用技能的效果与行为**（with-skill vs no-skill 对比），任务自带 Docker 环境和 verifier 判分，目前面向 claude-code / codex / gemini-cli / openhands / opencode / terminus / pi 等 harness，**没有 DSH 适配**。
- DSH 已有 ACP server：`dsh --profile acp`（`@deepseek-ai/dsh-acp`，apps/cli README：automation-only ACP JSON-RPC stdio），而 BenchFlow 的自定义 agent 可以用 ACP 注册（`skillsbench_agentbeats/acp_bridge.py` 里调用 `benchflow.agents.registry.register_agent(name, install_cmd, launch_cmd, protocol="acp", ...)`）。所以接 DSH 的路径是：写一个 BenchFlow agent 注册包装（启动 `dsh --profile acp` + 在任务容器里装 dsh CLI + 注入 DSH home/模型配置），再跑 `bench eval run --agent <dsh> --skill-mode with-skill --skills-dir ...`。
- 给 DSH 用需要额外适配的点：① DSH 的 ACP profile 在全新容器里首次初始化 profile、模型 provider/凭据怎么注入（`DSH_HOME`/credentials/环境变量）未验证；② 任务的技能目录是 `tasks/<id>/environment/skills/`，BenchFlow 会按各 harness 的约定装技能（claude-code→`~/.claude/skills` 等），DSH 默认读 `~/.dsh/skills` 或项目根 `.dsh/skills/`，需要自定义映射（复制/软链到项目 `.dsh/skills`，或设 DSH_HOME）；③ DSH 技能 frontmatter 与 agentskills 规格（name/description）是否 100% 兼容未验证；④ 若走 AgentBeats，DSH 只有 ACP stdio 没有 A2A HTTP 服务，需 A2A 包装。

## 建议的 DSH 接入形态

- **首期：仅参考或基准库 + skill 包装**（高性价比，不写插件）：把本仓当「技能评测任务语料 + verifier 参考」。加一个 `skillsbench` 技能文档，教 agent/人如何：校验任务、用 `--sandbox docker --agent oracle` 先证题可解、读 `jobs/` 结果；或只挑 `tasks/<id>/environment/skills/` 和 verifier 来测 DSH 技能装载。
- **二期（若要出 DSH 分数）**：写一个**薄 BenchFlow agent adapter**（不是 host 工具插件）：包含 `register_agent(name="dsh-acp", launch_cmd=..., protocol="acp")` 的 Python 包装 + 容器内 dsh 安装/配置脚本，参照 `skillsbench_agentbeats/acp_bridge.py` 与 `agent_under_test.py` 的模式；属于 benchflow 侧扩展，要固定 benchflow 版本（0.6.x 钉死）。
- **不推荐**：MCP 或 host 工具插件——bench 是长时批处理任务（Docker 构建/运行/评测），不适合挂进 DSH 工具调用循环。
- 优先级：低于「技能优化」类工具；先当评测参考，真要量化 DSH 技能机制时再做 adapter。

## 配置项与验收方式

- 当前只读可做的验证：`git -C repos/skill-evolution/skillsbench show HEAD:tasks/3d-scan-calc/task.md` 与 `oracle/solve.sh`、`verifier/test.sh` 能读出完整任务包；`git ls-tree --name-only HEAD tasks/ | wc -l` = 87、`tasks-extra/` = 14；`python3 .github/scripts/validate_tasks.py tasks tasks-extra`（需先物化 tasks 并装 PyYAML）。
- 装好后最小验证（在 `/tmp` 副本里做，不动仓库）：`uv sync --locked` → `uv run pytest tests/agentbeats`（mock adapter，无网络）；`uv tool install "benchflow>=0.6.2,<0.7"` → `bench tasks check experiments/sanity-tasks/hello-world` 或某个 task → `bench eval run --tasks-dir tasks/<id> --agent oracle --sandbox docker`，期望 oracle 任务 `verifier/reward.txt` = 1.0。
- 配置项：`--sandbox docker|modal|daytona`、`--agent`、`--model`、`--skill-mode with-skill|no-skill`、`--skills-dir`、`--jobs-dir`；`.envrc`/`--env-file` 放各家 API key；AgentBeats 侧 `SKILLSBENCH_WORKER_URL`、`SKILLSBENCH_AGENT_HARNESS/MODEL/API_KEY/BASE_URL` 等。

## 未验证与风险

- **未实跑**：没有安装 benchflow、没有在副本里 `uv sync`、没有跑任何 Docker 任务；上述验收命令均为读文档/脚本推断。
- BenchFlow 是否支持直接用任意 `launch_cmd` 的 ACP agent 注册，只从 `acp_bridge.py` 的 `register_agent(...)` 调用形状看到，未读 benchflow 包源码确认；其 A2A 相关分支 README 自述「尚未作为公开 pinned 版本发布」。
- 仓库钉死 `a2a-sdk==0.3.20`、`benchflow>=0.6.3,<0.7`、`skills-ref` git rev，时间久了依赖漂移风险；有些任务需公网/外部 API。
- 当前工作区 `tasks/` 被 sparse 排除，直接 `ls tasks` 看不到；`git show` 取 blob 遇 TLS 错误要重试（本次已遇到并在重试后成功）。
- AgentBeats 部分大量 Docker/Amber/A2A 编排与 GHCR 镜像前置检查，本机没有跑通条件；对 DSH 适配价值有限，别先投入。
