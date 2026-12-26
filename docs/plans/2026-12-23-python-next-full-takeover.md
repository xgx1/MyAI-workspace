# Python 全面顶替：目标文档（v1 定稿）

2026-12-23。状态：**v1 定稿**——两轮 20 个问题全部答完；后续要改主意就改这份文档。

## 0. 一句话目标

把系统（Arch Linux）和虚幻（ue6-main）里的 CPython 彻底顶到最新、最实验性：**CPython 3.16.0a3**、free-threading（默认无 GIL）、PGO+LTO、**自己把 Meta 的 CinderX 移植到 3.16**、pip 跟上；Arch 用 AUR `python316` 的 PKGBUILD 打底重打包，**同名顶替 `python` 包并全量重编 459 个反向依赖（必须全部成功，编不过就拉源码适配）**；UE 开新分支 `ue6-pynext` + 新 worktree，先合 EpicGames 的 `ue6-main`，再彻底换掉它内嵌的 Python。**只用顶替方案，没有中间方案。**

## 1. 决策快照（全部已拍板）

| # | 项 | 决定 |
|---|---|---|
| Q1 | Python 版本 | **3.16.0a3** + 我们自己移植 CinderX（Meta 官方只支持 <3.16） |
| Q2 | GIL / 自由线程 | **free-threaded：默认无 GIL**（`--disable-gil` 单一构建，不出变体）；`PYTHON_GIL=1` / `-X gil=1` 作故障开关 |
| Q3 | Arch 顶替机制 | **同名 `python` 包顶上 + 锁住防覆盖** |
| Q4 | 全量重编失败 | **必须全部成功**；编不过就拉源码适配（打补丁） |
| Q5 | UE 分支 / worktree | 分支 **`ue6-pynext`**，worktree **`/home/sx/projects/unrealengine/ue6-pynext`** |
| Q6 | UE 上游 | **先合 EpicGames/UnrealEngine `ue6-main`（86bc26025）**，再改 Python |
| Q7 | pip 用法 | **两个都要**：系统 python 直接 `pip install` + venv/uv |
| Q8 | CinderX 启用 | **全局默认开** |
| Q9 | CPython fork | **GitHub `xgx1/cpython` 公开 fork** |
| Q10 | CinderX 移植范围 | **完整 CinderX（JIT + Static Python）** |
| Q11 | 能不能改 CPython | **允许**（在 `xgx1/cpython` 的分支上打补丁） |
| Q12 | 3.16 新版 | **每个新版都跟**（a4、b1……都重新打包 + 重编 + 重移植） |
| Q13 | pip 补丁放哪 | **`xgx1/pip` 公开 fork** |
| Q14 | pacman 防覆盖 | **`pacman.conf` IgnorePkg 锁住** |
| Q15 | UE 本地改动 | **全部带进新分支**（先 commit 再带：2 个未推提交 + `GameActivity.java.template` 未提交改动） |
| Q16 | UE 用哪份 Python | **和系统同一份 3.16 构建（含 free-threaded）** |
| Q17 | 编译 `-march` | **`-march=native`** |
| Q18 | EXTERNALLY-MANAGED | **移除**（系统 `pip install` 能直装） |
| Q19 | 施工顺序 | **并行**（Arch 线和 UE 线同时推进） |

## 2. 事实底座（2026-12-23 已核对）

- CPython：最新预览 **3.16.0a3**（`v3.16.0a3` tag 存在）；最新稳定 3.15.3 / 3.14.11。**3.16 官方无 JIT**（PEP 836 2026-10-19 撤回；issue #163777 要移除 main 的 JIT）。
- **CinderX**（`facebookincubator/cinderx`）最新 2026.12.21.0，`requires_python = <3.16,>=3.14.5`；README：纯扩展、Features = JIT Compiler + Static Python（parallel GC / light frames 还不兼容 stock CPython）；有 cp314 / cp314t / cp315 / cp315t 轮子。→ **3.16 要自己移植**。
- free-threaded：`--disable-gil`；3.16 需 `--with-mimalloc`；3.15 起有 abi3t。free-threaded 构建里可用 `PYTHON_GIL=1` / `-X gil=1` 运行时把 GIL 开回来。
- pip 最新 26.3.1（2026-12-10），requires ≥3.10，classifier 到 3.15（没有 3.16）。本机 Arch：`python 3.14.10-1`、`python-pip 26.3-1`、全机 1562 包、**python 反向依赖 459 个**。机器 32 核 / 62G / 根盘剩 129G。
- UE 本地：`ue6/` 在 `ue6-main` = `d827233d194`，领先 origin 2 个提交（`Tests: cover SDL3 local_build failure paths…`、`Linux build checks and repository hygiene`），另有 1 个未提交改动 `Engine/Build/Android/Java/src/com/epicgames/unreal/GameActivity.java.template`；`ThirdParty/Python3` 是 **3.11**（无 PythonVersions.txt）。
- EpicGames/UnrealEngine 可读（gh 账号 xgx1，`pull:true`）：`ue6-main` = `86bc26025`，**Python 已是 3.13**（`PythonVersions.txt`: `DIR_3.13=3.13`、`ABI_3.13=versioned`、`DEFAULT=3.13`）；`5.9` = `7db6902dcb`。
- 本地 ue 仓库只有 origin = `xgx1/UnrealEngine`，没配 Epic remote。

## 3. 为什么选 free-threaded（已向用户解释过）

