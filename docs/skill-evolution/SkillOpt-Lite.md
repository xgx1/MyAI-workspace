# SkillOpt-Lite

- **定位**：SkillOpt 的「极简 vibe 版」（EvolvingLMMs-Lab，MIT，Python ≥3.10，★217）。它不是又一套训练 CLI，而是把「跑 rollout → 看失败样本 → 让 **coding agent** 改 `skill.md` → val 门禁 → 回滚/保留」的闭环写成 `.github/prompts/*.prompt.md`，由宿主 agent 自己执行。两个斜杠命令：`/skillopt-loop`（只许改 `skill.md`，六个基准示例）与 `/harnessopt-loop`（skill + agent 代码一起改，示例是 spreadsheetbench）。仓库内嵌 `skillopt/` 研究包副本（6 个 env），**没有** `skillopt_sleep`。

- **入口与用法**
  - 官方姿势：在编码 agent（VS Code Copilot Chat / Codex CLI / Claude Code / kimi-code / glm-code / deepseek-tui）里打开 `copilot_example/<env>/`，直接在聊天框输入：
    ```text
    /skillopt-loop rounds=10 batch=40 target=gpt-5.4-nano
    /harnessopt-loop rounds=2 batch=40 target=gpt-5.4-nano skill=skill_best_nano.md
    ```
  - 兜底（头跑/自己准备环境）：
    ```bash
    cp .env.example .env && $EDITOR .env
    source ./env.sh                 # 打印 mode，设好 PROJECT_ROOT / PYTHONPATH
    python data/download.py --config livemath   # 从 HF 拉分割
    bash copilot_example/livemath/run.sh --eval_limit 5 --limit 5   # 冒烟
    ```
  - `run.sh` 实际做的事：`source ../env.sh` → `cd $PROJECT_ROOT` → `python scripts/eval_only.py --config configs/<env>/default.yaml --skill ... --split train|val|test --target_model ... --out_root ...` → 调 `copilot_example/make_samples.py` 把 `results.jsonl` 摊成 `workspace/.skillopt/samples/{failed,passed}/<id>.md`。
  - **硬缺口（读源码核实）**：`git ls-tree HEAD` 里**没有 `scripts/` 目录**（只有 `skillopt/`、`copilot_example/`、`harness_example/`、`configs/`、`data/`…）。所以每个 `run.sh` 里的 `python scripts/eval_only.py`、`pyproject.toml` 的 `skillopt-train = scripts.train:main` / `skillopt-eval = scripts.eval_only:main` 现在都是断的，`make_samples.py` 则是 `copilot_example/make_samples.py` 真实存在。上游 main（4cb4eee）与 `upstream` 只多一个 `docs/older-version` 分支，没有藏着这个目录。
  - loop 的门禁规则（prompt 里写死的，同 `skillopt/evaluation/gate.py`）：`cand > best` → accept_new_best；`cand > current` → accept；`cand ≤ current` → reject 并回滚 `__before.md`；`|Δ| < 0.01` → flat。历史快照落 `workspace/.skillopt/history/`。

- **依赖与外部要求**
  - Python ≥3.10；`requirements.txt`：`openai>=1.30`、`pyyaml`、`numpy`、`openpyxl`、`azure-identity`、`azure-core`、`httpx`；dev 有 ruff/pytest；`serve` 额外装 vllm。
  - **包名冲突**：本仓 `pyproject.toml` 的 `name` 也叫 `skillopt`，版本 `0.1.0`；与上游 microsoft/SkillOpt（`skillopt` 0.2.0）不能装在同一个 venv，否则互相覆盖。
  - 认证三选一（`.env` + `env.sh` 用 `SKILLOPT_AUTH_MODE` 分派）：`azure_cli`（`az login`，默认）、`azure_key`（`AZURE_OPENAI_API_KEY`）、`openai`（`OPENAI_API_KEY` + 可选 `OPENAI_BASE_URL`，内部改写为 `AZURE_OPENAI_ENDPOINT` + `AUTH_MODE=openai_compatible`）。**任何 OpenAI 兼容端点（DeepSeek、vLLM、together）都走第三档。**
  - 数据：HF 数据集 `yshenaw/SkillOpt_Lite_Benchmarks`（`data/download.py` 用 `huggingface_hub.snapshot_download / hf_hub_download`）；SearchQA / DocVQA / ALFWorld 还要各自的原始语料（`docs/data.md`、`download.py` 会打印说明）。
  - 没有 Docker/Node 依赖；没有 API key 时无法真正评测（除了读代码/prompt）。

