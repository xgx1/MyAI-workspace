# ChatFlow 虚拟化交接（阶段 2–3）

写给接手这个专项的新会话：本会话只做到阶段 1，阶段 2/3 是整块改写，别在旧会话里续。

## 现状（已落地）
- 阶段 1 已推送：`93172676ff` refactor(ui-chat)「顶行取法收敛到 flow-rows seam」。`packages/client/ui-chat/src/flow-rows.ts` 是顶行取法的唯一定义处。
- 引擎按整行集合的几何读取**已是对数级**：`chat-viewport`(52) + `chat-scroll`(75) + `fold-follow`(15) = 142 例全绿，其中两条 4096 行顶行定位用例 349–501 ms。所以「再优化轮询/查找」没有收益，别做。
- 实机量测（3081，真浏览器，18 行已折叠会话）：407 个 DOM 节点、约 22 节点/行、列高 2331 px。按此比例 1600 行极端会话约 3.5 万个节点。收益在**首屏与滚动帧**，不在单次取行。

## 三条被否掉的捷径（省时间，别重试）
1. **行高 stub / 占位假高度** → 否。`ChatView.module.css` 的行距由 `:has()` 与兄弟组合决定，占位块会让窗口边界高度跳动，滚动条抖。
2. **只隐藏窗口外 DOM、不改取行** → 否。引擎按整行集合查询 `[data-chat-anchor-key]` / `[data-chat-flow-key]` / `[data-chat-turn]`，隐藏不降低查询成本，DOM 也不会减少。
3. **分段虚拟化 / 只对超长会话启用** → 否。`flow-motion` 的折叠批次跨帧持有元素引用（`InputFoldBox.element`、`ShrinkAnchor.element`），分段边界一出现这些引用就失效。

## 唯一干净路径：阶段 3「行几何 owner」
引入一个行几何对象，**由 ChatView 实例持有，绝不做成模块级单例**（多实例并存是既有用法）：
- `count`：总行数
- `rectOf(i)`：第 i 行在列表坐标系（非视口）里的绝对 rect
- `indexOfAnchor(key)`：anchor key → 行号
- `totalSize`：列表总高
- `isHidden(i)` / `isMotion(i)`：该行是否在窗口外 / 是否处于折叠动画批次

改写 `use-chat-viewport.ts` 的四处取法：`readingReference`、`measureClosing`、`keepAboveClosing`、`anchor`。
同时把行身份与 `flow-motion` 批次持有的元素身份对齐——**批次里存行 key，不存 element 引用**，这样窗口外 DOM 可以安全卸载。

## 验收
- `nub run test packages/client/ui-chat`：全绿，含 4096 行顶行定位用例。
- `nub run build`：10/10。
- 3081 真机：>1000 行会话首屏 DOM 节点 < 1500；滚动/折叠不掉帧。
- 阶段 1 的 seam 只保留一套取法，不留新旧两路。

## 环境提醒
- 改动落点 `deepseek-harness-dev`（分支 `dev`，HEAD `93172676ff`；dev 实例 3081 / `~/.dsh-dev`）。生产检出只准读，别在那里构建。
- **`/home` 现已 99%（800G 剩 12G，btrfs）且内核报 `incorrect extent count`，写对象会被静默截断成 0 字节**（本会话的 .git 对象损坏就是这么来的）。动手前先腾空间，提交后跑 `git fsck --connectivity-only` 复核。
