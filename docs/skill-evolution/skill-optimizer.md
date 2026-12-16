# skill-optimizer

- 定位：fastxyz/skill-optimizer（fork `xgx1/skill-optimizer`，commit `eeb37df`，2026-05-01）的「Docker 评测工作台 + Agent Skill」：用确定性 grader 评测技能在真实模型上的表现，MIT，TypeScript（ESM，`node >=20`），版本 2.0.0。名字叫 optimizer，但 2.0 之后核心是 eval workbench（`run-case`/`run-suite`），不再是模型训练式优化器。

## 入口与用法

- 两种用法：
  1. 把仓库内的规范技能 `skills/skill-optimizer/SKILL.md`（+ `references/workbench.md`）装进 agent，用于编写/调试 case、suite、grader。仓库同时给 Claude Code / Codex / Cursor / OpenCode / Gemini 准备了插件清单（`.claude-plugin/`、`.codex-plugin/`、`.cursor-plugin/`、`.opencode/`、`gemini-extension.json`）。
  2. 本机 CLI：`npm install && npm run build` 后 `node dist/cli.js`（bin 名 `skill-optimizer`），源码直跑 `npx tsx src/cli.ts ...`。
- 实际命令（来自 README / `src/cli.ts`）：
  - `npx tsx src/cli.ts --help`
  - `npx tsx src/cli.ts run-case ./case.yml --model openrouter/google/gemini-2.5-flash`
  - `npx tsx src/cli.ts run-case ./case.yml --models openrouter/a,openrouter/b --trials 2 --concurrency 2 --keep-workspace`
  - `npx tsx src/cli.ts run-suite examples/workbench/pdf/suite.yml --trials 1`
  - `docker build -t skill-optimizer-workbench:local -f docker/workbench-runner.Dockerfile .`（工作台容器镜像，默认名字 `skill-optimizer-workbench:local`）
- 编程 SDK（`npm run build` 后从 `skill-optimizer` 导出）：`loadWorkbenchCase`、`loadWorkbenchSuite`、`runWorkbenchCase`、`runWorkbenchSuite`、`runGraderCommands`、`parseModelList`。
- 开发自检：`npm run typecheck`、`npm test`（一串 `tsx tests/smoke-*.ts`）、`npm run build`。

## 依赖与外部要求

- Node.js >=20（本机 v26.14.0，满足）；npm。依赖 `@mariozechner/pi-agent-core`、`@mariozechner/pi-ai`、`@mariozechner/pi-coding-agent`、`mcporter`、`yaml`、`dotenv`。
- **Docker**（本机 29.10.1 已装），且要构建 `skill-optimizer-workbench:local` 镜像（基于 `node:22-bookworm`，装 python3/git/ripgrep/jq 等，入口 `dist/workbench/container-runner.js`）。
- **`OPENROUTER_API_KEY`** 必需（真模型运行）；模型引用**硬性只接受 `openrouter/...`**（`src/workbench/models.ts` 的 `ensureOpenRouterModelRef` 校验），不支持 OpenAI-compatible/自定义端点，也不读 DSH 的 auto-router/密钥池。本机当前未设 `OPENROUTER_API_KEY`。
- Case / suite 数据文件（YAML）：
  - case 字段：`name`、`references`（拷进 `/work`，技能放这）、`task`、`graders: [{name, command}]`（旧字段 `check:`/`artifacts:` 会直接报错）、`setup`、`cleanup`、`env`（白名单转发的环境变量名）、`model`、`timeoutSeconds`、`mcpServers`、`mcpServices`。
  - suite 字段：`name`、`references`、`models`（行内 case 的模型矩阵）、`env`、`setup`、`appendSystemPrompt`、`timeoutSeconds`、`cases`（inline 或路径）。
- 执行模型：每个 trial 起 Docker 容器跑 setup → agent → grade → cleanup 四阶段；agent 阶段只能看到 `/work`（看不到 `/case`、`/results`、grader），技能从 `/work` 发现；agent 是 **Pi coding agent**（工具 read/bash/edit/write/grep/find/ls，`noSkills:true` + additionalSkillPaths=[/work]），只支持 OpenRouter 模型。
- grader 契约：shell 命令，环境变量 `$CASE`、`$WORK`、`$RESULTS`；stdout 打 JSON `{ "pass": bool, "score": number, "evidence": [...] }`，否则以退出码 0/非 0 判定。
- 产物：`.results/<run-id>/` 下 `suite-result.json`/`run-result.json`、`trials/<case>--<model>--001/{trace.jsonl,result.json,summary.json,workspace/}`。

## 和 DSH 的关系

