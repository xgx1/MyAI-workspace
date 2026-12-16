# Resource2Skill

- 定位：微软 Resource2Skill（fork `xgx1/Resource2Skill`，commit `1d562f9`，2026-12-02；upstream `microsoft/Resource2Skill`，AgentOpt 系列成员，arXiv 2606.29538）——把人类教程视频/文章/代码等多媒体资源蒸馏成「可浏览、可组合、可执行」的领域技能库，自带运行 agent 循环 + 5 个领域 MCP server + 六阶段自进化 harness。MIT，Python 3.11，纯脚本入口 `cli.py`（891 行，无 pyproject/setup.py）。
- 关键概念差异：这里的「skill」不是 DSH 的 `SKILL.md` 提示技能，而是**领域执行资产**（一段可调用代码 / 版式壳 / 组件），落在 `skills_wiki/<domain>/`（wiki 条目，带文本+代码+截图）或 `skills_library/<domain>/`（旧库，`skill.json`），由领域 MCP 工具注入。

## 入口与用法

- 唯一入口 `python cli.py <subcommand>`，子命令（`cli.py:652` 起）：`domains`、`validate-domain --domain`、`collect`（自动采集 daemon）、`analyze --video`、`batch`、`build`、`retrieve`、`plan`、`execute --skill`、`agent --domain --task`、`score-skills`、`score-demos`、`evolve`、`evolve-distiller`、`evolve-agent`、`auto-collect`、`harness-loop`、`brand-extract`。
- README 给出的实际命令：
  - `python cli.py domains`
  - `python cli.py validate-domain --domain web`
  - `python cli.py agent --domain web --task "Build a one-page landing site … Save and STOP." --model gpt-5.4 --reasoning low --max-iter 40`
  - `python cli.py harness-loop --domain web --model gpt-5.4 --skill-limit 50 --collect-cycles 1`
- 运行流程（源码）：`cmd_agent` → `core.agent_executor.run_agent`；按 `domains/<d>/domain.yaml` 的 `mcp:` 段以 `python domains/<d>/mcp_server/server.py` 起 stdio MCP server，把该 server 的工具 + `core/skill_wiki/mcp_tools.register_wiki_tools` 注册的 11 个通用 wiki 工具（`list_tiers`/`list_categories`/`list_skills`/`get_skill_text`/`get_skill_code`/`get_skill_visual`/`get_skill_recipe`/`search_skills`/`propose_category`/`apply_skill`/`reload_registry`）喂给模型，模型经 `core.llm.call_azure_openai` 自己循环到 `TASK_COMPLETE`。
- 领域 server 的 `@mcp.tool` 数量：web 15、excel 18、blender 19、ppt 46、reaper 15。web 的工具面：`create_project`/`write_file`/`read_file`/`add_component_from_skill`/`render_page`/`inspect_dom`/`list_skills`/`get_skill_info`/`get_skill_code`/`save_project`/`generate_web_schema`/`init_web_from_schema`/`reflect_and_swap`/`reload_registry`。
- server 可单独起：`python domains/web/mcp_server/server.py [--skills-dir DIR]`；不给 `--skills-dir` 时按 `domain.yaml` 的 `library_backend` 解析（**五个域当前都是 `wiki`**，即读 `skills_wiki/<d>`）。
- 自进化闭环（`core/harness.py` 六阶段）：`score-skills`（跑技能并渲染→视觉打分）→ `score-demos` → `evolve`（补 query_pool / 剪枝 / 架构建议，`--dry-run` 只看建议）→ `evolve-distiller`（改蒸馏提示词）→ `evolve-agent`（提取高分技能组合）→ `auto-collect`（按缺口定向采集）。

## 依赖与外部要求

