---
name: myai-workspace-ops-conventions
description: "MyAI 工作区的模型选型、重试与并发配置、.NET 运行时适配及交付验收约定"
---

# MyAI 工作区运维与交付约定

## 适用场景
在 MyAI 工作区做模型选型、服务/重试配置、.NET 项目适配，以及任务交付与验收时使用。

## 要点
- 模型选型：排除无 OpenAPI 的平台；更换模型时删除旧条目；默认使用 Auto + max 思考档；Gemini 仅用于 hardest 任务（<1%）。
- 重试策略：只保留单一自定义重试层，精确指定次数与间隔；不要与官方重试层叠加。
- 并发与槽位：每会话 8 个并发，槽位保留 1 小时；OpenViking 侧 24 个，待实测调整。
- 本地服务（如 5099 端口）无鉴权，需关注资源利用率。
- .NET：只部署 .NET11 运行时；.NET10 项目须在 Directory.Build.props 中添加 RollForward=LatestMajor。
- 平台基线：Windows/Linux（2022+），最低显卡 RTX 4050 或 RX 7600；UE6 使用 DX12/Vulkan，渲染目标 SM6。
- 交付风格：先定位根因，逐条验证，提供清单与可核查证据（构建门禁、测试报告）；未完成项单列并说明原因；强制执行硬电路熔断与边界披露。

## 检查清单
- [ ] 候选平台是否提供 OpenAPI
- [ ] 换模型时旧条目是否已删除、是否使用 Auto+max 默认档
- [ ] 重试是否仅一层自定义策略，无官方层叠加
- [ ] .NET10 项目是否已添加 RollForward=LatestMajor
- [ ] 交付是否附可核查证据，未完成项是否单列说明原因
