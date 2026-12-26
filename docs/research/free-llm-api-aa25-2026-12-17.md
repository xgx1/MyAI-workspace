# 免费 LLM API 套餐 × AA 智能指数 ≥25（2026-12-17 实查）

> 数据日期：**2026-12-17**（Artificial Analysis 榜单页面内嵌数据 + 各平台公开模型接口实测）。
> 筛选口径：**模型在 Artificial Analysis Intelligence Index 上的最高档位分数 ≥ 25**。分数是模型能力上限；免费端点若锁定低推理档，实际分数可能更低（例如 Gemini 3.8 Flash High 30.7 / Low 22.5）。
> 9 月的广度基线见 [free-llm-api-inventory-2026-09-20.md](./free-llm-api-inventory-2026-09-20.md) 与 [free-llm-api-channels-2026-09-20.md](./free-llm-api-channels-2026-09-20.md)；本文只记录 12-17 复核的口径变化与 AA 交叉结果。

## 0. 一句话结论

**今天不用付费、无需第三方逆向，真正能调到 AA ≥25 模型的常规 API 渠道只有 3 个，另有 1 个待账号确认：**

| 渠道 | 免费性质 | 可用 ≥25 模型（AA 分） | 门槛 | 实测状态 |
|---|---|---|---|---|
| **NVIDIA NIM** (`integrate.api.nvidia.com/v1`) | 开发者计划免费托管推理（原型/研发/测试） | **Kimi K3.1 Pro 46.6、Step 5 Preview 40.4、Inkling 2 Small 30.7、MiniMax-M3.1-Flash 29.1、GLM-5.3-Flash 27.7** | 注册 NVIDIA Developer 账号，API key；无公开卡要求 | 模型表 GET 200（33 个）；未带 key 做对话实测 |
| **OpenRouter `:free`** | 免费模型变体，账号级限流 | **`z-ai/glm-5.3:free` = GLM-5.3 (Max) 31.6** | 注册 + API key；不绑卡 | 模型表 GET 200（472 个，17 个零价含 3 个音乐模型，文本 14 个）；无 key 对话 401 |
| **Kilo Gateway** | 匿名免费路由（按 IP 限流） | **`z-ai/glm-5.3:free` = GLM-5.3 31.6** | 无需账号、无需 key | 对话 **200 实测返回 `PONG`**，`cost: 0`，3.3s，上游 Decart；`kilo-auto/free` 也 200 但路由到 Nemotron 3.5 Super VL（13.6） |
| **Google AI Studio 免费层（候补）** | 账号免费层（限额按项目） | 可能：**Gemini 3.8 Flash (High) 30.7**（免费层 20 RPD 为 9 月第三方口径） | Google 账号 | 未登录控制台确认；官方现行目录把 Gemini 4 Hydrogen 等列为付费模型 |

**国内厂商的“持续免费档”没有一个覆盖 ≥25 分模型**：智谱免费 GLM-4.7-Flash 系、魔搭每日 credits 覆盖的 Qwen3.5/GLM-4.7-Flash、硅基流动免费小模型、百度/讯飞免费档均在 AA 榜 <25 或未入榜。国内高阶开放权重模型（Kimi K3.1 Pro、MiniMax M3.1 Flash、GLM-5.3-Flash）反而能在 **NVIDIA NIM 的免费托管**下调到。一次性试用金里的高阶模型（如阿里百炼的 Qwen4 Max）另列，不算持续免费。

## 1. AA 基准（2026-12-17）

