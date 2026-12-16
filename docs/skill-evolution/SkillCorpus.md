# SkillCorpus

- 定位：EverMind 的开源技能语料 + 检索栈：`aggregate → curate（安全/许可证/质量/去重）→ export` 构建技能库，`match` 训练 Qwen3-Embedding/Reranker 0.6B 检索模型，`evaluate`/`lifecycle` 做基准与技能退役判定，`skillcorpus_plugin/` 提供各 agent 宿主的按轮技能检索插件（含官方 DeepSeek Harness 插件）。主代码 Apache-2.0（`match/`、`evaluate/`、`lifecycle/` 各 MIT），Python ≥3.10（引擎 3.11+）+ TypeScript；包版本 0.4.0（`pyproject.toml`），仓库 HEAD `f909964`（2026-11-09）。
- 关键目录：`skillcorpus/`（CLI 与 pipeline）、`skillcorpus_plugin/engine-typescript/`（DSH 插件 `@evermind-ai/dsh-skill-search`，v0.4.0，约 4k 行 TS + 23 测试）、`skillcorpus_plugin/engine-python/`（`skillsearch` 引擎，唯一依赖 httpx）、`plugin-{openclaw,openclaw2,hermes,raven,workbuddy}/`、`examples/skillhub_demo.py`。

## 入口与用法

- 语料构建 CLI（Python）：`pip install -e .`（或 `pip install -r requirements.txt`）；`export SKILLCORPUS_HOME=/data/skillcorpus`；
  - `python -m skillcorpus.cli init` / `stats` / `build`（默认 demo：`configs/sources.demo.yaml` 4 个公开源）/ `build --sources-config my.yaml` / `build --source anthropics/skills` / `build --dry-run` / `export --out DIR`。
  - 完整 62 源 `sources.full.yaml` 不随公开仓发布；产物落 `$SKILLCORPUS_HOME/{cache,index.db,skills,state,export,corpus}`。
- 托管 SkillHub API（只读，免 key）：`curl "https://skillhub.evermind.ai/openapi/v1/skills?q=extract+tables+from+a+PDF"`（discover 元数据 → `/skills/{ref}` 读 `skill_md` → `/download` 取 zip）；`python examples/skillhub_demo.py "..."` 是只用标准库的端到端示例（`--install ./skills` 下载脚本，`--ask` 需 `OPENAI_API_KEY`）。
- 检索模型：`skillcorpus/match/serve.py` 暴露 `POST /embed`、`POST /score`（`bash skillcorpus/match/scripts/run_server.sh`，约 2.5GB 显存，无鉴权、默认 127.0.0.1）；训练/评测脚本见 `skillcorpus/match/README.md`。
- **DSH 官方插件（engine-typescript）**：包名 `@evermind-ai/dsh-skill-search`，Cordis 函数插件（`name='skill-search'`、`inject=['agents','llm']`）。上游安装法：把 `engine-typescript/` 拷到 DSH 检出 `packages/skill/skill-search/` → `tsconfig.host.json` 加引用 → `pnpm install` → profile 加一行插件配置；两种模式：
  - `mode: on_demand`（默认，0.3.0 起）：经 `ctx.inject(['tools'])` 注册工具 `skill_search`，参数 `{ query: string }`，返回 `{ skills: string, matched: boolean }`。
  - `mode: auto`：挂 `agent/pre-step` waterfall，每轮用最新用户消息检索，命中后把 `# Skills` 文本包成带 `source.kind='skill-search'`（`form:'instructions'`、`skillIds`）的 user message，返回 `{ kind:'enter', messages:[...decision.messages, injection] }`。
  - 检索流水线：rewrite（可选 LLM 清洗 query）→ 多源扇出（本地 BM25 + SkillHub + ClawHub + skillhub.cn）→ 加权 RRF（K=60）→ hydrate 正文（远端经下载/解压缓存）→ gate（可选 LLM 过滤/最多 `maxSelect` 条）→ 解析 `{baseDir}` 等相对引用 → 渲染。任何源/模型失败只损失本轮技能，不失败本轮对话。
  - DSH 侧应禁用 `dsh-tool-skill`（二者把同一技能目录各发布一遍：一个是工具目录，一个是注入文本），或只留其一。
