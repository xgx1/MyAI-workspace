# EnvOpt

- **定位**：微软 AgentOpt 系列，为**训练策略模型**闭环构建训练环境（分析 dev 轨迹→行为地图→规划目标环境→编码 agent 构建/评审/探针→RL 训练→dev 评估下一轮）。面向 Qwen3-4B/8B 在 τ²-Bench / BFCL-v4 / AppWorld 上的后训练，**不是技能优化/评估/检索工具**。MIT 许可，Python 3.10+（控制容器用 python 3.11）。本仓是 `xgx1/EnvOpt` fork（HEAD `e9d3d0b`，2026-12-02），上游 `microsoft/EnvOpt`。

## 入口与用法

- 无 `pyproject.toml` / `requirements.txt`（只有 `lab/benchmarks/tau2/requirements-user.txt`）；脚本按仓库根执行或放入 run 目录执行。顶层兼容入口：`cli.py → generation.cli.main`、`workspace.py → control.workspace.main`、`labclient.py → evolution.labclient`。
- 三层命令：
  - **generation（造环境任务/轨迹）**：`generation/cli.py`，子命令 `produce / scenes / config / pack`。源码树里可先离线看 seed 世界：
    ```bash
    python generation/cli.py scenes --world telecom_support
    python generation/cli.py config --config configs/default.yaml
    ```
    真正 `produce` 必须在 run-local 副本里跑（`generation/paths.py` 的 `run_root()` 强制检查 `run.json` + `code/generation`）：
    ```bash
    python workspace.py new --note "what this is for"          # -> runs/<id>（内部用 control/workspace.py）
    python workspace.py round <id> -- python code/cli.py produce \
      --world telecom_support --order "interactive+many_faults=20" --config config/default.yaml
    ```
    输出 `tasks.jsonl / sft.jsonl / pool.jsonl / journal.jsonl`（`generation/cli.py`）。
  - **control + lab（演化循环/训练/评测）**（README Quick Start）：
    ```bash
    export ENVOPT_API_URL=https://your-endpoint/v1 ENVOPT_API_KEY=...
    export ENVOPT_MODEL_DIR=/path/to/Qwen3-4B ENVOPT_REFERENCE_CHECKPOINT=/path/to/Qwen3-4B_torch_dist
    export ENVOPT_WORK_ROOT=/path/to/scratch ENVOPT_CONDA_ENVS_DIR=/path/to/conda/envs
    python -m lab.runtime.api_proxy &                       # 本地转发 127.0.0.1:8812，API key 不进容器
    python -m lab.baseline --benchmarks tau2 --splits dev --out runs/baseline-tau2
    python -m control.evolve --benchmark tau2 --baseline runs/baseline-tau2/dev/tau2 \
      --method envopt --iterations 10
    # 续跑/联合训练：
    python -m control.evolve --resume --run runs/<run-id>
    python -m control.evolve --targets targets.yaml --iterations 10
    ```
    `control/loop.py` 当前参数还有 `--model-profile {qwen3_4b_instruct,qwen3_8b_thinking,qwen3_8b_nothinking}`、`--seed-bank --corpus --budget(默认96) --note`；`control/workspace.py` 管理 run 目录与轮次（`new/list/show/run/round/evolve`）。
- 流水线模块（README）：`evolution/trajectory_analysis.py`（行为地图）、`control/planner.py`（环境计划）、`control/world_agent.py` + `control/distribution.py`（构建/评审/探针）、`lab/rl/`（RL 训练）、`lab/evaluation.py` + `lab/benchmarks/`（评测）。
- 评测器在启动时用 `lab/models.py::profile()` 选定 Qwen3-4B-Instruct-2507（默认）或 Qwen3-8B，从 `ENVOPT_MODEL_DIR` / `ENVOPT_MODELS_ROOT` 找模型。

## 依赖与外部要求

- README 明示：**一台带 NVIDIA GPU 的 Linux 机器**、Docker、`codex` CLI、为 vLLM 和 slime/Megatron、各基准准备的 Python 环境、一个 OpenAI 兼容 API 端点。
- 源码证据：
  - `control/agent.py` 固定镜像 `envopt-evolver:codex-0.167.0-alpha.3.2-r1`，在 Docker 内跑 `codex exec --json`；`control/sandbox.py` 检查/构建 `docker build -t envopt-evolver:py311 control`；`control/Dockerfile.codex` 基于 `node:22` 安装 `@openai/codex@0.167.0-alpha.3.2` 并建 `evolver` 用户；`control/world_agent.py` 用 `docker run --network=host --read-only` 起容器。
  - `lab/runtime/gpu.py` 调 `nvidia-smi`；`lab/rl/runner.py` 检查 `import slime, sglang, megatron, ray, torch, jsonschema; assert torch.cuda.is_available()`，并读 `ENVOPT_SLIME_ENV/ENVOPT_SLIME_SOURCE/ENVOPT_MEGATRON_SOURCE`；`lab/rl/config.yaml` 默认 `gpus_per_node: 4`、`tensor_model_parallel_size: 4`、`rollout_gpus_per_engine: 1`、`max_tokens_per_gpu: 32768`。
  - 模型权重：`lab/models.py` 默认 `models/Qwen3-4B-Instruct-2507`（或 `ENVOPT_MODEL_DIR`），另需 Megatron `torch_dist` 的 reference checkpoint（`ENVOPT_REFERENCE_CHECKPOINT` / `ENVOPT_WORK_ROOT/reference/torch_dist`）。
  - `lab/service.py` 还会检查 `docker_images` 是否存在；`lab/benchmarks/{tau2,bfcl,appworld}` 默认从 `../../benchmark-sources/<name>` 读基准源（可用 `TAU2_UPSTREAM_ROOT / BFCL_HOME / APPWORLD_HOME`）。