- 抓取来源：<https://artificialanalysis.ai/models> 页面内嵌 `initialModels` 数据。
- 299 条榜单记录，139 条带分数；**去重后 79 个受评模型，36 个模型 ≥25 分**（82 条记录 ≥25，含同模型不同 effort 档位）。
- ≥25 的 36 个模型（最高档）：Claude Fable 5.2 (64.8)、GPT-6.3 Astra (64.0)、Gemini 4 Neon (61.5)、Gemini 4 Carbon (60.1)、Claude Opus 5.5 (59.1)、GPT-6.2 Sol (57.3)、Claude Sonnet 5.5 (54.7)、Gemini 4 Hydrogen (54.1)、GPT-6.1 Terra (51.4)、Gemini 4 Argon (50.5)、Muse Wonder Full (49.9)、MiniMax-M4 (46.7)、**Kimi K3.1 Pro (46.6)**、Muse Wonder (43.7)、Qwen4 Max (42.8)、GLM-5.4 (41.7)、Muse Ember 1.1 (40.8)、**DeepSeek V4.1 Flash 1214 (40.6)**、**Step 5 (40.4)**、Amazon Ergo (38.0)、Claude Haiku 5.5 (36.5)、Grok 4.7 (35.4)、**Tencent Hy4 (34.6)**、**Ling 3.2 Flash (32.7)**、Beam 2.0 Pre-RL (31.4)、**ERNIE 5.5 Flash Preview (31.3)**、**Inkling 2 Small (30.7)**、Nex N3-Flash-Preview (30.3)、**MiMo-V2.6-Pro (29.9)**、**MiniMax-M3.1-Flash (29.1)**、**Qwen3.8-Flash-Next (28.5)**、JoyAI-VL-Preview (27.9)、GPT-6 Luna (27.9)、**GLM-5.3-Flash (27.7)**、**MiMo-V2.6-Flash (26.8)**、**Mistral Large 4 (26.1)**。
- 补充逐模型核过分（不在榜单的常见免费模型）：GLM-5.3 (Max) **31.6**；Gemini 3.8 Flash High **30.7**（Low 22.5）；GLM-5.3-Flash (Max) 27.7；Solar Mini 4.5 **24.45（差 0.55 未达线）**；Qwen4 35B A3B 24.7；Qwen3.8-27B 20.1；Gemma 4 31B 4.4；Nemotron 3 Ultra 11.8；Nemotron 3.5 Super VL 13.6；Nemotron 3.5 Lightning 5.5；Command A+ 6.2；Hy4 Flash 24.3。

## 2. 达标渠道详情

### 2.1 NVIDIA NIM（唯一覆盖多个 ≥25 模型的免费 API）

- Base URL：`https://integrate.api.nvidia.com/v1`（OpenAI 兼容）
- 入口：<https://build.nvidia.com> ｜模型列表（实测 200）：`GET https://integrate.api.nvidia.com/v1/models`，共 33 个模型。
- **当前列表中 ≥25 的模型 ID**：

| 模型 ID | AA 分 | 对应 AA 模型 | 备注 |
|---|---:|---|---|
| `moonshotai/kimi-k3.1-pro` | 46.6 | Kimi K3.1 Pro | 开放权重；1M 上下文（目录） |
| `stepfun-ai/step-5-preview` | 40.4 | Step 5 | 端点是 Preview，AA 分对应正式 Step 5，preview 未单列 |
| `thinkingmachines/inkling-2-small` | 30.7 | Inkling 2 Small | 开放权重 |
| `minimaxai/minimax-m3.1-flash` | 29.1 | MiniMax-M3.1-Flash | 开放权重 |
| `z-ai/glm-5.3-flash` | 27.7 | GLM-5.3-Flash (Max) | 开放权重 |

- 刚好低于线：`qwen/qwen4-35b-a3b` 24.7、`nvidia/nemotron-3-ultra-550b-a55b` 11.8、`nvidia/nemotron-3.5-super-vl-120b-a12b` 13.6、`poolside/laguna-xs-2.1`（未在 AA 分表）。
- 门槛与条款：NVIDIA Developer Program 成员，注册后拿 key；**免费托管仅限原型、研究、开发与测试**，生产需 NVIDIA AI Enterprise 授权。2025-09-19 版 API Trial ToS §1.4 保留按时间/请求数限流权，§3.3 明示收集输入输出以改进 NVIDIA 产品（含模型）。**限额按模型不同且不公开**（不再使用旧 credit 制，40 RPM 只是历史观测不是 SLA）。
- 实测边界：`/models` 200 已确认（19:35）；本轮没有可用的本地 NVIDIA key，**对话端到端未实测**，首次接入请用最小请求验通。
- 风险：数据用于改进 NVIDIA 产品；不能当生产 SLA；429 要退避并 fallback。