- 它解决什么：给技能写「用户式任务 + 确定性 grader」的评测用例，在隔离工作区里跑模型并产出可复查的 trace/result 证据；核心价值是 case/suite/grader 的设计范式与 `SKILL.md` 里的评测编写方法。
- 需要什么适配才能给 DSH 用：
  - **agent 不是 DSH**：容器里的 agent 固定是 Pi + OpenRouter，把 DSH 技能放进 `references/` 只是让 Pi 当普通文件读，测不到 DSH 的技能 loader/工具/提示词注入方式，也测不到 DSH 自己的模型。要让 DSH 本体当被测 agent，得改 `src/workbench/pi-agent.ts` 或 `container-runner.ts`：在 agent 阶段容器里调用 DSH CLI（需要把 DSH 装进镜像/挂载），并替换 prompt 拼接与 trace 记录格式 —— 这是较大的 fork 改动。
  - **模型提供方不兼容**：只接受 `openrouter/...` refs，需要 OpenRouter 账号和 key；想走 DSH 的 auto-router 或其它网关得改 `models.ts`/`pi-agent.ts`（目前无 OpenAI-compatible base URL 开关）。
  - **依赖 Docker 守护进程 + 自建镜像**，且依赖网络拉 `node:22-bookworm` 和 npm 包。
  - **MCP 支持**是在 case 里给被测 agent 配 MCP server（`mcpServers`/`mcpServices`），不是「把 skill-optimizer 当 MCP server」——仓库里 `./server` 导出实际是 OpenCode 插件（只往 config.skills.paths 注册技能目录），不是 MCP 服务。
  - 可直接吸收的部分：`skills/skill-optimizer/SKILL.md` + `references/workbench.md` 里的评测编写规范（正向/负向 case、trace 判负例、fail 分类后再改技能），可以改写成 DSH 风格的自有技能。
- 适配工作量：作为「参考/评测用例模板」几乎零成本；要作为「跑 DSH 技能的评测 harness」改造量大、且受 OpenRouter 与 Docker 约束。

## 建议的 DSH 接入形态

- 优先级：**中低**（排在 SkillEvaluator 之后；目前只建议作为参考/基准库，不做 host 工具插件）。
- 形态一（推荐先做）：**skill 包装 + 仅参考**。把 `skills/skill-optimizer/SKILL.md` 作为写评测用例的参考（或改造后软链进 `~/.dsh/skills/`，如需改名要在 frontmatter `name:` 写清）；把它的 case/suite/grader 结构抄进 DSH 自己的技能验收流程（例如 `docs/skill-evolution` 后续的验收用例）。
- 形态二（第二轮可选）：**独立 CLI 工具**，在需要做一次 skill A/B 对照时手动跑（`skill-optimizer run-case ...`），结果放 `~/.dsh/tmp/`；不进 `~/.dsh/profiles` 的常驻插件。
- **不建议**：MCP（无 server 面）；host 工具插件 `dsh-skill-optimizer`（Docker 长任务 + 必填 OpenRouter key，对 DSH 日常会话是重依赖，且测的不是 DSH 自身）。
- 如后续确实要 fork 适配，建议新开分支做三件事：① 容器镜像里装 DSH CLI 并把 agent 阶段换成 DSH（产出兼容 trace.jsonl）；② 增加 provider 选项（OpenAI-compatible base URL/key）复用 DSH auto-router；③ 保留现有 grader 契约不变。

## 配置项与验收方式

- 本机已具备：Node v26.14.0、Docker 29.10.1；缺：`OPENROUTER_API_KEY`（未设置），也未执行过 `npm install`/镜像构建。
- 装好后最小验证（按 README/AGENTS.md）：
  1. `cd repos/skill-evolution/skill-optimizer && npm ci`（或 `npm install`；不必改仓库，可在临时副本里验证）→ `npm run typecheck` → `npx tsx src/cli.ts --help`，应列出 `run-case`/`run-suite` 及选项。
  2. `npm test`：smoke 脚本跑 case/suite/grader/trace/metrics 等；其中 `smoke-workbench-container.ts`、`smoke-workbench-docker-runner.ts`、`smoke-workbench-run-case.ts` 可能依赖 Docker 与已构建镜像（未核实）。
  3. `docker build -t skill-optimizer-workbench:local -f docker/workbench-runner.Dockerfile .`（网络拉基础镜像）。
  4. 设好 `OPENROUTER_API_KEY` 后：`npx tsx src/cli.ts run-suite examples/workbench/pdf/suite.yml --trials 1`，预期 `.results/<run-id>/suite-result.json` 含每个 case/model 的 pass 与 grader evidence、`trials/*/trace.jsonl` 生成。
- 相关环境变量：`OPENROUTER_API_KEY`（必需）；case `env:` 里显式列出的名字才会被转发进容器；`--out` 改结果目录（默认 case/suite 同目录 `.results`），`--image` 改镜像名（默认 `skill-optimizer-workbench:local`）。

## 未验证与风险

- **全部未实跑**：没装依赖、没构建镜像、没跑 smoke，也没有 OpenRouter key；以上均据 README/AGENTS.md/CHANGELOG/src 源码。
- 与 DSH 模型栈不兼容：只认 OpenRouter，无 OpenAI-compatible/本地网关选项，接入真跑要先解决 key 与 provider 限制。
- Docker 依赖重：容器阶段要构建 node:22-bookworm 镜像，且 `npm test` 部分用例依赖 Docker；本机 docker 在但未验证能否拉取镜像/构建（本机访问 GitHub/PyPI 偶发 TLS 错误）。
- 上游 fork 停在 2026-05-01（v2.0.0），README 提到的旧 1.x API/CLI（`skill-benchmark.json`、reference solution 等）已移除，照老文档写会报错；别把 CHANGELOG 里旧版字段当现状。
- 许可证 MIT（LICENSE 文件 1072 字节），二次分发保留版权声明即可。
