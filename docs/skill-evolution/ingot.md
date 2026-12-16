# ingot

## 定位

- **一句话**：本地优先的 Agent Skill 库 + MCP 路由服务器 + 变更控制 UI：技能按整目录内容哈希做 revision，优化器（SkillOpt）生成的挑战版本隔离在 `runs/pending/`，必须带留出集 A/B 证据并经人工批准才能原子替换，可回滚、留审计。
- **许可证**：Apache-2.0（LICENSE 为 Apache License 2.0；NOTICE 署 James Maki / Paul Logan）。
- **语言**：Python 3.12（Dockerfile 基镜像 `python:3.12-slim-bookworm`）；外围是 Docker Compose、少量 bash 脚本、无构建步骤的 FastAPI/HTML UI；MCP 用 FastMCP v3（streamable HTTP）。
- **版本 / 来源**：fork `xgx1/ingot`，HEAD `9954fac9`（2026-11-16，Merge PR #49），上游 `SlanchaAI/ingot`（★51）；fork 无本地 upstream ref，未 diff 差异。

## 入口与用法

主入口是 Docker Compose（不是单命令 CLI）：

```bash
cp .env.example .env                 # 填 API_KEY（OpenRouter）或把 BASE_URL/MODEL_BASE_URL 指到本地 Ollama/vLLM
# scripts/fetch_skills.sh anthropics # 可选：拉第三方 PDF skills 做演示（未钉版本，需先读各 skill 许可证）
docker compose up -d --build         # mcp :8000 / ui :8080 / 内置 Langfuse :3100
docker compose ps
docker compose run --rm agent "How do I merge several PDFs into one and add page numbers?"  # 参考 agent（deepagents）

# 优化与变更控制（profile optimize，按需一次性容器）
docker compose run --rm optimize <skill>            # 默认 --body；另有 --description / --scripts
docker compose run --rm optimize-mine <skill>       # 从 Langfuse trace 挖失败用例（只读出候选，不改 eval 集）
docker compose run --rm optimize-compat <skill>     # 多模型 lift 矩阵（COMPAT_MODELS）
docker compose run --rm optimize-loop               # 后台健康循环，只写 pending
docker compose run --rm --entrypoint python optimize -m optimize.promote approve <skill>
docker compose run --rm --entrypoint python optimize -m optimize.promote rollback <skill> <revision>
```

- **MCP 服务**（`python -m mcp_server.server`，默认 `127.0.0.1:8000/mcp`，环境变量 `PORT`/`HOST`）暴露 5 个工具：
  - `list_skills()` → `[{name, description, uses}]`
  - `suggest_skills(task: str, k: int = 5)` → 按描述 embedding 相似度排序（低于阈值再回退 related 并标 `related: true`）
  - `get_skill(name: str)` → 返回 `# Skill: <name>@<revision>` + description + body，并累计 uses
  - `reload_skills()` → 重读 roots 并重建 router
  - `route_and_load(task: str, harness: str, cwd: str, available_tools?: list[str], available_mcps?: list[str])` → `{match, related_match, score, reason, skill_body, skill_root, revision, alternatives, novel}`；一次只带一个被选中 skill 的 body，`novel: true` 表示弱/强模型升级信号
- **路由键**：只有 `skills/<name>/SKILL.md` 的 YAML frontmatter `description` 参与 embedding 路由，body 是加载内容；`metadata.skill-router` 可声明 harnesses/scopes/path_patterns/platforms/required_tools/required_mcps/trust/activation/priority/conflicts。
- **UI**：`http://localhost:8080`（compose 默认 `admin` / `ingot`），展示证据、风险摘要、unified/side-by-side diff、批准/带理由拒绝、版本浏览器、历史与回滚。
- **自带 agent 链路**：`agent/run.py` 用 deepagents/LangGraph + `route_and_load`，弱模型服务 match、`novel` 时升级 `STRONG_MODEL`；Claude Code / Codex 另有 `scripts/{claude,codex}_setup.sh`（写用户级 MCP 注册与官方 Langfuse connector，**不适用于 DSH**）。

## 依赖与外部要求

