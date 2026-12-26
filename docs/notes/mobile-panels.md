# 手机端缺失面板入口与打不开的面板（t-mobile-panels）

对应 `t-mobile-survey`（问题清单第 4/6/7 条）与任务 `t-mobile-panels`。本轮不猜结论：先在手机视口（390×844 / 360×800，`isMobile+hasTouch`）经 LAN 网关（`http://192.168.1.6:10001/`，即用户手机唯一可用入口）逐项实测，再按实测缺口修，最后桌面 1280×800 回归。

## 一、盘点结论（先测后判）

`t-mobile-survey` 之后有几处修复已经落地，实测排除：

- **面板数据源已按页面主机名取地址**：`dsh-extensions` `e643eb3`（2026-12-18）之后，API 池（10003/status）、观察台（10005）、自动化观察台（10030）、自进化（10012）的客户端都用 `window.location.hostname`，LAN 网关（`~/.dsh/bin/dsh-lan-gateway.mjs`，2026-12-18 panel forwards）把 10003 `/status`、10005 全量、10030 的 `/observatory` `/report` `/health` 发布到 LAN。实测 192.168.1.6 上这些端口全部 200。
- **抽屉里选面板会自动收起**：`ui-layout` `stores.ts` `selectPanel()` 在 viewport < 768 时把 `narrowExpanded=false`，点面板后抽屉关闭、主面板出现，不需要额外提示。
- **全局面板入口全部在册**：抽屉 `nav[aria-label="全局面板"]` 实测 9 个入口：插件 / 自动化任务 / 任务管理 / API 池 / 观察台 / 自动化观察台 / 上下文洞察 / OpenViking / 更多。
- **自进化（10012）已退役**：`~/.dsh` `0b47677`（2026-12-25）把 `dsh-evolution-status` 从 web profile bundles 撤出，10012 服务不再监听，7 大引擎状态合并进自动化观察台（10030）。手机上「看不到自进化面板」是退役结果，不是故障；LAN 网关里 10012 的 forward 是遗留死转发，可选清理（本次未动）。

实测仍然存在的缺口（本轮修复对象）：

| # | 面板 | 现象（390×844 实测） | 根因 |
|---|---|---|---|
| 1 | 抽屉与入口 | 侧栏打开按钮 28×28，全局面板行 32px，账号菜单（登录态=未登录）32px —— 手机上唯一入口全是小触控目标（survey 第 7 条） | `ui-sidebar`/`ui-settings-account` CSS 没有 `@media (pointer: coarse)` 规则 |
| 2 | 观察台（dsh-view，10005） | 面板能开、iframe 200，但页面不可读：表头 5 个 pill+2 按钮被挤成竖排单字；无 viewport meta；grid `minmax(340px,1fr)` 在 390 里贴边；按钮高 22px | `~/.dsh/bin/dsh-view.py` 的 PAGE 没有窄屏适配 |
| 3 | 设置 → 模型（模型路由/模型选择） | 模型提供商行「编辑 / 删除」按钮 28px 且允许折行：`Auto（本地自动路由）` 行出现「编 辑 / 删 除」两行字 | `ui-settings-models` `.rowActions` 按钮 `white-space` 默认 normal、可收缩 |
| 4 | OpenViking（Studio，10006） | 手机上白屏/浏览器无法连接；本机模拟里 iframe 固定 `http://127.0.0.1:10006/studio/`，Studio 页报「无法读取本地加密凭据。请使用 HTTPS 或 localhost…」 | 见下「确实无法在手机可用」 |

以下面板实测**本来就正常**（截图见证据目录），本轮不改：API 池、自动化观察台、上下文洞察、插件、自动化任务、任务管理（含「模型路由」弹窗）、模型选择菜单、设置 → 模型页导航。

## 二、改动文件

### 1) deepseek-harness（worktree 分支 `task/tmobilep`，commit `c832d4a051`）

- `packages/client/ui-sidebar/src/client/HeaderLeadingControls.module.css`：`@media (pointer: coarse)` 下把抽屉唯一的入口按钮（`shell.leading` 的 opener）改为 `::after inset: -8px`，视觉仍是 28px 图标、命中区 44×44；`--dsh-frame-leading-clearance` 等桌面几何不变。
- `packages/client/ui-sidebar/src/client/SidebarRoot.module.css`：`@media (pointer: coarse)` 下 `.panelEntryWide .panelRow { min-height: 44px }`（抽屉/展开态全局面板行 32→44）与 `.iconButton::after { inset: -8px }`（侧栏折叠按钮）；桌面展开/rail 几何不动。
- `packages/client/ui-settings-models/src/client/ModelsSection.module.css`：`.rowActions .secondaryButton/.dangerButton { flex: none; white-space: nowrap }`（按钮不再被压到折行），`@media (pointer: coarse)` 下同选择器 `height: 44px`。
- `packages/client/ui-settings-account/src/client/AccountMenu.module.css`：`@media (pointer: coarse)` 下未登录「更多」（设置入口）行 32→44px。
- 测试（styles 合约，与各包既有 CSS 断言同风格）：
  - `packages/client/ui-sidebar/tests/sidebar-styles.client.spec.ts`：新增粗指针块断言（面板行 44px、iconButton::after 命中、opener 44px 命中且桌面仍 28px / 32px）。
  - `packages/client/ui-settings-models/tests/styles.client.spec.ts`：新增 rowActions nowrap + 粗指针 44px 断言。
  - `packages/client/ui-settings-account/tests/account-menu-styles.client.spec.ts`：新增未登录行粗指针 44px 断言。
