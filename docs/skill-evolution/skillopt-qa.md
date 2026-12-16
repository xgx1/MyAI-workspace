# skillopt-qa

- **定位**：SkillOpt 的「精简、忠实重实现」教学版（作者 joshhu，★57，Python ≥3.10）。只做一件事：在 **HotpotQA 多跳问答**上训练一份自然语言技能 `best_skill.md`——文本空间优化器，不微调权重，整套 trainer/optimizer/evaluator 只有 832 行，可读性极高。README 声称 MIT，但仓库里**没有 LICENSE 文件**（以 README 声明为准）。

- **入口与用法**（全部走 `uv`，项目规范禁止直接用 pip）
  ```bash
  uv venv && uv pip install -e ".[dev]"
  cp .env.example .env          # OPENAI_API_KEY=EMPTY 即可（本机服务忽略 key）
  # 1) 数据：HotpotQA -> data/hotpotqa/{train,val,test}/items.json
  uv run skillopt-download --out data/hotpotqa --n-train 64 --n-val 64 --n-test 200
  # 2) 训练（产物在 outputs/<run_name>/）
  uv run skillopt-train --config configs/hotpotqa/default.yaml \
      --split-dir data/hotpotqa --out-root outputs
  # 3) 测试（完全离线，注入 fake LLM，无网络无服务）
  uv run pytest
  ```
  - 训练常用覆写：`--target-model`、`--base-url`、`--optimizer-model`、`--num-epochs`、`--batch-size`、`--val-size`、`--workers`、`--metric {em,f1}`、`--no-test`。
  - 产物：`outputs/<run_name>/best_skill.md`（唯一可部署物）、`history.json`（每步 train/val、接受/拒绝）、`skills/skill_vXXXX_{seed,accept,reject}.md`、`steps/step_XXXX.json`、`test_result.json`。
  - 部署方式：`best_skill.md` 本身就是一段文字，拼到任意 QA agent 的 system prompt 里（见 `skillopt/agent.py` 的 `BASE_INSTRUCTIONS` + `# Skill\n{skill}`）。
  - 一次训练步骤（`skillopt/trainer.py` 的 `Trainer.fit`）：`agent.run_batch`（ThreadPoolExecutor 并行 rollout）→ `evaluator.evaluate`（HotpotQA 风格归一化 EM）→ `optimizer.propose_skill` 提一次**有界编辑** → val 集重跑，`cand > best + min_improvement` 才接受；连续 `patience` 次拒绝即早停；`optimizer` 记住最近 3 个被拒版本，接受后清空。

- **依赖与外部要求**
  - `pyproject.toml`：`openai>=1.40`、`datasets>=2.19`、`pyyaml`、`tqdm`；dev 加 `pytest`/`pytest-cov`；`serve` extra 是 `vllm>=0.6`（注释说见 `scripts/serve_vllm.sh`，但 `scripts/` 里只有 `download_data.py`、`train.py`、`__init__.py`——**该脚本不存在**）。
  - 模型端点：任意 **OpenAI 兼容 chat** 端点，不需要 GPU 包。`configs/hotpotqa/default.yaml` 里 `base_url: http://localhost:8081/v1`（README 写的却是 `localhost:8080`，属文档漂移），`target_model`/`optimizer_model` 都是 `gemma-4-26b`（最近一次提交就叫 `gemma4`，README 举例还是 `qwen3.6-27b`）。**两个 model 字段必须等于服务 `/v1/models` 回报的 served-model-name**，否则调用失败。
  - API key：从 `cfg.api_key_env`（默认 `OPENAI_API_KEY`）读，本机服务给任意非空值即可。
  - `enable_thinking: false` 通过 `extra_body.chat_template_kwargs` 关闭思考（vLLM 扩展；OpenAI/严格网关可能 400，要按端点调）。
  - 数据：HotpotQA 经 `datasets` 从 HuggingFace 下载（`--hf-config distractor|fullwiki`），需要网络；train/val 取自 HotpotQA train，test 取自 validation。