### 2.2 OpenRouter `:free`（只需一个 key 聚合免费池）

- Base URL：`https://openrouter.ai/api/v1`；模型表：`GET /api/v1/models`（公开，实测 200）。
- 实测模型表：**472 个模型，17 个零价记录**；剔除 3 个 Lyria 音乐生成后只有 14 个文本/对话免费条目，其中**唯一 ≥25 的是 `z-ai/glm-5.3:free`**（别名 `~z-ai/glm-latest:free`）。
- `z-ai/glm-5.3:free`：GLM-5.3 (Max) **31.6**；上下文 1,048,576；支持 tools、reasoning、reasoning_effort、structured_outputs。
- 其余零价文本条目（均 <25 或未入 AA）：`openrouter/free`（随机免费路由）、`nvidia/nemotron-3.5-super-vl:free` 13.6、`nvidia/nemotron-3.5-lightning:free` 5.5、`nvidia/nemotron-3-ultra-550b-a55b:free` 11.8、`nvidia/nemotron-3-nano-omni-30b-a3b-reasoning:free`、`google/gemma-4-26b-a4b-it:free`、`google/gemma-4-31b-it:free` 4.4、`liquid/lfm-3-1.7b:free`、`recursive/flint-v1.1:free`、`~recursive/flint-latest:free`、`scaledown/toolcall:free`、`scaledown/toolcall-fast:free`。
- ⚠️ 目录静态快照曾列 `inclusionai/ling-3.2-flash:free`、`baidu/ernie-5.5-flash-preview:free`、`thinkingmachines/inkling-2-small:free`，但 **2026-12-17 实际 `/api/v1/models` 已查无此三条**，不能算可用。
- 限额：20 RPM；未累计充值 ≥$10 时 **50 请求/日**；累计充值 ≥$10 后 1,000 请求/日（官方 FAQ；以 `GET /api/v1/key` 的限额字段为准）。所有免费变体共享账号级限额。
- 条款：免费变体 prompt/completion 可能被记录并用于训练；ToS 禁止转售 API 访问/开发竞品；官方称免费模型不适合生产。
- 实测边界：无 key 请求 `POST /api/v1/chat/completions` 返回 `HTTP 401 No cookie auth credentials found`，确认必须账号 key；未做带 key 端到端。

### 2.3 Kilo Gateway（唯一零账号实测跑通 ≥25 的渠道）

- 实测 Base URL：`https://api.kilo.ai/api/gateway/v1`；对话端点 `POST .../v1/chat/completions`。
- 模型表公开：`GET https://api.kilo.ai/api/gateway/v1/models`（实测 200，468 个模型）。
- **实测 2026-12-17 19:37**：
  - 请求 `model="z-ai/glm-5.3:free"`（消息 `Reply with exactly: PONG`，max_tokens 400）→ **HTTP 200**，返回 `content: "PONG"`，`finish_reason: stop`，上游 `provider: Decart`，`usage.total_tokens: 73`，`usage.cost: 0`，3.3s。
  - 请求 `model="kilo-auto/free"` → HTTP 200，返回 `PONG`，但 `model` 字段为 `nvidia/nemotron-3.5-super-vl:free`（AA 13.6），**自动路由不保证 ≥25**，不要作为达标模型依赖。
- 免费零价条目里 ≥25 的仍只有 **`z-ai/glm-5.3:free`（31.6）**；`upstage/solar-mini-4-5-free` 24.45 差一点未达线，其余为 Nemotron/Gemma 等低分模型或 AA 未收录小模型。
- 限额与门槛：**无需账号、无需 key**；按 IP 限流（基线实测口径 200 请求/小时/IP）。
- ⚠️ 条款：Kilo 官方警告 Auto Free 可能路由到会记录 prompt/输出并用于改进服务的 provider；不要提交敏感数据。免费池/路由周变。
- 对比：OpenRouter 同名模型要 key 且有 50 次/日；Kilo 是当前零门槛验证最顺手的入口，但稳定性与隐私最弱。

### 2.4 Google AI Studio / Gemini API（候补，需控制台确认）