- 构建产物 `packages/client/<pkg>/lib/client.js`（未入库，`.gitignore`）：本次在 worktree 里用根 `node_modules/.bin/tsdown` 重建了 `ui-sidebar`、`ui-settings-models`、`ui-settings-account` 三个包。

### 2) ~/.dsh（main 分支，commit `e257a1b`，已推送）

- `bin/dsh-view.py`：`<meta name="viewport" content="width=device-width, initial-scale=1">`；`header` 允许换行（`flex-wrap: wrap`）；`.grid` 用 `minmax(min(340px,100%),1fr)`；卡片 `.row` 允许换行、桌面输入框可伸缩；`#events{overflow-x:auto}`；新增 `@media (max-width:720px)`：正文 14px、按钮 `min-height:44px`、卡片图高度自适应、时间轴缩略图 150px、行内控件间距 8px。已 `systemctl --user restart dsh-view.service` 生效（静态只读页，瞬时重启）。

### 3) MyAI（本 worktree 分支 `task/tmobilep`）

- `docs/notes/mobile-panels.md`（本文）+ `deepseek-harness` submodule 指针。

## 三、改前 / 改后实测（数字来自探针 JSON，见证据目录）

| 指标 | 改前（生产 :10001 当前 main） | 改后（本次重建 bundle 通过路由替换加载 + dsh-view 已重启） |
|---|---|---|
| 390×844 文档宽 / 横向溢出 | 390 / 390 | 390 / 390 |
| 360×800 文档宽 / 横向溢出 | 360 / 360 | 360 / 360 |
| 抽屉入口按钮 | 28×28，命中区 28（点 x-4 / y+34 落到别处） | 视觉 28，命中区 44（`::after inset -8px`，同点都命中 opener） |
| 抽屉全局面板行 | 258×32 | 258×44 |
| 账号菜单（未登录「更多」→设置入口） | 32px | 44px |
| 设置 → 模型 提供商行按钮 | 28px 高、`white-space: normal`、`flex: 0 1 auto`，第 2 行「编辑/删除」折成 2 行文字 | 44px 高、`nowrap`、`flex: 0 0 auto`，全部 1 行，宽 51/51/49/51 |
| 观察台（dsh-view）390 | 无 viewport、表头挤成竖排单字、页面 1400px 级宽度 | viewport+换行：表头 144px 四行、按钮 44px、单列卡片、文档宽 390 |
| 观察台 iframe 内文 390 | 旧版竖排不可读 | 9343 字符，可读 |
| OpenViking | 手机不可用（见下） | 同（本轮不改） |
| 1280×800 桌面回归 | 面板行 32、设置按钮 28×51/49、opener 无（桌面展开态） | 同上逐项一致（仅 white-space 变 nowrap，尺寸不变） |

## 四、逐面板手机证据（390×844 经 LAN 网关，`http://192.168.1.6:10001/`）

截图目录 `/home/sx/.dsh/tmp/tmobilep-panels/shots/`（`final-390x844-*` = 本次重建 bundle 后；`lan-390x844-*` = 改前生产同路径实测，用于对照）：

- `final-390x844-00-landing.png` 落地页；`01-drawer.png` 抽屉（9 入口，44px 行）；
- `10-panel-key-pool.png` API 池（200 /status，正文 3.7k 字符）；
- `10-panel-view.png` 观察台（iframe 200，响应式页面）；
- `10-panel-obs.png` 自动化观察台（200 /api/state + /observatory）；
- `10-panel-ctx.png` 上下文洞察；
- `10-panel-ov.png` OpenViking（失败页，见限制）；
- `10-panel-task.png` 任务管理；`10-panel-plugins.png` 插件；`10-panel-schedules.png` 自动化任务；
- `20-account-menu.png` 账号菜单（44px 行）；`21-settings.png` 设置；`22-settings-models.png` 设置 → 模型（按钮 44px 不折行）；
- `24-routing-dialog.png` 任务管理「模型路由」弹窗（390：350×674，无溢出）；
- 模型选择菜单 390：`lan-390x844-33-model-menu.png`（240×110 三项，弹出在视口内；本次未改该面板）。
- 360×800：`final-360x800-*`；桌面回归 1280×800：`final-1280x800-*`、`desk-1280x800-50-panel-*`（OV Studio 桌面可加载 onboarding）。
- 探针原始 JSON：`/home/sx/.dsh/tmp/tmobilep-panels/final-390.json`、`final-360.json`、`final-1280.json`、`shell-desk-before.json`、`shell-desk-after.json`；脚本副本 `worktree/.scratch/mobile-panels/`。

