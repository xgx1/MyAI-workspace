# CoralBricks $9.99/月「无限量」订阅深挖（2026-12-21）

> 全部官网口径为 2026-12-21 15:12 CST 现场抓取（页面本体，非二传）；30 天用量沿用 `deepseek-flash-price-options-2026-12-21.md` 同一口径（`~/.dsh/tmp/ds-price/flash_agg_30d.json`）。
> 本地存档：`~/.dsh/tmp/cb/`（terms.txt / pricing.txt / subscriptions.txt / docs.txt / status.html 等）。

## 0. 一句话结论

**$9.99/月 买的是「一个人 + 一路串行 agent」的无限量 Value 档开放模型 + 专属 API key，不是无限并发 API；买不到现成的——只能等邀请，或在放席位时抢（下一次北京时间 2026-12-22 02:00，500 席，此刻距开抢约 10 小时 47 分）。**

按我们 30 天真实用量（47,973 次调用 / 9.018B tokens / 46.9M 输出）：同样的 Value 档按量价是 **$54.04/月**，订阅 $9.99 只要它的 18.5%；但**订阅 key 同时只能跑 1 个请求**，我们峰值 5 小时窗口的用量在 1 并发串行下要 ~12.6 小时才能跑完（2.5 倍），所以它只适合挂一路串行的主 agent，不能承接整个 DSH 的并行 subagent / 多会话负载。定性：**极端档，建议免费申请、拿到再试一个月，不撤现主链路。**

## 1. 官网口径：$9.99 给什么、限什么

| 项 | 官方原文要点 | 来源 |
|---|---|---|
| 价格 | $9.99/月；USD、未含税；绑定卡按月自动续费；Billing 里可随时取消，取消后 key 用到已付月末；无按比例退款 | 定价页 / 订阅页 FAQ |
| 用量 | “Unlimited tokens, with no per-token charges”；“There is no token cap.” | 定价页 Subscription |
| 并发（真正的硬限） | “Concurrency: **one request at a time** on the subscription key. A request sent while one is running is refused with a 429, and can be sent again as soon as one finishes.” | 定价页 FAQ |
| 模型 | 仅 5 个、全部 Value 档：`deepseek-v4.1-flash-value`、`amazon-ergo-1.0-value`、`deepseek-v4.1-flash-abliterated-value`、`qwen4-35b-a3b-value`、`qwen4-35b-a3b-abliterated-value`；“No other model is available on the subscription key.” | 定价页 FAQ / 订阅页 |
| 接口 | 专属 API key；OpenAI 兼容 Chat Completions + Responses；Anthropic 兼容 Messages；base URL `https://inference.coralbricks.ai/v1` | 订阅页 / 模型页 |
| 能力 | DeepSeek V4.1 Flash（1214）763B 参数、1M 上下文、默认最大输出 384K、图片输入、工具调用；默认不思考，`reasoning_effort` 可设 low/high/max；Amazon Ergo 1.0 与 Flash Abliterated 默认思考 | 模型页 / 定价页 FAQ |
| 速度 | “Performance varies with request shape, context length, and fleet load.”（无速度承诺） | 定价页 FAQ |
| Flex | 订阅 key 不能用 Flex（`flex_subscription_key`，Flex 是按量特性） | docs |
| 计费边界 | 订阅 key 的请求被月费覆盖；你其它按量 API key 照旧按 token 计费 | 定价页 FAQ |
| 获取 | “by invitation only”：申请表（邮箱 + 你建什么 + 可选项目链接 + 想看哪些模型）；受邀邮件通知，**保留席位 72 小时** | 订阅页 |
| Search | 订阅页另有 “NEXT SUBSCRIPTION LAUNCH · Tue, Dec 22, 2:00 AM GMT+8 · 500 seats · First come, first served · Join the live alert（Notify me 邮箱）” | 订阅页 / 页头倒计时 aria-label |

### 1.1 三档速度/价格对照（官网页面快照，2026-12-20 20:39 PT，24h 滚动值）

| 档 | decode p50 | TTFT p50 | 输入 / 缓存读 / 输出（每 1M） |
|---|---|---|---|
| **Value（订阅即此档）** | **102 tok/s** | **780 ms** | $0.005 / $0.003 / $0.57 |
| Standard | 365 tok/s | 350 ms | $0.19 / $0.008 / $0.60 |
| Fast | 504 tok/s | 390 ms | $0.45 / $0.009 / $1.80 |

