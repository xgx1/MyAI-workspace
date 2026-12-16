# EvalOpt

- **定位**：微软 AgentOpt 系列，用**成对人类偏好**演化开放式任务的评测器（evaluator），不改模型权重；产出可复用的 JSON evaluator spec（任务表 → 观察 → 偏好程序），对单个输出做逐点打分。MIT 许可，Python ≥3.10。本仓是 `xgx1/EvalOpt` fork（当前 HEAD `ac8d3a0`，2026-12-09），上游 `microsoft/EvalOpt`。

## 入口与用法

- 无 `pyproject.toml`/console script，全部是脚本（每个脚本 `sys.path.insert(0, repo_root)` 后 import `evalopt`），在仓库根执行：
  ```bash
  cp -r repos/skill-evolution/EvalOpt /tmp/EvalOpt && cd /tmp/EvalOpt
  python3 -m venv .venv && . .venv/bin/activate
  pip install -r requirements.txt pytest
  export EVALOPT_BASE_URL="http://127.0.0.1:10003/v1"   # 任意 OpenAI 兼容端点
  export EVALOPT_API_KEY="..."                          # 未设时回退 OPENAI_API_KEY
  export EVALOPT_MODEL="your-model"                      # 默认 gpt-4o
  # 1) 偏好采集（可选：已有 pairs 跳过）
  python scripts/mine.py select --config configs/mining.example.json --out runs/mining
  python scripts/mine.py ingest --out runs/mining --answers answers.jsonl
  # 2) 演化评测器
  python scripts/evolve.py --seed configs/t2i_seed.json --pairs runs/mining/pairs.jsonl \
    --out runs/t2i --discover 3
  python scripts/trim.py --evaluator runs/t2i/final.json --out runs/t2i/trimmed.json
  # 3) 在留出集上对比评测器（第一个是基线）
  python scripts/evaluate.py --evaluator configs/t2i_seed.json \
    --evaluator runs/t2i/final.json --pairs heldout.jsonl --cache runs/eval
  # 4) 用演化后的 critique 指导改写（可选）
  python scripts/refine.py --inputs in.jsonl --out rev.jsonl --evaluator runs/t2i/final.json \
    --cache runs/refine --domain "image caption"
  ```
- 脚本参数（源码 `scripts/*.py`）：
  - `evolve.py`：`--seed --pairs --out` 必填；`--fit 1500 --check 1000 --confirm 1500`、`--steps 12`、`--max-steps 4`、`--discover 0|K`、`--domain`、`--model`、`--effort`、`--workers 64`、`--resume-from`、`--exclude`、`--split-seed`、`--prior-validations`；重跑同一 `--out` 断点续跑。
  - `evaluate.py`：`--evaluator`（可多次）、`--pairs`、`--cache`、`--workers`。
  - `mine.py` 子命令：`select --config --out [--workers]`、`ingest --out --answers [--raters]`。
  - `refine.py`：`--inputs --out --cache [--evaluator --model --effort --domain --top --same-length --workers]`。
  - `trim.py`：`--evaluator --out`。
- 数据格式（README + `evalopt/data.py`）：
  - 偏好对 JSONL：`{"pair_id", "input_id", "task", "winner": {"content"|"images":[...], "content"?}, "loser": {...}, "human_share"?(0–1，仅评测用), "task_images"?: [...]}`。
  - 采集池 JSONL：按任务分组 `{input_id, task, candidates:[{content|images}...]}`；标注答案：`{question_id, rater, answer: A|B|tie, adjudicator}`。
  - 评测器 spec JSON（`evalopt/evaluator.py` 顶部注释）：`{name, model?, effort?, sheet:{purpose, fields}, groups:[{name, view_px, fields}], retired, program:{rules}}`；示例 `configs/t2i_seed.json`（文生图）。
- 输出（`--out` 下）：`final.json`（验证选出的最佳评测器）、`state.json`（方向/尝试/检查/验证记录）、`cache/`（任务表、观察、调用缓存，可复用）。

## 依赖与外部要求

- 依赖很少（`requirements.txt`）：`requests>=2.31`、`numpy>=1.24`、`pillow>=10.0`；测试需 `pytest`（`pytest.ini` 设 `pythonpath=.`、`testpaths=tests`）。无 Docker、无 GPU。
- 模型端点：任意 OpenAI 兼容 `/chat/completions`，**必须支持 `response_format: {type:"json_schema", json_schema:{strict:true,...}}`**；候选含图片时还需视觉输入。请求失败退避重试 6 次、超时 600s；401/403 抛 `AuthError` 终止整次运行（`evalopt/llm.py`）。
- 并发上限：`EVALOPT_MAX_CONCURRENCY`（默认 32，进程级信号量）。
- 计算量：演化默认 FIT/CHECK/CONFIRM 各 1500/1000/1500 对；`--discover K` 的每个 screen 约 300 次解释调用 + 每个 pilot/FIT/CHECK 输出一次 judge 调用（README）。小数据必须调小 `--fit/--check/--confirm/--steps`。

## 和 DSH 的关系

