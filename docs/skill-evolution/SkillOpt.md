# SkillOpt

- **定位**：微软 AgentOpt 系列的「把技能文档当可训练参数」优化器（NeurIPS'26 Spotlight，★约 2 万）。MIT，Python ≥3.10。仓库里其实是两套东西：
  - `skillopt/` 研究训练器：rollout → reflect → 聚合 → 有界编辑 → **held-out 验证门**，六基准 + WebUI；
  - `skillopt_sleep/` 部署期「睡眠」引擎（零研究依赖）：harvest → mine → replay → consolidate → **stage** → adopt，最终产物是一份 `best_skill.md`；
  - 仓库已自带 **DSH 插件** `plugins/dsh/`（包名 `dsh-skillopt` 0.2.1，7 个 `skillopt_*` 工具），对着 DSH 的 Cordis 插件框架写的。

- **入口与用法**
  - 安装：`pip install skillopt`（PyPI 0.2.0）；要 Sleep 的 `openai_compatible` 端点、Cursor/Pi/OpenCode 源与 backend、多技能 fan-out 等新特性，必须用源码 `pip install -e .`（`docs/reference/cli.md` 开头明写 PyPI 与 main 的差异）。
  - 训练 / 评测（研究侧）：
    ```bash
    skillopt-train --config configs/searchqa/default.yaml --out_root outputs/searchqa_run
    skillopt-eval  --config configs/searchqa/default.yaml \
                   --skill outputs/searchqa_run/best_skill.md --split valid_unseen
    ```
  - Sleep CLI（`skillopt-sleep`，等价于 `python -m skillopt_sleep`）：动作为 `run | dry-run | status | adopt | harvest | schedule | unschedule | evalkit`。
    ```bash
    skillopt-sleep status  --project "$(pwd)"
    skillopt-sleep dry-run --project "$(pwd)" --source claude --backend mock --progress
    skillopt-sleep run     --project "$(pwd)" --source claude --backend handoff --preferences "Prefer pytest."
    skillopt-sleep adopt   --project "$(pwd)"   # 唯一的活文件落地边界，先备份
    ```
    常用参数：`--scope invoked|all`、`--source claude|codex|copilot|copilot_cli|cursor|pi|opencode|auto`、`--backend mock|claude|codex|copilot|cursor|pi|opencode|handoff|azure_openai`、`--model`、`--max-sessions/--max-tasks`、`--edit-budget`、`--target-skill-path`、`--skill-root`、`--tasks-file`、`--lookback-hours`、`--auto-adopt`（运维）。
  - DSH 插件（`plugins/dsh/src/index.js`，424 行纯 ESM，`package.json` 用 `dsh.bundle.patch: cordis.patch.yml` 自描述为 bundle）：暴露 `skillopt_status`、`skillopt_dry_run`、`skillopt_run`、`skillopt_adopt`、`skillopt_harvest`、`skillopt_schedule`、`skillopt_unschedule`；参数 `project / source / backend / model / maxTasks / progress / preferences / output / hour / minute / json`。实现方式是把动作翻成 argv，交给 `scripts/sleep.py` → Python 引擎（`config.pythonCmd`、`config.module` 可换成任意 `python -m <module>`）。
  - 零成本自检：`python -m skillopt_sleep.experiments.run_experiment --persona researcher --assert-improves`（mock 后端，断言 lift>0 且 gate 挡掉有害编辑）。

