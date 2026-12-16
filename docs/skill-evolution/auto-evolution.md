# 夜间自进化（dsh-auto-evolution）

2026-12-16 落地。DSH 在每天 22:00–05:00 自动运行的编排器：一条线把 OpenViking 记忆变成技能，另一条线分析当天绘图产物、沉淀技能与 PS2(pstool) 工具提案；同时在每次提示词注入 PS2 工具清单，并提供侧边栏「自动化观察台」与每日报表。

插件源码在 [dsh-extensions/plugins/dsh-auto-evolution](</mnt/Storage/projects-legacy/MyAI/dsh-extensions/plugins/dsh-auto-evolution/README.md>)，详细配置、环境变量与接口见该 README。

## 两条线（功能清单）

- **记忆 → 技能线（固定 10 路并行）**：读取全部 OpenViking 记忆（用户记忆与各项目 peer 记忆，逐文件 sha256）；新增/更新文件复制进 `runs/<runId>/memory-archive/` 并写索引；`rules`/`preferences`/`tools`/`identity|profile|soul` 直接入候选，其他更新文件按规则/技能信号预筛；事件类只归档不处理。候选按固定 10 并发池调用 auto-router 判定 `event` 或规则/技能材料；规则/技能材料写成 `SKILL.md`，项目相关的进 `<项目>/.dsh/skills/<name>/`，通用的进个人技能库 `~/projects/my-skills/_auto/<name>/` 并软链到 `~/.dsh/skills/`。同内容去重、无效丢弃、命名冲突加后缀，已判定（同 sha）不重复调用。本轮只做技能部分。
- **今日绘图 → 技能 / 预处理 / PS2(pstool) 工具线（固定 10 路并行）**：扫描当天（按 mtime 与 `images.json` 清单）的绘图产物；有产物时**恰好 10 次调用**，10 个分析视角各一个 worker（提示词与构图 / 模型与参数 / 预处理与后处理 / 失败与重试 / 成本与速度 / 技能沉淀 / DSH 与工具链问题 / PS2(pstool) 工具链 / 归档与命名 / 质量评估），无产物不发起调用。产出：技能候选（同上落点）、pstool Rust 工具提案、DSH/工具链 bug 与问题记录（写到 `runs/<runId>/proposals/`）。默认只把清单元数据送给模型（不含像素）。

## 调度与窗口

- 用户级 systemd：`dsh-auto-evolution.timer` 每天 22:00 拉起 `dsh-auto-evolution.service`（oneshot，Type=oneshot 由包装脚本 `~/.dsh/bin/dsh-auto-evolution.sh run` 执行）；`dsh-auto-evolution-report.timer` 每天 05:00 兜底重写日报。单元源文件在 `~/.dsh/deploy/systemd-user/`，由 `deploy/install-systemd-units.sh` 部署。
- 窗口 22:00–05:00 写在脚本里：窗口外普通 `run` 直接跳过；`--force` 可手动强制（默认最长 3 小时）。窗口内到达 05:00 会用 AbortController 中止剩余请求并把未完成任务标为失败/中断，已完成的产出保留。
- 并发纪律：两条线各自独立池，各固定 10 个 worker；LLM 调用统一走本机 auto-router `http://127.0.0.1:10003/v1`（默认 `model=auto`），超时 240s，失败不拖垮其他 worker。
- 手动命令：`~/.dsh/bin/dsh-auto-evolution.sh catalog|status|report|run [--force] [--lines=memory,drawing] [--date=YYYY-MM-DD] [--now=ISO]`。

## 产出落点

- 状态与缓存：`~/.dsh/auto-evolution/state.json`、`memory-index.json`、`classified-memory.json`、`generated-skills.json`、`ps2-tools.json`（pstool --help 生成的工具清单）；每次运行归档在 `runs/<runId>/`。
- 技能：个人技能库 `~/projects/my-skills/_auto/<name>/SKILL.md`；项目技能 `<项目>/.dsh/skills/<name>/SKILL.md`；运行时软链 `~/.dsh/skills/<name>`。
- 报表：`~/.dsh/auto-evolution/reports/<日期>.md` 与 `latest.md`，含运行概况、两条线统计、昨天晚上完成的优化、现在正在进行的优化、需要关注。

## 自动化观察台与提示词注入

- 插件宿主半边在 `127.0.0.1:10030` 提供只读接口：`/observatory`（状态 JSON）、`/report/latest`、`/report?date=YYYY-MM-DD`、`/health`。浏览器半边注册侧边栏入口「自动化观察台」和主面板：进行中的优化、本轮产出、每日报表（可切日期）、两条线功能清单、PS2 工具清单；10 秒轮询。
- 每次组装提示词时，宿主通过 `ctx.systemPrompt.section` 注入 PS2(pstool) 工具清单与规则：每次提示词先读清单；可联网且 pstool 能快速执行时优先用 PS2 工具而不是临时脚本。清单由 `pstool --help` 实时解析生成，缺失时用插件内置兜底。

## 验证（2026-12-16）

- `dsh-auto-evolution/tests/selftest.cjs`：包契约、观察台采集与 HTTP、PS2 解析与提示词渲染、client bundle 契约。
- `dsh-auto-evolution/tests/orchestrator.test.mjs`：假 LLM 服务下验证窗口外跳过、归档、记忆线最大并发 = 10、绘图线恰好 10 次调用且 10 路并行、技能/提案/日报、二轮去重。
- 真实模型临时 HOME 冒烟：1 条偏好记忆 → 判定 + 写 `~/.dsh/skills/<name>` 指向的 `SKILL.md` + 日报，全程隔离在临时目录。
- 当前限制：DSH/工具链 bug 只落提案文档，不自动修改生产源码；绘图线只看清单/元数据，不做像素级评估。
