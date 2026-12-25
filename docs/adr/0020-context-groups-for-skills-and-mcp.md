# 技能与 MCP 按命名分组按需加载

- 状态：已演进至 0.2.0（2026-12-25 校准，配合 [ADR-0021](0021-unified-task-manager-v3-prefix-cache-and-skill-evo.md)）

`~/.dsh/skills/` 的 388 个技能和 7 个 MCP server 此前全部默认进入模型上下文并预注册工具，工具选择与 token 压力都随数量增长。决定引入 `dsh-context-groups` 插件：把自定义技能与 MCP 按主题/来源分成命名组，模型默认只看到紧凑的组目录（id、名称、描述、MCP 名单），调用 `load_group` 后才把该组技能目录加入上下文并挂载该组 MCP。

## 决定

- **分组范围**：只分组 `~/.dsh/skills`（`user-dsh`）的技能。项目级 `.dsh/skills`、`.agents/skills`、bundled/runtime 与插件自带技能始终可见，不受分组影响。
- **配置来源**：`~/.dsh/context-groups.toml`。组支持显式技能名/短 glob 与来源根目录；MCP server 定义整体搬入组内 `[[groups.mcp]]`，profile/preset 不再保留 `mcp-client` 条目。
- **常驻豁免**：`pinned = true` 的组在会话启动时自动加载（基础组）；用户直接 `/技能名` 仍可调用未分组/未加载技能；`excluded_skills` 是硬排除，三层都不可见。
- **按需加载语义**：`load_group` 可一次加载多组；组目录常驻系统提示，技能正文仍由 `skill` 工具按需读取；MCP 连接在组加载后才创建并注册工具。加载状态是会话内存态，新会话重置，不做 unload。
- **未分组技能**：不进入模型目录，但保留用户 `/技能名` 直调；需要模型看见时写进某组或 `always_visible`。
- **旧机制退场**：用插件内置的 `skill` 工具/目录实现替换官方 `tool-skill`（须在 profile/preset 停用它以免重复注册）；排除旧 `enable-project-skills` 技能；关闭 OpenViking 技能目录注入（`skillCatalog = false`），避免第二套技能目录。
- **只读面板**：侧边栏提供分组清单、描述、成员与当前会话加载状态，不提供任何加载或改配置操作；加载只由模型调用 `load_group` 触发。

## Considered Options

- **只把分类描述加进 prompt，仍全量保留技能/MCP**：否——上下文与工具数量不降，无法验证按需加载。
- **启动时仍连全部 MCP，只隐藏工具**：否——保留了进程与连接成本，且服务器故障仍影响启动；分组要真正做到“未加载完全不注册”。
- **自动按项目路径/模型猜组并预加载**：否——可预测性差、易把无关 MCP 拉起；由模型显式 `load_group`，用户可用 `/技能名` 兜底。
- **做 unload 与热重载配置**：v1 不做——MCP 断开与技能目录收缩的状态一致性复杂；会话内存态、新会话重置更简单可验。

## Consequences

- 模型先读组目录再调 `load_group`，多一轮决策；组描述必须足够具体，否则会漏选或乱选。未分组技能用户仍能 `/name`，但模型不知道它存在。
- 分组文件是唯一 MCP 事实源；再加 MCP 改 TOML 即可，不再改 profile/preset。替换 serverName 或删除组时需检查旧连接随新会话刷新。
- `src/skill.ts` 是官方 `tool-skill` 的 vendored fork，升级官方包要对照 diff；官方 `skill-filesystem` 与 OpenViking 自己的 provider 保持不变。
- 状态面板通过宿主路由轮询会话内存快照；MCP 异步连接失败不回滚组技能可见性，只显示失败状态。
- 配置校验（重复组 id、跨组重复 serverName、非法模式/目录）在启动时拒绝整份配置并给出文件路径与组位置，避免半生效。

## 2026-12-25 校准（v0.2.0：18 高内聚全局分组 + 项目级分组 + 零重载持久化）

配合统一任务管理器 Schema v3（废除旧 3 套 `task-console-*` 预设、工作流内化进 `dsh-task-manager`）与前缀缓存体系（见 [ADR-0021](0021-unified-task-manager-v3-prefix-cache-and-skill-evo.md)），`dsh-context-groups` 升级至 0.2.0：

- **全局 18 高内聚分组（12 → 18）**：撤销 `projects` 全局组（项目技能迁回各自 `<项目根>/.dsh/skills/`），拆纯 `3d` / `gis`、`ui-design` / `docs-notes`、`dsh-dev` / `desktop-ops`、`software-dev` / `dotnet` / `git-release`，新增按需工具组 `browser`、`reverse-eng`、`skill-evolution`，共 18 组：`base`、`code-search`、`software-dev`、`dotnet`、`git-release`、`rust`、`unreal`、`unity`、`3d`、`gis`、`ui-design`、`docs-notes`、`dsh-dev`、`desktop-ops`、`media`、`browser`、`reverse-eng`、`skill-evolution`。
- **按需工具门控（`tools = [...]`）**：每组除技能与 MCP 外，支持经 `tools.restrict({ deny })` 门控冷工具（收纳 `ego_*` 30、`blender_*` 6、`desktop_*/window_*/seat_input` 7、技能演化 26 共 69 个冷工具），未加载时完全隐藏。
- **冲突流程技能清零与 `inline_skills`**：88 条冲突外部流程技能清零（15 条融入 `dsh-task-manager` v3，其余物理删除或取消软链 + `excluded_skills` 双保险）；常驻 `base` 极简瘦身（Q28）并支持 `inline_skills` 直接内联静态前缀。
- **项目级 `<项目根>/.dsh/context-groups.toml`（Q29）**：支持按项目声明 `pin_global_groups`（如代码项目自动 pin `code-search` 省掉首轮握手）、`hide_global_groups`、`inline_skills` 与项目私有组（禁止与全局组 id 重名；小项目无需配置，完全向下兼容）。
- **Session 持久化与增量技能目录**：推翻 v1「纯内存 WeakMap、重启即丢」的局限，将 `loadedGroups` 持久化进会话存储（重启、恢复、压缩后自动静默保活已加载组与 MCP，不再要求模型重调 `load_group`）；`<available_skills>` 改为增量 Delta（`diffCatalogEntries` / `renderCatalogDelta`），不再整表重吐；只读状态面板迁入每会话右侧边栏。