FAQ 原文：“The Subscription, Value, Standard and Fast all serve the same DeepSeek V4.1 Flash weights. They differ in speed, time to first token, how many requests run at once, and price.”（同权重，差在速度 / TTFT / 并发 / 价格。）

## 2. 怎么拿到（两条路，都不花钱）

1. **邀请制申请**：订阅页表单填 Email（用将来登录的邮箱）+ “Tell us what you're building” + 可选项目链接 + 想看哪些模型 → “We read every request. If you're invited, we email you and hold your seat for 72 hours.”
2. **抢放席位**：页头横幅/订阅页 `#next-launch` 区块倒计时 **2026-12-22 02:00 GMT+8（= 12-21 18:00 UTC）**，**500 seats · first come, first served**；“Join the live alert → Notify me” 邮箱登记，席位开放时发邮件。抓取时点 15:12 CST，倒计时显示 10h47m。
   - 官网没有解释两种路径的关系（邀请 vs 抢座）；页面明确写 “$9.99 a month, by invitation only. Request access and tell us what you're building.”，同时横幅又挂公开放席。
3. **注册/登录**：Auth0 登录页（邮箱 + Continue / Continue with Google / passkey），带 Cloudflare Turnstile 人机验证 iframe。我们没有提交任何表单、没注册、没填卡。
4. 支付：页面只说 “Renews monthly on your card” + “You can change the card from Billing.”；**支付通道（是否 Stripe）、税率、是否支持中国区/开票，均未在公开页面确认**。

## 3. 合同红线（Terms of Service，Last updated 2026-12-16）

- **5.4 Subscriptions**（原文）：“A subscription is for the personal use of the individual who holds it. Each subscription comes with its own API key and its own limits, including the number of requests it may run at once.”
  - 禁止：转售 / 再许可 / 出租 / 出借 / 转让订阅、其 API key 或模型访问；把订阅访问作为产品/服务一部分提供给他人（含代理、中转、自建 API）；**与他人共享 key 或访问**；**持有或使用多于一个订阅，或用多个账号绕开订阅限制或“一人一座”**。
  - 合规后果：“we may suspend or cancel it, and any related accounts, **immediately and without notice**. Fees already paid … will not be refunded, in whole or in part.” 限制只针对订阅，按量 key 允许转售（5.5）。
- **3.2**：禁止干扰服务或绕过 rate limits；禁止多账号 / 邮箱别名 / 脚本注册 / 机器人自动化拿免费、试用、promo 权益。
- **责任上限**：过去 12 个月为该服务已付金额（对订阅即 ~$120/年）；服务可修改、暂停、终止任何部分，无可用性保证；另含仲裁/适用法（Washington）。
- **数据**（Trust Center + docs）：默认保留内容 30 天、元数据 45 天；组织级开关可开 Zero Data Retention（内容/元数据都不留，但有状态特性会拒绝）；“We do not train on your prompts or completions … every customer, every plan”；**SOC 2 Type II 仍在观察期**，报告未出；可申请 DPA / SCC。
- 提示：12-16 刚改过条款，说明网站/条款仍在快速迭代。

## 4. 公司、口碑、状态

