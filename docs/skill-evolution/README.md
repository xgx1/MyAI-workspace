# skill-evolution 子模块（18 个 fork）

2026-12-16：全部 fork 到 xgx1 名下并挂为 MyAI 子模块 `repos/skill-evolution/<Repo>`（提交 `5a47e73`）。原上游保留在各子模块的 `upstream` remote。大仓库用 partial clone（`--filter=blob:none --sparse`）：默认只见顶层文件，要更多目录用 `git -C <repo> sparse-checkout add <dir>`。

| 本地目录 | 上游 | 许可证 | 语言 | ★ | 一句话 |
|---|---|---|---|---|---|
| [SkillOpt](</mnt/Storage/projects-legacy/MyAI/repos/skill-evolution/SkillOpt/README.md>) | microsoft/SkillOpt | MIT | Python | 19,978 | 技能训练式优化器 + SkillOpt-Sleep 夜间自进化 |
| [SkillOpt-Lite](</mnt/Storage/projects-legacy/MyAI/repos/skill-evolution/SkillOpt-Lite/README.md>) | EvolvingLMMs-Lab/SkillOpt-Lite | MIT | Python | 217 | 一行 vibe 的轻量 skillopt-loop / harnessopt-loop |
| [skillopt-qa](</mnt/Storage/projects-legacy/MyAI/repos/skill-evolution/skillopt-qa/README.md>) | joshhu/skillopt-qa | — | Python | 57 | SkillOpt 最小复现 |
| [darwin-skill](</mnt/Storage/projects-legacy/MyAI/repos/skill-evolution/darwin-skill/README.md>) | alchaincyf/darwin-skill | MIT | HTML/Skill | 7,319 | 达尔文.skill：评估→改进→测试→保留/回滚 棘轮 |
| [ingot](</mnt/Storage/projects-legacy/MyAI/repos/skill-evolution/ingot/README.md>) | SlanchaAI/ingot | Apache-2.0 | Python | 51 | 技能变更管理 + SkillOpt 集成 + 证据门禁评测 |
| [skills-vote](</mnt/Storage/projects-legacy/MyAI/repos/skill-evolution/skills-vote/README.md>) | MemTensor/skills-vote | MIT | Python | 309 | 技能生命周期治理：收集/推荐/归因/进化 |
| [hermes-agent-self-evolution](</mnt/Storage/projects-legacy/MyAI/repos/skill-evolution/hermes-agent-self-evolution/README.md>) | NousResearch/hermes-agent-self-evolution | MIT | Python | 5,968 | DSPy+GEPA 优化 Hermes 的技能/提示/代码 |
| [Resource2Skill](</mnt/Storage/projects-legacy/MyAI/repos/skill-evolution/Resource2Skill/README.md>) | microsoft/Resource2Skill | MIT | Python | 646 | 人类多模态资源蒸馏成可执行技能 |
| [SkillEvaluator](</mnt/Storage/projects-legacy/MyAI/repos/skill-evolution/SkillEvaluator/README.md>) | NVIDIA/SkillEvaluator | Apache-2.0 | Python | 5,009 | 技能质量/安全/重叠/兼容性/真实效果评估 |
| [skill-optimizer](</mnt/Storage/projects-legacy/MyAI/repos/skill-evolution/skill-optimizer/README.md>) | fastxyz/skill-optimizer | MIT | TypeScript | 87 | Docker+OpenRouter 的确定性技能评测工作台 |
| [skillsbench](</mnt/Storage/projects-legacy/MyAI/repos/skill-evolution/skillsbench/README.md>) | benchflow-ai/skillsbench | Apache-2.0 | PDDL/Python | 1,970 | 技能效果基准 |
| [SkillLearnBench](</mnt/Storage/projects-legacy/MyAI/repos/skill-evolution/SkillLearnBench/README.md>) | cxcscmu/SkillLearnBench | MIT | Python | 87 | 自动生成技能的持续学习基准 |
| [GDPevo](</mnt/Storage/projects-legacy/MyAI/repos/skill-evolution/GDPevo/README.md>) | Prism-Shadow/GDPevo | Apache-2.0 | Python | 129 | 真实业务任务上的 agent 自进化基准 |
| [SkillCorpus](</mnt/Storage/projects-legacy/MyAI/repos/skill-evolution/SkillCorpus/README.md>) | EverMind-AI/SkillCorpus | Apache-2.0 | Python | 718 | SKILL.md → 可检索策展语料库 |
| [SkillLens](</mnt/Storage/projects-legacy/MyAI/repos/skill-evolution/SkillLens/README.md>) | microsoft/SkillLens | MIT | Python | 256 | 技能全生命周期研究框架 |
| [EvalOpt](</mnt/Storage/projects-legacy/MyAI/repos/skill-evolution/EvalOpt/README.md>) | microsoft/EvalOpt | MIT | Python | 78 | 从成对偏好进化 evaluator |
| [EnvOpt](</mnt/Storage/projects-legacy/MyAI/repos/skill-evolution/EnvOpt/README.md>) | microsoft/EnvOpt | MIT | Python | 55 | 让策略自建训练环境 |
| [FreeHand](</mnt/Storage/projects-legacy/MyAI/repos/skill-evolution/FreeHand/README.md>) | microsoft/Freehand | MIT | Python | 12,314 | AgentOpt 系列成员（待调研确认定位） |