- 它解决「**开放式输出（文案/图/网页/幻灯片/报告…）没有客观答案，如何从少量人类偏好里演化出一个可解释、可复用的打分器**」。对 DSH 的意义：
  1. 可以用它给技能产出/回复质量构造领域评测器（可作为 skill 评估、交付质检、rubric 演化的一环），而不是技能检索器或技能优化器。
  2. 演化后的 spec 是普通 JSON，推理时只需 `Evaluator.load(spec)` → `sheet(task)` → `observe(task, sheet, candidate)` → `score(sheet, obs)` / `critique(sheet, obs)`（`evalopt/evaluator.py`），很适合包成 DSH 工具。
- 需要适配的点：
  1. **模型端点**：`EVALOPT_*` 环境变量指到 DSH 可用的兼容端点；要确认其支持 strict JSON-schema（本机路由未实测）。
  2. **单输出打分入口**：仓库只有批量脚本（`evaluate.py` 面向 pairs、演化面向训练），没有「给单任务+单输出打分」的 CLI；需要薄包装调用 `Evaluator` 类。
  3. **偏好来源**：`mine.py select` 只出盲评问题 JSONL，答案目前靠外部标注工具/人；DSH 可把问题接到 GUI 的 `ask_user_question` 或人工流程收集，再 `ingest`。
  4. 演化/采集是重离线任务（多小时/大量调用），不适合放进同步对话工具里直接等。

## 建议的 DSH 接入形态

**host 工具插件 `dsh-evalopt`（薄包装库/子进程）**，按需分两档：

- 常驻小工具：`evalopt_score`
  - 参数：`spec`（evaluator JSON 路径）、`task`（任务文本）、`candidate`（`{content?: string, images?: string[]}`）、可选 `task_images[]`、`cache_dir`。
  - 行为：`Evaluator.load → sheet → observe → score`，返回 `{score, report, critique, observations}`；env 用 `EVALOPT_BASE_URL/API_KEY/MODEL`（可指向 DSH 现有路由）。
- 离线重工具：`evalopt_evolve`
  - 参数：`seed`、`pairs`、`out`、可选 `fit/check/confirm/steps/max_steps/discover/domain/model/effort/workers`；实现为子进程跑 `scripts/evolve.py`（做后台 job，不阻塞会话），返回 `final.json` 路径。
- `evalopt_evaluate`：参数 `evaluators[]`、`pairs`、`cache`、`workers`，子进程跑 `scripts/evaluate.py` 返回对比指标文本。
- `evalopt_mine_select` / `evalopt_mine_ingest`：参数同脚本；用于生成盲评问题与汇总答案。
- **优先级：P2（中）**。`evalopt_score` 实现成本最低、可先落地验证端点兼容性；演化与采集默认成本高，作为可选离线工具或先仅参考其 spec 格式与 rubric 设计。

## 配置项与验收方式

- 配置（全部环境变量，`evalopt/llm.py`）：`EVALOPT_BASE_URL`（默认 `https://api.openai.com/v1`）、`EVALOPT_API_KEY`（回退 `OPENAI_API_KEY`）、`EVALOPT_MODEL`（默认 `gpt-4o`）、`EVALOPT_MAX_CONCURRENCY`（默认 32）。spec 内 `model`/`effort` 可逐评测器覆盖；`--model/--effort` 覆盖演化 agent。
- 最小验收（离线，先用模拟模型）：
  1. 拷贝到临时目录建 venv，`pip install -r requirements.txt pytest`；`python -m pytest` 应全过（`tests/test_core.py` 44 个 + `tests/test_mining.py` 4 个用例，测试内文件头写明用 simulated model、不访问 API）。
  2. `python scripts/evolve.py --help`、`python scripts/evaluate.py --help` 正常输出参数。
- 联机最小验收：
  1. 造 2–4 条文本偏好对 JSONL（`winner/loser` 用 `content`），先用 `configs/t2i_seed.json` 或按 `tests/test_core.py` 里的 `SPEC` 写一个纯文本 seed；`export EVALOPT_BASE_URL=... EVALOPT_API_KEY=... EVALOPT_MODEL=...`。
  2. `python scripts/evaluate.py --evaluator <seed.json> --pairs pairs.jsonl --cache /tmp/evalopt-cache --workers 2`：能返回 `vote-weighted agreement/accuracy` 说明端点支持 strict JSON-schema；若 400/401 则是端点不兼容或凭据问题。
  3. `evalopt_score` 适配器：对一条 `candidate.content` 调用返回数值分数与 `critique`。

## 未验证与风险

- 本轮**只读源码与 README，未安装、未实跑 pytest、未调用模型**。测试「无需 API」来自 README 与测试文件中的 `fake`/monkeypatch 结构（源码可见），实际运行结果未验证。
- 最大不确定性：本机 OpenAI 兼容端点是否支持 `response_format` 的 `json_schema` strict 模式；若不支持，需在适配器侧换成兼容模型/端点，或修改 llm 客户端（仓库只读，改在 fork 或包装层）。
- 演化/采集的时间与 token 成本高（默认数千对、每个 screen 数百调用）；`configs/t2i_seed.json` 面向图像，其他领域要自写 seed 与 `--domain`，且需要足够多的人工偏好标签。
- 仓库无打包元数据、脚本硬编码 `sys.path` 指向仓库根，包装时需固定 `cwd` 或改成 `PYTHONPATH`；缓存目录不指定会散落各 run。
- 子模块是部分克隆，本次 sparse-checkout 了 `evalopt/ scripts/ configs/ tests/`；`site/`、`docs/` 未拉全。
