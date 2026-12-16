# SkillLearnBench

- 定位：测量「持续学习方法自动生成 agent 技能」的基准——20 个真实任务 / 15 个子域 / 100 个实例，四种基线（one-shot、self-feedback、teacher-feedback、skill-creator）在同一批任务上比赛谁生成的技能更能让 agent 把活干成。许可证 MIT（LICENSE 首行 `MIT License, Copyright (c) 2026 cxcscmu`），主语言 Python。上游 `cxcscmu/SkillLearnBench`，COLM 2026 论文（arXiv 2604.20087），fork 落在 `repos/skill-evolution/SkillLearnBench`（commit `726e1f7`，partial clone，顶层只有 README/LICENSE/两个入口脚本，代码要 sparse-checkout）。

## 入口与用法

两阶段命令行，都不是库：

- Phase 1（生成技能）`generate_skills.py`：默认 skills-only 模式，跑 agent 让它先写 `environment/skills/<name>/SKILL.md` 再解题，按 `baselines/<id>/method.toml` 的 `skills_only_mode` 提前中断或跳过 verifier。
- Phase 2（评测）`evaluate_skills.py`：对每个 task 建 Docker 镜像 → 起容器 → 把技能拷进容器的 agent 技能目录 → 跑 agent → 跑 verifier（`tests/test.sh`，pytest，结果写 `/logs/verifier/reward.txt` 0/1）→ 可选算 LLM-as-judge 指标。

实际命令（来自 README，均需先 `cp .env.example .env`）：

```bash
python generate_skills.py --tasks court-form-filling --methods b1-one-shot --models claude-sonnet-4-6
python generate_skills.py --tasks court-form-filling --dry-run        # 先干跑
python evaluate_skills.py court-form-filling github-repo-analytics --dry-run
python evaluate_skills.py court-form-filling -a claude-code -m claude-sonnet-4-6 --max-workers 1
python evaluate_skills.py --skill-path skills/b1-one-shot-claude-sonnet-4-6 skills/human_authored none
```

关键参数：`--skill-path`（多值，`none` = 无技能基线；默认 `output/skill_generation_results/human_authored`）、`--agent`（默认 `claude-code`）、`--model`（默认 `claude-sonnet-4-6`）、`--repeats`、`--max-steps`（默认 100 步）、`--max-workers`（≤50）、`--judge-model`（默认 `gpt-5-mini`）、`--skip-metrics` / `--metrics-only`、`--job-config`（JSON 重跑清单）、`--dry-run`。结果落 `output/evaluation_reports/<config>/<task>/report.csv`。

技能与任务的数据形状：

- 技能：`skills/<config>/<task>/<skill-name>/SKILL.md`，YAML frontmatter 至少 `name` / `description`（human_authored 里还有 `license`）。
- 任务：`tasks/<task>/<task>-N/{instruction.md, task.toml, environment/Dockerfile, tests/test.sh, tests/test_outputs.py, solution/solve.sh}`；`task.toml` 声明 verifier/agent 超时、CPU/内存/是否联网，`[environment].required_env` 指定要透传进容器的环境变量。
- 技能进容器的通道写死在各 task 的 Dockerfile：`COPY skills /root/.claude/skills`，另外还有 `/root/.codex/skills`、`/root/.gemini/skills`、`/root/.agents/skills` 等通用位置（`agents/__init__.py` 的 `skill_dir` 可覆盖）。

## 依赖与外部要求

- Python：脚本级项目，没有 pyproject/setup.py。`tomllib` 优先、`tomli` 兜底（README 注明 tomli 只在 <3.11 需要），即 3.11+ 最省事；本机 3.14.10。
- pip 依赖：`anthropic openai rich tomli json-repair dataclaw`（`dataclaw` 是轨迹格式转换 CLI，评测轨迹指标的硬依赖，缺了 `convert_claude_log_to_dataclaw.py` 直接报错）。
- Docker：硬要求（`generate_skills.py` 里 `_require_docker()` 直接退出码 2）；本机 docker 29.10.1 在。每个 task 一份镜像，容器里还要装 Node 20 + 对应 agent CLI（`npm install -g @anthropic-ai/claude-code` 等，走 NodeSource）。
- 模型端点：三个 provider 的地址在代码里写死（`_PROVIDER_PING` 里是 `api.anthropic.com` / `api.openai.com` / `generativelanguage.googleapis.com`），**没有任何 `*_BASE_URL` 支持**；`core/eval_runner.py` 起容器时只透传 `agent["env"]` 与 `task.toml` 的 `required_env`。想把请求改道到自建代理/中转，必须改 `agents/__init__.py` 或那两处透传逻辑。
- Key：`ANTHROPIC_API_KEY`（解题 agent，`evaluate_skills.py` 启动前会 ping `anthropic.com/v1/models` 做 fail-fast）、`OPENAI_API_KEY`（judge，未加 `--skip-metrics` 时必需）、`GEMINI_API_KEY`（可选，跑 gemini 模型时）、`GH_TOKEN`（`github-repo-analytics` 任务要）。`generate_skills.py` 只认 `claude-*` / `gemini-*` 前缀的模型名，其它一律「Cannot determine provider」。

## 和 DSH 的关系

它解决的是 DSH 现在完全没有的那一环：**「这个技能写得好不好」和「装上它任务成功率到底涨没涨」的量化和对照**。对 DSH 有两个可用的面，价值不同：

