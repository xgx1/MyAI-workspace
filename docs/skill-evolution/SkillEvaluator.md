# SkillEvaluator

- 定位：NVIDIA 的技能/插件评估框架（fork 自 NVIDIA/SkillEvaluator，commit `eedaa7f`，2026-12-15），Apache-2.0，Python（`requires-python >=3.12,<3.15`，当前版本 1.5.0）。三层评估：Tier 1 静态+可选 LLM 检查（500+ 规则：质量/模式/版本/PII/许可证/Unicode/脚本 lint/Harness 兼容/安全/依赖审计）；Tier 2 技能内去重与跨技能重叠（embeddings+chat）；Tier 3 用 Harbor 在 Docker 里跑真 agent 对照（带/不带技能，算 Skill Lift、pass@k）。

## 入口与用法

- 安装：`pip install skillevaluator` 或 `uv tool install --python 3.13 skillevaluator`；全量 `pip install "skillevaluator[all]"`（pyproject 版本 1.5.0，console script `skillevaluator = skillevaluator.cli:cli`，另有 pytest 插件入口）。
- 唯一总入口是 Click CLI `skillevaluator`，子命令很多（`cli-reference.mdx` 有完整表）：`validate`（三合一入口）、`tier1/tier2/tier3`、`harness-check`、`quality-check`、`security-scan`、`pii-scan`、`lint-scripts`、`dedup-scan`/`similarity-check`、`doctor`、`health-check`、`models`、`ci init/status`、`dashboard` 等。
- 常用命令：
  - `skillevaluator validate ./my-skill --tiers 1`（无 key 静态检查，默认写 JSON+HTML 报告 + `BENCHMARK.md`，`-r cli,json,html,markdown,sarif,junit,badge`）
  - `skillevaluator validate ./my-skill --no-llm --tiers 1 -o ./reports`
  - `skillevaluator tier1 ./my-skill --no-llm`、`skillevaluator tier2 ./my-skill --catalog ./skill-catalog.json`、`skillevaluator tier3 ./my-skill`
  - `skillevaluator harness-check ./my-skill`（`--harness codex,claude-code`；`--harness-profiles DIR`；`-v`）
  - `skillevaluator doctor --tier 1`（就绪检查）
- 退出码：0 成功 / 1 校验失败或运行未完成 / 2 用法错误。
- 仓库里还带一个给 agent 用的技能 `skills/skillevaluator/SKILL.md`（frontmatter name=skillevaluator），通过 `npx skills add NVIDIA/SkillEvaluator` 分发，教模型按需选 tier、跑 CLI、读报告。
- Docker 自跑：`docker build -t skillevaluator:local .` 后 `docker run --rm skillevaluator:local validate /workspace/skills/simple --no-llm --tiers 1`（需挂载技能目录；镜像以 UID 10001 运行）。

## 依赖与外部要求

- Python 3.12–3.14（本机 `/usr/bin/python3.14` = 3.14.10，`~/.local/bin/uv` 存在，满足）。
- 基础依赖自带：click、pydantic、pyyaml、rich、bandit、regex、uv（`uv>=0.11.27` 用来 `uv tool run` 拉起固定版 SkillSpector 2.13.7）。
- 外部扫描器：Gitleaks、可选 Semgrep；SkillSpector 与 Gitleaks 首次使用会从 GitHub/PyPI 下载，缺失必需扫描证据时校验结果记 `INCOMPLETE` 且非零退出（`installation-options.mdx` 明写）。
- LLM 阶段/Tier 2/Tier 3 需要 provider：`SKILL_EVAL_LLM_PROVIDER` ∈ openai / anthropic / nv_build / aimlapi / bedrock / openai-compatible，配套 key（`NVIDIA_API_KEY`/`OPENAI_API_KEY`/`ANTHROPIC_API_KEY`…）；`openai-compatible` 走 `SKILL_EVAL_LLM_BASE_URL` + `SKILL_EVAL_LLM_API_KEY`，可指向自定义网关（Tier 2 另需 embeddings 端点）。本机目前三个 key 都未设置。
- Tier 3 额外要 `harbor[gke]==0.27.0` + Docker（本机 Docker 29.10.1 在）+ 目标 agent CLI（Harbor 装 claude-code/codex/opencode，hermes/pi 为实验项）。
- 可选依赖组：`[llm]`、`[tier2]`、`[tier3]`、`[security]`（pip-audit）、`[publisher]`、`[dashboard]`（streamlit）、`[all]`、`[dev]`。