- Base URL：`https://generativelanguage.googleapis.com/v1beta/openai`（OpenAI 兼容层）。
- 现行模型目录（公开目录复核日 2026-11-16）列出的可调用模型：`gemini-4-hydrogen`、`gemini-3.8-flash`、`gemini-3.6-flash`、`gemini-3.5-flash-lite`、`gemini-3.1-flash-lite`；目录备注「Check the project limits in AI Studio. No universal RPM/RPD is claimed. Free-tier content can be used to improve Google products.」
- 9 月基线口径：Gemini 3.8/3.6/3.5/3 Flash 免费层 **20 RPD**、5 RPM、250K TPM（社区实测）；3.5/3.1 Flash-Lite 500 RPD；Gemma 4 14,400 RPD。若该口径仍成立，**Gemini 3.8 Flash (High) 30.7** 达标（Low 档 22.5 不达标）；**Gemini 4 Hydrogen 54.1 当前看到的是付费定价（$1.5/$7.5 per M），没有免费层证据，不能算**。
- 结论：**3.8 Flash 列为「待确认候补」**；请登录 AI Studio 看项目的可用模型与 Free Tier 列。免费层数据会被用于改进 Google 产品，不要提交机密/敏感数据。

## 3. 国内厂商复核（持续免费档无 ≥25）

| 平台 | 持续免费/免费额度模型（2026-12 目录） | AA 对照 | 备注 |
|---|---|---|---|
| 智谱 BigModel `https://open.bigmodel.cn/api/paas/v4` | `glm-4.7-flash`、`glm-4-flash-250414`、`glm-z1-flash`、`glm-4.6v-flash`、`glm-4v-flash`、`glm-4.1v-thinking-flash` | GLM-4.7-Flash 已不在现行 AA 受评表（旧模型，<25），其余未入榜 | 零 token 价不等于无限；并发/账号限额；需实名。GLM-5.3/5.4 无官方免费条目 |
| 魔搭 ModelScope `https://api-inference.modelscope.cn/v1` | `Qwen/Qwen3.5-35B-A3B`、`Qwen/Qwen3.5-27B`、`ZhipuAI/GLM-4.7-Flash` | 均未达 ≥25（Qwen3.5 未入当前 AA 表） | 每日登录 200 credits（绑阿里云再 +50），24h 过期；非商用/开发评估；credits 动态消耗，非固定次数 |
| 硅基流动 SiliconFlow `https://api.siliconflow.cn/v1` | 9 月清单免费模型：Qwen2.5-72B/7B、Qwen3-8B、GLM-Z1-9B 等 11 个 | 均远低于 25 | 实名；免费 L0 1000 RPM；12 月未逐模型重抓，但模型族明显低于线 |
| 百度千帆 / 讯飞星火 / 腾讯混元 / Gitee AI 等 | 免费档是 ERNIE-Speed/Lite、Spark Lite 等小模型 | 均 <25；混元 lite 已疑似下线 | 高阶 ERNIE 5.5 Flash Preview 31.3 / Tencent Hy4 34.6 没有持续免费证据 |

**一次性/限时赠送额度（不属于持续免费）**：
- 阿里云百炼：每模型约 100 万 token / 90 天；模型池最大（含 Qwen 系），但高阶 Qwen4 Max (42.8) / Qwen3.8-Flash-Next (28.5) 是否在赠送范围内需以控制台逐模型页为准，本轮未登录核验。
- 腾讯混元 100 万 tokens 包（1 年）、华为云 ModelArts 每模型 100 万–200 万、火山方舟每模型约 50 万等：模型清单与到期规则以控制台为准；多数不覆盖最新旗舰。
- 结论：不要把试用额度写成「长期免费」；若要做低成本主力，优先靠 NVIDIA 免费托管 + OpenRouter/Kilo GLM-5.3 免费变体，再准备付费兜底。

## 4. 免鉴权 / 公益网关实测（2026-12-17 19:30–19:38）