| | 普通构建（GIL 在） | free-threaded（GIL 没了） |
|---|---|---|
| 多线程 CPU 密集 | 同一刻只有一个线程在跑 Python | 真并行 |
| C 扩展 | cp316 ABI，现有生态 | 必须用 **cp316t** 重编（ABI 带 t 后缀），没适配的扩展 import 不了 |
| 单线程速度 / 内存 | 正常 | 略慢 / 对象头更大（3.14–3.15 已把差距缩小） |
| 运行时能不能换 | 不行 | 能：`PYTHON_GIL=1` / `-X gil=1` 临时把 GIL 开回来 |

## 4. 施工方案

### 4.1 仓库（三个公开 fork）
- `xgx1/cpython`：基于 `v3.16.0a3`；分支 `main` = 上游镜像（只 fetch/rebase），`xgx1/3.16-xgx` = 我们的构建/补丁。
- `xgx1/cinderx`：基于 Meta 上游（2026.12.21.0 附近）；分支 `xgx1/3.16` = 移植到 3.16。
- `xgx1/pip`：pip 26.3.1 起，打 3.16 适配补丁。

### 4.2 构建参数（冻结）

```
./configure --enable-optimizations --with-lto --disable-gil --with-mimalloc
CFLAGS="-march=native ..."
```
- PGO 由 `--enable-optimizations` 触发；LTO 由 `--with-lto`；`--disable-gil` + `--with-mimalloc`（3.16 必须）。
- 构建产物：**同名 `python` 包 3.16.0a3** + 459 个重建的反向依赖包。
- 重建顺序：先 `python`，再按反向依赖拓扑序；**任何一个失败 → 拉那个包的源码适配 → 继续，直到全部成功**。
- 防覆盖：`pacman.conf` 的 `IgnorePkg` 收录 all 被顶掉的包（重编的 459 个 + python 本身）。

### 4.3 Arch 打包
- 基础 PKGBUILD：AUR `python316`（Heptazhou，pkgver=3.16.0a3），fork 成我们的。
- 产物包名保持 `python`（同名顶替）与官方 `python` 3.14.10 的版本号比较：3.16.0a3 更高，会被选为最新。
- 回滚保留：3.14.10 原包缓存 + `/usr/lib/python3.14` 旧环境。

### 4.4 pip
- pip = Python 的包安装器：`python3 -m pip install <包>` 装进「当前解释器」的 site-packages。
- 系统直装：**移除** python 包的 PEP 668 `EXTERNALLY-MANAGED` 标记（Q18）。
- 让 pip 支持 3.16：pip 26.3.1 官方 classifier 只到 3.15 → 实测，必要时 `xgx1/pip` 打补丁。
- venv / uv 照常可用。

### 4.5 UE（`ue6-pynext` 分支 + worktree）
1. `git worktree add /home/sx/projects/unrealengine/ue6-pynext -b ue6-pynext ue6-main`（先 commit `GameActivity.java.template` 改动；本地 2 个未推提交一起带）。
2. 加 EpicGames/UnrealEngine remote，fetch，**合 Epic `ue6-main`（86bc26025）** → 拿 Python 3.13 + `PythonVersions.txt` + 上游更新。
3. 把 3.13 换成 3.16.0a3：`Engine/Source/ThirdParty/Python3/3.16`（头/库）、`Engine/Binaries/ThirdParty/Python3/Linux/...`、改 `PythonVersions.txt` 的 `DIR_*` / `DEFAULT`。
4. 重编 PythonScriptPlugin / 受影响模块；跑 `RunPythonTests.py`。
5. UE 用和系统**同一份** 3.16 构建（含 free-threaded）。
6. 风险：3.13→3.16 的 C API 适配；free-threaded 嵌入 UE 的影响。

### 4.6 默认启用 / 开关
- `sitecustomize` 里 `import cinderx.jit; cinderx.jit.auto()` → 所有 python 进程默认带 JIT。
- 开关：`PYTHON_GIL=1` 临时开 GIL；CinderX 的关闭方式（环境变量）执行时定。

## 5. 验收标准
- 系统：`python3 --version` = `3.16.0a3`；`sys._is_gil_enabled()` == False；`import cinderx` + `cinderx.jit.auto()` 可用；`pip install` 系统直装能用；459 个包全部装回、能 import；常用工具能跑。
- UE：Editor 能开、PythonScriptPlugin / 自动化脚本能跑、`RunPythonTests.py` 通过。

## 6. 风险与回滚
- 3.16 alpha ABI 会变 → 每个新版都重新打包 + 重编 459 + 重移植 CinderX（Q12）。
- free-threaded 下大量 C 扩展编不过 → 按 Q4 全部适配，工程量可能很大。
- 移植 CinderX 到 3.16 是最大不确定项（Meta 只到 3.15）。
- 回滚：保留 3.14.10 原包缓存 + `/usr/lib/python3.14`；`pacman.conf` IgnorePkg 撤掉即可回官方。
- UE 本地 2 个未推提交 + 1 个未提交改动不能丢（Q15：全部带进新分支）。

## 7. 执行时自定的细节（不再问）
- CinderX fork 公开（跟 cpython/pip 对齐）；
- CinderX 在 UE 的 Python 环境里也默认开；
- cinderx 的关闭开关（env var 或 `-X`）执行时定；
- 重编包的清单 = `pacman -Qi python` 的 `Required By`（459）+ 传递依赖。
