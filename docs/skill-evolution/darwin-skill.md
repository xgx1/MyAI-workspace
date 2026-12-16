# darwin-skill（达尔文.skill 3.0）

## 定位

- **一句话**：把 Agent Skill 当可训练资产做「评估 → 改进 → 实跑 → 盲评 → 保留/回滚」的棘轮式进化方法论；核心交付是一份 SKILL.md（主 agent 按流程派子 agent），外加一个零依赖的确定性裁决脚本 `scripts/darwin.py`。
- **许可证**：MIT（Copyright 2026 alchaincyf 花叔）。
- **语言**：方法论为 Markdown / Agent Skill 指令；脚本为 Python 3（仅标准库，无 `pyproject.toml` / `setup.py` / `package.json` 等包清单）；可选截图脚本为 Node ESM。
- **版本 / 来源**：SKILL.md metadata `version: 3.0.3`；fork `xgx1/darwin-skill`，HEAD `92669bde`（2026-12-11，`v3.0.3`），上游 `alchaincyf/darwin-skill`（★7.3k）。仓库只读，本次未改动、未 diff fork 与上游（本地无 upstream ref）。
- **目录**：`SKILL.md`（358 行流程与 rubric）、`scripts/darwin.py`（417 行，三个子命令）、`references/eval-protocol.md`（执行者/评委/触发测试 prompt 与六陷阱）、`references/runtime-neutrality.md`（runtime 中立性红灯扫描）、`references/v3-evidence.md`、`templates/result-card.html`、`test-prompts.json`（自测用 4 条 dev/holdout 题）、`assets/`（宣传图）。

## 入口与用法

三种用法都由主 agent 读 `SKILL.md` 触发（用户说「给所有 skill 体检 / 评估 xx / 优化 xx / 复测 xx」）：

| 用法 | 做什么 | 成本（文档口径） |
|---|---|---|
| 体检 | 只跑 E0 脚本，出排序表 | 约等于零 token |
| 评估 | Phase 0–2：建测试集 → 带 skill 与裸跑各跑一遍 → 1 评委盲评 → 9 维读评，不改文件 | 约 2D+2 个子 agent（D=开发集条数） |
| 进化 | Phase 0–5：最多 3 轮、每轮一个假设 → 实跑 → 3 评委盲评 → `tally` 裁决 → 留出集验收 → 报告 | 约 25 次子 agent |

确定性脚本（全部离线、stdout 输出；`check` 只读，`pair`/`tally` 只写 `--out` / `--key` 指定路径）：

```bash
# E0 体检：frontmatter、description 路由线索、正文行数、引用可达、密钥/个人路径/危险命令、软化措辞
python3 scripts/darwin.py check <skill目录或装着多个skill的上级目录> [--json] [-v] [--top 10]

# 盲评配对：把两组产出随机标成 A/B，去掉 transcript.md 并抹掉能看出来历的路径
python3 scripts/darwin.py pair --a W/runs/x --b W/runs/s0 --out W/blind/lift --key W/keys/lift.json --judges 1 --redact W [--seed 1]

# 计票与棘轮裁决：输出 keep / revert；给 --old-skill/--new-skill 才做棘轮体积裁决
python3 scripts/darwin.py tally --key W/keys/lift.json --votes W/votes/lift --old-skill old/SKILL.md --new-skill new/SKILL.md

# 成果卡片截图（可选）：需 playwright/playwright-core + chromium
node scripts/screenshot.mjs /abs/path/card.html /abs/path/card.png --no-open
```

实验工作目录约定（`references/eval-protocol.md`）：`W/s0` 原始快照、`W/runs/{x,s0,s1,...}/<testid>/` 产出、`W/blind/<轮次>/jN/` 盲评材料、`W/keys/<轮次>.json` 密钥、`W/votes/<轮次>/jN.json` 投票。工作目录不要建在任何 skills 目录下（会被 runtime 当成新 skill 扫描）。

## 依赖与外部要求

