# hermes-agent-self-evolution

- **定位**：MIT，Python ≥3.10。Nous Research 的 Hermes Agent 技能自进化工具：用 DSPy + GEPA（或 MIPROv2）改写 `SKILL.md` 正文，LLM 评委打分 + 约束门禁 + holdout 显著性检验，产出候选技能与 diff。fork：`xgx1/hermes-agent-self-evolution`（upstream `NousResearch/hermes-agent-self-evolution`，HEAD `56bd77e`，2026-12-15）。当前**只实现了 Phase 1（SKILL.md）**；tool 描述/系统提示/代码演化在 README 表中标为 Planned（`evolution/targets/` 另有独立的 tool-description 离线演化 CLI，`evolution/code`、`routing`、`continuation`、`verification` 是研究/门禁子包）。

## 入口与用法

- 入口：`python -m evolution.skills.evolve_skill ...`，或包装脚本 `./evolve.sh <skill或路径> [迭代次数] [flags]`（自动找 `.venv/bin/python` 或 `$PYTHON`）。
- 典型命令（来自 README / `docs/models.md` / `examples/README.md`）：

```bash
# 合成评测集（默认 eval-source）
python -m evolution.skills.evolve_skill --skill github-code-review --iterations 10 \
  --eval-source synthetic --eval-model "$EVAL_MODEL" --optimizer-model "$OPTIMIZER_MODEL"
# 手写 golden 集（train/val/holdout 或 golden.jsonl）
python -m evolution.skills.evolve_skill --skill arxiv --eval-source golden \
  --dataset-path datasets/skills/arxiv --eval-model ... --optimizer-model ...
# 有唯一答案的题：精确匹配，不走评委模型
python -m evolution.skills.evolve_skill --skill x --eval-source golden --dataset-path ds/ --metric exact ...
# 数据集审计 / 离线干跑
python -m evolution.core.dataset_builder audit golden/ops-bot --skill ops-bot
./evolve.sh examples/hermes-agent-fixture/skills/testing/demo-skill --dry-run
```

- `--skill` 可以给名字，也可以直接给 `SKILL.md` 或技能目录路径（`skill_module.find_skill`）；按名字搜索顺序：`<hermes-agent>/skills`、`<hermes-agent>/optional-skills`、`$HERMES_HOME/skills`（默认 `~/.hermes/skills`）。hermes repo 路径来自 `--hermes-repo` / `HERMES_AGENT_REPO` / `~/.hermes/hermes-agent` / 同级 `../hermes-agent`。
- 一次运行做什么：建 train/val/holdout 数据集 → 把 skill 正文装成 DSPy `ChainOfThought` 的 instructions（`SkillModule`，单轮 `task_input → output`，**不调工具、不起 agent loop**）→ GEPA/MIPROv2 进化 → 约束检查 → holdout 上与 baseline 做配对置换检验（p<0.05 才算 improved）→ 写 `output/<skill>/<时间戳>/{baseline_skill.md, evolved_skill.md, skill.diff, metrics.json}`。`--apply` 只在 judge 指标且显著提升时覆盖源 `SKILL.md`（heuristic/exact 禁止 `--apply`）。
- 退出码：0 improved、1 错误、3 无可部署提升、4 样本不足、5 LM 预算耗尽。
- 门禁（`constraints.py`，README「Guardrails」）：≤15KB（基线更大时上限放宽到基线大小最多 100KB，只许缩不许涨）、最多 +20%、保留 ≥80% 基线命令/路径/代码片段、frontmatter 有 `name`+`description`、嵌套技能头/删半以上正文/改 Warning/Important/Caution/Incident/Never 行会失败；`--run-tests` 在一次性克隆的 hermes-agent 仓库里跑 `pytest tests/ -q`；`SKILL.probes.jsonl` 可选 lesion 探针门（无此文件=无门，存在但坏了 fail closed）；默认启发式指标不能 `--apply`。

## 依赖与外部要求

- Python ≥3.10（`pyproject.toml`）；依赖 `dspy[optuna]>=3.5.0,<4`、`pyyaml`、`click`、`rich`；dev 加 `pytest>=7`。
- 模型端点**显式传入**：`--api-base`（只接受 loopback/私网 http；公网必须 https 且加 `--allow-remote-endpoint`）、`--api-key-env NAME`（传环境变量名，不传 key；不给则发占位 key）、`--reflection-api-base/--reflection-api-key-env` 可把 reflection 模型放另一台。自定义端点走 chat-completions，模型名要带 provider 前缀（`openai/...`）。**`models.py` 明确不读 `OPENAI_BASE_URL`、不设全局**（与 README Quick Start 里 export `OPENAI_BASE_URL` 的示例不一致，以 `--api-base` 为准）。
- 角色：`task`(=`--eval-model` 跑技能)、`judge`(`--judge-model`，默认 eval-model，temperature 0)、`reflection`(=`--optimizer-model`，temperature 1，32k 输出)、`dataset`、`relevance`。预算：`--request-timeout`（默认 120s，上限 1800）、`--lm-retries`（默认 2）、`--max-lm-calls`、`--max-wall-seconds`。
- 不需要 GPU / Docker / 数据库。`--eval-source sessiondb` 会读 Claude Code / Copilot / Hermes 的会话历史，必须显式 `--allow-session-data`（README 提醒 secret 过滤不是匿名化）。本地 Ollama 只用于校准/探针类命令（`EVOLUTION_LOCAL_MODEL` 仅接受 `qwen4:35b` 或 `nemotron-3-super:latest`，`127.0.0.1:11434`）；主 evolve 路径不需要本地模型。

