# GDPevo

- 定位：在**真实企业任务**上量「agent 自进化（自己总结经验/技能）到底有没有用」的基准——240 个任务 / 24 个任务组，覆盖 CRM、ERP、金融、医疗、法律、数据分析、工程运营；每组一套共享业务环境 + 5 个训练任务 + 5 个保留测试任务，四种模式 `base` / `fewshot` / `self` / `reflect-3` 对比。许可证 Apache-2.0（LICENSE 首行为 Apache License 2.0），主语言 Python（任务环境是 stdlib HTTP 服务）+ Markdown/YAML（工作区与规范）。上游 `Prism-Shadow/GDPevo`，arXiv 2608.03764，fork 在 `repos/skill-evolution/GDPevo`（commit `5082a77`，partial clone）。
- 一句话区别：**它没有可执行的评测程序**。仓库给你的是数据 + 一组「用 agent 打开这个目录、照 README 的 prompt 干活」的工作区；编排逻辑写在文档里，执行者是 Codex / Claude Code 这类 CLI agent。

## 入口与用法

入口是「把目录交给 agent + 发一句固定 prompt」，不是命令行：

- `data/task_groups/task_group_00X/`：`task_group.yaml`（索引：场景、env 文件清单、train/test 任务路径、评分目标）+ `env/`（共享业务环境，Dockerfile + `server.py` + `generate_data.py` + `judge_api.py` + `endpoints.txt`）+ `train_tasks/001..005/`、`test_tasks/001..005/`，每个任务 `input/prompt.txt` + `input/payloads/answer_template.json` + `output/answer.json`（参考答案）+ `eval/eval.sh`（规则评测器）+ `notes/notes.md`。
- `evaluation/eval_workspace/<框架>/`：正式评测工作区，已提供 `claude_code`、`codex`、`claude_code_deepseek_v4_pro`（Anthropic 兼容端点的样板）、`claude_code_glm_5_2`、`claude_code_kimi2_6`、`panofy` 及中文镜像，外加 `codex_skill_creator_comparison`（五种 skill creator 的受控对比，带 `configs/models/*.yaml`）。目录结构固定：`guides/`（流程/模式/指标/报告格式）、`task_group/`、`skills/`、`runs/`、`original_traces/`、`scratch/`、`report/`，其中后四个默认是空目录，要自己 stage。
- `data_construction/Stage_1..3/`：造数据集的三阶段工作区（场景发现 → 任务组合成 → 质量过滤），对 DSH 当前需求用不上，但「怎么造一个可信任务组」的 guide 值得抄。

评测流程（`evaluation/eval_workspace/claude_code/README.md` + `guides/workflow.md`）：

1. 起环境：按 `task_group/<id>/env/Dockerfile` 建镜像，在按 owner/run 命名的 Docker bridge 网络上以别名 `task-env` 起容器，`TASK_ENV_BIND=0.0.0.0`、`TASK_ENV_PORT=9000+组号`，**不发布宿主端口**；用一个一次性容器 `GET /health` 验证。
2. 生成技能：每个非 base 模式生成 3 份独立技能包（干净上下文各跑一次），落 `skills/<condition>/<condition>_attempt_0N/SKILL.md`。
3. 跑测试：`runs/<condition>/<test_task>/attempt_0N/`，每个测试任务每模式独立跑 3 次；技能模式下 solver 用同编号的技能包。
4. 打分聚合：调 `eval/eval.sh` 得单次分，按 `acc@3` + population `std@3` 聚合并汇总 token / 轮次 / 工具调用 / 成本，写 `report/<task_group_id>.yaml`。

实际起一个 agent 的容器内命令（`CODEX_ORCHESTRATOR.md` L48-64）：

```bash
CLAUDE_CONFIG_DIR=/tmp/gdpevo-claude-config claude -p --permission-mode bypassPermissions \
  --session-id "$CLAUDE_SESSION_ID" "$PROMPT"
```

启动 prompt 形状（`README.md` 末尾）：`Please evaluate task_group/<task_group_id> using README.md and guides/. Model: <model>. ...`。

## 依赖与外部要求