- **Python**：3.x 即可，仅标准库（`argparse/json/random/re/shutil/statistics/sys/pathlib`），无第三方包。本机 `python3` 3.14.10 已实跑通过。
- **Node**：仅成果卡片截图需要（本机 v26.14.0）；`screenshot.mjs` 需要 `playwright` 或 `playwright-core`，找不到会报错提示安装。不截图则完全不需要 Node。
- **模型 / API key**：脚本本身不联网、不调模型。评估与进化的模型开销来自「独立子 agent 执行任务 + 独立评委盲评」，由宿主 runtime 的 subagent 能力承担；DSH 里有 `subagent` / `subagent_fork` / `workflow` 可用。
- **git**：进化模式要求目标 skill 在 git 仓库内（建 `auto-optimize/YYYYMMDD-HHMM` 分支、每轮 `git commit`，回滚用 `git revert` 保留历史）；不在仓库时退回带时间戳的目录备份。
- **运行时文件**：`results.tsv` 写在 **SKILL.md 同目录**（9 列表头，`.gitignore` 已忽略）；`.last-update-check` 也是同目录，由「版本检查」节读/写（内容是 `off` 可关；到期时会跑 `git -C <skill目录> ls-remote --tags --refs --sort=-v:refname origin 'v*'`，只读远端标签）；可选 `test-prompts.json` / `trigger-tests.json` 放技能目录。
- **外部服务**：无。测试任务若会产生对外动作（发布、推送、发消息、花钱），流程要求不自动执行、列进「未验证」。

## 和 DSH 的关系

- **解决什么**：DSH 已有 ~325 个技能软链在 `~/.dsh/skills/`（`dsh-extensions/install-skill.sh` 从 `dsh-extensions/skills/<组>/...` 等三源软链过来，全部技能对模型可见），但缺「这个 skill 装上后是否真的让 agent 做得更好」的行为评估与改动留/回滚纪律。darwin-skill 正好补这一段：E0 零成本体检先排序，E1 读评定位毛病，E2 实跑盲评定去留，留出集查过拟合。
- **直接可用程度高**：它是一个纯方法论 Skill + 本地 stdin/stdout 脚本，不绑 Claude Code 等单一 runtime；`references/runtime-neutrality.md` 还专门把「钉死单一 runtime」列为要修的红灯。
- **DSH 适配点（均来自读码/实测，非猜测）**：
  1. **技能清单与软链**：`darwin.py check ~/.dsh/skills/<name>` 能直接跟软链读取（已实测 `tdd`、`ask-matt`；`find_skills` 用 `resolve()`，1–3 层 glob）。全量 325 个技能体检是零 token 只读操作。
  2. **git 落点**：DSH 技能实体在 `dsh-extensions/skills/` 的子模块仓里，不在 `~/.dsh/skills`；进化的分支/commit/revert 要在所属源仓做（受工作区「子模块先提交再推上层」规则约束），且 `results.tsv` 默认写进 SKILL.md 同目录，会在源仓留下未跟踪文件——建议把 `results.tsv` 放 `W/` 或另作约定。
  3. **裸跑组不纯的陷阱（DSH 具体形态）**：DSH 子 agent 也会看到全部技能清单；「裸跑」prompt 必须像 `eval-protocol.md` 那样明确写「不要加载任何 skill」，并在报告里注明对照组是否被内置/全局技能污染。
  4. **触发测试**：DSH 没有「真实加载统计」可查，只能按 eval-protocol 做模拟——把目标 skill 与 10–20 个邻居 skill 的 `name` + `description` 给独立 subagent，问会加载哪个；该触发/不该触发各半，按命中率与误触率裁决 description 改动。
  5. **技能发现**：若把 darwin-skill 自身装进 `~/.dsh/skills/darwin-skill`，DSH 会自动把其 `description`（含「优化skill/评分/体检/达尔文」触发词）列进系统提示；它自带的 `test-prompts.json` 是自测题，不影响发现。

## 建议的 DSH 接入形态

- **首选：skill 包装**（不改代码、不上服务）。把整个 `darwin-skill/` 目录（保留 `SKILL.md` + `references/` + `scripts/` + `templates/` 相对结构，不能只拷 SKILL.md）挂进 `dsh-extensions/skills/<组>/` 后由 `install-skill.sh` 软链到 `~/.dsh/skills/darwin-skill`。模型用现有 bash 调 `python3 .../scripts/darwin.py`，用 `subagent` 派执行者/评委。
- **可选：轻量 host 工具插件 `dsh-darwin`**（只做确定性脚本的薄封装，避免模型拼命令行；非必需，优先级低于 skill 包装）。若做，暴露 3 个工具：
  - `darwin_check(paths: string[], json?: boolean, verbose?: boolean)` → 调 `darwin.py check --json`，返回各技能 errors/warnings/info 与 lines/desc_chars；
  - `darwin_pair(a: string, b: string, out: string, key: string, judges?: number(默认3), tests?: string, redact?: string[])` → 生成盲评目录，返回评委目录列表与 key 路径（key 不进 out）；
  - `darwin_tally(key: string, votes: string, oldSkill?: string, newSkill?: string)` → 返回逐条胜负、检查项中位数、verdict(`keep|revert` 或 null) 与事实性指控提醒。
