# SkillLens

- **定位**：微软 AgentOpt 系列的研究框架，系统研究「模型生成的 agent 技能」全生命周期（经验生成 → 技能抽取 → 技能消费），回答「什么样的技能对目标模型真正有用」。MIT 许可，Python ≥3.10（`pyproject.toml` 要求 `requires-python = ">=3.10"`）。本仓是 `xgx1/SkillLens` fork（当前 HEAD `471e833`，2026-12-02），上游 `microsoft/SkillLens`。

## 入口与用法

- 包入口：`pyproject.toml` 注册 `skilllens = "skilllens.cli:main"`，也可 `python -m skilllens`。
- 三个子命令（`skilllens/cli/__init__.py`）：
  - `skilllens extract`（默认）：从统一 `Trajectory` 经验池抽取技能，输出 `skill_set.json`。
  - `skilllens convert`：把 5 个基准（ALFWorld/BFCL/SEAL-0/SpreadsheetBench/SWE-bench）的原生轨迹转成统一 `Trajectory` 池。
  - `skilllens infer`：跑基准推理，可带 `--skill-set` 注入抽取出的技能。
- 抽取主流程（README Quick Start）：
  ```bash
  # 在可写副本里安装（保持子模块只读）
  cp -r repos/skill-evolution/SkillLens /tmp/SkillLens && cd /tmp/SkillLens
  python3 -m venv .venv && . .venv/bin/activate
  pip install -e .          # 只装核心依赖；基准 extras 见下
  # 通用轨迹池直接喂 extract（无需 convert，格式见下）
  python -m skilllens extract -c configs/example.yaml \
    -i /path/to/experience_pool.json -o output/ \
    --set llm.provider=vllm --set llm.base_url=http://127.0.0.1:10003/v1 \
    --set llm.model=your-model --set llm.api_style=chat \
    --set extraction.method=parallel --set extraction.max_concurrency=4 \
    --max-trajectories 3
  ```
- 输入格式（`skilllens/loader/trajectory_loader.py` 的 `from_generic`，`extract` 对 `{trajectories:[...]}` 或顶层列表直接调用它）：
  `{id, task_name, agent, steps:[{role: system|user|agent|tool, content, tool_calls?, observation?}], final_answer, reward, outcome, benchmark, task_id, metadata}`。
  单文件若不是经验池包裹则走自动格式探测（ATIF / mini-swe-agent / SpreadsheetBench / generic）。
- 输出（`skilllens/cli/extract.py`）：`<output>/<benchmark>/<run_name>/skill_set.json`，另写 `run.log`、`store_history.jsonl`；`run_name` 由方法/批量/模型/输入时间戳拼成。
  `skill_set.json` 的 schema（`skilllens/schema/skill.py`）对齐 Agent Skills 开放标准：`skills[].{name, description, body, references[{filename,content}], scripts[{filename,content}], source_trajectories}`，外加 `extractor_model / extraction_method / extraction_config / metadata`。
- 两种抽取法：`sequential`（单遍）和 `parallel`（逐轨迹提 mode + 分层归并，论文主方法）。抽取过程是 LLM 的 tool-calling 循环，驱动 `SkillStore` 的 `list_skills/view_skill/read_skill_file/add_skill/update_skill/delete_skill/finish_extraction`（`skilllens/extraction/skill_store.py`）。

## 依赖与外部要求

- 核心依赖（`requirements.txt` / `pyproject.toml`）：`openai>=1.0`、`pydantic>=2.0`、`pyyaml>=6.0`、`tenacity>=8.0`、`python-dotenv>=1.0`。
- 模型配置（`skilllens/client/openai_client.py`、`skilllens/config.py`）：`llm.provider` 支持 `openai | azure | vllm | gemini`；`api_style` 默认 `responses`（OpenAI Responses API `/responses`），可显式设 `api_style: chat` 走 Chat Completions 回退。环境变量可覆盖：`OPENAI_API_KEY`、`OPENAI_BASE_URL`、`LLM_MODEL`、`AZURE_OPENAI_API_KEY`、`AZURE_OPENAI_ENDPOINT`（Azure 还依赖 `azure-identity` 的 Managed Identity，非核心依赖）。
- 模型需支持 OpenAI 风格 **tool calling**（抽取靠工具调用落盘技能）。
- 基准 extras（只有跑 `infer/convert` 才需要，抽取不需要）：
  - `alfworld`：`textworld, alfworld, numpy` + `scripts/setup_alfworld.sh` 下载约 180MB 数据。
  - `swebench`：`litellm, typer, rich, jinja2, datasets, platformdirs` + 每任务 Docker 容器。
  - `spreadsheet`：`pandas, openpyxl, tqdm` + 约 1.3GB 数据 + 自建镜像（`sb-executor` 约 14GB、`sb-api` 约 1.2GB）。
  - `bfcl`：`tree_sitter, json5, tiktoken, overrides, tqdm, typer, rich, numpy, pandas, filelock, tabulate, mpmath, sympy`（数据随包内置）。
  - `seal0`：`aiohttp, beautifulsoup4, fastapi, uvicorn, httpx` + Serper（`SERPER_KEY_ID`）/ScrapeDo（`SCRAPEDO_API_KEY`）或微软内部后端。
- 抽取本身不需要 Docker/GPU；`infer` 基准需要各基准的数据、沙箱或工具服务。

## 和 DSH 的关系