## 和 DSH 的关系

- 它解决：**SKILL.md 文本的自动优化 + 一套可核查的验收门禁**（大小/保留率/显著性检验/统计口径），可直接借鉴到 DSH 技能改写流程。
- 给 DSH 用需要的适配：
  1. **技能定位无需改**：`--skill ~/.dsh/skills/<name>`（软链）或 `dsh-extensions/skills/.../SKILL.md` 路径可直接传；不依赖 hermes repo。但 `--run-tests` 是 hermes 的 pytest 套件，对 DSH 技能不适用——只能不用它，或另外实现 DSH 侧的检查门。
  2. **执行器不是 DSH agent**：`SkillModule` 只把技能正文当单轮 LLM 指令，不执行工具/脚本/文件操作。所以只能评估「单轮问答里指令文本对回答的影响」，对依赖工具执行（run_command、读文件）的 DSH 技能评估不了；golden 样例必须是单轮可答的题。
  3. **端点对接**：DSH 本机有 OpenAI 兼容入口（AGENTS.md 记的 auto-router `http://127.0.0.1:10003/v1`），属 loopback，可作 `--api-base`；是否需要 key、是否接受 DSPy 的请求形状未验证（用 `--api-key-env` 引环境变量）。
  4. **落盘安全**：DSH 运行时技能是软链到 `dsh-extensions/skills/`，不要对软链目标用 `--apply`；收 `evolved_skill.md` + `skill.diff` 人工审阅后再按仓库流程提交。

## 建议的 DSH 接入形态

- **首期（最省事）**：skill 包装 —— 在 DSH 里加一个 SOP 技能（如 `skill-self-evolution`），说明如何装独立 venv、给目标 SKILL.md 写 golden 集（`task_input` + `expected_behavior` 或 `exact:`/`json:` 标签）、跑 `evolve_skill`、读 `metrics.json`/`skill.diff`。不改宿主、不引入常驻依赖。
- **二期**：host 工具插件 `dsh-skill-evolve`（TS 插件壳 + 专用 Python venv 子进程），暴露：
  - `skill_evolve_dry_run(skill, hermes_repo?)` → 跑 `--dry-run`，返回前置校验结果；
  - `skill_evolve_run(skill, dataset_path, eval_model, optimizer_model, iterations=10, metric="judge", eval_source="golden", eval_source_sessiondb=false, output_dir?, max_lm_calls?, max_wall_seconds?, api_base?)` → 包装 `python -m evolution.skills.evolve_skill`；固定**不传 `--apply`**，只把候选写入 `output_dir`；端点默认取本机 auto-router，由参数覆盖；
  - `skill_evolve_report(run_dir)` → 读 `metrics.json` 摘要 + `skill.diff`。
- 备选：同一个 CLI 包成 Python MCP server（若不想写 TS host 插件）。
- **不要**把它当「改完自动覆盖技能」流水线：judge 分数不是 ground truth（README 自述），且 DSH 技能很多依赖工具，单轮评估覆盖不到。

## 配置项与验收方式

- 最小验证（不调模型，仅本地）：在独立目录建 venv（如 `/tmp` 或 `~/.dsh/tmp/`，**别在仓库里建**），`pip install -e ".[dev]"`；仓库根跑 `./evolve.sh examples/hermes-agent-fixture/skills/testing/demo-skill --dry-run`（期望打印 `DRY RUN` 且 exit 0）；`python -m pytest -q`（CI 做法：单测不调 LLM，`HOME` 隔离）。
- 最小真实推理：examples/README 给的是 Ollama `qwen4:35b`；**本机无 ollama / 本地模型**，要改用 `--api-base http://127.0.0.1:10003/v1 --eval-model openai/<模型> --optimizer-model openai/<模型> --eval-source golden --dataset-path examples/golden-datasets/demo-skill --metric heuristic`，看 `output/demo-skill/<ts>/metrics.json` 与 `skill.diff`（heuristic 必然不能 `--apply`，退出码 3 也正常）。
- 必配护栏：`--max-lm-calls` / `--max-wall-seconds` 防跑飞；key 只经 `--api-key-env`。

## 未验证与风险

- **本调研未安装、未实跑**：上述 dry-run / pytest / 真实推理均未执行（按任务约束不安装）。依赖 `dspy[optuna]` 能否在本机 Python 3.14 上装上未验证，建议专用 venv 用 3.12。
- README Quick Start 用 `OPENAI_BASE_URL`/`OPENAI_API_KEY`，但 `evolution/core/models.py` 与 `docs/models.md` 说显式 `--api-base`、不读该变量；以源码为准，README 示例可能过期。
- auto-router `:10003` 是否兼容 DSPy 的 `openai/...` chat-completions 调用未验证；远端端点必须 https + `--allow-remote-endpoint`。
- 单轮无工具的 `SkillModule` 评估与真实 DSH agent 表现差距大；演进后的文本可能对 judge 过拟合（README 提到关键词指标可被 gaming，故 heuristic 禁 apply）。
- 仓库为部分克隆，本次只读未改；子目录已完整签出，后续若需更新注意网络偶发 TLS 错误。