- **不建议 MCP**：无长驻服务、无状态、无网络依赖；包成 MCP 只多一层进程。
- **优先级**：**高（P1）**——零安装成本、直接补 DSH 技能库的评估/优化短板；先在 1–2 个自研技能上小规模试用，再决定是否扩到全部。

## 配置项与验收方式

配置项：几乎没有。可选开关只有技能目录里的 `.last-update-check`（写 `off` 关闭版本检查，避免 `git ls-remote` 联网）与 `trigger-tests.json`（触发测试题）。

最小验证（今天已实跑的部分标「已验证」）：

1. **已验证**：`python3 scripts/darwin.py check <darwin-skill 仓库目录>` → 0 错误 0 警告 1 提示（正文 350 行，description 341 字符；提示软化措辞 3 处）。
2. **已验证**：`python3 scripts/darwin.py check ~/.dsh/skills/tdd ~/.dsh/skills/ask-matt` → 能读软链；`tdd` 0 错误 0 警告 1 提示（无 test-prompts.json）；`ask-matt` 1 警告（description 没写何时用）。
3. **已验证**：在 `/tmp` 造 `a/t1/answer.md` 与 `b/t1/answer.md`，用 `--seed 1` 跑 `pair` → 生成 `blind/j1/t1/{A,B}` 与 `key.json`；手写 `votes/j1.json`（B 胜、检查项 2>1），`tally --old-skill --new-skill` 输出「胜 1 平 0 负 0 / 裁决：keep（严格更好）」。
4. **待验收（安装后）**：把目录挂到 `~/.dsh/skills/darwin-skill`，新会话里问「给所有 skill 体检」——应触发技能且只跑 `check` 输出排序表、不改任何文件；再对一个小技能说「评估 <name>」，检查是否派独立子 agent 并产出带 E0/E1/E2 证据等级的评分卡。
5. **待验收（可选）**：`node scripts/screenshot.mjs <card.html> <card.png> --no-open` 能做成果卡片（需先有 playwright + chromium）。

## 未验证与风险

- **未实跑 E2/E3**：未派子 agent 在本机跑过完整「评估/进化」流程，也未验证 DSH subagent 产出能否满足 `eval-protocol.md` 的 prompt 约束（每执行者独立目录、只回 ≤5 行摘要、产出 answer.md + transcript.md）；成本可能明显高于文档估算（DSH 子 agent 每次都是完整模型回合）。
- **未安装**：按要求未改 `~/.dsh`、未建软链、未改 `repos/skill-evolution`，所以「技能出现在 DSH 技能清单」只到读码推断。
- **结果文件落点**：`results.tsv`、`.last-update-check` 默认写 SKILL.md 同目录；DSH 技能实体位于 `dsh-extensions/skills` 子模块仓，会产生未跟踪文件或子模块状态变脏。
- **版本检查联网**：`git ls-remote origin` 指向 fork 的 origin（`xgx1/darwin-skill`），若 fork 未同步上游标签，可能误报或漏报新版本；沙箱断网时写 `failed` 7 天后再试。
- **模型偏差**：README 自陈局限——每条 skill 只有几条测试，只发现大差异；评委是 LLM，成对比较和随机顺序只能抵消部分偏差；触发测试是模拟的，与 DSH 真实加载逻辑有出入。
- **全量体检未跑**：只抽了 2 个 DSH 技能；`check` 会扫描技能的 `references/` 与 `scripts/` 下 ≤1MB 文本文件，325 个技能的耗时未测。
- **git 纪律**：进化流程的 `git commit` / `git revert` 会改目标技能所在源仓；若对生产技能直接跑，需按仓库约定处理分支与推送，本调研未验证任何写入路径。
- **fork 差异未审**：本地没有 `upstream/*` ref，没有核实 fork 相对上游改了什么；按 commit 标题只见到 check 的多语言触发词修复。