- **和 DSH 的关系**
  - 它解决的是「技能优化到底怎么做才不是瞎改」的**最小可信实现**：验证门、拒绝记忆、慢更新、有界编辑四个机制都在 200 行内可读，且测试用 fake LLM 断言语义（只有当技能里出现 `step by step` 时 agent 才答对，optimizer 恰好提议这句话）——这对 DSH 内部要写「技能自进化」逻辑时是最省的参考模板。
  - 但它**不是给 DSH 用的生产工具**：绑定 HotpotQA + EM/F1 + 单文件技能，没有 skill 目录、没有会话 harvest、没有多技能、没有 MCP/插件面。
  - 要接进 DSH 需要三处适配：① `skillopt/llm.py` 的 `base_url` 指向 DSH 的网关/任意 OpenAI 兼容端点（本机 auto-router 是 `http://127.0.0.1:10003/v1`，模型名要按该服务实际可用名填）；② `skillopt/agent.py` 的 `BASE_INSTRUCTIONS` 换成读 DSH 的 `SKILL.md`（现在技能是直接注入 system prompt 的字符串）；③ 数据/评分换成 DSH 的真实任务集（HotpotQA 的 EM/F1 跟技能质量没有直接关系）。
  - 反过来说，如果只是要「拿一个真实的小基准验证某份 skill 有没有变好」，它开箱即用（需要端点 + 网络下载数据），比 SkillOpt 轻得多。

- **建议的 DSH 接入形态**
  - **仅参考 / 基准库（推荐，优先级最低）**：不装插件、不进 `~/.dsh`，在 `~/.dsh/tmp/` 建独立 venv 或直接用 `uv run` 按需跑；把它当「验证门 + 拒绝缓冲」的算法模板，真要做 DSH 侧实现时照抄逻辑。
  - 可选：把 `skillopt/trainer.py` + `optimizer.py`（合计 251 行）抽成一个 DSH 内部脚本，接 DSH 的 skill 库与自动评测；不建议做成 host 工具插件（暴露面小、HotpotQA 依赖重、还要 HF 下载）。
  - 不建议把它当 MCP server：没有 server 代码，也没有服务接口。

- **配置项与验收方式**
  - 装：`cd repos/skill-evolution/skillopt-qa && uv venv && uv pip install -e ".[dev]"`（本机是否装了 `uv` 未验证，`command -v uv` 先看）。
  - 配置：`cp .env.example .env`；改 `configs/hotpotqa/default.yaml` 的 `model.base_url` / `target_model` / `optimizer_model`；`curl $BASE/v1/models` 核对模型 id 完全一致。
  - **零依赖验收（推荐先跑这个）**：`uv run pytest` → 4 个测试文件应该全绿，全程无网络、无 API 花费（`tests/test_trainer_functional.py` 的 `FakeLLM` 就是为此写的）。这是判断「仓库本身能不能用」最便宜的一步。
  - 端到端验收：`uv run skillopt-download ...`（需 HF 网络）→ `uv run skillopt-train --config ... --split-dir data/hotpotqa --out-root outputs --num-epochs 2 --batch-size 4 --val-size 8` → 看 `outputs/<run>/best_skill.md` 与 `history.json` 的 ACCEPT/reject 序列，最后 `test_result.json` 有 EM/F1。
  - 产出验证：`head -40 outputs/<run>/best_skill.md` 应是技能文字（不是 JSON/报错），`history.json` 里至少一条 `accepted: true` 才算门禁真的放行过。

- **未验证与风险**
  - 未安装、未跑 `pytest`、未连端点；以上来自 README / CLAUDE.md / 源码阅读。`uv` 是否在本机可用、HF 能否直连、`datasets>=2.19` 的下载行为都未实测。
  - 文档漂移：README 端口 `8080` vs 配置 `8081`、README 模型 `qwen3.6-27b` vs 配置 `gemma-4-26b`；`scripts/serve_vllm.sh` 被 pyproject 注释引用但不存在。照 README 原样跑大概率连不上。
  - 本机没有本地大模型（已清空），端到端必须临时起 vLLM（需要显存）或换成外部 OpenAI 兼容服务——后者要注意 `chat_template_kwargs` 可能被 400 拒绝。
  - eval 只有 HotpotQA EM/F1，技能「变好」不等于 DSH 实际任务变好；±1 分波动（README 自己写了）意味着小样本结论不可靠。
  - 许可证只有 README 声明，无 LICENSE 文件；若计划在本仓分发/派生，需要先向作者确认。