- Python 3.11（requirements 注释：Blender 域需要 3.11 的 `bpy` wheel，其余四域 3.10 也能跑；无 `pyproject.toml`，靠 `pip install -r requirements.txt`）。
- `requirements.txt` 顶层包：`mcp>=1.26`（1.10.x 会让 server 崩）、`google-genai`（`cli.py` 启动即 import）、`jsonschema`、`python-dotenv`、`pyyaml`、`requests`、`pillow`、`lxml`、`numpy`；域相关：`python-pptx`/`pdf2image`/`pymupdf`、`openpyxl`、`pretty_midi`/`mido`、`playwright`。
- 系统依赖：LibreOffice `soffice`（PPT 渲染 QA）、`fluidsynth` + GM 音色库（`VWS_REAPER_SOUNDFONT`）、`pip install bpy`（Blender，约 250MB）、`python -m playwright install chromium`（Web 渲染）。**无 Docker。**
- 模型端点（`.env`）：`AZURE_OPENAI_ENDPOINT` + `AZURE_OPENAI_API_KEY`（或 `AZURE_OPENAI_USE_AAD=1`），按模型可用 `AZURE_OPENAI_ENDPOINT_54` / `AZURE_OPENAI_DEPLOYMENT_54` / `AZURE_OPENAI_API_VERSION_54` 覆盖（`gpt-5.4-pro`/`gpt-5.5` 走 Responses）。
- `core/llm.py` 硬编码 Azure URL 形状：`{endpoint}openai/deployments/{deployment}/chat/completions?api-version=…` 与 `{endpoint}openai/v1/responses`；**没有 OpenAI 兼容 base_url 入口**（`OPENAI_BASE_URL` 只被 PPT 生图 backend 读）。
- 其他 key：`GEMINI_API_KEY`（wiki 的 LLM helper / 蒸馏 / 质量提示；`core/skill_wiki/llm_client.py` 默认 `gemini-2.5-flash`，回退 `gemini-2.5-pro`；旧 embedding 路线 `skill_retriever.py` 用 `gemini-embedding-001`）；`OPENAI_API_KEY` 仅部分工具（生图等）。
- wiki 的 `search_skills` 是两段式：本地 Okapi BM25（`core/skill_wiki/bm25.py`，无依赖、无 embedding）+ **LLM 重排**（`llm_rerank.py` → `call_azure_openai`，并 `os.environ.setdefault("AZURE_OPENAI_USE_AAD","1")`；候选 ≤ k 时才不走模型）。
- 数据：仓库带两套资产。`skills_wiki/<domain>/<id>/{meta.json,text/overview.md,code/skill.py,visual/*.jpg}`——git 树里 web 852 / ppt 992 / excel 549 / blender 580 / reaper 849 个条目目录；`skills_library/<domain>/.../skill.json`——web 358 / ppt 362 / excel 41 / blender 191 / reaper 225 个。README 另指向 Hugging Face 数据集 `microsoft/RESOURCE2SKILL`；`index.json` 不随仓库提交，运行期由 `meta.json` 重建（`registry.rebuild_from_meta`）。

## 和 DSH 的关系

- 它解决：把人类素材变成**带可执行资产**的技能库，并围绕「检索→应用→视觉打分→扩采集/改提示词」做自进化；不是改 `SKILL.md` 文本的优化器。
- 需要什么适配才能给 DSH 用：
  1. **模型层**：agent 循环只走 Azure 形状请求，DSH 的 auto-router（`http://127.0.0.1:10003/v1`，OpenAI 兼容）不匹配；要接需在 `core/llm.py` 加 openai-compatible 分支（`agent_executor.py` 里两处调用点），或前面挂一层转换代理。
  2. **概念映射**：它的 tier/capability 契约（T1–T5；T1/T2 参考条目、T3–T5 可执行，`capabilities.json` 里 `tier_to_verbs`）、质量门禁（`exec_ok`/`render_ok`/`visual_similarity`）、`propose_category` 人工合并，才是可借鉴的部分；直接拿它的 skill 当 DSH 技能用不了。
  3. **工具面**：领域 server 绑定自己的工作区模型（`create_project`/`save_project`/`render_page`），和 DSH 的文件/子进程工具面不同；跨域套壳要改 adapter。
  4. **采集管道**：`collect`/`auto-collect` 要访问 YouTube/GitHub 并调 Gemini/Azure vision，与本地 DSH 无直接接缝。
- 适配量：当「技能库结构 + 自进化流程」参考零成本；要让它真正在 DSH 会话里跑（MCP 或 host 工具），中等偏大。

## 建议的 DSH 接入形态

