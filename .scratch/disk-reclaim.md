# /home 空间审计（只读，2026-12-11）

磁盘 `/dev/nvme0n1p5`（btrfs）**800G 用 783G，剩 12G = 99%**；内核报 `incorrect extent count`，git 写对象被静默截成 0 字节（本会话已两次实测复现）。结论：**不腾出空间，任何落在这块盘的 git 写都不可信。**

## 大头（按大小）

| 路径 | 大小 | 归属 | 风险 |
|---|---|---|---|
| `~/.cache/hoja-target` | 27G | Rust 构建 target 缓存 | 可删（下次重编变慢） |
| `~/projects/unrealengine` | 294G | UE 源码引擎 | **不要删** |
| `~/projects/ps-showcase-new` | 13G | 其它项目 | 需用户确认 |
| `~/projects/reveal` | 12G | 其它项目 | 需用户确认 |
| `~/.model` | 10G | 本地模型（llama-rerank / 嵌入） | **不要删**（GPU 重排在用） |
| `~/MyAI/dsh-extensions` | 8.7G | 扩展仓（vendor submodule） | 需用户确认 |
| `~/projects/sleep-secret` | 7.4G | 其它项目 | 需用户确认 |
| `~/.cache/sleep-secret-desktop-target` | 6.2G | Rust target 缓存 | 可删 |
| `~/MyAI/test-project` | 6.4G | 测试用工程 | 需用户确认 |
| `~/.cache/ue6-thinlto` | 5.8G | UE ThinLTO 缓存 | 可删 |
| `~/.cache/vr-gaze-viewer-target` | 5.6G | Rust target 缓存 | 可删 |
| `~/MyAI/dsh-extensions-dev` | 5.1G | 扩展仓 dev 副本 | 需用户确认 |
| `~/.cache/nub` + `uv` + `rustgis-target` | 10.2G | 包管理与 target 缓存 | 可删 |
| `~/.dsh/tmp` | 4.8G | **其它会话的临时产物**（park-android 1.1G、MoonVR-* 655M×2、upl 666M、moon-proton-pfx 381M…） | 需用户确认（可能正在用） |
| `~/MyAI/deepseek-harness` + `-dev` + `.git` | 5.1G | 本目标的两份检出 + 共享对象库 | 不要删 |
| `~/.dsh/sessions` + `storages`（含 dev） | 233M | 会话与存储（已压缩归档过） | 不要删 |

## 建议（按“改天再说”代价从小到大）
1. **只清 build cache**：`~/.cache/{hoja-target,sleep-secret-desktop-target,ue6-thinlto,vr-gaze-viewer-target,nub,uv,rustgis-target}` ≈ **53G** —— 全是可再生的构建缓存，删完下一次编译慢，但立刻把盘从 99% 拉回 ~92%。
2. 再加 `~/.dsh/tmp` 里 ≥200M 的其它会话产物 ≈ **4.3G**（这些是别人会话的中间结果，删前最好确认它们没在跑）。
3. 长期：`~/projects` 已占 366G（unrealengine 294G），要根治得从项目侧腾（ps-showcase-new 13G / reveal 12G 之类）。

## 腾完之后的复核顺序
1. `df -h /home` 应见可用 ≥30G。
2. 探针：`printf probe | git hash-object -w --stdin` → `git cat-file -s <hash>` 必须返回 22（而非报“对象文件为空”）。
3. 探针通过才提交：dev 检出 `git add packages/client/ui-primitives/tests/markdown-math.client.spec.ts` → commit → `git push fork dev` → `git fsck --connectivity-only`。
4. 若仍被截断，说明不只是“满”，要 `sudo btrfs scrub start /home` 或 `btrfs check --readonly` 查 extent 损坏。