- **和 DSH 的关系**
  - 它输出的东西是**方法论 + prompt 模板**，不是库：`skillopt-loop.prompt.md` 已经把「how to gate / 何时回滚 / 样本怎么读 / dead-band 多少」写死了；这套流程在 DSH 里可以用一个 skill（`SKILL.md`）原样复刻，执行层换成 DSH 的 `bash`（跑 `run.sh`）+ `edit`（改 `skill.md`）+ `run_code`（读样本、算指标），不依赖 Copilot 的 `.github/prompts` 发现机制。
  - 需要适配的点：① `.github/prompts/*.prompt.md` 的 frontmatter 是 Copilot 语法（`tools: ['codebase','editFiles','runCommands']`、`${input:...}`），DSH 技能要重写成 `description/name` + 正文；② 闭环依赖的 `scripts/eval_only.py` 在上游缺失，得先补一个等价 evaluator（或改用 `skillopt/envs/<env>/` 里现成的 rollout/adapter 自己拼）；③ 评测目标模型/端点用 DSH 侧的（`OPENAI_BASE_URL` 指向自己的网关），别依赖 TRAPI/Azure 内部实例；④ `--limit`/`--seed` 这类参数在 prompt 里直接拼 shell，DSH 上要注意路径与注入。
  - 也可以只借它的 `skillopt/envs/`（6 个基准的 rollout/adapter/prompts）当 DSH 技能评测的题库——这是本仓最实用的部分。

- **建议的 DSH 接入形态**
  - **skill 包装**（推荐，成本最低）：写一个 `skillopt-lite` 技能，正文 = 改写后的 `/skillopt-loop` 流程（rounds/batch/target 语义保留），把「跑一次 eval → 生成 samples → 读 failed 样本 → 最小补丁 → val 门禁 → 回滚/保留」写成 DSH 可执行步骤；引用本仓 `copilot_example/<env>/run.sh` 与 `make_samples.py`（先修 `scripts/` 缺口）。
  - **可选 host 工具**：若要做成 `dsh-skillopt-lite`，工具面建议只暴露 `skillopt_lite_eval(env, skill, split, limit, seed)` 与 `skillopt_lite_gate(candidate, baseline)` 两个，避免把整个 shell 面暴露给模型；但上游 roadmap 里的「agent-agnostic loop runner」还没做（README Roadmap 两项都未完成），此时做工具等于自己实现调度。
  - **不建议**把 `harnessopt-loop` 直接接进 DSH：它允许改 agent 代码（`rollout.py/react_agent.py/codegen_agent.py/executor.py/adapter.py`），必须放在独立 worktree 里跑，否则会改到正在用的代码。

- **配置项与验收方式**
  - 独立 venv（避免与上游 `skillopt` 冲突）：`python3 -m venv ~/.dsh/tmp/soptlite-venv && ~/.dsh/tmp/soptlite-venv/bin/pip install -r repos/skill-evolution/SkillOpt-Lite/requirements.txt`。
  - 认证：`.env` 里 `SKILLOPT_AUTH_MODE=openai`、`OPENAI_BASE_URL=https://api.deepseek.com/v1`、`OPENAI_API_KEY=...`；`source ./env.sh` 应打印 `mode=openai` 与 endpoint。
  - 数据：`python data/download.py --config livemath` → 期望 `data/livemath_split/{train,val,test}` 落地。
  - 最小验证：`bash copilot_example/livemath/run.sh --eval_limit 5 --limit 5` → 期望打印 `Wrote: failed=N passed=M` 且 `workspace/.skillopt/samples/failed/*.md` 非空。**当前 main 会在 `python scripts/eval_only.py` 处直接报 `No such file or directory`**——所以验收前必须先补 `scripts/eval_only.py`（或改 `run.sh` 指向自写 evaluator）；`data/download.py` 是否能在本机网络下跑通也未验证（要 HF）。

- **未验证与风险**
  - 未安装、未下载数据、未跑 `run.sh`；以上命令来自 README / docs / 源码阅读。`data/download.py` 的 HF 拉取、`run.sh` 的 `--split_dir` 默认值、各 env 的 `run.sh` 参数都在本机未验证。
  - **最大风险是缺 `scripts/`**：README、README 的目录树、`docs/quickstart.md` 都写着 `scripts/eval_only.py`，但仓库里没有；这不是 sparse-checkout 漏拉（`git ls-tree HEAD` 也没有），说明公开版本漏打包了关键 runner。直接照 README 走必然卡住。
  - 包名 `skillopt` 与上游撞车；同一机器上同时调研 SkillOpt 与 Lite 时要分 venv。
  - 需要 Azure/OpenAI/HF 网络与模型账单；`harnessopt` 会改源码，DSH 上必须隔离 worktree。
  - prompt 以英文为主、面向 Copilot/Codex 语法，搬到 DSH 要重写；没有单元测试目录（无 `tests/`），行为没有回归保障。