- Python 引擎：`pip install -e skillcorpus_plugin/engine-python`；`from skillsearch import SearchConfig, SkillSearch; text = await SkillSearch(SearchConfig(skills_dir='~/.agent/skills')).retrieve("extract tables...")`；`skillsearch-serve` 起 HTTP adapter（`POST /retrieve`，供任意宿主）。

## 依赖与外部要求

- 语料构建：Python ≥3.10，pyyaml/numpy/click/faiss-cpu/sqlite-vec/openai/pyarrow/zstandard；`configs/default.yaml` 中 OpenAI 兼容的 LLM 与 embedding 端点（不可达时降级为规则分类/质量分，不阻塞）；`[eval]` 额外 torch/transformers/datasets/litellm/python-docx/openpyxl/pdf2image/Pillow/PyMuPDF；Docker 用于 evaluate/skillsbench。
- DSH 插件（TS）：peerDependencies `@deepseek-ai/{cordis,dsh-agent,dsh-invariants,dsh-llm,dsh-session,dsh-skill,dsh-tools}` 与 `@deepseek-ai/schemastery`（全是 `workspace:^`）；无额外 npm 依赖（ZIP 用自写 reader+zlib）；运行时不需 API key 也能用本地源。
- 默认外网源：`hubEndpoint=https://skillhub.evermind.ai`、`clawhubEndpoint=https://clawhub.ai`、`skillhubCnEndpoint=https://api.skillhub.cn`（任一置空字符串即禁用该源）；rewriter/gate 需要 DSH 里已配置的 `provider`+`model`（只配一个会阻止加载）。
- Python 引擎：Python ≥3.11，运行依赖只有 httpx。

## 和 DSH 的关系

