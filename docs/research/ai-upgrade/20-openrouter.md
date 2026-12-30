# 20 · OpenRouter 的“Go / Zen”与 Go 模型选型调查

数据截点：**2026-12-30 15:25–15:45 CST（UTC+8）**  
范围：只读调查；未改生产配置、未订阅/充值/购买、未调用付费 API、未落盘任何密钥。价格均为 **USD / 1M tokens**，除非另注。  
**推荐假设（需你确认）**：你是**重编码 / 排障 / 多工具 agent** 的重度用户，工作区在 UTC+8（中国），长上下文、高缓存命中、多轮工具调用是常态；若你的实际用法不同（例如主要是图像生成或一次性问答），推荐顺序会变。

## 结论先行

1. **OpenRouter 没有 “Go” 或 “Zen” 套餐。** 官方定价页（2026-12-30）只有 **Free / Standard / Business / Enterprise**；你登录后的 **Manage plan 显示当前账号是 Standard**（credit 充值费 5.5%）。OpenRouter 相关的 “Go” 只有 **Go 客户端 SDK**（`github.com/OpenRouterTeam/go-sdk`），不是模型/套餐。
2. **你说的 “Go / Zen” 应是 OpenCode（opencode.ai，Anomaly）的两个产品**：
   - **OpenCode Go**：固定月费订阅（Go $10/月、Go Plus $40/月、Go Teams $20/成员/月；含一组共享 allowance 的精选模型，5 小时 / 周 / 月三层限额）。
   - **OpenCode Zen**：现在官方文档标题是 **Console models**（旧名 Zen；`/docs/zen` 会跳到 `/docs/console/models`；旧 API `/zen/v1/models` 仍可用），是**按量付费**的模型目录；和 OpenRouter 是两家独立平台。
3. **若你确实在用 OpenCode Go（$10 档）**，按你的重编码/多工具 agent 场景，最合适的默认主力是 **DeepSeek V4.1 Flash 1214**；其次用 **GLM-5.3**（纯文本长编码）或 **GLM-5.3-Flash**（带图/视频 + 低成本编码）。理由是可量化的：
   - Go 的付费模型**共享同一份 allowance**；每个模型的“月额度”只是“只用它时能覆盖的 list-price 用量”。DeepSeek V4.1 Flash 1214 的 Go 月额度 **$100**、单价 **$0.15 / $0.60**、缓存读 **$0.003/M**；同样 1% allowance，能换到的 token 远多于大多数模型（尤其高缓存命中场景）。
   - **GLM-5.3** 月额度虽 $200，但单价 **$1.40 / $4.40**、缓存读 **$0.26/M**；按 allowance 归一化后，输入/输出单位 token 消耗约为 DeepSeek Flash 的 3.7–4.7 倍，缓存读约 43 倍（原始缓存单价差约 87 倍）。它是强编码备选，但不适合作为高缓存循环里最省额度的唯一主力。
   - **GPT-6 Luna / Claude Haiku 5.5 / Gemini 4 Argon / Grok 4.7** 在 Go 的月额度都只有 **$15**（且单价不低），消耗 allowance 很快；适合**定点任务**（OpenAI/Anthropic/Google 风格、视觉、特定推理），不适合当全天循环主力。**Claude Sonnet/Opus/Fable、GPT 6.2/6.3 Sol/Astra、Gemini 4 Neon 不在 Go 目录里**，需走 Zen / OpenRouter。
   - Go 计费有**峰时 ×2**：DeepSeek V4.1 Flash 1214 在 UTC 周一至周五 01:00–04:00 / 06:00–10:00（即 **北京时间工作日 09:00–12:00、14:00–18:00**）价格翻倍；批量任务尽量错开这两个窗口。
4. **若你其实是在 OpenRouter Standard 上按量用**：没有 “Go 套餐额度”，所有模型按 provider 价从余额扣，卡充值 +5.5%（最低 $0.80）/crypto +5%；付费模型无平台级 RPM（provider 限速透传，免费 `:free` 模型另有 20 RPM / 50 或 1000 请求/天）。OpenRouter 适合偶尔调 **Claude Sonnet 5.6 / Opus 5.6、GPT 6.2 Sol、Gemini 4 Neon** 等 Go 里没有的型号；高频 agent 循环仍建议放 Go。
5. **Zen vs OpenRouter**：同一主流模型的 list price 多数相同（如 Claude Sonnet 5.6 $2/$10、GPT 6.2 Sol $2/$10、Gemini 4 Neon $3/$15）；Zen 充值手续费 **4.6% + $0.31** 略低于 OpenRouter **5.5%（最低 $0.80）/ crypto 5%**。OpenRouter 胜在目录宽（491 条模型条目、多 provider/路由/fallback）和免费模型；Zen 胜在精选端点、简单按量充值与略低手续费。**主力高频用 Go 订阅；Zen/OpenRouter 留作 Go 外型号和超限兜底。**

