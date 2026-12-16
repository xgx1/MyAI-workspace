# skills-vote

- 定位：MemTensor（OpenMem）的 Agent 技能生命周期治理框架：技能收集/画像 → 任务前推荐 → 任务后归因反馈 → 技能演化（arXiv:2605.18401）。MIT，Python ≥3.12（uv 管理），包版本 1.2.0；仓库 HEAD `55ea783`（2026-07-08）。
- 仓库实际分三块：① 两个可安装的「技能」`integration/skills/skills-vote`（托管云）与 `skills-vote-local`（本地库检索）；② 库+基准 `src/skills_vote/`（`skillsvote`/`svt` CLI、推荐/评估/反馈/演化、Harbor 跑 Terminal-Bench/SWE-Bench Pro）；③ `scripts/` 论文实验配置。

## 入口与用法

- 托管版 `skills-vote`（agent skill，靠 SKILL.md 驱动，无需装包）：
  - 前置 `SKILLS_VOTE_API_KEY`；`uv run -qq scripts/recommend.py <<'EOF'` 读 stdin 一个 JSON（`query`、可选 `client_name`/`client_version`/`download_dir`），POST `https://api.skills.vote/api/v1/recommend`，把推荐技能从 GitHub 下到 `.skills_vote/`；任务结束再跑 `scripts/feedback.py` 提交 `session_id`+环境标签+子任务归因到 `/feedback/insert`。
  - 脚本带 PEP 723 行内依赖：httpx、pydantic、python-dotenv；API 基址可用 `SKILLS_VOTE_BASE_URL` 覆盖（`scripts/utils.py`）。
- 本地版 `skills-vote-local`（同样以 SKILL.md 为入口）：
  - `configs/config.yaml`（从 `configs/config.yaml.example` 复制），核心是 `skill_library.include` 的 `**/SKILL.md` glob、`retrieval.method`（`agentic_search` 默认 / `vector_search`）、`routing.mode`（默认 `subagent_multi_pass`）、`max_passes`。
  - 主 agent 跑 `uv run -qq scripts/route_prompt.py --role main`（无法派子 agent 时加 `--fallback`）；默认 agentic 模式由 `sync_skills.py` 把 include 命中的技能软链进 `<技能根>/.skills/` 并渲染 find/grep 检索提示词，由主 agent 或子 agent 按提示词选技能。
  - `vector_search` 才需要：`uv run scripts/index.py` 建 Chroma 索引、`uv run scripts/recommend.py -q "..." --top-k 5` 查询、OpenAI 兼容 embedding（默认 bge-m3/1024）；`scripts/check_env.py` 自检 uv+config。
- 库/基准（与本机宿主无关，论文复现）：`uv sync` 后 `uv run scripts/recommend.py -c scripts/configs/recommend.yaml`、`uv run scripts/evaluate.py -c scripts/configs/evaluate.yaml`、`skillsvote run -c <harbor yaml>`；`evaluate_skill` 用 claude-agent-sdk 对 SKILL.md 打一致性/完整性/可验证性分，`evolve` 产出 `error_fix`/`knowledge_addition`/`prerequisite_addition`/`create_skill`/`skip` 动作。

## 依赖与外部要求

- Python 3.12 + `uv`；库依赖见 `pyproject.toml`：claude-agent-sdk>=0.1.50、harbor==0.5.0、omegaconf、polars、pydantic、PyYAML、tomlkit；实验另需 Docker(amd64)、tmux/tmuxp、`/responses` 兼容的模型端点（`.env` 的 `OPENAI_API_KEY`/`OPENAI_BASE_URL`/`CODEX_FORCE_API_KEY=1`）、约 2TB 存储。
- 托管技能：`SKILLS_VOTE_API_KEY`（请求头 `Authorization: api_key <k>`）+ 可访问 `api.skills.vote`；可选 `GH_TOKEN`/`GITHUB_TOKEN`（下 GitHub 技能防限流）。
- 本地技能：只要 `uv`（agentic_search 无 key、无 embedding）；`vector_search` 需 chromadb + embedding 端点；Windows 需 PowerShell 脚本，本机按 Linux/bash 口径。

## 和 DSH 的关系

- 解决的问题：DSH 现在靠 `dsh-tool-skill` 发布会话技能目录（`skill-catalog` 目录消息）+ `skill` 加载工具，模型按名自选加载；技能多到上千条目录放不下，也没有「按任务推荐 + 使用后归因演化」。skills-vote 提供任务级推荐（本地/云）和反馈-归因-演化闭环。
- 结构冲突（关键）：DSH 的技能是 `~/.dsh/skills/` 下的受管软链（`install-skill.sh`），而 `skills-vote-local` 用 `Path(__file__).resolve().parents[1]` 当技能根，把 `configs/config.yaml` 和 `.skills/` 写进技能根；`resolve()` 会追软链到 `dsh-extensions/skills/...` 源仓库，等于往只读技能源仓写状态。适配必须先把技能根**物化**到可写目录（如 `~/.dsh/skills-vote-local/`），再软链 SKILL.md 或让 DSH 技能根指向那份副本。
- 云托管版是第三方 SaaS：每次推荐上传任务描述、反馈上传归因；是否用取决于愿不愿意把任务 query 发出去，以及有没有 key。
- 库里的 evaluate/feedback/evolve/harbor 是离线基准与论文实验（Claude Agent SDK + Docker + Codex），不是宿主运行时依赖；DSH 侧只需要技能包，不需要装 `skills_vote` 库。