1. 任务成功率面（强相关）：`tasks/` + `tests/` 是一套自带 verifier 的 100 实例评测集，可以把 DSH 当被评测 agent 塞进去，得到「DSH + 某技能目录」vs「DSH 裸跑」的 pass rate 差。
2. 技能质量面（可直接复用）：`evaluation/skill/metrics/` 三个脚本 `compute_coverage.py`（功能覆盖）、`compute_executability.py`（可执行性）、`compute_safety.py`（安全性），加上 `evaluation/trajectory/` 的 oracle 轨迹对比（执行顺序、关键点召回、完整性、技能调用率），是一套现成的「技能体检」。它们只依赖 `OPENAI_API_KEY` + `AsyncOpenAI`，抽出来当一个 DSH 工具插件不算难。

要接上需要改的东西（都不大，但都在容器里）：

- 在 `agents/__init__.py` 的 `AGENTS` 里加一个 `dsh` 条目：`env: [DEEPSEEK_API_KEY]`、`install` 换成装 dsh（或挂载现成检出）、`run` 用 `dsh --profile headless --json "$(cat {instruction_file})"`（headless bundle 已验证存在：`packages/bundle/headless`，支持 `--json` 事件流、`--permission-mode`、`--add-dir`）。
- 在 task 的 Dockerfile 里补 DSH 的技能注入位置：`/root/.dsh/skills` 或项目级 `<workdir>/.dsh/skills`，并把 `DSH_HOME` 指过去；否则技能根本进不了 DSH 的发现路径。
- 答案落点照旧（verifier 读容器内固定路径，如 `/root/sc100-filled.pdf`），所以要在 headless 里给 `--add-dir` 和写权限，不能让它掉进只读沙箱。
- 若要 judge 换成 DeepSeek，得给 `AsyncOpenAI(base_url=...)`，否则只能继续用 OpenAI key。

## 建议的 DSH 接入形态

**第一轮结论：仅参考 / 基准库，不做 host 工具插件，优先级 P2。**

- 不做 `dsh-skilllearnbench` 插件：它的价值在「跑一次得到一组 pass rate」，不是会话内高频调用；做成插件只会把 Docker 与外部付费 key 的负担塞进每次会话启动。
- 建议的第一步是**一次性离线基准**：手工加一个 `dsh` agent 条目 + Dockerfile COPY 行，挑 2-3 个便宜 task（`court-form-filling`、`organize-messy-files`、`weighted-gdp-calculation`）跑 `--skill-path` 三档（`none` / 我们的技能 / `human_authored`），拿到「DSH 技能是否真的涨分」的第一个数字。
- 第二步（若数字有用）才做轻量插件 `dsh-skill-qa`，暴露 `skill_quality_eval` 一个工具：`{ skill_paths: string[], tasks?: string[], judge_model?: string, mode: "coverage"|"executability"|"safety"|"all" }` → 返回每技能的分数与扣分理由。这层不碰 Docker，只跑 judge。
- 它和写侧工具（SkillOpt / SkillLens / ingot）是**配套关系**：写侧产出候选技能，这里给出「有没有用」的外部读数。

## 配置项与验收方式

最小验证（不接 DSH，只验证仓库能跑）：

```bash
cd repos/skill-evolution/SkillLearnBench
pip install anthropic openai rich tomli dataclaw json-repair
cp .env.example .env   # 填 ANTHROPIC_API_KEY / OPENAI_API_KEY / GH_TOKEN
git sparse-checkout add tasks/court-form-filling   # partial clone，tasks/ 默认没取
python evaluate_skills.py court-form-filling --dry-run          # 只打印计划，不建镜像
python evaluate_skills.py court-form-filling -a claude-code -m claude-sonnet-4-6 --max-workers 1 --repeats 1
ls output/evaluation_reports/human_authored/court-form-filling/   # 期望有 report.csv
```

验收判据：`report.csv` 有 pass rate 行；任一 trial 目录的 `verifier/reward.txt` 为 0/1；`docker ps -a` 无残留容器。

接 DSH 后的验收：同一 task，`--agent dsh`（新加的条目）跑出来的 `reward.txt` 与 `claude-code` 同一技能配置下同量级；差太多说明 headless 的提示词/沙箱/技能注入没对齐，先别信分数。

## 未验证与风险

- **本轮零实跑**：没有 anthropic/openai key，没有起过容器，也没装 `dataclaw`。上面所有结论来自读 `README.md`、`evaluate_skills.py`、`generate_skills.py`、`core/*.py`、`agents/__init__.py`、`methods.toml`、`tasks/court-form-filling/*`。
- 上游漂移：`CONTRIBUTING.md` 与 `--job-config` 引用的 `tools/check_runs.py`、`tools/clean_runs.py` 在 HEAD 树里**不存在**（`git ls-tree HEAD tools/` 为空），重跑流程得自己写清单。
- 路径坏链：`evaluation/trajectory/RUN_GUIDE.md` 与 `run_trajectory_eval.py` 的 docstring 都写着从 `evaluation/metrics-computation/` 运行，而 HEAD 下只有 `evaluation/skill` 和 `evaluation/trajectory`，实际要按 `python evaluation/trajectory/run_trajectory_eval.py --task-id ... --config ...` 跑。
- 成本：20 task × 4 method × 6 model 是设计上的全量矩阵，官方也标了「very time-consuming」；单次 trial 的 agent 上限 100 步。接 DSH 时务必用 `--tasks` 收窄。
- 端点写死（见上）：这既是接自建模型网关的障碍，也是安全边界——它不会偷偷把 key 发到别处。
- 技能注入靠 Dockerfile 的 `COPY skills ...`，而 DSH 的 `~/.dsh/skills` 是软链目录；在容器里软链会断，必须 `cp -L` 或 `docker cp` 实体文件。