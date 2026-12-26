# AA>30 · 月 300B tokens 极低价 Token 方案

数据截点：2026-12-21 18:xx CST（18:10 后补查 CheapestInference 实时价、Terms、combined keys 与 Reddit 实况）。沿用 2026-12-21 早间 9.018B/月 基准的 token 结构，等比放到 **300B/月**（×33.27）：未缓存输入 **6.58B**、缓存读 **291.86B**、输出 **1.56B**；约 **159.6 万次请求**，均长 ~18.8 万输入 token、~978 输出 token。AA 当前分：DeepSeek V4.1 Flash 1214 Max **37.67** / High **35.59**，均 >30。

## 结论

- **理论最低（ToS 和限量忽略、能拿到多席位）**：CoralBricks Value $9.99/月/席，1 并发。按实测 102 tok/s，需要 7 席 ≈ **$70/月**；如果掉到只接受 10 tok/s 的底速，需要 61 席 ≈ **$610/月**。ToS 明确一人一订阅、多开违规；12-22 02:00 CST 才放出 500 席邀请，不能把 7 席当可执行前提。
- **规则内可叠购方案：CheapestInference Core Pool**：每个 8h 时段按地区定价——亚洲 00–08 UTC $26、欧洲 08–16 UTC $24、美洲 16–24 UTC $22；3 块覆盖 24h = **$72/月/并发通道**（年付 85 折 **$61.20**），不是全天 $22。每订阅 1 请求并发，同账号可合并多份订阅为 combined key；官方文档明确 Parallel（+1 并发）与 Boost（不增并发、只给并行槽补容量）。3 条并发（9 订阅）= **$216/月**（年付 $183.60）；102 tok/s 需 7 条并发（21 订阅）= **$504/月**（年付 $428.40）。Terms 1.2 允许持续重负载和自动化工作负载，但保留内部阈值不公开的 fair-use 限速/暂停权，不退款、不保证速度/吞吐/请求数。
- **真实口碑/速度**：CheapestInference 自己没公布过 CI 端点的 tok/s 或 TTFT 基准。Reddit r/opencodeCLI 原帖（2026-07-28，42 条评论）里，早期几条只说“快、没延迟、模型没量化”，没人给数字；8–10 月出现多条负面反馈（用户自称、未独立复现）：速度不稳（有时“慢于阅读速度”）、约 20M input 后触发 fair-use 限速、TTFT 6 分钟、退款/扣款投诉，以及 DeepSeek 端点被指实际回 MiMo、上下文只有约 200–250k 而非 1M。245 tok/s 是 AA 对 DeepSeek V4.1 Flash 1214 (Max) 的测量，102 tok/s 是 CoralBricks 的公开值，**两者都不是 CI 实测**。押这个方案前必须小额月付实测自己 188k 上下文的吞吐。
- **不用新平台/不赌条款**：OpenRouter **Batch API** 上的 DeepSeek V4.1 Flash 1214（Sail Research fp4，batch）输入 $0.05/M、缓存 $0、输出 $0.15/M → **≈$563/月**（按本 token 结构）；异步 batch，仅 OpenRouter 主站 Batch API 可用。
- **主流非 batch 按量最低**：Fireworks spot $0.0375/$0/$0.30 → **≈$715/月**；Fireworks Flex → $1,399/月；官方 DeepSeek 按本结构全 off-peak ≈$2,799/月、峰谷混合 ≈$3,888/月。
- **需求侧参照**：OpenCode Go 39 个 $10 账号 ≈ **$390/月**（全部排到 off-peak 则 28 个 ≈$280/月），额度按 DeepSeek 官方价折算；多账号同样违反 ToS，且 39 个账号的供给/支付是硬门槛。

## 对比表（按 300B/月）