## 和 DSH 的关系

- 它解决什么：按 Agent Skills 规范给 SKILL.md（及插件包）做静态质量/安全/兼容性体检、技能间去重、以及用真 agent 对照跑出「技能有没有用」的量化幅度。可直接拿来当 DSH 技能仓（`~/.dsh/skills/` 软链源 `dsh-extensions/skills/`、项目 `.dsh/skills/`）的发布前门禁和体检工具。
- 需要什么适配：
  - **Harness 兼容性缺 DSH profile**：包内 `src/skillevaluator/harness/profiles/` 只有 7 个 yaml（claude-code / codex / copilot-cli / hermes / openclaw / opencode / pi）。`overlay.load_profiles()` 从目录 glob `*.yaml`，CLI 支持 `--harness-profiles DIRECTORY` 覆盖 profile 目录 → 无需改包，另写一个 `dsh.yaml` 描述 DSH 的技能发现根（`~/.dsh/skills`、项目 `.dsh/skills`）、frontmatter 校验、描述截断/列表预算、软链行为，用 `--harness-profiles` 传入即可。profile 字段可照 codex.yaml 抄（`roots`/`limits`/`rules[{id,when,effect,message,fix,confidence}]`）；`effect` 只允许 not_loaded/degraded/advisory。
  - **插件评估不覆盖 DSH 插件**：`plugin:` 规则只认 `.claude-plugin/`、`.codex-plugin/`、`.cursor-plugin/`、Agent Plugins v1，DSH 的 cordis npm 插件不在其列，只能对插件里的 `SKILL.md` 做技能级检查。
  - **Tier 3 不跑 DSH agent**：`--agents` 只支持 claude-code / codex / opencode（+ 实验 hermes / pi），测的是「别的 agent 用这个技能的效果」，不是 DSH 里的 Skill Lift。要对 DSH 本体做真实验，需要自写 Harbor agent adapter 或走 `pi`/外部 runner，属于第二轮工作。
  - **Tier 1/Tier 2 的 schema/quality/PII/lint 检查**与 harness 无关，对 DSH 技能直接有效（DSH frontmatter 也只有 `name`/`description` 等字段，与 Agent Skills 规范同源）。
- 适配工作量：Tier 1 可直接用；harness 兼容要补一份 dsh.yaml；Tier 2 接 embedding+chat 网关；Tier 3 暂不建议接。

## 建议的 DSH 接入形态

- 优先级：**高**（第一轮唯一无 key、无 Docker 就能给全部 DSH 技能做体检+门禁的工具）。
- 主形态：**本机 CLI（uv tool 安装到独立 venv）+ skill 包装**。
  - `uv tool install --python 3.13 skillevaluator`（或 `uvx --from skillevaluator skillevaluator ...`），把 `repos/skill-evolution/SkillEvaluator` 的 `skills/skillevaluator` 软链进 `~/.dsh/skills/`（按 dsh-extensions/install-skill.sh 的软链规则，不复制）。模型按该技能说明调用 CLI。
  - 如要纳入检查脚本：在 `~/.dsh/tmp/` 产报告，别往 `~/.dsh/skills/` 写文件。