| 渠道 | 实测结果 | 是否给出 ≥25 |
|---|---|---|
| **Kilo Gateway** | `z-ai/glm-5.3:free` 匿名 HTTP 200，返回 PONG，cost 0；`kilo-auto/free` 200 但路由到 13.6 分模型 | ✅ GLM-5.3 31.6（仅显式指定模型时） |
| **LLM7.io** `https://api.llm7.io/v1` | `/models` 200（93 条，模型目录已全部带按 token 定价/usage_based_only，无免费档标注）；`Bearer unused` 调 `gpt-oss:20b` 返回 200（Ollama 指纹），但该模型能力未入 ≥25 表 | ❌ 无 ≥25 证据 |
| **Pollinations** `https://text.pollinations.ai/openai` | `/models` 200，匿名模型 `openai-fast` 描述为 GPT-6 Luna non-reasoning（AA 非推理档 9.4）；实测对话返回 **HTTP 400 Invalid model or alias `openai/gpt-6-luna:classic`** | ❌ 当前不可用且档位 <25 |
| **OVHcloud AI Endpoints** `https://oai.endpoints.kepler.ai.cloud.ovh.net/v1` | `/models` 200（33 个，匿名可读）；含 `DeepSeek-V4.1-Flash-1017`（AA 未单列 1017 档，同族 1214 Max 40.6）、`Qwen3.8-27B` 20.1、`Qwen3.5-397B-A17B`（未入榜）、`gpt-oss-120b` 等；匿名 2 RPM/IP/模型 | ⚠️ 无严格匹配 ≥25 的已评分型号；DeepSeek 1017 可自行试但不计入 |
| **AI Horde** `https://aihorde.net` | 公开模型列表可读；志愿者模型（GLM-Steam-320B、Skyfall-31B 等）未入 AA 评分 | ⚠️ 无 ≥25 证据；队列长 |
| **OpenRouter 免 key** | 对话 401，必须注册 key | — |

## 5. 其他被检查但不达标 / 已失效的渠道

| 渠道 | 现状 | 结论 |
|---|---|---|
| Groq | 免费层 30 RPM / 1,000 RPD / 8,000 TPM / 200,000 TPD 每模型；模型仅 `openai/gpt-oss-120b`、`openai/gpt-oss-20b`、`qwen/qwen3.8-27b` | 最高 qwen3.8-27b 20.1，全部 <25 |
| SambaNova | 免费层 20 RPM / 20 RPD / 200K TPD；模型 `gpt-oss-120b`、`gemma-4-31B-it` | 最高 Gemma 4.4，<25 |
| Cloudflare Workers AI | 免费 10,000 Neurons/日；免费模型为 Gemma/gpt-oss/Nemotron 等；GLM-5.3、Kimi K2.6、DeepSeek V4 等需 Workers Paid | 无 ≥25；数据不用于训练是其优势但能力不够 |
| Cohere Trial key | 1,000 calls/月，20 RPM；Command A+ 等 | Command A+ 6.2，<25；非商用 |
| Mistral / GitHub Models / Cerebras / Hugging Face / Ollama Cloud | 本轮复核（12-17 前序排查）：Mistral 无免费 API；GitHub Models 2026-07-30 停止；Cerebras 无长期免费层（仅 $5 试用且需支付方式）；HF 无实用免费额度；Ollama Cloud 转按量计费 | 9 月基线里部分条目已过期，不要照旧抄 |
| Together / Chutes / Nebius / Modal 等 | 需绑卡或按量付费 | 不属于免费 API |
| AIHubMix 免费 coding 模型（`coding-glm-5.1-free` 等） | 免费条目存在，但 GLM-5.1、Kimi for coding 等未被现行 AA 表评分 | 无法证明 ≥25，未计入；有账号可自测 |

## 6. 推荐接入顺序与配置