| 方案 | 月成本 | 模型/AA | 计价与容量 | 主要约束 |
|---|---:|---|---|---|
| CoralBricks 7 席 | $70 | DeepSeek V4.1 Flash 值，1214 同权重；37.67 | $9.99/席，1 并发，不限量；102 tok/s | ToS 禁多订阅；邀请制/限量；每席仅 1 并发 |
| CheapestInference Core ×9 订阅（3 通道） | $216（年付 $183.60） | 池内 DeepSeek V4.1 Flash；AA 同系列 >30 | 分区 8h 块 亚/欧/美 $26/$24/$22，1 请求/订阅，3 块/天；按 245 tok/s 假设 | 无速度/SLA；fair-use 可限速/暂停不退款；Reddit 多起慢速/分钟级 TTFT/上下文缩水反馈 |
| OpenCode Go ×39 账号 | $390（全 off-peak $280） | DeepSeek V4.1 Flash 1214 | 每账号 $10 含 $100 等值额度 | ToS 禁多账号；39 个账号可行性与维护成本 |
| OpenRouter Batch · Sail fp4 | $563 | DeepSeek V4.1 Flash 1214 fp4 | $0.05 输入 / $0 缓存 / $0.15 输出；batch | 仅 Batch API；fp4；异步完成时间/容量上限需确认 |
| Fireworks spot（非 batch） | $715 | DeepSeek V4.1 Flash 1214 | $0.0375 / $0 / $0.30；缓存读免费 | spot/flex 端点可用性可能变动；AA 端点仍 >30 |
| Fireworks Flex（非 batch） | $1,399 | 同上 | $0.075 / $0.0015 / $0.30 | 标准按量 |
| DeepSeek 官方（混峰谷） | $3,888 | DeepSeek V4.1 Flash | 官方 9.018B 实测日均节奏同比放大 | 最贵；仅作基线 |
| DeepSeek 官方（全 off-peak） | $2,799 | 同上 | 全部安排到 off-peak 的假想下界 | 排程/延迟代价；不一定可完全做到 |

## CheapestInference 阈值（含 TTFT=0.78s、每请求均长 188k 输入/978 输出假设）

公式：单条 24h 并发通道 $72/月（年付 $61.20），所需通道数 N = ceil(0.6158 × (978 / 解码速度 + 0.78))；N 条通道 = 3N 个订阅。9 个订阅 = 3 条通道 = $216/月（年付 $183.60）。

| 实测解码 tok/s | 所需 24h 通道 | 月成本 | 年付折算月成本 |
|---:|---:|---:|---:|
| 245 | 3 | $216 | $183.60 |
| 150 | 5 | $360 | $306 |
| 102 | 7 | $504 | $428.40 |
| 80 | 9 | $648 | $550.80 |
| 50 | 13 | $936 | $795.60 |
| 10 | 61 | $4,392 | $3,733.20 |

- 只有实测 ≥92.4 tok/s（按 7 条通道计），$504/月才低于 OpenRouter Batch $563；≥133.3 tok/s（5 条通道 $360）才低于 OpenCode Go $390。若掉到 50 tok/s，13 条通道 $936/月，已比 Batch 贵 66%。
- “读缓存”是否受支持未在 CI 公开文档确认。188k 输入如果没有前缀缓存，prefill 会主导，本表会显著低估通道数和成本；Reddit 用户对上下文的反馈是约 200–250k（不是宣称的 1M）。
- Combined keys 支持 Parallel（每份 +1 并发）和 Boost（不增并发、给并行槽补容量，用于持续高强度）两种角色；Boost 也是另购订阅、各自计费，本测算未含。
- Terms 1.2 虽写明持续重负载和自动化负载在“不限量”范围内，但 fair-use 内部阈值不公开，可被 throttle/pause 至账期结束且不退款；有 Reddit 用户报告约 20M input（多为缓存）后即被限速、TTFT 达 6 分钟。按 300B/月 的强度，不能当稳定的 24/7 生产底座。

## CoralBricks 对照

- 102 tok/s 时 1 席可承载约 50.8B token/月（按 300B 的 token 比例）；7 席刚好覆盖 300B（含 TTFT 约 7 席）。
- 10 tok/s 底速下约 60.7 条并发 → 61 席 × $9.99 ≈ $609/月。
- 12-22 02:00 CST 的邀请制放座仅 500 席、ToS 只允许一人一订阅；多开被封号/回收不在本测算的“成本”里。1 席 $9.99 可以先拿，但 7 席不能作为规划前提。