| 维度 | 核对结果 | 来源 |
|---|---|---|
| 公司 | Coral Bricks AI Inc.，San Francisco；联系 hello@coralbricks.ai；招分布式系统/GPU 基础设施 + 推理研究两个岗 | about / careers |
| 创始人 | Hitesh Jain、Divy Vasal（公司自述：相识 18 年，Meta/AWS 14 年） | about |
| 投资 | Afore Capital and Foundations Accelerator（about 页面原文） | about HTML |
| 工程实证 | GitHub org Coral-Bricks-AI 16 个仓库（`reef` 56★）；HF org 3 个 drafter 模型；LiteLLM 官方 provider 列表与 Firmrock 网关均有 CoralBricks 独立 provider；博客有 SGLang/MTP/DFlash2 投机解码、H100 优化、MLCommons 实验等长文 | github/API、HF API、Bing、官网 blog |
| 外部口碑 | 几乎没有独立用户评测：HN 只有一条 2026-05-27 Show HN（9 分、23 评论，创始人 Hiteshjain118 投稿）与一条 drafter（2 分）；Bing/DDG 搜不到 Reddit 或中文第三方评测（DDG 返人机验证，Bing 结果全是官网/聚合站） | HN Algolia / Bing |
| 运行状态 | status.coralbricks.ai（Instatus）：抓取时全部 Operational；30 天上线率各模型均 100%；历史仅 1 起事件：2026-10-22 合作云厂商断电，API 与 Flash Fast 中断 30 分钟，自动切换供应商 | status 页 + history.atom |
| 其他 | 官网自述 “No other model…” / 未含税 / 价格按 USD；“Value” 档原文定位是 “Lowest price for agents that loop” 与 “parallel background work where cost matters more than speed” | 模型页 FAQ |

## 5. 按我们真实用量算

### 5.1 30 天基线（同一份 `flash_agg_30d.json`：47,973 次调用）

| 指标 | 数值 |
|---|---|
| 总 tokens | 9.018 B（未命中输入 197.84 M / 缓存命中 8,773.21 M / 输出 46.90 M） |
| 平均每次调用 | ~187,997 tokens 上下文；978 输出 tokens |
| W49 峰值周 | 20,571 次 / 4.826 B tokens |
| 最大 5 小时窗口 | 4,132 次 / 0.823 B tokens |
| 最大单日 | 5,533 次（12-03） |

### 5.2 账面成本（沿用前一份报告的单价，$0.005 / $0.003 / $0.57）

| 方案 | 月费 | 相对订阅省的 |
|---|---|---|
| CoralBricks Value 按量（本次同款） | $54.04 | 订阅 $9.99 省 $44.05（81.5%） |
| CoralBricks Standard 按量 | $135.92 | 省 $125.93（92.6%） |
| DeepSeek 官方 CN 分时 | ¥779.07（≈$116.1） | 订阅 ¥67.0 省 ¥712（91.4%） |
| OpenCode Go（$10 + 超额余额） | ≈$27 | 省 ≈$17（63%） |
| **CoralBricks Subscription** | **$9.99 ≈ ¥67.0** | — |

**打平线**：$9.99 = 17.5 M 输出 tokens = 2.00 B 未命中输入 = 3.33 B 缓存命中读。也就是**只要用量达到我们 30 天的 18.5%，订阅就打平**；我们 9.018 B 的月用量远超它。但换来的是 Value 档的速度（102 tok/s）和 1 并发。

### 5.3 1 并发串行够不够：用我们的数据实测推算

- 纯 decode：46.90 M ÷ 102 tok/s = 459,833 秒 = **127.7 小时/月**；TTFT：47,973 × 0.78 s = **10.4 小时**；合计 ≈ **138 小时/月**（≈ 4.6 h/天，占整月 19%）。如果只跑订阅这一路串行，月总量放得下。
- 峰值周 W49（占全月 53% 的 tokens / 44% 输出）：输出 20.80 M ÷ 102 = 56.6 小时 + TTFT 4.5 小时 = **≈ 61 小时/周**（占一周 36%）；均速可行，但这一周是连续高强度。
- **最大 5 小时窗口**：4,132 次 / 0.823 B tokens，按输出占比估 ≈ 4.28 M 输出 → 11.7 小时 decode + 0.9 小时 TTFT = **≈ 12.6 小时** > 5 小时窗口（**2.5 倍**）。结论：**该窗口的用量 1 并发串行追不上**，届时会有请求等待/429；这说明其并发来自多个会话/subagent 并行，订阅 key 承接不了。
- 体感：平均每次 978 输出 tokens，Value 档要 ~9.6 s，Standard 只要 ~2.7 s，**每次多等 ~6.9 s**；按 47,973 次/月折算 ~92 小时/月的额外等待（≈ 3.7 h/天；注意这不是纯新增时延——大部分时间我们本来在等工具）。
- 自带限制：订阅 key 不能 Flex；并发 1 时 429 带 `Retry-After: 2 秒`（docs: “concurrency_limit … Retry after Retry-After (2 seconds)”）。并行 agent 的流量要留在按量 key。