---

## 1. 先把名字对齐：四个东西不是一回事

| 名称 | 实际是什么 | 官方入口（本次已实测） | 计费与额度 |
|---|---|---|---|
| **OpenRouter Standard** | OpenRouter 的按量付费账户档位；还有 Free / Business / Enterprise | [定价页](https://openrouter.ai/pricing)、[Manage plan](https://openrouter.ai/settings/manage-plan) | 按 provider list price 从充值余额扣；卡充值 **5.5%**（$0.80 起）、crypto **5%**；付费模型限速按 provider 透传，无平台固定请求配额 |
| **OpenRouter Go SDK** | OpenRouter 的 Go 语言客户端库，不是套餐 | [Go SDK 文档](https://openrouter.ai/docs/client-sdks/go/overview) | 走 OpenRouter API，计费同你的 OpenRouter 账户（Standard 即按量） |
| **OpenCode Go** | OpenCode 的编码模型订阅：Go / Go Plus / Go Teams | [Go 文档](https://opencode.ai/docs/console/go)、[Go 控制台/价格](https://opencode.ai/console/go) | Go **$10/月**（3/6/12 月：$28.50/$55.50/$108）；Go Plus **$40/月**（$114/$222/$432）；Go Teams $20/成员/月；模型共享 allowance，5h=月额度 20%、周=50%、月=100% |
| **OpenCode Zen / Console models** | OpenCode 的按量付费模型目录；官方文档已改名 Console models，旧 URL `/docs/zen` 跳转过来 | [Console models 文档](https://opencode.ai/docs/console/models)、[旧 Zen 入口重定向后页面](https://opencode.ai/docs/zen) | 按量充值余额；充值处理费 **4.6% + $0.31**；无公开平台级 RPM 限额；免费模型仅能在 OpenCode 客户端用，其他客户端/agent 需用付费模型或 Go |

**与 OpenRouter 的关系**：OpenCode 可以把 OpenRouter 当 provider 之一用（见 [OpenRouter 的 OpenCode 集成文档](https://openrouter.ai/docs/cookbook/coding-agents/opencode-integration)），但 **OpenCode Go / Zen 的订阅与余额不经过 OpenRouter**，是两套独立账户和计费。  
**“OpenRouter 有 Go/Pro/Max $2 套餐”的说法**只在第三方博客搜索摘要里出现过；我没打开该第三方页，且它与 OpenRouter 官方定价页及你账号的 Manage plan 页面直接冲突，**不采用**（列入“仅收集到线索”）。

---

## 2. 计费、限额与数据边界

### 2.1 OpenCode Go（$10 档，2026-12-30）

- **价格**：Go $10/月；Go Plus $40/月；Go Teams $20/成员/月。Go/Go Plus 可选 3/6/12 月预付，分别省 5%/7.5%/10%（3 月 Go $28.50，6 月 $55.50，12 月 $108）。Go Teams 仅月付。
- **额度窗口**（官方文档原文口径）：
  - 所有 Go 付费模型**共享同一份 allowance**；切换模型不会重置，只是从同一份额度里扣。
  - **5 小时限额 = 月额度 20%**（从你第一次使用额度开始滚动 5 小时）。
  - **每周限额 = 月额度 50%**（周一 00:00 UTC 重置）。
  - **每月限额 = 100%**（按计费周期重置）。
  - 每个模型的“monthly usage”是该模型单独使用时的月度限额；例如某模型 $15 月额度，用掉 $1.50 即消耗月额度 10%；某模型 $60 月额度，用掉 $6 也是 10%。
  - 达到限额后：可继续用免费模型，或在 Go 订阅页打开 **Use balance** 用 Console 余额按量兜底。**换模型不能绕过共享限额。**
- **端点**：`https://opencode.ai/inference/go`（不同模型可用原生 OpenAI/Anthropic/Google/Responses 格式，控制台翻译）；模型目录公开端点 `https://opencode.ai/inference/go/v1/models`，用量端点 `/inference/go/v1/usage`。
- **数据/区域**：Go 默认拦截“会拿请求数据训练”的付费端点，允许区域默认 Europe & US；对来自中国的请求，**未保存隐私设置的工作区也允许 Global**。DeepSeek V4.1 Flash 1214 / V4 Pro 和 LongCat 2.5 需要在 Settings › Privacy 的 Regions 里选 **Global**；LongCat 2.5 托管在中国；Beam Contributor 在中国（含港澳）等地区不可用。OpenAI/Anthropic/Google/xAI 模型分别保留 30/30/55/30 天；多数开放模型 0 天（详见 Go 文档 Privacy 表）。

### 2.2 OpenCode Zen / Console models

- **按量付费**，无订阅；充值处理费 **4.6% + $0.31**。支持自动充值/预算（文档 Auto-recharge and budgets）。
- **限速**：文档未给出平台级 RPM/TPM 限额；用量受余额和预算约束。
- **模型**：`/zen/v1/models` 实测返回 **145 条目**（按 type：chat 93、video 11、image 7、decision 7、embedding 12、transcription 7、speech 6、realtime 2）。免费模型见官方页列表（Big Pickle、DeepSeek V4.1 Flash 1214 Free、MiMo-V2.6-Flash Free、Nemotron 3.5 系列等，共 11 条），但**免费模型要求 OpenCode 客户端**，其他客户端/agent 要用付费模型或 Go。
- **数据**：绝大多数模型零保留、不训练；例外包括 Big Pickle/Tidepool/Iceman/Flint/Nemotron Free 等免费模型可能用于改进模型/日志；OpenAI 30 天、Anthropic 30 天、Google 最多 55 天、xAI 30 天。免费模型不要把私密代码/个人数据放进去。

### 2.3 OpenRouter Standard

- **定价**：不 mark-up 模型价（按 provider list price 透传）；充值卡费 **5.5%（最低 $0.80）**、crypto **5%（无最低）**；BYOK 每月 $25,000 list-price 用量内无 BYOK 费，超出 5%。
- **限速**（[Limits 文档](https://openrouter.ai/docs/api_reference/limits) + [FAQ](https://openrouter.ai/docs/faq)）：
  - 付费模型无平台固定配额，**provider 限速透传**（定价页 Rate limits 行写 "Passthrough from the provider(s)"）。
  - 免费变体（id 以 `:free` 结尾）：**20 req/min**；累计充值 < $10（文档表为 Less than 10 credits）**50 req/day**；累计充值 ≥ $10 **1,000 req/day**（文档提到核算阈值实际从 9 credits 起授予高日限）。
  - 新账号有临时按模型 RPM 限制，首次充值后数天内自动解除；Enterprise/invoiced 等无此限制（文档原文还列了 Pro）。
  - Key 管理 API 默认 10,000 次/天；部分读接口有 per-IP burst limit；Enterprise 可配 TPM/RPM capacity。
- **模型**：`/api/v1/models` 实测 **491 条模型条目**（定价页宣传 800+ models 可能含 provider/变体口径）。同一模型可能有多个 provider、量化、flex/priority 服务档，价格不同；本报告价格取 `/api/v1/models` 的 model 级标价，选路由时需看 endpoint 价（例：GLM-5.3 的端点最低价 $0.0774/$1.554，明显低于 model 标价，见下文证据）。

---

## 3. OpenCode Go 模型对比（主表）

抓取方式：`https://opencode.ai/inference/go/v1/models`（2026-12-30 15:35 CST 左右，公开可读 JSON，42 条目录；下表为与编码 agent 相关的 chat 模型，未含 Decision/Embedding 与部分旧型号）。  
“Go 月额度”单位为 USD list-price 用量，Go Plus 为括号内或另注。预设所有付费模型 **tools=支持**（除非另注）；“结构化”指 API 元数据 `capabilities.structured_output`；“视觉/多模态”指输入模态。

| 模型（目录 id） | 上下文 / 最大输出 | 输入模态（视觉等） | 工具 / 结构化 | 思考档 | 标准价 in / out / cache read（$/1M） | Go 月额度 | 备注与官方定位 |
|---|---|---|---|---|---|---:|---|
| **DeepSeek V4.1 Flash 1214**（`deepseek-v4.1-flash`） | 1,000,000 / 384,000 | 文 + 图（jpeg/png/gif/webp） | ✅ / ✅ | low, high, max | **0.15 / 0.60 / 0.003**（工作日峰时 ×2 = 0.30/1.20/0.006） | **$100**（Plus $200） | 12-14 更新：long-horizon agentic、computer use、project building；**allowance 性价比最高** |
| DeepSeek V4 Pro（`deepseek-v4-pro`） | 1,000,000 / 384,000 | 仅文本 | ✅ / ✅ | high, max | 0.66 / 1.98 / 0.022（峰时 ×2） | $15（$60） | 旗舰 coding/reasoning/agentic；无视觉、额度低 |
| **GLM-5.3**（`glm-5.3`） | 1,000,000 / 131,072 | 仅文本 | ✅ / ✅ | low, high, max | 1.40 / 4.40 / 0.26 | **$200**（$400） | 官方定位：long-horizon coding、agents、复杂项目交付；纯文本强备选 |
| GLM-5.4（`glm-5.4`） | 1,000,000 / 131,072 | 文 + 图 + PDF | ✅ / ✅ | low, high, max | 1.40 / 4.40 / 0.26 | $15（$60） | 12-03 新旗舰多模态；Go 额度低 |
| **GLM-5.3-Flash**（`glm-5.3-flash`） | 1,000,000 / 131,072 | 文 + 图 + 视频 | ✅ / ✅ | low, high, max | 0.15 / 0.50 / 0.03 | $60（$180） | 多模态高效编码/长 agent；带图/视频首选之一 |
| **GPT-6 Luna**（`gpt-6-luna`） | 1,050,000 / 128,000 | 文 + 图 + PDF | ✅ / ✅ | none, low, medium, high, xhigh, max | 0.10 / 0.50 / 0.01（>272k 输入 0.20/0.75） | $15（$60） | OpenAI 最省 GPT-6，高吞吐；**limited_regions=true**，Go 额度低 |
| GPT-5.6 Luna（`gpt-5.6-luna`） | 1,050,000 / 128,000 | 文 + 图 + PDF | ✅ / ✅ | none…max | 0.20 / 1.20 / 0.02（>272k 0.40/1.80） | $15（$60） | 更便宜的 GPT-5.6 高吞吐档；单价是 GPT-6 Luna 的 2 倍，额度相同 |
| **Claude Haiku 5.5**（`claude-haiku-5-5`） | 1,000,000 / 128,000 | 文 + 图 + PDF | ✅ / ✅ | low, medium, high, xhigh, max | 0.10 / 0.50 / 0.01；**>100k 上下文 0.50 / 2.50** | $15（$60） | 快速 Claude，响应/分类/轻量 agent；Go 唯一 Claude；额度低且长输入涨价 |
| **Gemini 4 Argon**（`gemini-4-argon`） | 1,048,576 / 65,536（Go 元数据） | 文 + 图 + 视频 + 音频 + PDF | ✅ / ✅ | low, medium, high | 4.00 / 20.00 / 0.20 | $15（$60） | Google 旗舰推理：复杂软件工程、数学科学、长程自主 agent；**最贵档之一，额度 $15** |
| **Grok 4.7**（`grok-4.7`） | 500,000 / 500,000 | 文 + 图 | ✅ / ✅ | low, medium, high, xhigh | 2.00 / 6.00 / 0.50；>200k 4.00 / 12.00 | $15（$60） | xAI 前沿长程 agent/coding/视觉；500k 上下文；limited_regions=true |
| **Kimi K3.1 Pro**（`kimi-k3.1-pro`） | 1,048,576 / 1,048,576 | 文 + 图 + 视频 | ✅ / ✅ | default max；low, high, max | 2.00 / 10.00 / 0.20（cache write 2.00） | $60（$120） | 1M 上下文、多模态、常开推理；coding/3D/金融研究；高额度但单价高 |
| Kimi K3.2 Flash（`kimi-k3.2-flash`） | 1,048,576 / 1,048,576 | 文 + 图 + 视频 | ✅ / ✅ | default high；low, high, max | 0.30 / 1.20 / 0.006 | $15（$60） | 更小更快的多模态 Kimi；缓存很便宜但 Go 额度只有 $15 |
| MiniMax M3.1 Flash（`minimax-m3.1-flash`） | 1,000,000 / 524,288 | 文 + 图 + 视频 | ✅ / **未声明** | low…max | 0.15 / 0.60 / 0.015 | $20（$80） | 1M 上下文多模态编码；元数据未给 structured_output |
| MiniMax M4（`minimax-m4`） | 1,000,000 / 262,144 | 文 + 图 + 视频 | ✅ / **未声明** | default max；low…max | 0.80 / 3.10 / 0.05 | $15（$60） | 新旗舰多模态长程编码/agent |
| **Qwen3.8 Flash**（`qwen3.8-flash`） | 1,000,000 / 131,072 | 文 + 图 + 视频 | ✅ / ✅ | low, medium, xhigh | 0.15 / 0.47 / 0.016（write 0.20） | $30（$90） | 视觉语言模型：视觉推理、文档、agent；带图低成本备选 |
| Qwen3.8 Max（`qwen3.8-max`） | 1,000,000 / 131,072 | 文 + 图 + 视频 | ✅ / ✅ | low, medium, xhigh | 2.00 / 6.00 / 0.25（write 2.50） | $15（$60） | 2.4T 参数多模态旗舰 |
| Qwen4 Max（`qwen4-max`） | 1,000,000 / 262,144 | 文 + 图 + 视频 | ✅ / ✅ | low, high, xhigh | 1.50 / 4.50 / 0.075（write 1.875/3） | $15（$60） | 新旗舰多模态：编码、办公、前端、复杂 agent |
| Step 5（`step-5`） | 1,000,000 / 65,536 | 文 + 图 + 视频 | ✅ / ✅ | low…max | 1.00 / 2.70 / 0.10 | $15（$60） | StepFun 旗舰 agentic/coding |
| Hy4.1 flash（`hy4-flash`） | 1,048,576 / 65,536 | 文 + 图 | ✅ / ✅ | none, high | 0.07 / 0.281 / 0.003 | $100（$200） | 腾讯低价 Hy4 档；额度高、每 token 极便宜，能力需自测 |
| MiMo-V2.6-Flash（`mimo-v2.6-flash`） | 1,048,576 / 131,072 | 文 + 图 + 音频 + 视频 | ✅ / **未声明** | 支持（无档位枚举） | 0.14 / 0.28 / 0.0028 | $60（$120） | 多模态编码 agent；音视频输入；能力/结构化需自测 |
| Muse Ember 1.1（`muse-ember-1.1`） | 1,048,576 / 270,000 | 文 + 图 + 视频 + PDF | ✅ / ✅ | minimal…max | 0.07 / 0.35 / 0.002 | $60（$240） | Meta 高效推理：工具调用/编码子任务/抽取；**limited_regions=true；ZDR=false** |
| SubQ Savant 1.5（`subq-savant-1.5`） | 4,194,304 / 4,194,304 | 文 + 图 + PDF | ✅ / ✅ | default high；low, high, max | 0.10 / 0.50 / 0.01 | $60（$240） | 4M 上下文；**limited_regions=true；ZDR=false** |

**表外补充（Go 目录其余项）**：
- 还有 `deepseek-v4.1-flash-fast`（$20/$80，0.30/1.20，峰时 ×2）、`glm-5.3-fast`（$20/$80，2.80/8.80）、`kimi-k3.1-pro-fast`（$20/$80，4.00/20.00）、`kimi-k3`（$15/$60，3.00/15.00）等；fast 版本额度低、价格高，只在需要速度时考虑。
- `Beam Contributor` / `Iceman Contributor Free` 在 Go 里免费，但 API 元数据明确 `training: true`、`zdr: false`；Beam 还受地区限制（含中国大陆/港澳不可用）。**不要放私密代码/公司数据。**
- `Jev`（1.14/1.16）、`Gemini Decision 1/2`、`GPT-6 Luna Decision` 是 Decision（结构化判断）模型；3 个 embedding 模型；另有图像/语音不在 Go 编码模型口径内。
- OpenCode 控制台 Go 页写 “34 models”，而公开模型 JSON 为 42 条；差异是 control 页面只列 chat 模型（含免费/受限）而 JSON 还含 decision/embedding 等。两者均以抓取时 JSON 为准。

---

## 4. OpenCode Zen / OpenRouter 与 Go 的模型/价格对照

单位 $/1M tokens；价格取各平台官方页面/模型 JSON，2026-12-30 截取。

| 模型 | Go 是否可用（月额度） | OpenCode Zen/Console 价 | OpenRouter 价 | 上下文 | 工具 / 视觉 / 结构化 |
|---|---|---|---|---|---|
| GPT-6 Luna | ✅ $15 | 0.10 / 0.50 / cache 0.01 | 0.10 / 0.50 / cache 0.01；>272k 0.20/0.75 | 1.05M | ✅ / 图+PDF / ✅ |
| GPT-5.6 Luna | ✅ $15 | 0.20 / 1.20 / 0.02 | 0.20 / 1.20 / 0.02；>272k 0.40/1.80 | 1.05M | ✅ / 图+PDF / ✅ |
| GPT-6.1 Sol / 6.2 Sol / 6 Sol | ❌ | 2.00 / 10.00 / 0.10–0.20 | 2.00 / 10.00 / 0.10–0.20；>272k 4/15 | 1.05M | ✅ / 图+PDF / ✅ |
| GPT-6.2 / 6.3 Astra | ❌ | 8.00 / 40.00 / 0.40；>272k 16/60 | 8.00 / 40.00 / 0.40；>272k 16/60 | 1.05M | ✅ / 图+PDF+音频 / ✅ |
| Claude Haiku 5.5 | ✅ $15 | ≤100k：0.10 / 0.50；>100k：0.50 / 2.50 | 同 Zen；cache 0.01/0.125 | 1M | ✅ / 图+PDF / ✅ |
| Claude Sonnet 5 / 5.5 / 5.6 | ❌ | 2.00 / 10.00；cache 0.10–0.20 / write 2.50 | 2.00 / 10.00；cache 0.10–0.20 / write 2.50 | 1M | ✅ / 图+PDF / OpenRouter 元数据支持 structured；OpenCode 5/5.5/5.6 条目未声明 structured_output |
| Claude Opus 5.5 / 5.6 | ❌ | 4.00 / 20.00；cache 0.20 / write 5.00 | 4.00 / 20.00；cache 0.20 / write 5.00 | 1M | 同上 |
| Claude Fable 5.2 | ❌ | 8.00 / 40.00；cache 0.20 / write 10.00 | 8.00 / 40.00；cache 0.20 / write 10.00 | 1M | 同上 |
| Gemini 4 Argon | ✅ $15 | 4.00 / 20.00；cache 0.20 | 4.00 / 20.00；cache 0.20 | 1.05M | ✅ / 全模态 / ✅ |
| Gemini 4 Neon | ❌ | 3.00 / 15.00；cache 0.15 | 3.00 / 15.00；cache 0.15 | 1.05M | ✅ / 全模态 / ✅ |
| Gemini 4 Carbon | ❌ | 4.00 / 20.00；cache 0.20 | 4.00 / 20.00；cache 0.20 | 1.05M | ✅ / 全模态 / ✅ |
| Gemini 4 Hydrogen | ❌ | 1.50 / 7.50；cache 0.075 | 1.50 / 7.50；cache 0.075 | 1.05M | ✅ / 全模态 / ✅ |
| Grok 4.7 | ✅ $15 | ≤200k 2.00 / 6.00；>200k 4/12 | 同 Zen；cache 0.50 | 500k | ✅ / 图 / ✅ |
| DeepSeek V4.1 Flash 1214 | ✅ $100 | 现价 60% off：0.12 / 0.48（cache 0.0024）；原价 0.30 / 1.20 | 峰时 0.30 / 1.20；非峰 0.15 / 0.60；cache 0.006/0.003 | 1M | ✅ / 图 / ✅ |
| DeepSeek V4 Pro | ✅ $15 | 1.74 / 3.48；cache 0.145 | 0.90 / 1.70；cache 0.08（模型级标价；端点价会变） | 1M | ✅ / 无图 / ✅ |
| GLM-5.3 | ✅ $200 | 60% off：0.56 / 1.76；cache 0.104（原价 1.40/4.40/0.26） | 模型级标价 0.0774 / 1.554（最低端点 Wafer fp4；不同 provider 差异很大，选路由需看 endpoint） | 1M | ✅ / 无图 / ✅ |
| Kimi K3.1 Pro | ✅ $60 | 2.00 / 10.00；cache 0.20 / write 2.00 | 2.00 / 10.00；cache 0.20 / write 2.00 | 1M | ✅ / 图+视频 / ✅ |
| GLM-5.3-Flash | ✅ $60 | 0.15 / 0.50；cache 0.03 | 0.15 / 0.50；cache 0.03 | 1M | ✅ / 图+视频 / ✅ |
| Qwen3.8 Max | ✅ $15 | 2.00 / 6.00；cache 0.25 | 2.00 / 6.00；cache 0.25（0902；另有 Max Prime 4/12） | Go 1M；Zen 262,144 | ✅ / 图+视频 / ✅ |
| Qwen3.8 Flash | ✅ $30 | 0.15 / 0.47；cache 0.016 | 0.15 / 0.47；cache 0.016 | 1M | ✅ / 图+视频 / ✅ |

**费率小账（不是官方承诺，仅按 list price 估算）**：
- 以 DeepSeek V4.1 Flash 1214 非峰时 Go 价 $0.15/$0.60、Zen 现价 $0.12/$0.48 比较：如果你的月用量折合 Go 非峰时 list-price **低于约 $12.5**，按量 Zen 可能比 Go $10 订阅更便宜；超过约 $12.5，Go 的 $100 额度开始明显更划算（未计峰时 ×2、缓存结构、手续费与限额阻断）。如果你 90%+ 命中缓存，DeepSeek 的 $0.003/M 缓存读会让 Go 更划算。
- 以 Go 的 $10 订阅对比 Zen/OpenRouter 按量时，注意 Go 的**月额度按模型 list price 折算**：$10 换来 DeepSeek V4.1 Flash $100、GLM-5.3 $200、GLM-5.3-Flash $60、GPT-6 Luna/Claude Haiku/Gemini Argon/Grok $15 的等值用量；不能把不同模型的“$额度”当成同一模型价格直接横比，要看**归一化后的 token 成本 = 单价 ÷ 月额度**。

---

## 5. 对你的推荐（重编码 / 排障 / 多工具 agent，假设）

### 5.1 如果确认你用 OpenCode Go $10

**首选主力：DeepSeek V4.1 Flash 1214**
- 理由：Go 月额度 $100（并列第二高，仅次于 GLM-5.3 的 $200），单价/缓存读为全表最低档之一（$0.15/$0.60，cache $0.003，峰时 ×2）；1M 上下文、384k 输出、图输入、tools + structured 全支持；官方描述明确针对 long-horizon agentic、computer use、project building。对高缓存命中的多轮 agent，每 1% allowance 能换到的请求数远高于其他模型。
- 用法：默认开 high/max reasoning（按 agent 需要）；批量任务避开北京时间工作日 09:00–12:00、14:00–18:00 的峰时 ×2；Go 的 5h/周上限是全局共享的，若触顶可启用 Use balance 或转免费模型。

**第二/备选：GLM-5.3（纯文本复杂编码）与 GLM-5.3-Flash（多模态/便宜）**
- GLM-5.3：月额度最高 $200，1M 上下文、tools/structured、reasoning low/high/max，官方定位 long-horizon coding/agents/复杂项目交付；文本任务可作为 DeepSeek 外的“换脑子”备选。但单价/缓存读高（$1.40/$4.40/$0.26），同样额度下 token 效率低于 DeepSeek Flash（按 allowance 归一化输入/输出约 3.7–4.7 倍、缓存读约 43 倍）；且没有图输入。
- GLM-5.3-Flash：$60 额度、$0.15/$0.50/cache $0.03，支持图/视频输入，适合截图排障、带视觉的低成本长任务。
- 若需要更强长上下文多模态/难任务：Kimi K3.1 Pro（$60 额度，1M，图/视频，2/10/cache 0.20）；但单价高，建议只用于疑难或需要多模态证据的排障。

**闭源/其他 Go 模型的正确用法（不要当全天主力）**
- **GPT-6 Luna**：单价极低（0.10/0.50），适合“快速子任务/结构化输出/批量分类/已知套路修复”；但 Go 月额度只有 **$15**，且 `limited_regions=true`，不适合当全天主循环。GPT-5.6 Luna 同理但单价是 2 倍，除非需要 5.6 的行为，否则不如 6 Luna。
- **Claude Haiku 5.5**：Go 里唯一 Claude；适合需要 Claude 风格/视觉/快速分类的场景；**注意 >100k 上下文价格直接变 0.50/2.50（5 倍）**，长会话要主动压缩，否则额度消耗很快；$15 额度。
- **Gemini 4 Argon**：复杂软件工程/数学/长程自主 agent 的旗舰推理，但 4/20 的单价 + $15 Go 额度，只适合少量最难的题；多模态/全模态值得用，但建议在 Zen/OpenRouter 按量按需调用，别让它吃掉 Go 的首日 5h 额度。
- **Grok 4.7**：500k 上下文、2/6、$15 额度；适合特定长程/视觉任务，但同样不能当全天主力。
- **DeepSeek V4 Pro**：$15 额度、0.66/1.98；适合少量硬推理/规划，不适合高频循环（且无视觉）。
- **新旗舰 GLM-5.4 / MiniMax M4 / Qwen4 Max / Kimi K3.2 Flash**：都是 $15 或 $20 低额度档；除非你需要它们的新能力（如 Qwen 的视觉文档、GLM-5.4 多模态），否则优先级低于 DeepSeek Flash / GLM-5.3。Kimi K3.2 Flash 缓存读 $0.006 很便宜，但 $15 额度限制总盘子。
- **Hy4.1 flash / MiMo-V2.6-Flash**：额度高/单价极低，可做低价值批量/子任务试水；本次没有独立 benchmark，先小额实测正确率，再决定是否替换主力。
- **不要用**：Beam / Iceman Contributor（training=true，且 Beam 在部分中国地区不可用）；Muse Ember / SubQ 等 limited_regions=true 且 ZDR=false 的模型处理公司代码前先确认隐私设置。

### 5.2 如果你其实是在 OpenRouter Standard 上按量用

- 先确认账户：你当前是 **Standard**，不是 Go；没有 Go 额度可“选模型”。按量建议：
  - 高频/批量：DeepSeek V4.1 Flash 1214（OpenRouter 峰时 0.30/1.20、非峰 0.15/0.60；注意按 UTC 时段计价）或 GLM-5.3 最低价端点（$0.0774/$1.554，需核对 fp4 量化与 provider 质量）。
  - 需要主流闭源时：GPT-6 Luna（0.10/0.50）、Claude Sonnet 5.6（2/10，cache 0.10）、GPT-6.2 Sol（2/10）、Gemini 4 Neon（3/15）；最难的题再上 Claude Opus 5.6（4/20）或 GPT 6.2/6.3 Astra（8/40）。OpenRouter 的价值是**一个 key 覆盖所有型号 + provider fallback/路由**，但无订阅折扣，长会话成本会明显高于 Go。
- 如果只是偶尔用主流闭源模型，比较 Zen 与 OpenRouter：两者同型号标价基本一致；Zen 手续费 4.6%+$0.31，OpenRouter 卡 5.5%（最低 $0.80）/crypto 5%，小额/中等金额 Zen 略省；OpenRouter 模型/端点更全。**建议：Go 跑主力，OpenRouter/Zen 只做 Go 外型号与超限兜底，不要三边同时留大额余额。**

### 5.3 需要你拍板的点（目前按最保守假设推进，没阻塞任务）

1. **“Go”到底是哪一个**：是 OpenCode Go 订阅（$10 或 Plus），还是 OpenRouter Standard 按量 / OpenRouter Go SDK？如果是 OpenRouter Standard，就不存在 “Go 里选模型”，直接按 5.2 执行。
2. 你是否有 **OpenCode Go** 订阅且实际可结算（Go 官方说明面向国际用户；默认允许区域 Europe/US，来自中国的请求在未保存隐私设置的工作区也允许 Global；如果保存过隐私设置，DeepSeek V4.1 Flash/V4 Pro、LongCat 2.5 要在 Privacy › Regions 选 Global）。
3. 是否需要**图像/视频/音频输入**：需要 → DeepSeek V4.1 Flash 1214 / GLM-5.3-Flash / Qwen3.8 Flash；不需要 → GLM-5.3 可作纯文本备选。
4. 你的日用量是否会撞 Go 的 **5 小时 20% / 周 50%** 限额：会 → 打开 Use balance 或留 Zen/OpenRouter 余额；不会 → 只用 Go 即可。
5. 是否接受把**私密代码**发给会保留 30/55 天的闭源 provider（OpenAI/Anthropic/Google/xAI）或 limited-regions/ZDR=false 的模型；不接受则只用 DeepSeek/GLM/Kimi 等 ZDR 为 true 的模型（Go 数据表：DeepSeek V4.1 Flash/V4 Pro ZDR=true，GLM/Kimi/MiniMax/Qwen 等多数 ZDR=true；GPT/Claude/Gemini/Grok/Muse/SubQ 为 false）。

---

## 6. 证据与可访问性（已验证 vs 仅线索）

**已验证可访问（2026-12-30 15:25–15:45 CST，ego 共享浏览器实测打开/读取）**

| URL | 验证结果 | 用途 |
|---|---|---|
| https://openrouter.ai/pricing | 200 页面；标题 Pricing；打开并读到 Free/Standard/Business/Enterprise 表 | 证明 OpenRouter 无 Go/Zen 套餐；5.5%/8% 平台费、限速说明 |
| https://openrouter.ai/settings/manage-plan | 登录后只读打开；显示当前 **Standard**，Top-up platform fee 5.5% | 证明当前账号不是所谓 Go 计划（未记录账号邮箱等个人信息） |
| https://openrouter.ai/docs/faq | 200（另取 `/docs/faq.md` 200） | 费率、免费模型限额、无 Go/Zen 订阅说明 |
| https://openrouter.ai/docs/api_reference/limits | 200 页面；标题 API Credit & Rate Limits | 付费/免费/新账号/key/Enterprise 限速细节 |
| https://openrouter.ai/api/v1/models | 200 JSON；491 条模型条目；抓取选定模型的定价/上下文/参数 | OpenRouter 模型价格与能力对比 |
| https://openrouter.ai/api/v1/models/z-ai/glm-5.3/endpoints | 200 JSON；确认同模型多 provider/量化价格差异（例：Wafer fp4 0.0774/1.554） | 说明 OpenRouter 端点价差 |
| https://openrouter.ai/docs/client-sdks/go/overview | 200 页面；标题 OpenRouter Go SDK | 证明 “Go” 是 SDK |
| https://openrouter.ai/docs/cookbook/coding-agents/opencode-integration | 200 页面；OpenCode 与 OpenRouter 集成 | 证明 OpenCode 与 OpenRouter 是独立平台/可选 provider |
| https://opencode.ai/docs/go（重定向到 /docs/console/go/） | 200 页面；读到 Go/Plus/Teams 价格、5h/周/月限额、隐私、API | Go 产品定义与限额主证据 |
| https://opencode.ai/console/go | 200 页面；Go $10/Plus $40 与 34 models 的限额/估算请求表 | Go 控制台口径与模型额度 |
| https://opencode.ai/docs/zen（重定向到 /docs/console/models/） | 200 页面；标题 Console models；读到按量价格、免费模型、隐私 | 证明 Zen = Console models（旧名） |
| https://opencode.ai/inference/go/v1/models | 200 JSON；42 条；含 price/limit/modalities/capabilities/go monthly_usage | Go 模型对比表主数据 |
| https://opencode.ai/zen/v1/models | 200 JSON；145 条；含 price/limit/modalities/capabilities | Zen/Console 模型对比数据 |

**仅收集到线索、未采用/未验证**
- 第三方博客摘要声称“OpenRouter 有 Free/Go（$2/月，实收 $2.63，含 $4 额度）/Pro/Max”及“OpenRouter Go subscription”等：**未打开核验**，与 OpenRouter 官方两处页面冲突；本报告不采用。
- 第三方站点 `betterclaw.io`、`hugobatista/opencodego-compare`、`threatfrontier.com`、Reddit/HN 讨论等：只出现在搜索引擎摘要，未逐篇打开、不用于价格/额度结论。
- OpenCode Go 的实际购买/结算流程、各支付方式、你账号是否具备 Go 订阅资格：未登录 Go 控制台、未订阅、未测试。
- 未对任何 Go/Zen/OpenRouter 付费模型发真实请求做质量/速度 benchmark；表中“能力”来自官方模型元数据、官方页面描述与参数声明，不是独立跑分。

**未做/限制**
- 未改生产配置/代码、未订阅/充值/购买、未泄露或落盘任何 API key/账号邮箱；仅在共享浏览器读取公开文档与登录后的 plan 页面，所有写操作仅为本文件。
- 价格、额度、模型目录会变动（尤其 Zen 的 60% 限时折扣、DeepSeek 峰谷时段、Go 模型目录）；使用前以官方页面和 `/inference/go/v1/models` 实时返回为准。