## 适配调研（docs/skill-evolution/）

第一轮：8 名 teammate 并行，每个仓库一份 `<Repo>.md`（定位 / 入口 / 依赖 / DSH 适配点 / 建议形态 / 验收 / 风险）。索引在这里：

- [SkillOpt](<./SkillOpt.md>)
- [SkillOpt-Lite](<./SkillOpt-Lite.md>)
- [skillopt-qa](<./skillopt-qa.md>)
- [darwin-skill](<./darwin-skill.md>)
- [ingot](<./ingot.md>)
- [skills-vote](<./skills-vote.md>)
- [hermes-agent-self-evolution](<./hermes-agent-self-evolution.md>)
- [Resource2Skill](<./Resource2Skill.md>)
- [SkillEvaluator](<./SkillEvaluator.md>)
- [skill-optimizer](<./skill-optimizer.md>)
- [skillsbench](<./skillsbench.md>)
- [SkillLearnBench](<./SkillLearnBench.md>)
- [GDPevo](<./GDPevo.md>)
- [SkillCorpus](<./SkillCorpus.md>)
- [SkillLens](<./SkillLens.md>)
- [EvalOpt](<./EvalOpt.md>)
- [EnvOpt](<./EnvOpt.md>)
- [FreeHand](<./FreeHand.md>)

待第一轮完成后补：统一接入形态决策表 + 第二轮插件清单。

## 夜间自进化编排（2026-12-16 落地）

- [auto-evolution](<./auto-evolution.md>)：dsh-auto-evolution 插件——22:00–05:00 定时编排（记忆→技能 / 今日绘图→技能与 PS2 工具提案）、自动化观察台、每次提示词注入 PS2(pstool) 工具清单。
## 第一轮调研结论：优先级与建议形态

| 优先级 | 仓库 | 建议 DSH 形态 | 备注 |
|---|---|---|---|
| **P1** | SkillOpt | 官方自带 DSH 插件 `plugins/dsh`（7 个 skillopt_* 工具）→ 搬进 dsh-extensions，补 DSH transcript 适配（`harvest_dsh.py`，读 `~/.dsh/sessions/**/session.v4.jsonl.zstd`） | Sleep 源只有 claude/codex/...，无 dsh；memory 落 CLAUDE.md 也要改 AGENTS.md |
| **P1** | SkillCorpus | 官方自带 DSH 插件 `skillcorpus_plugin`（dsh-skill-search，on_demand 注册 skill_search）→ 修 3 处后搬进 dsh-extensions | 要删 `dsh-invariants` 依赖、跟随软链（~/.dsh/skills 全是软链）、按 nub/profile 新方式装；先只开本地源 |
| **P1** | SkillEvaluator | 装 CLI（uv tool install skillevaluator）+ 仓内 skill 包装 + 写 `dsh.yaml` harness profile；二期 host 插件 dsh-skillevaluator | Tier1 无需 key；Tier3 不支持 DSH 本体 |
| **P1** | darwin-skill | skill 包装（挂 SKILL.md + scripts/darwin.py 已实测可跑）；可选薄插件 dsh-darwin（darwin_check/pair/tally） | 纯标准库 Python，不用 key |
| P2 | skills-vote | 用 `skills-vote-local` skill 包装（复制到可写目录再软链，避免写进只读源仓） | 云端 SaaS 会上传任务 |
| P2 | SkillLens | host 插件 dsh-skilllens（extract/export_skills）或先 skill 包装 | 无 SKILL.md 导出器；sequential 方法有 bug |
| P2 | EvalOpt | host 插件 dsh-evalopt（evalopt_score 等），离线重活用子进程 | 需严格 JSON-schema response_format（未实测） |
| P2 | hermes-agent-self-evolution | skill 包装 + 独立 venv；二期 dsh-skill-evolve 插件 | 端点需显式 --api-base；门禁/统计可借鉴 |
| P2 | ingot | 仅参考 optimize/tasks 格式与门禁不变量；要接则 MCP（需避 8000 端口、改 harness 白名单） | 依赖重（8+ 容器） |
| P2 | FreeHand | ACP 子 agent（DSH 已有 subagent-acp 接缝）或基准参考；不做插件 | 无沙箱需隔离 FREEHAND_HOME |
| P3 | SkillOpt-Lite / skillopt-qa / skill-optimizer / Resource2Skill / EnvOpt / skillsbench / SkillLearnBench / GDPevo | 仅参考 / 基准库（不接插件） | 各有缺口：Lite 缺 scripts/、qa 绑定 HotpotQA、optimizer 要 Docker+OpenRouter、Resource2Skill 绑 Azure、EnvOpt 要 GPU、基准要 Docker/ACP |