- 仅跑 `generation/` 的门槛低得多：纯标准库 + `jsonschema`（`generation/world.py`、`generation/environment.py` import；`config.py` 读 YAML 时 import `yaml`）；`control/Dockerfile` 装 `PyYAML==6.0.2 jsonschema==4.23.0`。生成时模型客户端 `generation/llm.py` 只说 OpenAI Chat 协议，默认 base URL `http://127.0.0.1:8812/v1`（即 `lab.runtime.api_proxy`），或 `ENVOPT_BASE_URL` / 配置 `base_url`；`generation/llm.py` 可实现 student / user simulator / task proposer，评分可选 `judge_model`。

## 和 DSH 的关系

- 它解决的是「**为待 RL 训练的 policy 自动造带工具的训练环境与任务**」：行为地图→规划→用 Codex agent 写/审/测环境→slime+Megatron 在线 RL→评测。与 DSH 的技能演化/评估/检索都不直接对应。
- 对 DSH 可借鉴的部分：
  1. `generation/scene.py` / `generation/world.py` / `seed/` / `examples/` 的「SQLite 世界 + 工具 + Scene 场景 + 程序化/语义 rubric 评分」设计，可作为 DSH 构造可验证评测环境/沙箱任务的参考。
  2. 失败轨迹驱动环境生成的闭环思路（`evolution/trajectory_analysis.py`）可参考到 DSH 的评估/回归任务生成。
- 无法直接给 DSH 用的原因：整条链要 GPU 与 Docker/codex 训练栈；student 是 OpenAI 兼容的 policy 端点（`--student-base-url`），不是 DSH agent；`control` 的构建 agent 固定为容器里的特定版本 codex；输出目标是 RL checkpoint，不是技能文件。

## 建议的 DSH 接入形态

- **仅参考/基准库，不接入**（推荐）。不写 host 插件、不做 MCP、不做 skill 包装。
- 若后续要做 DSH 的环境化评测，可另立小项目借鉴其 Scene/rubric 设计，而不是直接部署 EnvOpt；最多保留只读 CLI 探查：`python generation/cli.py scenes --world <name>` 查看 seed 环境定义。
- **优先级：P3（仅参考）**。

## 配置项与验收方式

- 配置项（README「Configuration」+ 源码）：
  - `ENVOPT_API_URL`、`ENVOPT_API_KEY`（上游 OpenAI 兼容端点）；`ENVOPT_PROXY_PORT`（默认 8812，`lab/runtime/api_proxy.py` 读取）；`ENVOPT_BASE_URL`（generation 直连时覆盖，`generation/llm.py`）。
  - `ENVOPT_MODEL_DIR`、`ENVOPT_REFERENCE_CHECKPOINT`、`ENVOPT_WORK_ROOT`、`ENVOPT_RUNS_ROOT`（默认 `runs/`）、`ENVOPT_CONDA_ENVS_DIR`、`ENVOPT_SLIME_ENV`、`ENVOPT_SLIME_SOURCE`、`ENVOPT_MEGATRON_SOURCE`、`ENVOPT_MODELS_ROOT`。
  - 配置文件：`configs/default.yaml`（generation 模型/并发/k/budget 等）、`configs/tau2.yaml`、`lab/config.yaml`（lab 服务端口 8977、judge/evolver 模型与预算）、`lab/rl/config.yaml`（slime/Megatron 训练参数与 GPU 数）、`lab/serving/*.yaml`（Qwen3 各档 serving）、`lab/benchmarks/*/config.yaml`。
- 最小验收（无 GPU 也能做的部分，计划未实跑）：
  1. 拷贝到临时目录建 venv，`pip install PyYAML==6.0.2 jsonschema==4.23.0`。
  2. 在仓库根运行 `python generation/cli.py scenes --world telecom_support`：应打印 world 的 tools 数、user-held 数、seed table，并列出 `interactive`/`solo` 基线和 seed bank 场景；这一步不访问模型（源码路径只做 World.load + load_bank）。
  3. `python workspace.py --help` / `python -m control.evolve --help` 应输出子命令/参数（若缺 `lab` 依赖可能导入失败，未验证）。
  4. 完整闭环（`lab.baseline` → `control.evolve` → RL）需要 NVIDIA GPU、Docker 镜像、codex 镜像、Qwen3 权重、slime/Megatron 环境与基准源，本机不具备，不建议作为验收项。

## 未验证与风险

- 本轮**只读源码与 README，未安装、未运行任何命令**（包括 `scenes`）；上述验收步骤是依据代码路径推断的。
- 硬件/成本门槛极高：GPU 训练、4 GPU/节点的 RL 配置、Docker + 固定 alpha 版 codex 镜像、vLLM/slime/Megatron/sglang/ray 多套环境、大模型权重；无 GPU 时只剩 `generation/` 的造任务部分。
- `generate produce` 不能在源码树直接跑：`generation/paths.py` 要求 run-local 目录且输出必须落在 `out/ rounds/ artifacts/ logs/ notes/`，否则直接报错；`config.py` 对未知配置键直接抛 `KeyError`。
- 仓库无测试目录、无打包元数据；README 里 Quick Start 与当前 `control/loop.py` 的参数略有演进（多了 `--model-profile`、`--targets` 等），以源码为准。
- 子模块为部分克隆，本次 sparse-checkout 了 `control/ evolution/ generation/ lab/ configs/ examples/ seed/`；图片等二进制资源未全拉。