- **依赖与外部要求**
  - Python ≥3.10；核心依赖 `openai>=1.30`、`pyyaml`、`numpy`、`openpyxl`、`azure-identity`、`azure-core`、`httpx`。可选 extras：`claude`（claude-agent-sdk + json_repair）、`qwen`（vllm）、`alfworld`、`webui`（gradio 5.50–<7）、`dev`。
  - 模型端点：默认 Azure OpenAI（`AZURE_OPENAI_*`，`.env.example` 给了 `api_key / azure_cli / managed_identity` 三路）；研究侧可走 `openai_compatible`（`OPENAI_COMPATIBLE_BASE_URL / API_KEY / MODEL`，DeepSeek 官方端点就是这形态）；Sleep 的 `azure_openai` backend 支持 `AZURE_OPENAI_AUTH_MODE=openai_compatible` 指到任意 OpenAI 兼容服务（`.env.example` Path 3，另有 `SKILLOPT_SLEEP_COMPAT_MAX_TOKENS`、`SKILLOPT_SLEEP_CHAT_EXTRA_BODY`）。
  - 外部 CLI：`claude / codex / cursor / pi / opencode` 这几个 backend 要本机 CLI 已装且已认证；`mock` 与 `handoff` **不发任何网络请求**（handoff 把每个模型调用写成 `PROMPTS.md`，交互式 agent 回答 `answers/<id>.md` 后重跑，靠确定性重放续跑）。
  - 数据：`data/*_id_split`、`data/*_path_split` 下的 `{train,val,test}/items.json` 已随仓库（六个基准）；SearchQA 另有 `scripts/materialize_searchqa.py`。Sleep 的状态与配置在 `~/.skillopt-sleep/`（`config.json`、`state.json`、`evidence.jsonl`）。
  - Sleep 目前只认这些 transcript 源：`~/.claude/{history.jsonl,projects/}`、`~/.codex/archived_sessions`、`~/.pi/agent/sessions`、`~/.cursor/projects`、VS Code Copilot workspaceStorage、OpenCode SQLite。**没有 DSH。**

- **和 DSH 的关系**
  - 它解决的正是 DSH 缺的一环：把日常会话变成「通过验证门的技能/记忆更新」。作者甚至已经把 DSH 当一等宿主（插件是标准 bundle），所以**宿主侧不用从零写**。
  - 但适配只到「壳」：引擎的源常量在 `skillopt_sleep/harvest_sources.py` 的 `SUPPORTED_SOURCES`（claude、codex、copilot、copilot_cli、cursor、pi、opencode、auto），**没有 dsh**；`auto` 也只做 Codex→Claude 优先。DSH 侧真实数据在两处：`~/.dsh/sessions.db`（SQLite，本机 4.2 GB；运行中被独占锁——我用 `sqlite3` 只读打开都拿到 `database is locked`）和 `~/.dsh/sessions/<slug>/<session-id>/session.v4.jsonl.zstd`（zstd 帧，`session.lock` 只是空锁文件）。
  - 活文件路径也对不上：Sleep 的「记忆」硬编码为 `<project>/CLAUDE.md`（`skillopt_sleep/cycle.py:877`），技能默认落 `~/.claude/skills/<managed_skill_name>/SKILL.md`（`config.py` 的 `managed_skill_path()`）。DSH 用的是 `<project>/AGENTS.md` 与 `~/.dsh/skills/<name>/SKILL.md`（本机是**软链**，实体在 `dsh-extensions/skills/...`）。`--target-skill-path` 能把技能指到任意 `SKILL.md`，记忆路径没有覆盖开关。
  - 数据边界：真实 backend 会把截断后的会话摘要发给 provider（README「Data boundary」段有明确声明）。敏感会话先 `harvest --output tasks.json`，脱敏后把顶层 `reviewed` 置 `true`，再 `--tasks-file` 重放（真 backend 会拒绝未 review 的任务文件）。
  - 可映射字段：DSH 的技能调用就是 `skill` 工具 + `{name}`，对应 `SessionDigest.skills_used`；工具名（`run_code`/`bash`/`edit`…）对应 `tools_used`；会话的工作目录对应 `project`。