- Docker：必需。环境镜像 `python:3.12-slim`，`ENTRYPOINT ["/app/setup.sh"]`，依赖全在 stdlib（`http.server`），`generate_data.py` 固定种子（本组 41001）保证可复现。
- 一个装在容器里的 agent CLI：默认 `claude`（Claude Code）或 `codex`；模型/端点来自该 CLI 的配置，不是仓库里的代码——`claude_code_deepseek_v4_pro/README.md` 就是靠 `ANTHROPIC_BASE_URL=https://api.deepseek.com/anthropic` + `ANTHROPIC_MODEL=...` 把 Claude Code 指到 DeepSeek 的。**这条对 DSH 很重要：换执行器不需要改数据，只需要换那个命令行。**
- `.env`（每个工作区一份，`.env.example` 已给）：`GDPEVO_RUN_OWNER`、`TASK_ENV_BIND=0.0.0.0`、`TASK_ENV_PORT=9001`、`GDPEVO_ENV_BASE_URL=http://task-env:9001/`、`GDPEVO_JUDGE_PATH=/api/judge`。`.env` 被 gitignore，仓库里不含任何 key。
- git-lfs：只有 `task_group_022/env/atlas_baseline.sqlite3` 走 LFS（`.gitattributes`），其余任务组是普通二进制/JSON；本机 `git-lfs` 在。
- 数据取用：partial clone，默认只有顶层。要某一组得 `git sparse-checkout add data/task_groups/task_group_00X`（本次只取了 001，4.5MB 级）。

## 和 DSH 的关系

它回答的正是 DSH 技能体系最缺的那个问题：**「把这批经验写成 SKILL.md 塞给 agent，换个没见过的同类任务还能不能涨分」**。四个模式刚好对应 DSH 可以复用的四种技能来源：`base`（无技能基线）、`fewshot`（照抄带答案的示例）、`self`（只给输入+环境，自己总结 SOP —— 相当于 DSH 的「做题后自动沉淀技能」）、`reflect-3`（只用训练集的 judge 分数迭代，不泄露答案 —— 相当于「技能迭代 + 有限反馈」）。

两个设计细节值得直接搬进 DSH：

- **训练态 judge 只对 train 开放**（`POST /api/judge` 返回 `correct` / `score` / `scope: train_only`，拒绝 test task id），测试态必须关掉——这就是「评测信号不能泄进被测任务」的最小实现。
- **污染判据写死**：solver 只挂 `/work` 一个目录，看到 `env/`、别人的 attempt、测试答案就写 `contamination_report.txt` 并作废重跑。

接入 DSH 需要做的适配（都是「换执行器 + 换指标源」，不用动数据）：

1. 容器内 agent 从 `claude -p ...` 换成 `dsh --profile headless --json "$PROMPT"`（headless bundle 已确认支持 `--json` 事件流、`--permission-mode`、`--add-dir`、从启动环境或 `.env` 取 key）。`CODEX_ORCHESTRATOR.md` 里关于 `CLAUDE_CONFIG_DIR` / session-id 的段落对 DSH 无效，要换成 DSH 的 session id 语义。
2. 技能注入：GDPevo 把技能包整体挂到 `/work/skill/` 并在 prompt 里点名读 `skill/SKILL.md`。DSH 侧要么保持这个「prompt 点名」方式（最省事、与 DSH 技能格式兼容——都是 `SKILL.md` + frontmatter），要么用 `--add-dir` 指到项目 `.dsh/skills`。
3. 指标：`guides/metric_and_scoring.md` 的 token 统计规则是**按 Claude Code session JSONL 的 `message.id` 去重**（input/cache 各条重复、output 累积），换成 DSH `--json` 事件必须重写这段聚合，否则成本/轮次数全是错的。轮次和工具调用数同理。
4. 编排者：README 假设主 agent 是 Codex。DSH 里等价物是「一个会话 + 一份工作区 README + 一条启动 prompt」，不需要新代码。

## 建议的 DSH 接入形态

**第一轮结论：仅参考 / 基准库 + 一份 DSH 版工作区模板，优先级 P2（低于 SkillOpt/SkillLens 这类写侧工具）。**