## 6. 风险（极端档六项披露，保留前一份报告口径）

1. **收益天花板**：9.018 B tokens 月耗从 ¥779 变 ¥67（省 91%）；与 OpenCode Go 比也省 ~¥114/月。
2. **最坏翻车**：无 SLA；条款保留随时停/改/拒；“unlimited” 仍受 1 并发与平台容量约束；仅限个人、不可分享/转售；数据默认存 30 天（要自己开 ZDR）；被拒/抽不到席位则白等。
3. **隐含前提**：能拿到席位；有可用支付卡；Value 档速度可接受；你接受“单 agent 串行”场景；主链路是否真的愿意切到它。
4. **可逆性**：月付随时取消（双向门）；没有年付/预充值；切回现有 provider 成本为零。
5. **二阶副作用**：若把它设成默认 provider，任何并行 subagent/workflow 会 429 排队；小平台依赖（若后续涨价/关停要重迁）；③ 若把 key 给同事或做代理=直接触犯 5.4，可能连账号一起没了。
6. **止损底线**：最多付 1 个月 $9.99；不充大额；不共享、不转售、不持有第二份；抢不到就算了，主链路不动。

## 7. 建议动作

1. **免费的先做**：用你打算登录的邮箱交 Request access（表单要“Tell us what you're building”；建议照实写：“个人 DSH 编码 agent，OpenAI 兼容 API，单并发串行；月约 4.8 万次调用 / 9 B tokens，97% 缓存命中”）；不需要卡。
2. **想赌抢座**：12-22 02:00（北京时间）前登记 Notify me，设闹钟守 500 席；抢到就付 1 个月 $9.99 实测。
3. **试用验收（1 周）**：只把**单会话串行**的主 agent 切到 `deepseek-v4.1-flash-value` 订阅 key，记录 p50 响应/429 次数/输出质量（对比当前 deepseek-v4.1-flash）；并行任务仍用现有按量 key。
4. **止损**：不年付（也没有年付选项）、不在该平台充钱、不共享 key。

## 8. 未证实 / 待确认（写清边界）

- 邀请 vs 500-seat launch 的关系官方没说；500 席是什么口径（总席/新增/每次）未知。
- 订阅 key 是否支持 `background: true`（docs 只明确 Flex 不行，未写订阅）；并发 1 的边界（流式断连、取消、长请求是否立刻释放并发）未说明。
- `rate_limit_exceeded` 的 RPM 阈值未公开；“无限” 没有公平使用数字，但条款保留停服。
- 注册/支付：是否支持中国地区、税、支付通道（Stripe？）未验证；我们未注册、未提交任何表单。
- 精选评测：官网公开 evals 只覆盖 Fast 端点（BFCL v4 / AA-LCR 等），Value 档没有公开准确率对比；官方声称所有档同一权重。
- 第三方独立评测缺失（无 Reddit/社区口碑），判断只能基于官网、GitHub、HN 帖与状态页。

## 9. 来源清单（2026-12-21 15:12 CST 抓取）

- 订阅页：https://www.coralbricks.ai/subscriptions（含 `#next-launch` 区块）
- 定价页（Subscription FAQ）：https://www.coralbricks.ai/pricing
- Terms of Service（2026-12-16）：https://www.coralbricks.ai/terms
- Docs：https://www.coralbricks.ai/docs
- DeepSeek V4.1 Flash 模型页：https://www.coralbricks.ai/models/deepseek-v4.1-flash
- About / Careers / Trust：https://www.coralbricks.ai/about · /careers · /trust
- 状态页：https://status.coralbricks.ai（Instatus history.atom）
- GitHub org：https://github.com/Coral-Bricks-AI（API 抓取 16 仓库）；HF：https://huggingface.co/coral-bricks-ai
- HN Show HN（item 48297491）：https://news.ycombinator.com/item?id=48297491
- LiteLLM 文档（CoralBricks provider）：https://docs.litellm.com.cn/docs/providers/coralbricks
- 内部基线：`docs/research/deepseek-flash-price-options-2026-12-21.md`、`~/.dsh/tmp/ds-price/flash_agg_30d.json`、官网原文存档 `~/.dsh/tmp/cb/`