- **Python 依赖**（`requirements.txt` 精确钉版）：`fastmcp==3.4.4`、`mcp==1.28.1`、`fastembed==0.8.0`、`pyyaml==6.0.3`、`numpy==2.5.1`、`deepagents==0.6.12`、`langgraph==1.2.9`、`langchain-mcp-adapters==0.3.0`、`langchain-openai==1.3.5`、`langfuse==4.14.0`、`skillopt==0.2.0`、`litellm==1.93.0`、`fastapi==0.139.2`、`uvicorn==0.51.0`、`pyjwt[crypto]`、`itsdangerous`、`httpx`、`pytest==9.1.1`。本机 Python 3.14.10 上实测：`yaml` 有，`fastmcp/fastembed/langfuse/skillopt/fastapi/deepagents` 均未安装（按要求未安装任何依赖）。
- **Docker**：Docker daemon + Compose ≥ 2.24.4（`!override` 语法）；默认占宿主机回环端口 8000、8080、3100。`optimize*` 服务挂载 `/var/run/docker.sock`，供 `EXEC_SANDBOX=docker` 启动锁死沙箱容器（无网络、只读 rootfs、nobody、丢 capabilities）；docker 不可达时默认 fail-closed，`EXEC_SANDBOX=1` 为裸子进程旧模式，`off` 只做静态检查。
- **模型端点与 key**：`BASE_URL` 默认 `https://openrouter.ai/api/v1`，`API_KEY`（旧名 `OPENROUTER_API_KEY`）；OpenRouter 调用硬编码 ZDR provider 偏好。可指向本地 OpenAI 兼容 vLLM/Ollama（http 无需 key），`MODEL_BASE_URL/MODEL_API_KEY` 可只把执行类角色放本地。默认模型：`AGENT_MODEL=qwen/qwen3-32b`、`SKILLOPT_MODEL=z-ai/glm-5.2`、`STRONG_MODEL=SKILLOPT_MODEL`、`JUDGE_MODEL=google/gemini-2.5-flash`（须与 `SKILLOPT_MODEL` 不同，支持 `JUDGE_MODELS` 集成评委）。
- **嵌入模型**：CPU ONNX，默认 `EMBED_MODEL=onnx-community/Qwen3-Embedding-0.6B-ONNX`（`onnx/model_q4.onnx`），Dockerfile 构建时预下载（约 925MB）+ `BAAI/bge-small-en-v1.5` 回退（约 34MB）；换模型要重标 `MIN_SCORE=0.53 / RELATED_SCORE=0.37 / COLLISION_SCORE=0.94`。
- **Langfuse**：评测后端默认随 compose 起（自己还有 postgres/clickhouse/minio/redis/langfuse-web/worker 一堆容器，演示账号 `demo@local.dev` / `localdemo123`）；可用 `docker-compose.external-langfuse.yml` + `LANGFUSE_*` 接自有/云端 v4。**trace mining 无本地回退**（`optimize-mine`/`optimize-loop` 连不上 Langfuse v4 就直接报错失败）；`optimize` 的 A/B 只在 Langfuse 可用时顺便记 experiment，缺失时本地跑。
- **数据/文件**：`skills/`（生效技能，唯一被 `optimize/promote.py` 写的目录）、`optimize/tasks/<skill>.yaml`（运行期任务集，仓库不自带：`train` / `holdout`（默认至少 3 条，`PROMOTE_MIN_SAMPLES`）/ `routing`，支持 `acceptance.forbid` 正则与 `check: {fixture, assert}` 执行落地，扁平 `tasks:` 视为泄漏不可 promote）、`runs/pending/`（每 skill 一个审核槽）、`runs/evidence/<skill>/<ts>/`、`runs/revisions/`（回滚快照+索引）、`runs/approval-audit.jsonl`、`runs/mine-cache/`、`runs/eval-cache/`、`runs/skill_usage.json`。
- **技能目录 roots**：固定先读仓库内 `skills/`，再按 `SKILL_ROUTER_PATHS`（`os.pathsep` 分隔）追加；只认每个 root 下一层的 `*/SKILL.md`（`glob("*/SKILL.md")`，跳过点开头目录），同名先到先得。