## 已验证 / 未验证

- 已核（官网/实时接口）：AA 当前 DeepSeek V4.1 Flash 1214 37.67 / 35.59；OpenRouter /models 端点价格与 batch 变体（Sail fp4 $0.05/$0.15、cache $0）；OpenRouter Batch API 文档与 POST /api/v1/batches；CheapestInference 实时 /pools（Core 三块 亚/欧/美 $26/$24/$22、年付 85 折、各块 status limited）、FAQ（$22 起是单块最低价，多订阅可并行/合并；Terms 1.2）、combined keys 文档（Parallel/Boost 规则）；CoralBricks 价格/ToS/席位机制来自本日早间报告及实时页。
- 已读（公开言论，未独立复现）：Reddit r/opencodeCLI 2026-07-28 帖共 42 条评论；多条用户反馈慢速、约 20M input 后 fair-use 限速、TTFT 达 6 分钟、DeepSeek 端点被指回 MiMo、退款/扣款争议、上下文约 200–250k。
- 未验证：没有购买 CheapestInference/CoralBricks 实测长上下文；CI 没有任何公开的 CI 端点 tok/s/TTFT 独立基准；没有确认 CI 的自动前缀缓存与 188k 上下文 TTFT；用户所述限速阈值/上下文缩水/端点串模/退款争议未独立复核；没有验证 OpenRouter Batch 对本负载 1.6M 请求的排队/完成时间；AA 分只用 DeepSeek V4.1 Flash 1214 作为模型版本，第三方别名是否同步到 1214 需实测；按 100% 全日利用率计算，未计税/手续费/失败请求和限流。

## 来源

- [CheapestInference /pools](https://cheapestinference.com/pools)：Core 三块 亚/欧/美 $26/$24/$22、覆盖 24h $72（年付 85 折 $61.20），1 请求/订阅；FAQ 明确多订阅合并。
- [CheapestInference FAQ](https://cheapestinference.com/faq)、[Terms](https://cheapestinference.com/terms/)、[Combined keys 文档](https://docs.cheapestinference.com/guides/combined-keys/)：How do I get more parallel requests、Terms 1.2 fair-use、Parallel/Boost 角色。
- [Reddit r/opencodeCLI：cheapestinference.com（2026-07-28 起，42 条评论）](https://www.reddit.com/r/opencodeCLI/comments/1v8z47x/cheapestinferencecom/)；关键用户评论：[速度不稳/上下文约 250k](https://www.reddit.com/r/opencodeCLI/comments/1v8z47x/cheapestinferencecom/p5nrr0t/)、[20M input 后 fair-use 限速](https://www.reddit.com/r/opencodeCLI/comments/1v8z47x/cheapestinferencecom/p7jjaan/)、[TTFT 6 分钟](https://www.reddit.com/r/opencodeCLI/comments/1v8z47x/cheapestinferencecom/pbz10bd/)、[support 承认 fair-use 降速](https://www.reddit.com/r/opencodeCLI/comments/1v8z47x/cheapestinferencecom/pd644l1/)、[DeepSeek 端点被指回 MiMo](https://www.reddit.com/r/opencodeCLI/comments/1v8z47x/cheapestinferencecom/pbwytvu/)。
- [OpenRouter batch model](https://openrouter.ai/deepseek/deepseek-v4.1-flash-1214:batch) / [Batch docs](https://openrouter.ai/docs/batch-quickstart)
- [OpenRouter endpoints API](https://openrouter.ai/api/v1/models/deepseek/deepseek-v4.1-flash-1214/endpoints)
- [AA DeepSeek V4.1 Flash 1214](https://artificialanalysis.ai/models/deepseek-v4-1-flash-1214-reasoning)
- 本日早间 [CoralBricks 报告](./coralbricks-subscription-2026-12-21.md)、[DeepSeek Flash 价格报告](./deepseek-flash-price-options-2026-12-21.md)
- 本报告页面快照统一以来源链接为准（临时快照已清理）。