**推荐落地方案（按能力/稳定/门槛综合）**：
1. **质量优先**：NVIDIA NIM → `moonshotai/kimi-k3.1-pro`（46.6），备选 `stepfun-ai/step-5-preview`（40.4）。适合原型/个人研发，注意非商用与数据条款。
2. **通用稳定**：OpenRouter `z-ai/glm-5.3:free`（31.6，1M 上下文、tools、reasoning），需注册 key；免费 50 次/日，做小流量 agent 要加缓存与降级。
3. **零门槛/兜底**：Kilo Gateway `z-ai/glm-5.3:free`，匿名实测可用；只用于非敏感任务。
4. **补充**：Google AI Studio `gemini-3.8-flash`（30.7，若能确认免费层）或等待更新免费清单；不要把 Gemini 4 Hydrogen 当免费。
5. **国内合规/低延迟**：国内持续免费档没有 ≥25，建议走上述 NVIDIA 上的国产开放权重模型，或以阿里百炼/火山等试用额度短期验证，再决定付费。

### 6.1 OpenAI 兼容客户端（Python）

```python
import os
from openai import OpenAI

# NVIDIA NIM：注册 build.nvidia.com 拿 key
client = OpenAI(base_url="https://integrate.api.nvidia.com/v1", api_key=os.environ["NVIDIA_API_KEY"])
r = client.chat.completions.create(
    model="moonshotai/kimi-k3.1-pro",
    messages=[{"role": "user", "content": "用一句话解释什么是 RAG"}],
)
print(r.choices[0].message.content)

# OpenRouter：注册 openrouter.ai 拿 key（免费模型有 50/1000 RPD 限制）
client = OpenAI(base_url="https://openrouter.ai/api/v1", api_key=os.environ["OPENROUTER_API_KEY"])
r = client.chat.completions.create(
    model="z-ai/glm-5.3:free",
    messages=[{"role": "user", "content": "用一句话解释什么是 RAG"}],
)
print(r.choices[0].message.content)
```

### 6.2 Kilo 匿名调用（已实测，可直接 curl 验证）

```bash
curl -sS https://api.kilo.ai/api/gateway/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d '{"model":"z-ai/glm-5.3:free","messages":[{"role":"user","content":"Reply with exactly: PONG"}],"max_tokens":400}'
```

说明：免费模型通常强制开启推理，给太小的 `max_tokens` 会被 reasoning 占满导致 `content` 为空（实测 20 tokens 时为空、400 tokens 时正常）；至少留 300–500 tokens。不要把 key 写进仓库，放环境变量或密钥管理器。

## 7. 证据与边界

- AA 数据：2026-12-17 抓取 <https://artificialanalysis.ai/models> 内嵌 `initialModels`，原始解析文件 `/tmp/aa_leader_models.json`（299 条记录）。
- OpenRouter：`GET https://openrouter.ai/api/v1/models` 两次均为 200/472 个模型；零价过滤 17 条（含 3 个 Lyria 音乐模型）；`z-ai/glm-5.3:free` 存在、`ling/ernie/inkling :free` 三模型已不存在。对话无 key `POST /v1/chat/completions` → 401。
- Kilo：`GET .../v1/models` 200（468）；`POST .../v1/chat/completions` 对 `z-ai/glm-5.3:free` 与 `kilo-auto/free` 均 200，回复 `PONG`，`usage.cost=0`；显式 GLM 上游为 Decart，auto 上游为 Nvidia/Nemotron 3.5 Super VL。
- NVIDIA：`GET https://integrate.api.nvidia.com/v1/models` 200，33 个模型，含以上 5 个 ≥25 模型 ID。**未做对话实测**（环境未提供 NVIDIA key）。
- LLM7：`GET /v1/models` 200、`POST /v1/chat/completions` `gpt-oss:20b` + `Bearer unused` → 200（返回 reasoning，max_tokens=20 未出 content）。
- Pollinations：`GET text.pollinations.ai/models` 200；对话返回 400（invalid model/alias `openai/gpt-6-luna:classic`）。
- OVH：`GET .../v1/models` 200（33 个，匿名可读）。
- Google / Groq / SambaNova / Cloudflare / 国内平台：模型清单与限额取自 2026-12-17 本地免费 API 目录快照（各 provider JSON，核对日 2026-11-16/12-01）与 9 月基线；**未登录各账号控制台逐项实测**，所以 Google 3.8 Flash 的免费层额度、阿里百炼试用是否覆盖 Qwen4 Max 标为待确认。
- 时效：AA 榜、免费模型池、限额都会周变；投产前在自己的控制台核对，并保留付费 fallback。