## 和 DSH 的关系

- **解决什么**：① 技能库的服务化检索（embedding 路由 + 内容哈希 revision，`route_and_load` 是唯一服务契约）；② 变更控制（优化挑战者隔离、证据门禁校验、人工批准、原子换目录、快照回滚、审计）；③ SkillOpt 优化与证据门禁（trace 挖掘 → 反思式有界编辑 → 留出集 champion/challenger A/B → pending，永不自动激活）；④ 路由健康检查 `python -m optimize.routing_health`（只读，查 routing 用例回归与描述碰撞）。
- **DSH 现状**：DSH 没有内置技能路由/版本控制——所有技能靠 `~/.dsh/skills/` 软链被全局发现、name+description 全量进系统提示（325 个软链，无白名单）；技能实体在 `dsh-extensions/skills/<组>/` 子模块里。因此 Ingot 的「路由」与 DSH 原生发现重叠，真正有增量的是**证据门禁 + 隔离审核 + 可回滚的版本化技能管理**，以及给以后的技能仓库做质量门。
- **适配点（读码确认）**：
  1. **harness 白名单挡 DSH**：`Router._compatible` 默认 `harnesses: ["claude", "codex"]`；`route_and_load(..., harness="dsh", ...)` 会把未写 `metadata.skill-router.harnesses` 的技能全部过滤掉。适配二选一：调用时把 harness 映射成 `claude`/`codex`（简单但 traces/tags 会记错 harness），或在 fork 里把默认 harness 列表加上 `dsh`（并同步 `variants/{claude,codex}.md` 的加载逻辑——`body_for(harness)` 只认这两种变体文件）。
  2. **不要直接把 `SKILL_ROUTER_PATHS=~/.dsh/skills` 接到会 promote 的实例**：`skills/` 里的软链指向 `dsh-extensions/skills` 源仓；`approve_pending`/`rollback` 会 `rename` `skill.root`（registry 里 `skill_root = path.parent.resolve()`，即真实源目录），改名会让 `~/.dsh/skills` 软链悬空并把源子模块目录改名。要写就只让 Ingot 管自己的 `skills/` 拷贝，再通过 git/适配脚本同步回 DSH 源仓；或者只读地用 `SKILL_ROUTER_PATHS` 跑路由/健康检查。
  3. **技能名与 frontmatter**：Ingot 的 promote/UI 要求名称是 slug（`^[a-z0-9][a-z0-9-]*$`），且 `description` 非空否则不加载；DSH 技能绝大多数满足，但支持中文显示名的 skill 需确认 `name` 字段。部分 DSH 技能带额外 frontmatter（如 `metadata.author` 等），`parse_skill` 会保留并可往返。
  4. **MCP 接 DSH**：DSH 通过 `~/.dsh/profiles/web/cordis.patch.toml` 的 `@deepseek-ai/dsh-mcp-client` 接 streamable-http MCP（现有 `mcp-ue` 配置即 `transport = "streamable-http"`）。**本机 8000 已被 Unreal MCP 占用配置**（`url = "http://127.0.0.1:8000/mcp"`，当前无进程监听），Ingot 必须改发布端口（如 `127.0.0.1:18000:8000`，容器内 `PORT=8000` 不动），DSH 侧 URL 指 `http://127.0.0.1:18000/mcp`。工具名会显示为 `mcp__ingot__list_skills` 等。
  5. **强制调用**：Ingot 文档要求宿主在每次请求开头调一次 `ingot.route_and_load`（写进 CLAUDE.md/AGENTS.md）；DSH 里要么别用它的路由（只把 MCP 当技能库读/管理接口），要么在 AGENTS.md 加规则并承受额外一次调用往返。DSH 的工具目录里 MCP 工具可设 `toolLoading = "on-demand"`（见 mcp-ue 配置）省上下文。
  6. **trace 契约**：要让 `optimize-mine` 工作，DSH 需把会话根 span 的 `input={"task": ...}`、`output=<answer>` 导出到 Langfuse（或 LangGraph 的 `{messages: [...]}` 形状），并按文档给 trace 打 `skill 名` 与 `revision=name@rev` 标签；DSH 目前没有 Langfuse 连接器，这是最大缺口。没有 traces 时只能用手写 eval 集跑 `optimize`，不能做 trace 挖掘。
  7. **内存/模型成本**：整套栈要起 8+ 个容器（Ingot 三个 + Langfuse 全家桶）、约 1GB ONNX 嵌入模型、Docker socket 挂进优化容器，对单机日常 DSH 来说偏重。