## 建议的 DSH 接入形态

- **首选：skill 包装**（成本最低，不改 DSH 宿主）。把 `integration/skills/skills-vote-local` 放到可写的 `~/.dsh/skills-vote-local/`（或在 `dsh-extensions` 另建目录并排除 `.skills/`/`configs/config.yaml` 不入库），`install-skill.sh` 软链其 SKILL.md 指向 `~/.dsh/skills/`；config include 指向 `~/.dsh/skills/**/SKILL.md`。DSH 的 subagent 工具可满足 `subagent_multi_pass`，或先用 `main_single_pass`。
- **次选：host 工具插件 `dsh-skills-vote`**（若要把推荐变成结构化工具）：暴露 `skill_recommend({ query: string, top_k?: number }) → { skills: [{name, path, score}], reason }`（包装 `scripts/local_skill_search.py` 的 `recommend_local_skills`，或调用 `route_prompt.py` 的输出）；`vector_search` 另加 `skill_index()`。托管版可加 `skill_feedback(...)`，但依赖外部 key。工具需自带 uv 子进程或预建 venv，DSH 宿主不包 Python。
- **仅参考/基准**：`skills_vote` 库、harbor 配置、skillrouter、evolve 论文实验——只作演化算法与评测口径参考，不部署进 DSH。
- 优先级：**P2**。本地推荐的 SKILL.md 包装值得小范围试；云托管与基准流水线按参考处理。

## 配置项与验收方式

- 本地技能配置：`routing.mode`（`main_single_pass`/`main_multi_pass`/`subagent_single_pass`/`subagent_multi_pass`）、`routing.max_passes`、`retrieval.method`（`agentic_search`/`vector_search`）、`retrieval_context.mode`（`recommend_only`/`recommend_plus_skill_md`/`recommend_plus_skill_dir`）、`skill_library.include/exclude`；vector 模式加 `chroma.path/collection`、`embedding.provider/model/dimensions/base_url/api_key_env`、`retrieval.top_k`、`indexing.update_on_start`。不支持字段会被 `config_validation.py` 拒绝。
- 最小验收（在可写副本上跑，不改 `~/.dsh`）：
  1. `cp -r repos/skill-evolution/skills-vote/integration/skills/skills-vote-local /tmp/sv-local && cd /tmp/sv-local`，写 `configs/config.yaml`：`retrieval.method: agentic_search`、`routing.mode: main_single_pass`、`skill_library.include: ['~/.dsh/skills/**/SKILL.md']`。
  2. `uv run -qq scripts/check_env.py` 期望输出 `"ok": true`。
  3. `uv run -qq scripts/route_prompt.py --role main` 期望渲染检索提示词，且 `/tmp/sv-local/.skills/` 出现指向各 `SKILL.md` 所在目录的软链（`find .skills -maxdepth 1 -type l | wc -l` > 0）。
  4. 验收标准：DSH 会话加载该 SKILL.md 后能按提示词完成一次推荐；技能源仓库（`dsh-extensions`）里不产生 `configs/config.yaml` 与 `.skills/`。
  5. 若要 vector 模式：`uv run scripts/index.py` 后 `uv run scripts/recommend.py -q "..." --top-k 3` 返回 JSON；无 embedding 端点时用 `embedding.provider: hashing` 仅做冒烟。
- 托管版验收：设 `SKILLS_VOTE_API_KEY`（可用 `SKILLS_VOTE_BASE_URL` 指向测试端点），`bash scripts/check_api_key.sh` 通过后按 SKILL.md 的 recommend JSON 跑一次，确认输出 `session_id` 且 `.skills_vote/` 有下载；未拿到 key 前只能验证参数校验错误路径。

## 未验证与风险

- 本轮未安装、未执行任何 scripts、未设置任何 key；`api.skills.vote` 外网可达性、GitHub 下载、Claude Agent SDK 在本机的可用性均未验证。
- `uv run` 的 PEP 723 会在首次运行时拉 PyYAML/chromadb（本机 registry 时通时不通，需 `--prefer-offline` 或预建 venv）；`route_prompt.py` 依赖 GNU find/grep 语义，Windows 不适用。
- 软链根陷阱：不物化副本就直接把 SKILL.md 链进 `~/.dsh/skills/`，会写脏 `dsh-extensions` 技能源仓（`.skills/`、`configs/config.yaml`），违反本工作区「技能源仓只读、运行时不落草稿」约定；且 `sync_skills.py` 会清理/重建 `<根>/.skills` 下它管理的软链。
- 默认 `subagent_multi_pass` 依赖宿主把 `docs/handoff.md` 交给子 agent 再跑 `route_prompt.py --role subagent`；DSH 没有自动调度该脚本的钩子，需要主 agent 按 SKILL.md 手动委派或在 config 改为 `main_*` 模式。
- 托管服务隐私/条款未审；`feedback` 请求带 `envs`/`bins`/`mcps`/`subtasks` 等环境信息，不适合在不可信端点使用。
- 论文实验路径（harbor/Docker、claude-sonnet-4-6 等模型名）未验证，且与 DSH 适配无关，不建议纳入。