- 解决什么：上游 README 的对照说法是 `dsh-tool-skill` 把目录塞进工具 schema；本机 DSH 0.3.0-rc.1 的实际实现是 `tool-skill` 发 `skill-catalog` 目录上下文（`<available_skills>` 块）+ 注册 `skill` 加载工具，仍靠模型先知道技能名再按名加载。SkillCorpus 反过来——按用户刚说的话检索本地/远端技能库，把命中的 SKILL.md 正文直接放进上下文（on_demand 工具调用或 auto 每轮注入），自带改写/门控/融合/正文落地。
- 兼容性只读核对（DSH 检出 `deepseek-harness` 0.3.0-rc.1，插件 0.4.0）：DSH 确有 `agent/pre-step` waterfall（payload 含 `agent/messages/turn/step/signal/modelSelection`，`next(): Promise<PreStepDecision>`）、`PreStepDecision = {kind:'reject'} | {kind:'enter', messages, startsRequestSeries?}`、`createUserMessage`、`BlockAssembler`、`@deepseek-ai/dsh-llm` 的 `MessageSourceMap` 声明合并（现有 time-context 等同样用法）、`ctx.llm.stream`、`ctx.get('tools').schemas(agent)`、`defineTool` 的 name/description/parameters/output/execute 形态。插件用法与这些接口对得上。
- 需要的适配（按上游文档照搬会踩的坑）：
  1. **`@deepseek-ai/dsh-invariants` 不在当前 DSH 工作区**：`packages/`、`vendor/` 无此包，根 `node_modules/@deepseek-ai` 也没有，全仓无 `invariants` 服务；`docs/dependency-catalog.json` 残留一条 0.1.5-rc.2 记录，只有 `dsh-extensions/vendor/dsh-blender-plugin/node_modules/` 有一份 0.0.1-rc.5 旧拷贝。插件 `src/invariant.ts` 导入 `InvariantInstaller`、`package.json` 以 `workspace:^` 声明 peer 并导出 `./invariant`，按现状装不进来。适配需删除 `src/invariant.ts`、`./invariant` 导出和这条 peer，或改引外部版本（`publishConfig.access=restricted`，未必能从 registry 装）。
  2. **安装方式过期**：上游写 `cordis.yml`、`pnpm`、拷进检出加 tsconfig 引用；本机 DSH 用 `nub`（`nub install`、`nub run build`），生产 profile 配置在 `~/.dsh/profiles/web/cordis.patch.toml`/`cordis.toml`（检出根已无 `cordis.yml`，只有 snapshots 里保留旧样例）。新增包要走 DSH 五件套（包 tsconfig、`tsconfig.host.json` references、`nub run gen-tsconfig-paths`、`apps/cli/package.json` 依赖、`nub run build:lib:host`）及 README 双语配对/Agent Note 等仓库门禁。
  3. **技能目录路径 + 软链不跟随（实测读源码）**：`skillsDirs` 默认 `['.dsh/skills']` 相对 cwd；DSH 真实技能根 `~/.dsh/skills`（`skill-filesystem` `includeDefaultRoots=true`）里 325 个条目**全是软链**（`install-skill.sh` 受管软链到 `dsh-extensions/skills/...` 与各项目 `.dsh/skills`），而 `local-source.ts` 的 `walk()` 只下钻 `entry.isDirectory()`，软链目录与软链 SKILL.md 都被跳过——直接把 `skillsDirs` 指 `~/.dsh/skills` 会扫出 0 条技能。要么指向真实源目录（`/mnt/Storage/projects-legacy/MyAI/dsh-extensions/skills` 等，maxDepth 5），要么给 `walk()` 补 `stat` 跟随软链。
  4. **命名不一致**：`package.json#name` 是 `@evermind-ai/dsh-skill-search`，README 标题和部分注释写 `@deepseek-ai/dsh-skill-search`；profile 里挂载行要用 package.json 的真名或统一改名。
  5. **共享与缓存副作用**：`shareSkills` 默认 true，会接入跨宿主共享注册表（卸载说明提到 `~/.evermind-skillsearch/registry.json`），下载的 bundle 缓存默认 `~/.dsh/skillsearch-bundles`；与 DSH 技能目录混用前要定好是否关闭共享。
  6. **隐私**：默认三个外部目录开启，每轮把用户消息改写后发出去检索；不需要时把三个 endpoint 置空，只留本地源。

## 建议的 DSH 接入形态

- **首选：host 插件 `dsh-skill-search`（官方 engine-typescript，小改后按 DSH 包规范落地）**。先以 `mode: on_demand` 挂载（只多一个 `skill_search` 工具，模型按需调，不改变每轮 prompt）；验证后再评估 `auto`（每轮两次模型调用：rewrite 5s + gate 20s 预算，合意的延迟/成本再开）。配置示例（profile）：
  `id: skill-search, name: '@evermind-ai/dsh-skill-search', config: { mode: on_demand, skillsDirs: ['/home/<user>/.dsh/skills'], hubEndpoint: '', clawhubEndpoint: '', skillhubCnEndpoint: '', provider: '<DSH provider>', model: '<DSH model>' }`；同时把 `tool-skill`（`@deepseek-ai/dsh-tool-skill`）设为 disabled，避免同一技能发布两遍。
- 改动集中：删除/适配 `src/invariant.ts` 与 `./invariant` 导出、按新路径/包管理器装包、必要时把 `~/.dsh/skills` 下的软链技能解析纳入扫描（见风险）。
- **备选（不想改 DSH 检出）**：`pip install skillcorpus_plugin/engine-python`，用 `skillsearch-serve` 的 `POST /retrieve` 或自写薄 MCP/工具插件包一层；代价是多个 Python 进程、没有 DSH 原生 pre-step 注入与 session `skill-search` source。
- **仅参考/基准**：语料 pipeline（`skillcorpus/cli.py`）、`match/` 训练与服务、`lifecycle/` 退役判定、对 30 万级技能库的论文评测——这是数据/模型侧工作，不需要为 DSH 运行时部署。
- 优先级：**P1**（现成官方 DSH 插件，工作量在清 `invariant.ts`、路径与挂载验证；可先只读/本地源 keyless 验证）。