- 可选第二阶段：**host 工具插件 `dsh-skillevaluator`**（cordis 插件，参考 dsh-extensions/plugins 的写法），把常用只读检查封成工具，减少模型拼参数出错：
  - `skill_validate`：参数 `path`（必需）、`tiers`（默认 "1"，只允许 1/1,2）、`no_llm`（默认 true）、`checks`、`min_score`、`report`（默认 "cli,json"）、`output_dir`（默认 `~/.dsh/tmp/skillevaluator-out`）。返回结构化 JSON 摘要 + 报告路径 + 退出码。
  - `skill_harness_check`：参数 `path`、`harness`（默认 "dsh" 或 "all"）、`profiles_dir`（指向仓库里的 `docs/skill-evolution/profiles/` 或插件自带 dsh.yaml）、`verbose`。
  - `skill_quality_check` / `skill_dedup`：参数 `path`、`threshold`、`catalog`。
- 不建议做 MCP：CLI 已足够，本机也没有独立的 server 组件。

## 配置项与验收方式

- 前置：Python 3.12–3.14 + uv；暂不需要任何 API key（`--no-llm`）。
- 最小验证（装好后）：
  1. `uv tool install --python 3.13 skillevaluator && skillevaluator --version` → 应输出 1.5.0 左右版本号。
  2. `skillevaluator doctor`（或 `doctor --tier 1`）→ 看 Python/扫描器就绪情况。
  3. 选一个 DSH 技能目录（例如 `dsh-extensions/skills/<组>/skills/<名>`），跑 `skillevaluator validate <dir> --no-llm --tiers 1 -r cli,json -o ~/.dsh/tmp/se-out`，检查退出码与 JSON 报告字段（verdict/findings/exit code）。
  4. 写一份 `dsh.yaml` profile 后跑 `skillevaluator harness-check <dir> --harness dsh --harness-profiles <dir> -v`，确认 `dsh` 行出现并给出 loads/degraded/not_loaded。
  5. 若要 Tier 2：`export SKILL_EVAL_LLM_PROVIDER=openai-compatible SKILL_EVAL_LLM_BASE_URL=<网关>/v1 SKILL_EVAL_LLM_API_KEY=...` 后再跑 `skillevaluator tier2 <dir>`（未验证本机网关能否满足 chat+embeddings 要求）。
- 可配置 env：`SKILL_EVAL_LLM_PROVIDER`、`SKILL_EVAL_LLM_MODEL`、`SKILL_EVAL_LLM_BASE_URL`、`SKILL_EVAL_LLM_API_KEY`、`SKILL_EVAL_EMBEDDING_*`、`SKILL_EVAL_LLM_MAX_RETRIES` 等；`SKILLEVALUATOR_*` 管校验/报告/扫描器路径/沙箱。

## 未验证与风险

- **全部未实跑**：本机没装 `skillevaluator`（`which skillevaluator` 为空），未安装、未跑任何命令；以上命令来自 README/pyproject/docs 原文。
- 无任何 LLM key（NVIDIA/OpenAI/Anthropic 都没设）→ 目前只能用 keyless 的 `--no-llm`/`--tiers 1`/`harness-check`；Tier 2 需要 chat+embeddings，Tier 3 要 Docker+Harbor+key，都不能直接开。
- 首次运行扫描会联网下载 SkillSpector/Gitleaks；本机网络对 GitHub 偶发 TLS 失败（本次拉 blob 也遇到过），可能让检查卡在 INCOMPLETE。
- DSH 技能是软链（`~/.dsh/skills/* -> dsh-extensions/...`），扫描器/报告对软链目录的处理未验证，可能需传实体路径或 `--follow` 语义未知。
- DSH 的 skill frontmatter 与 Agent Skills 规范是否逐字段一致（如 description 长度限制、allowed-tools 语义）未核对，Tier 1 schema 可能对 DSH 自有字段报 finding；dsh.yaml profile 需要按 DSH 实际 loader 行为实测校准后再定规则。
- 许可证 Apache-2.0（含 NOTICE/THIRD_PARTY_NOTICES），与 DSH 使用兼容，但二次分发需带 NOTICE。
