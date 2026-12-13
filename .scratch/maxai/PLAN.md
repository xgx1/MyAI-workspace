# MaxAI：从自己的 fork 再分叉一份 DSH，砍到只剩需要的

2026-12-12 提出。目标：一个只保留必需能力的 DSH，插件/能力先全关，再一个个开回来。

## 待定的三个决策（决定做法，不定就开工等于白干）

1. **MaxAI 还追上游吗？**
   - 追（`origin` 仍指 deepseek-ai/deepseek-harness）：只能**关装配**，不能删源码——删过的包每次吃上游更新都冲突。
   - 不追（指针只留自己的 fork）：可以删源码，但上游的修复/新特性以后只能手工搬。
2. **"全删"删到哪一层？** 只删 `cordis.patch.toml` 里的装配行，还是连 `packages/` 源码一起删？源码删掉不影响运行面（还是同一份构建），只影响仓库体积和你以后能不能开回来。
3. **从哪分叉？** `fork/master`（= 生产在跑的 `ed34267e2b`）还是 `fork/dev`。

## 为什么建议先不 fork

"全关 + 一个个开" 今天就能做：`packages/bundle/base/cordis.patch.toml` 的 103 行是装配，profile 里任何一行都能 `disabled = true`（生产已经关了 27 行）。先拿一份"只留核心"的 profile 跑起来，确认最小可跑集，再决定要不要一个独立检出/独立仓库——关装配可回退，删源码不可回退。

## 103 行的分档

### 必须留（不留就起不来或会话跑不动）

| 行 | 理由 |
|---|---|
| typert / typert-loader / typert-gateway / remote-access | API 通道与 RPC 骨架 |
| session / session-log-deepseek / session-persistence-jsonl / session-data-persisted / session-query-sqlite / session-projection / session-projection-cache | 会话存取、投影、搜索 |
| storage / storage-json / storage-domain / working-directory | 状态与 cwd |
| credentials / authorization / deepseek-auth / deepseek-account | 登录态与凭证 |
| llm / llm-pi-ai（或 llm-deepseek）/ agent / agent-default-model / agent-loop / system-prompt | 模型与回合循环 |
| tools / tool-registry-native | 工具执行面（"tool executor unavailable" 说的就是这个） |
| agent-preset-registry | 预设机制，空白模式靠它 |
| sandbox / sandbox-policy / fs-sandbox / approval / permission | 安全边界，不能砍 |
| subprocess | 跑子进程 |
| web / web-deepseek-api | 前端壳与后端 API |
| token-meter / compaction-basic / command-compact | 上下文压缩（不压缩＝长会话必炸） |
| spill-local / spill-policy | 大结果外溢 |

### 考虑关掉（省启动、省请求、省 token）

| 行 | 关掉的代价 |
|---|---|
| session-title / session-title-llm | 新会话少一次模型请求（省 token，会话名变默认） |
| agent-instructions | 不再注入 AGENTS.md（空白模式本来也不要） |
| skill / skill-filesystem / tool-skill / upstream-skills | 没有技能面 |
| tool-bash / tool-pwsh / tool-fs / tool-fs-search / fs-observation-policy / shell-env / bash-sandbox / pwsh-sandbox / tool-jobs / jobs | 没有内建文件与命令工具（空白模式只要 run_rust） |
| ptc-runtime / workflow-ptc / tool-workflow / tool-registry-ptc | 没有 PTC 与 workflow 工具面 |
| subagent / subagent-spawn-in-process / subagent-fork-in-process / tool-subagent* / tool-agent-team / agent-team | 没有子 agent |
| goal / goal-round-driver / command-goal / tool-goal / plan-mode / tool-todo | 没有目标与计划面 |
| web-search-deepseek / web-fetch-http / tool-web / mcp-resources | 没有联网与 MCP |
| timer / hmr / otel / session-telemetry-otel / plugin-manager / tool-plugin-manager / plugin-package-inventory-deepseek / config-editor / settings | 运行时与管理面 |
| image-offload / tool-result-pruner / session-checkpoint-policy / timeout-policy / repeat-tool-reminder / command-feedback / user-questions / cli-account / deepseek-llm-api-extensions | 细节策略 |

### 我们自己的

| 行 | 说明 |
|---|---|
| tool-rust-ptc | 空白模式唯一工具 `run_rust`（在 profile 的 `preset-blank` 里挂） |

## 第一步（不需要任何决策就能做）

1. 在生产侧重启前，拷一份 `~/.dsh/profiles/web/cordis.patch.toml` 做实验件。
2. 把上表"考虑关掉"的行逐条 `disabled = true`，每加一批就重启一次，记下第一个起不来的行——那就是漏掉的必须项。
3. 得到最小可跑集后，再回答上面三个决策，决定 MaxAI 是"一个 profile"还是"一个独立检出/仓库"。