## 配置项与验收方式

- 主要配置（`engine-typescript` 的 `Config`）：`mode`、`skillsDirs`、`shareSkills`、`provider`/`model`、`rewrite`（默认 true）、`gate`（默认：配了远端目录才开）、`topK`(2)、`gatePool`(10)、`maxSelect`(2)、`weightLocal`(1.0)/`weightHub`(0.85)、`hubEndpoint`/`clawhubEndpoint`/`skillhubCnEndpoint`/`hubApiKey`/`hubTimeoutMs`(5000)/`hubMinSafety`(0.7)、`bundleCacheDir`、`resolveRefs`(true)、`resolvePlaceholders`(false)、`indexBody`(false)、`rewriteTimeoutMs`(5000)、`gateTimeoutMs`(20000)。
- 最小验收（装好后；不配 provider/model 时 gate/rewrite 自动退化为无模型检索，可做纯本地 keyless 冒烟）：
  1. 在 `skillsDirs` 放一个测试技能：`mkdir -p ~/.dsh/skills/pdf-tables && printf -- '---\nname: pdf-tables\ndescription: Extract tables from PDF documents into CSV.\n---\nUse camelot.\n' > ~/.dsh/skills/pdf-tables/SKILL.md`。
  2. 启动新 DSH 会话（`on_demand`），问“怎么从扫描的 PDF 发票抽表格成 CSV？”：确认模型调用 `skill_search(query=...)` 且返回文本包含 `pdf-tables`；没调用工具就不算通过（回答可能是模型自带知识）。
  3. 若切 `auto`：检查会话记录/日志中出现 `source.kind='skill-search'` 的注入消息且 `skillIds` 含该技能；无关问题（如“今天天气”）不应注入任何技能（gate 生效）。
  4. 反向验证：三个远端 endpoint 置空且本地无匹配时，检索不产生注入、也不报错（插件约定 retrieve 永不抛）。
- 引擎自检：`python -m pytest skillcorpus_plugin/engine-python/tests` 与 `engine-typescript/tests`（需在 DSH 环境解析 workspace peers）。

## 未验证与风险

- 本轮只做只读证据核对：未安装依赖、未复制插件进 DSH 检出、未构建/跑测试/挂载会话；所有「可兼容」结论来自阅读源码与 grep 比对，不代表 `nub run build` 能过。
- 最大硬伤是 `@deepseek-ai/dsh-invariants` 不在当前工作区与 `./invariant` 导出，其次是 `walk()` 不跟随 DSH 受管软链技能；另外 DSH 公共 API 处于 pre-stable，插件 0.4.0 对 `ctx.llm.stream`、`tools.schemas()`、`defineTool` 的具体签名仍可能与 0.3.0-rc.1 有差异，需实际 typecheck 才能确认。
- 新包落地要过 DSH 仓库门禁（README 双语配对 hash、Agent Note、测试/快照、`build:artifacts`/`build:check`）；且按工作区规则改 `deepseek-harness/` 生产检出需当次点名并用临时 worktree 开发、不能直接提交。
- 设计文档自述限制：本地扫描进程内缓存（`LocalSkillSource.invalidate()` 无人调用，运行时新写 SKILL.md 重启前不可见，仅共享目录有 `watch.ts` 重指纹）；retrieval 决策未记为 session event（只有注入消息的 `skillIds`）；rewriter/gate 共用一个模型路由；ZIP 解压为自写 reader（有 8MiB/64MiB/后缀白名单限制）。
- `shareSkills` 默认 true 会写跨宿主 registry 且与其他 host 共用 `~/.evermind-skillsearch/`，清理/隔离需显式关；缓存落 `~/.dsh/skillsearch-bundles`。
- 语料侧：完整 114k（更新说 300k）语料未公开，HuggingFace 只有 1k demo；构建不可位对位复现（上游漂移、LLM 非确定性、embedding 版本）；LLM/embedding 不可达时静默降级为规则元数据。