## 建议的 DSH 接入形态

- **第一轮建议：仅参考（设计/基准库），不部署**。可直接借鉴：
  - `optimize/tasks/<skill>.yaml` 的 `train`/`holdout`/`routing` + `acceptance.forbid` + `check: {fixture, assert}` 任务集格式（可给 darwin-skill / SkillOpt 类工具复用）；
  - 证据门禁的 10 条反刷分规则（分离 author/judge 模型、留出集 margin + 最小样本数、描述碰撞阈值、执行落地判定、长度惩罚、删除量告警、审批时重算 revision）；
  - 「pending 隔离 → 人类批准 → 快照 + 原子换目录 → 回滚 → 审计」的变更控制不变量（`ARCHITECTURE.md`）。
- **若以后要真接 DSH：MCP 形态**（不用写 host 插件，DSH 已有 `@deepseek-ai/dsh-mcp-client`）：
  - 只跑 `mcp` 服务 + 自有 `skills/` 库（从 DSH 技能源单向同步或拷贝），端口改到 18001/18000 避让 UE MCP；注册 `serverName = "ingot"`。
  - 暴露的工具：`ingot.list_skills()`、`ingot.suggest_skills(task, k)`、`ingot.get_skill(name)`、`ingot.reload_skills()`、`ingot.route_and_load(task, harness, cwd, available_tools?, available_mcps?)`——其中 `harness` 需先做 dsh→claude/codex 映射或 fork 打补丁放行 `dsh`。
  - 审核/推进仍走 UI `:8080` 或 `python -m optimize.promote`，不暴露写工具给模型（避免模型自批变更）。
  - 只有确实要上「trace 驱动自进化 + 人工审批门禁」时才需要 Langfuse 栈；只做版本化/路由可裁剪掉。
- **不建议**：skill 包装（它不是 skill，是服务栈）；host 工具插件 `dsh-ingot`（MCP 已覆盖读/路由接口；除非要做 DSH 技能子模块与 Ingot 库的同步/审批联动，否则多写一层维护）。
- **优先级**：**低（P2，参考优先）**。上游仅 ★51、自称「local development for one trusted operator」，依赖重且要改端口与 harness 过滤；第一轮先别的工具落地，Ingot 当门禁/证据格式参考。

## 配置项与验收方式

关键配置项（`.env`，详见 `docs/configuration.md`）：`BASE_URL/API_KEY`（或本地端点）、`AGENT_MODEL/SKILLOPT_MODEL/STRONG_MODEL/JUDGE_MODEL`、`MODEL_BASE_URL/MODEL_API_KEY`、`EMBED_MODEL/MIN_SCORE/RELATED_SCORE/COLLISION_SCORE`、`SKILL_ROUTER_PATHS`、`EXEC_SANDBOX/SANDBOX_IMAGE/SANDBOX_RUNTIME`、`SKILLOPT_EPOCHS/MINIBATCH/MAX_EDITS/GATE_METRIC`、`PROMOTE_MIN_MARGIN=0.15 / PROMOTE_MIN_SAMPLES=3 / PROMOTE_PASS_SCORE=0.5`、`AUTH_MODE/AUTH_USER/AUTH_PASSWORD`、`LANGFUSE_*`、`MAX_RUN_USD`。

本机已核实的前提：Python 3.14.10、Node v26.14.0、Docker 29.10.1、Compose 5.8.1 均在；`ss -ltnp` 当前 8000/8080/3100 无监听，但 8000 在 DSH 配置里属于 UE MCP。

最小验证（因本任务禁止安装/改配置，**以下均未执行**，仅供参考）：