- 不做 `dsh-gdpevo` host 插件：没有可包的 API，插件壳只会变成「一个必须由模型照文档执行的流程」，不如直接给工作区。
- 建议产出物（第二轮再做）：`skills/gdpevo-eval/`（DSH 技能），正文 = 一份把 `eval_workspace/claude_code` 改写成 DSH 版的流程（stage 规则、网络命名、四种模式、污染判据、报告格式），配套 `scripts/run_gdpevo.sh` 只做三件事：`docker build` 环境、`docker run --network <n> dsh --profile headless --json`、调 `eval/eval.sh`。把 token 聚合换成读 DSH 的 `--json` 事件。
- 短期最实际的用法：**拿 1 个任务组当「技能有没有用」的外部对照**，和 SkillLearnBench 二选一即可——GDPevo 更贴近 DSH 的真实场景（多步、读写业务系统、输出结构化 JSON），但单组成本更高；SkillLearnBench 便宜、verifier 更硬。

## 配置项与验收方式

最小验证（不接 DSH，先证明环境和评测器能跑通）：

```bash
cd repos/skill-evolution/GDPevo
git sparse-checkout add data/task_groups/task_group_001   # 已取则跳过
cp evaluation/eval_workspace/claude_code/.env.example evaluation/eval_workspace/claude_code/.env
# 填 GDPEVO_RUN_OWNER；TASK_ENV_PORT 用 9001（9000+1）
docker build -t gdpevo-tg001 data/task_groups/task_group_001/env
docker run -d --name gdpevo-env-001 -e TASK_ENV_BIND=0.0.0.0 -e TASK_ENV_PORT=9001 -p 127.0.0.1:9001:9001 gdpevo-tg001
curl -s http://127.0.0.1:9001/health && curl -s http://127.0.0.1:9001/api/manifest | head -c 300
```

评测器自检（不用花模型钱的关键一步）：把参考答案当提交打分，应得满分。

```bash
cd data/task_groups/task_group_001/test_tasks/001 && bash eval/eval.sh   # 按其入参约定喂 output/answer.json
```

接 DSH 后的验收：`base` 模式下 test_001 跑一次 `dsh --profile headless --json`，得到 `answer.json` → `eval.sh` 出分 → 与仓库已发布的 `experiments/claude_code_*` 里同任务的分数量级对得上（不同模型不必同分，但 0 分或异常高分都说明 stage 或评测器没对齐）。

## 未验证与风险

- **本轮零实跑**：没建过环境镜像、没跑过 eval.sh、没跑过任何 agent 容器。结论来自 `README.md` / `README.zh.md` / `data/README.md` / `evaluation/README.md` / `evaluation/eval_workspace/claude_code/{README.md,CODEX_ORCHESTRATOR.md,guides/*.md,.env.example}` / `task_group_001/{task_group.yaml,env/*,test_tasks/001/*}`。
- **没有代码入口**：整个评测靠「模型按文档执行」。这既是优点（换框架容易）也是最大风险（步骤多、易漂），任何一步（网络命名、不挂 `env/`、三次 attempt、judge 只在 reflect）漏了，结果就不可比且没人会报错。真要用必须把流程脚本化。
- 工作区的 `task_group/`、`runs/`、`skills/`、`original_traces/`、`report/` 都是空目录，第一次跑要自己 stage；仓库里不带任何已完成产物。
- 成本：单组一次正式评测 = 9 次技能生成 + 5 测试任务 × 4 模式 × 3 attempt = 60 次 solver 运行，还要 3 次重复实验才有 std；`claude_code` 工作区的已发布结果显示单 attempt 14-23 轮、20-36 次工具调用，费用按美元计。DSH 接入后这仍然是「一次几百块钱」的活，别当日常门禁。
- 指标口径绑死 Claude Code 轨迹格式（token 去重、轮次、工具调用都从 session JSONL 里抠），但这些数字在报告里是主要卖点，换 DSH 后必须重写并重新标定，否则「DSH 更省钱」之类的结论没依据。
- `task_group_022` 依赖 git-lfs 对象；partial clone + sparse-checkout 组合下要确认 LFS smudge 有跑（`git lfs ls-files`）。
- 数据本身来自 GDPval / SOP-Bench 一类真实岗位数据的改写，含虚构企业数据；`env.state_mode` 有 `read_only`（001 组就是），可复现性好，但别把真实凭据塞进 `.env`（`.env` 是 gitignore 的，仓库 `.gitignore` 还排除了 `docs/` 与 `export/`）。