## 五、确实无法在手机可用的面板

**OpenViking（Studio，127.0.0.1:10006）**：

- 现象：面板能打开（入口在、主面板标题/版本号正常），但 iframe 里是错误或空白——手机上 iframe 指向 `http://127.0.0.1:10006/studio/`，那是手机自己的回环，直接连接失败；即便把 10006 发到 LAN，Studio 的凭据存储要求 `crypto.subtle`（仅安全上下文：HTTPS 或 localhost）与 IndexedDB，LAN 明文 HTTP 下 `crypto.subtle` 为 undefined，页面报「无法读取本地加密凭据。请使用 HTTPS 或 localhost…」。
- 为什么本轮不改：`studioUrl` 由 `dsh-openviking-enhance`（dsh-extensions 下的 vendor submodule）宿主半边按本机 endpoint 生成，且 Studio 的加密存储是上游安全设计，改它等于在明文 HTTP 上降级凭据保护；要走 LAN 需先给网关加 HTTPS 信任链（独立议题）。
- 替代方案：手机上看用量/上下文走**上下文洞察**面板（正常）；OpenViking Studio 请在桌面本机 `http://127.0.0.1:10006/studio/`（或 GUI 的 OpenViking 面板在 `127.0.0.1:10001` 下）使用；`dsh-openviking` 的记忆/上下文能力本身在服务端工作，手机端会话照常可用。

## 六、构建与生效

1. **deepseek-harness**（worktree 内已构建并测试）：
   ```bash
   cd /home/sx/.dsh/task-manager/worktrees/tmobilep/deepseek-harness
   node_modules/.bin/vitest run packages/client/ui-sidebar/tests/sidebar-styles.client.spec.ts \
     packages/client/ui-settings-models/tests/styles.client.spec.ts \
     packages/client/ui-settings-account/tests/account-menu-styles.client.spec.ts   # 24 passed
   # 每包重建 client bundle（lib 是构建产物，未入库）
   for p in ui-sidebar ui-settings-models ui-settings-account; do (cd packages/client/$p && ../../../../node_modules/.bin/tsdown); done
   ```
   worktree 的 `deepseek-harness` 是从主检出 `git worktree add` 出来的；`node_modules` 为指向主检出的符号链接（仅用于构建/测试，不入库）。测试**基线对照**：另 4 个 ui-sidebar 组件套件在 worktree 因模块解析指向主检出 `ui-slots/lib` 而失败，改前改后同 4 个失败（环境问题，非本次改动），主检出跑同一套 9/9 全绿。
   生效路径（本次未自动 merge）：`task/tmobilep`（harness 分支）合入 master 后，在主检出 `deepseek-harness` 重建上述 3 个包，然后 `~/.dsh/bin/dsh-all-restart.sh`（或 `systemd-run --user --on-active=25s ~/.dsh/bin/dsh-all-restart.sh` 延时，避免断当前会话）。
2. **~/.dsh dsh-view.py**：已 commit + push，并已 `systemctl --user restart dsh-view.service` 生效（手机上打开观察台即是新页面）。
3. **MyAI**：`docs/notes/mobile-panels.md` + `deepseek-harness` 指针提交在 `task/tmobilep` 分支，**未 merge**（遵守「严禁自动 merge」）。

## 七、回滚路径

- `~/.dsh`：`git -C ~/.dsh revert e257a1b && systemctl --user restart dsh-view.service`（或 `git checkout e257a1b^ -- bin/dsh-view.py` 后重跑 `py_compile` + 重启）。
- deepseek-harness：`git -C .../deepseek-harness checkout task/tmobilep~1`（丢弃 `c832d4a051`）或合入前直接删分支；主检出未合入前生产不受影响（本次生产 :10001 运行的就是 main 代码，验证用路由替换加载重建 bundle，未写生产目录）。
- MyAI：删除 `task/tmobilep` 分支即可（仅文档 + 指针）。

## 八、边界与未做

- 未改全局字号规则（`t-ui-font20` 未落地，本轮只动触控目标与换行，没改任何根字号/全局 token）；未动 niri/waybar；未 pkill；未读剪贴板。
- 未改 `dsh-view-panel`/`dsh-key-pool`/`dsh-auto-evolution` 的插件代码（它们已按主机名取址且窄屏可读），仅 `dsh-view` 页面本体做了响应式。
- 未改 `dsh-openviking-enhance`（vendor submodule，见第五节）。
- 未清理 LAN 网关里已退役的 10012 forward（可选清理项，不在本轮范围）。
- 未在真机浏览器实测：仍为 Chromium 390×844 / 360×800 / 1280×800 视口模拟（isMobile+hasTouch，`matchMedia('(pointer: coarse)')` 实测为 true）；手机上的“真机差异”只可能来自浏览器/字体，布局结论已在 390 抓取。
- `@deepseek-ai/dsh-timeline` 的 `timeline_tree/timeline_tasks` 工具在本执行会话未暴露（`dsh-task-manager/src/tools-entry.ts` 把它们列在 manager 预设），因此进度只通过 `task_report` 汇报。