- **建议的 DSH 接入形态**
  - **第一层（立刻可做）**：把 `plugins/dsh` 当 `dsh-skillopt` bundle 装进 profile（或 fork 到 `dsh-extensions/plugins/dsh-skillopt` 用 `link:` 指过去），工具名沿用 7 个 `skillopt_*`，配置用 `pythonCmd / backend / project / preferences`（`autoAdopt`、`unscheduleAll` 是运维键，模型不可设）。这一层只能跑 `mock`/`handoff`，或把 `--source` 指到 claude 等外部源——**对 DSH 自己的会话还看不见**。
  - **第二层（真正打通，本任务重点）**：加 DSH transcript 适配器，二选一：
    1. **外部导出器（不改上游）**：写 `harvest_dsh.py`，读 `~/.dsh/sessions/**/session.v4.jsonl.zstd`（或给 `sessions.db` 做只读快照），归一成 `skillopt_sleep.tasks.v1` 任务文件——字段见 `skillopt_sleep/types.py` 的 `TaskRecord`：`id / project / intent / context_excerpt / attempted_solution / outcome / reference_kind / reference / judge / tags / source_sessions / split / origin / skill_hint`，然后用 `skillopt-sleep run --tasks-file <file>`。代价是 mine（采矿）阶段要自己补或跳过。
    2. **上游 harvest 源（推荐）**：仿 `harvest_opencode.py`（读 SQLite 的先例）写 `skillopt_sleep/harvest_dsh.py`，注册进 `harvest_sources.py` 的 `SUPPORTED_SOURCES`、`__main__.py` 的 `--source` choices、`config.py` 的 `dsh_home / dsh_sessions_db` 键，做到 `--source dsh` 与其它源同权（含 cursor 去重）。
    3. 再把记忆目标改成可配置（或接受产出 `CLAUDE.md`，adopt 后搬进 `AGENTS.md`）——注意这属于上游改动，得在我们自己的 fork/补丁里做。
  - 插件侧还需给 `skillopt_run` / `skillopt_harvest` 增 `tasksFile`（或 `source=dsh`）参数：插件用 `pick()` 做参数白名单，未在 `parameters` 声明 + `build()` 的 allowed 列表里的键会被静默丢弃，改的时候两处都要动。
  - 不建议把研究训练器（`skillopt-train`）接进 DSH：那是基准训练，输入是 benchmark 数据集，对 DSH 技能没有直接作用。

- **配置项与验收方式**
  - 装到独立 venv（别污染 DSH 的 Python 环境）：`python3 -m venv ~/.dsh/tmp/skillopt-venv && ~/.dsh/tmp/skillopt-venv/bin/pip install -e repos/skill-evolution/SkillOpt`。
  - 验收 1（零花费，不带 API）：`~/.dsh/tmp/skillopt-venv/bin/python -m skillopt_sleep.experiments.run_experiment --persona researcher --assert-improves` → 期望末行 `PASS: nightly consolidation improves held-out score AND gate blocks regressions.`
  - 验收 2（插件壳）：profile `bundles` 加 `dsh-skillopt`，或在 profile patch 里插 `id: skillopt, name: './src/index.js', config: { pythonCmd, backend: mock, project: <abs> }`；重启 3080 后让 agent 调 `skillopt_status` → 应返回状态与引擎可用；`skillopt_dry_run` 在 mock 下应跑完且**不**留提案。
  - 验收 3（真实跑）：`skillopt_run project=<dir> backend=azure_openai source=claude` → 检查 `<project>/.skillopt-sleep/staging/<timestamp>/` 的 `report.md` 与候选 SKILL；`skillopt_adopt` 前比对备份。

- **未验证与风险**
  - 本次**没有安装、没有挂插件、没有调真模型**：上面所有命令来自 README / docs / 源码阅读。本机 DSH 由 nub 管理（0.2.x），插件声明的 peer `@deepseek-ai/dsh-tools` 版本范围是否与本机实际版本匹配未验证。
  - 最大风险是「DSH 源缺失」：不做第二层，`skillopt_*` 在 DSH 里等于只看别家 transcript；`--source auto` 明确**不会**选 DSH（也不选 Copilot/Cursor/Pi/OpenCode）。
  - 本机 `sessions.db` 4.2 GB 且运行时锁死 → harvester 必须读 zstd 帧或快照，别直连库；全量 harvest 会很慢，先用 `--max-sessions/--max-tasks` 压。
  - DSH 受管技能是软链 → adopt 前用 `--target-skill-path` 指到实体文件，否则 `cp` 可能替换链接本身或写到错误位置。
  - `schedule` 用 crontab/schtasks，且**不保存** `--source`、`--model` 等参数（要提前写进 `~/.skillopt-sleep/config.json`）。
  - 真实 backend 要付费，且会把会话摘要发第三方；PyPI 0.2.0 与 main 有特性差，装错版本会出现「文档有、命令不认」。