- 优先级：**低**（本轮只做参考；不做常驻 host 插件）。
- 形态一（推荐）：**仅参考/基准库**——照抄它的 wiki 条目结构（meta+text+code+visual）、tier × capability 矩阵、三道质量门禁、六阶段 harness-loop，用来设计 DSH 自己的技能评估/蒸馏；`skills_wiki` 条目可当素材库。
- 形态二（可选实验）：**MCP**——单独起 `python domains/web/mcp_server/server.py` 作为 DSH 的 MCP server，暴露 `list_skills`/`search_skills`/`get_skill_code`/`add_component_from_skill`（需 Python 3.11 venv + chromium；`search_skills` 的重排要 Azure，可只走候选 ≤k 的短路路径或用 `list_skills` 浏览）。
- 形态三（不建议本轮）：host 插件 `dsh-resource2skill` 包一层 `search_skills`/`validate_domain`——要长期维护 Python venv，收益不抵成本。
- 不建议做 skill 包装：它的产物是领域资产，不是提示型 `SKILL.md`，塞进 `~/.dsh/skills/` 没有意义。

## 配置项与验收方式

- 本机未安装（本轮只读）。落地用临时 venv，不写仓库：
  1. `python3.11 -m venv ~/.dsh/tmp/r2s-venv && ~/.dsh/tmp/r2s-venv/bin/pip install -r repos/skill-evolution/Resource2Skill/requirements.txt`（装到 venv，不装进系统）。
  2. `cp .env.example .env` 填 `AZURE_OPENAI_*`（或 `GEMINI_API_KEY`）；`.env` 已被 `.gitignore` 忽略。
  3. 最小验证（不需模型 key，但 import 会加载 `google-genai`/`dotenv`）：`python cli.py domains` 应列出 web/ppt/excel/blender/reaper 5 行（含 categories/queries/mcp/mode 计数）；`python cli.py validate-domain --domain web` 按源码应打印 `PASS: web (execution_mode=sync_engine, categories=10)`（10 = domain.yaml 里 10 个 category 组，文本为源码拼装，未实跑）。
  4. 需 key 的真跑：`python cli.py agent --domain web --task "$(python -c 'import json;print(json.load(open(\"examples/case_prompts.json\"))[\"web\"])')" --model gpt-5.4 --reasoning low --max-iter 5`；`--dry-run` 只是不起 MCP server（用 `tools_fallback.json` + `dry_run_placeholders`），仍然要调模型，不是离线验证。
  5. 纯 wiki 面验证：起 web MCP server 后调 `list_tiers`/`list_skills(limit=5)`（本地、无模型）。
- 关键配置项：`AZURE_OPENAI_ENDPOINT`/`_API_KEY`/`_USE_AAD`、`GEMINI_API_KEY`、`GEMINI_MODEL`、`VWS_REAPER_SOUNDFONT`；各域 `domain.yaml` 的 `library_backend`（全 wiki）、`skill_selection: browse`、`mcp.command/args`、`failure_patterns`、`max_repeated_failures`。

## 未验证与风险

- **全部未实跑**：没装依赖、没跑任何 `cli.py` 子命令，以上命令/输出文案均据 README 与源码（`cli.py`、`core/llm.py`、`agent_executor.py`、`wiki_adapter.py`）。
- Python 3.11 是硬要求（Blender 域），本机现有版本未核；`mcp>=1.26` + `google-genai` + playwright chromium 安装体积不小，网络偶发 TLS 失败要重试。
- 模型栈锁 Azure OpenAI + Gemini：没 OpenAI 兼容 base_url 入口；`gpt-5.5` 走 Azure Responses 路径，换端点基本要改 `core/llm.py`。
- 仓库体量大：`skills_wiki` 14,860 个文件路径、`skills_library` 4,944 个，本轮只 sparse-checkout 了 `core/domains/examples`；两个 skills 目录的内容完整性与 HF 数据集差异**未核**（大仓部分克隆未拉 blob）。
- 会写仓库/外网的子命令不要在生产路径跑：`collect`/`auto-collect` 抓 YouTube/GitHub，`harness-loop`/`evolve` 会改 `domain.yaml`（自动追加 `query_pool`）与提示词，`demo/`/`state/`/`outputs/` 虽在 `.gitignore` 里，仍请用副本。
- `cli.py` 顶部残留旧名「VideoWorldSkills CLI」与 minecraft 示例；只支持 5 个领域，README 的 Quick Start 必须有模型 key 才能跑通。