1. **起服务**：在 `repos/skill-evolution/ingot` 复制 `.env.example` → `.env`（改 `API_KEY` 或 `BASE_URL=http://<host>:11434/v1`），用 override 把 mcp 映射改成 `127.0.0.1:18000:8000`，`docker compose up -d --build mcp ui langfuse-web`；`docker compose ps` 全健康；`curl http://127.0.0.1:18000/mcp` 返回任意 HTTP 响应（证明在监听）、`curl http://127.0.0.1:3100/api/public/health` 健康。
2. **放一个技能并直调 MCP**：`skills/demo/SKILL.md` 写好 frontmatter `name/description` + body；MCP Inspector 或 `mcp` 客户端调 `list_skills()` 应返回 1 条；`get_skill("demo")` 首行 `# Skill: demo@<64位hash>`；`route_and_load(task, harness="claude", cwd=...)` 给出 `match/related_match/novel`；`harness="dsh"` 在未改过滤前应为无 match（验证 harness 默认白名单）。
3. **变更门禁**：手工写 `optimize/tasks/demo.yaml`（`train` + ≥3 条 `holdout` + `routing`），`docker compose run --rm optimize demo` → 只生成 `runs/pending/demo.json` 与 `runs/evidence/demo/<ts>/`，`skills/demo` 不变；UI 登录 `admin/ingot` 看 diff/证据后点批准（或 `python -m optimize.promote approve demo`）→ `skills/demo` revision 变化、`runs/revisions/` 有旧快照；`rollback demo <旧revision>` 恢复；`runs/approval-audit.jsonl` 追加记录。
4. **接 DSH**：在 `~/.dsh/profiles/web/cordis.patch.toml` 加 `@deepseek-ai/dsh-mcp-client` 条目（`serverName="ingot"`、`transport="streamable-http"`、`url="http://127.0.0.1:18000/mcp"`），重启 web（`~/.dsh/bin/dsh-all-restart.sh`），新会话确认工具 `mcp__ingot__list_skills` 等出现并能返回技能。

## 未验证与风险

- **完全未实跑**：没构建镜像、没起容器、没装 Python 依赖、没调过 MCP/LLM；以上命令与预期来自 README、Dockerfile、docker-compose、requirements、`mcp_server/*.py`、`optimize/*.py` 读码。Python 3.14 宿主与钉住的 3.12 依赖兼容性未知（项目只按 3.12 镜像测）。
- **上游成熟度**：★51、README 明确「for one trusted operator」「only latest master receives security fixes」；fork 与上游差异未审。LLM judge / SkillOpt / 证据门禁的正确性未在本机验证。
- **安全边界**：MCP 无内置认证（FastMCP 以 `allowed_hosts=["*"]` 监听，compose 默认只绑 127.0.0.1，外露需自加认证代理）；UI 默认口令 `admin/ingot` 必须改；内置 Langfuse 带演示凭据且含 Postgres/ClickHouse/MinIO/Redis；优化容器挂 `/var/run/docker.sock` ≈ 近 root 权限，只应对可信输入使用。
- **端口冲突**：默认 8000/8080/3100；本机 DSH 已把 8000 配置给 Unreal MCP（`mcp-ue`），直接 `docker compose up` 会与之冲突（当前 UE 进程未起，暂不冲突）。
- **DSH 落点风险**：直接指向 `~/.dsh/skills` 软链会让 promote/rollback 对真实源目录 `rename`，破坏软链和子模块工作树；技能名/描述不合 slug 或 yaml 解析失败的技能会被忽略或无法审批；harness 映射错会把 DSH 会话错误记成 claude/codex。
- **成本与数据**：OpenRouter 调用（judge、SkillOpt、agent rollout）会花钱，虽有 `MAX_RUN_USD` 硬上限但默认不开；trace 挖掘依赖 Langfuse（内容可能含任务/答案原文）；镜像含 ~925MB ONNX 模型 + Langfuse 全家桶，磁盘与内存占用未测。
- **未核实项**：`scripts/fetch_skills.sh` 拉取的第三方技能许可证未逐一核（官方指向 `docs/skill-sources.md`）；`ui/app.py` 是否存在密码哈希/会话细节只看了部分；`docs/tutorial.md` 的 6 条 holdout 试跑是上游录像，不是本机结果。
