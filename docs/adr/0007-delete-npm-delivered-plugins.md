# 零 npm 插件铁律：所有 DSH 插件必须源码入库并 link 挂载

- 状态：已强化为铁律（2026-12-25 修订；原 2026-09 决定删除 3 个不需要的 npm 插件，现升级为全域强制约束）
- 关联：[ADR-0005](0005-submodule-layering.md)、[ADR-0021](0021-unified-task-manager-v3-prefix-cache-and-skill-evo.md)

生产 profile 的 9 个依赖中，6 个是 `link:` 源码安装、3 个走 npm registry：`@nanmicoder/dsh-agent-teams@0.1.17`、`dsh-context-compression-selector@0.1.0`、`dsh-lan-access@^0.1.1`。在"任何内容都应当源码安装"的总纲下，这三者的上游经实测**全部可 clone**（`git ls-remote` 三次探测均 exit=0），因此「clone 上游 → 改 `link:`」在技术上完全可行、且不损失任何能力。用户判定这三项能力不需要，决定**直接删除**。

## Considered Options

- **改为源码安装**（clone 上游 + `link:`）：机械上可行且零能力损失，是 agent 的推荐；被否——用户判定不需要这三项能力。
- **保留 npm 交付**：被否——与"源码安装"总纲冲突；且 `dsh-lan-access` 声明的是浮动范围 `^0.1.1`（实际装了 0.1.3），版本靠 lockfile 而非意图钉住。

## Consequences

- **净损失三项能力**：AgentTeams 多智能体系统（`agent_teams_*` 整套工具）、局域网访问（GUI 绑定 `0.0.0.0`）、上下文压缩档位选择器。技能 `agent-teams-orchestration-pitfalls` 随之失去对应工具，退化为纯知识文档。
- profile 依赖 9→6、bundles 11→8；`node_modules` 从 18M 降到约 0.2M——那 18M 里约 17.7M 正是这三个包的传递树（`dsh-context-compression-selector-runtime` 独占 13M）。
- 执行顺序固定为**最后一步**，随后重启 `dsh-web.service`（重启会中断当前对话，已获用户授权）。
- 此项推翻 2026-09-13「把 MemOS 与 agent-teams 从 `link:` 改为 npm 交付」的一半——当时为瘦身工作区而改，如今三个包整体退场。

## 2026-12-25 铁律强化（零 npm 插件）

在 2026-12-25 架构总定版中，本 ADR 从「删除不需要的 npm 插件」升级为**零 npm 插件铁律**：

- **强制规则**：所有 DSH 第三方插件必须以 git submodule 形式源码入库 `dsh-extensions/vendor/<插件名>/`，并在 `~/.dsh/profiles/web/package.json` 统一通过 `link:/mnt/Storage/projects-legacy/...` 挂载（Windows 经目录联接解析），绝不向 npm registry 开口子。
- **全量转源码落地**：已将此前走 npm 交付的 3 个活跃插件及 1 个新增上下文透视插件全部转为 `dsh-extensions/vendor/` 源码子模块：
  - `dsh-ego-browser`（`0.18.0`，确保防抢焦点补丁可控，不因 npm 更新静默丢失）
  - `dsh-openviking-enhance`（`0.3.2`）
  - `dsh-openviking-manager`（`1.0.1`，与 `vendor/OpenViking` `1.0.13` 联动对齐）
  - `dsh-context`（`0.100.0`，新增上下文构成与前缀缓存透视插件）
- **验收状态**：现网与重构 profile 均保持 **0 个 npm 交付插件**，全部依赖源码可控、跨机路径一致。