- 它解决的是「**从成功/失败的 agent 轨迹里提炼可复用技能**」——正是 DSH 技能自进化缺少的上游环节。它的技能模型直接声明对齐 agentskills.io 的 Agent Skills 标准（`name/description/body` + `references/`、`scripts/`），与 DSH 的 `SKILL.md` 目录格式同源。
- 缺口/需要适配的点：
  1. **轨迹输入**：SkillLens 不认识 DSH 会话格式，需要把 DSH 会话（`~/.dsh/sessions.db` 或导出 JSON）转成 `from_generic` 的 `Trajectory` 经验池（步骤 role/content/tool_calls/observation，outcome 可留空或按是否完成标注）。
  2. **模型接入**：默认 `responses` API，本机路由多数只保证 chat completions；要写死 `llm.provider: vllm` + `llm.base_url` + `llm.api_style: chat`，并确认端点支持 tool calling。
  3. **产物落地**：仓库**没有** SKILL.md 导出器（全包只在注释里提 SKILL.md，`extract` 只写 `skill_set.json`）。需要几十行的适配器把 `skills[]` 写成 `<out>/<name>/SKILL.md`（frontmatter `name/description` + body）以及 `references/<filename>`、`scripts/<filename>`，再放进项目 `.dsh/skills/` 或 `dsh-extensions/skills/` 待人工审。
  4. `skilllens infer` 与 5 个基准是为论文评测服务的，对 DSH 不必接入。

## 建议的 DSH 接入形态

**host 工具插件 `dsh-skilllens`（子进程包装 CLI，独立 venv）**，先于纯 skill 包装：

- `skilllens_extract`：参数 `input`(经验池 JSON 路径，或由插件接受 `trajectories` 内联数组/DSH 会话导出路径并转格式)、`output_dir`、可选 `model`、`base_url`、`api_style`(默认 `chat`)、`api_key_env`、`method`(默认 `parallel`)、`max_skills`、`max_trajectories`、`include_feedback`。返回 `run_dir`、`skill_set_path`、技能清单（name/description/字符数）。
- `skilllens_export_skills`：参数 `skill_set`(JSON 路径)、`out_dir`、可选 `names[]`。把 `skill_set.json` 转成 DSH 可识别的技能目录（`SKILL.md` + `references/` + `scripts/`），返回写出的路径；不自动启用，交由人工/现有安装流程审阅后安装。
- 可选 `skilllens_convert`（接收 DSH 会话导出转通用 Trajectory，参数 `session_ids[]` / `session_db`、`out`），避免依赖第三方导出脚本。
- 第一阶段也可只做 **skill 包装**：一份技能文档说明「导出会话 → 写通用轨迹 JSON → 调 `skilllens extract` → 转 SKILL.md」，不写插件；验证有价值后再升级为 host 工具。
- **优先级：P2（中）**。收益明确（技能抽取算法 + 与 DSH 技能格式接近），但必须先补齐 DSH 轨迹导出与 SKILL.md 导出两个适配器，且抽取要消耗多轮模型调用；不阻塞其它主线。

## 配置项与验收方式

- 配置：抽取用 YAML（模板 `configs/example.yaml`）：`llm.{provider,model,api_key,base_url,api_style,temperature,max_tokens}`、`input.{path,benchmark}`、`output.path`、`extraction.{method,batch_size,merge_group_size,max_concurrency,max_skills,max_skill_chars,max_modes_per_trajectory,include_feedback,meta_skill_guidance}`；CLI `--set key=value` 覆盖。环境变量：`OPENAI_API_KEY`/`OPENAI_BASE_URL`/`LLM_MODEL`。
- 最小验收（不跑基准）：
  1. 拷贝到临时目录建 venv，`pip install -e .`；`python -m skilllens --help` 列出 extract/convert/infer。
  2. 造 1–2 条最小通用轨迹 JSON（`{trajectories:[{id,steps:[{role:'user',content:'...'},{role:'agent',content:'...'}]}]}`），按上面的 `extract` 命令指向本机 OpenAI 兼容端点，`--set extraction.method=parallel --set extraction.batch_size=1 --set extraction.max_skills=2 --set extraction.max_concurrency=1 --max-trajectories 1`。
  3. 断言：退出码 0；`<output>/<benchmark>/<run_name>/skill_set.json` 存在且 `skills` 非空；每条 skill 有 `name/description/body`；`store_history.jsonl` 有操作记录。
  4. 适配器验收：用 `skilllens_export_skills` 导出后 `ls <out>/<name>/SKILL.md`，frontmatter 可被 DSH 技能加载器识别（仅落盘，不写 `~/.dsh/skills`）。

## 未验证与风险

- 本轮**只读源码与 README，未安装、未调用模型、未实跑**；以上验收命令是按入口/参数拼出的计划。
- **源码读出的缺陷**：`skilllens/cli/extract.py:127` 访问 `cfg.extraction.snapshot_interval`，但 `skilllens/config.py` 的 `ExtractionConfig` 没有该字段（pydantic 默认忽略未知键），`method=sequential` 会 `AttributeError`。建议只用 `parallel`，或接入时在适配器/补丁里修掉（仓库只读，不在子模块改）。
- 默认 `api_style=responses`，对只支持 Chat Completions 的本机端点会失败；未验证本机路由是否支持 Responses API 和完整 tool calling。
- 没有内置 SKILL.md 导出与 DSH 会话导入，适配器工作量需另估；抽取质量依赖轨迹质量与模型能力，论文指标未在本机复现。
- 子模块是 `--filter=blob:none --sparse` 部分克隆，本次仅 sparse-checkout 了 `skilllens/ scripts/ configs/ data/meta_skills/`；其余基准数据未拉全。
