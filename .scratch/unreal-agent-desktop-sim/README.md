# agent 桌面 UE 操作模拟测试

2026-11-27 自测记录：在 agent 桌面（nested niri，`ws-49e1c46e`）里驱动 UE6 编辑器与打包后的 PCGame，
验证「显示别人的窗口 + 定向投键鼠 + 单窗截图」这套链路对 UE 可用。测试工程
`test-project/unreal-pc-game`（在 MyAI `.gitignore` 里、不入库），这里只放脚本与结论。

## 跑法

```bash
. ./.scratch/unreal-agent-desktop-sim/ue-smoke.sh /home/sx/projects/MyAI/test-project/unreal-pc-game/PCGame.uproject
```

## 链路结论（都实测通过）

| 环节 | 证据 |
|---|---|
| 编辑器起在 agent 桌面、真 GPU（RADV NAVI31，Vulkan 1.4.363） | `niri msg --json windows` 出现 `app_id=UnrealEditor`，窗口 900x1274 tile（2026-11-29 复测；早期记录写作 1338） |
| 控制台输入 | 点 (589,989) 两次→`text 'stat fps'`→`keys enter`，日志 `Cmd: stat fps` |
| PIE | 点 Play(587,59)，日志 `PIE总开始时间：0.15秒`，工具栏变暂停/停止 |
| PIE 里键鼠 | 点视口中心触发鼠标捕获（标题变「鼠标光标的Shift+F1」），`keys w` 后画面移动 |
| 打包版 PCGame | 窗口 id 4，`scoped-shot` 出 Starter 画面，`keys w` 后相机推进 |

坐标是**千分数**（`agent-seat-probe agent-0 click 500 983` 表示钉住表面的 50%/98.3%），不是像素。

## 踩到的坑（按处理顺序）

1. **普通 `nohup ... &` 的 UE 会被回收**：本会话的 bash 一退出，UE 走退出路径撞
   `Assertion failed: Ptr [File:Runtime/Core/Public/Misc/LazySingleton.h] [Line: 109]` + `Signal 11`，
   窗口一个都不剩。必须 `setsid nohup bash -c '... >log 2>&1' &`（脚本里就这么写）。
2. **`--help` 已修，但只修在 `repos/agent-seat-probe` 那份构建**（c65a50e）：
   `/home/sx/projects/MyAI/repos/agent-seat-probe/target/debug/agent-seat-probe --help` 打印用法；
   `/mnt/Video2/System/repos/agent-seat-probe/target/debug/` 那份是旧构建，`--help` 仍 panic
   （`seat "--help" not found; seats = ["winit", "agent-0"]`）。脚本用前者。
3. **`repos/agent-seat-probe` 在新机器上编译不过**：`Cargo.toml` 依赖 `../niri/niri-ipc`，而
   `repos/niri` 是上游 main（无 `ScopedTarget`/`ScopedScreenshot`）；能编的是
   `/mnt/Video2/System/repos/niri` 的 `scoped-input-poc` fork。已有可用的 debug 构建，
   别为改一行 usage 去折腾依赖图。
4. **`-ResX/-ResY` 不生效**：niri 把窗口铺满 tile，请求的 1280x720 被忽略。
   **脚本里的千分数坐标是按标准 tile（约 900x1338）量的**：把父合成器里那个 `niri` 窗口
   挪到别的输出/工作区会把 tile 宽度改成 1277 或 2683，控制台输入框的纵向比例随之变化，
   点 983 就会落到状态栏上、命令进不去（2026-11-28 重启后实测踩到）。跑脚本前确认
   `niri msg windows` 里自己的编辑器窗口宽度还在 ~900 量级。
5. **打包版 `PCGame.sh` 报 `Project file not found: ../../../PCGame/PCGame.uproject`（已查清，不是启动器的问题）**：
   那条相对路径**相对可执行文件目录**解析，即 `Build/Linux/Engine/Binaries/Linux/../../../PCGame/PCGame.uproject`
   → `Build/Linux/PCGame/PCGame.uproject`，与 cwd 无关。报错的真因是那个 staged uproject 曾不见了
   （清单 `Manifest_UFSFiles_Linux.txt:1764` 证明打包时确实 stage 过它，是后来从产物里丢的）；
   2026-11-27 22:35 把 uproject 拷回 `Build/Linux/PCGame/` 后，从 `/tmp` 起也不再报。
   反证：把 `Build/Linux/PCGame/PCGame.uproject` 挪走后立刻回到 `Project file not found` + `Attempting to find via project info helper`。
   顺带修了手写启动器里的转义引号（`\"../../../PCGame/PCGame.uproject\"` 会把引号当字符传给引擎，
   UE 自己剥掉了所以旧写法也能跑），现在与引擎模板一致：`"$UE_PROJECT_ROOT/Engine/Binaries/Linux/UnrealGame" ../../../PCGame/PCGame.uproject "$@"`。
6. **冷启动首次 `ShaderCompileWorker terminated unexpectedly, return code 0`**：setsid 之后未复现，
   疑与父进程被杀同源；真机首次跑要么先预热 DDC，要么接受首帧慢。

7. **帧率 ~1 FPS 的根因是「嵌套窗口不在父合成器的活动工作区」，不是 niri 的 winit 后端本身**：
   父合成器只给真正被 present 的表面发 `wl_surface.frame`；窗口被藏在非活动工作区时一个回调都不来，
   winit 于是不派发 `RedrawRequested`，客户端掉到 niri 的 1 秒兜底节流
   （`src/niri.rs` 的 `FRAME_CALLBACK_THROTTLE = 995ms`）。同一个 UE 进程实测：
   窗口在非活动工作区 `0.01 FPS / 157914 ms`，移到活动工作区立刻 `60.00 FPS / 16.67 ms`。
   **要测性能/手感就把嵌套窗口挪到活动工作区**（`--focus false` 不动人的焦点）：

   ```bash
   NIRI_SOCKET=/run/user/1000/niri.wayland-1.<prod-pid>.sock niri \
     msg action move-window-to-workspace --window-id <desk.json 的 parent_window> --focus false home
   ```

   测完挪回 `ue`。注意「挪到别的输出/工作区」会改 tile 宽度、把千分数坐标带偏（第 4 条）。
   **不想让人看见又不掉帧的正解是 `opacity 0.0` 窗口规则，见第 10 条**——它不是「挪出屏幕」，是「留在活动工作区但画 0 alpha」。
   `request_redraw` 改成无条件、以及给 winit 加 16 ms 自驱动定时器**两条都试过**，
   隐藏场景仍只有 0.03–0.18 FPS——niri 自己不 render 就不发帧回调，客户端照样在等。
8. **「UE 同项目单实例」是误判**：双开实测正常，两个编辑器窗口都在。报
   `Existing instance is the same age or newer` 的是 **UnrealTraceServer**
   （`Engine/Source/Programs/UnrealTraceServer/src/Main.cpp`），不是编辑器。

9. **键盘是按 scoped pin 投递的，不是按焦点**（和鼠标一致）：`scoped-target <win>` 之后
   `agent-seat-probe agent-0 text/keys` 就进那个窗口，即使桌面焦点在别的窗口——
   实测把焦点放在另一个 UnrealGame、pin 住编辑器，编辑器照样收到 `Cmd: stat unit`。
   之前「按焦点投递」的结论是**假的**：那时嵌套窗口是隐藏的，整套渲染和输入都卡在 1 FPS，
   命令几十秒才落地，看起来像丢了。`niri msg action focus-window` 现在只是保险，不是必需。
   注意：窗口隐藏时不只是慢——`wl_keyboard.key` 其实已经送达客户端（WAYLAND_DEBUG 可见），
   是客户端拿到帧的节奏太差导致处理/回显延迟，别据此判断「投递失败」。

## 已知未测

- VR/OpenXR（需要物理 GPU 会话，agent 桌面不做）。
- 菜单操作、蓝图编辑器、资产导入等更复杂的 UI 路径，只测了控制台 + PIE + 视口。
- 打包版启动脚本的相对路径坑（第 5 条）只是绕过、没修产物。

10. **既不可见又不掉帧：给嵌套窗口加 `opacity 0.0` 窗口规则**（2026-11-29 定论）。窗口必须留在
    父合成器的**活动**工作区才有满帧（第 7 条），而「挪到屏幕外」在 niri 里做不到（第 11 条），
    所以唯一正解是让 niri 画 0 alpha。生产配置 `/home/sx/.config/niri/config.kdl` 里那条
    「嵌套 niri 丢到 ue」的规则加上 `opacity 0.0`（**必须单独一行**，拼在 `open-focused false` 后面
    会报 `identifiers cannot be used as arguments`）：

    ```kdl
    window-rule {
        match app-id=r#"^niri$"#
        open-on-workspace "ue"
        open-focused false
        opacity 0.0
    }
    ```

    实测（窗口停在活动工作区）：vkcube 600 帧 3.83–4.20 s = **142.9–148.1 fps**；生产整屏右边缘
    76x1338 条带 `mean=0 sd=0`（纯黑，肉眼与像素都看不出）；把窗口挪到非活动工作区 ue 时同一进程
    掉到 9.6 / 2.0 fps。A/B 反证用第 14 条的 `toggle-window-rule-opacity`：toggle 一次变可见，条带
    `mean=0.38 sd=0.29`；再 toggle 回来又是 `mean=0 sd=0`。**scoped-shot 不受 opacity 影响**——
    隐藏状态下单窗截图照常拿到正常画面，这条链路可以「人看不见、机器看得见」地跑。

11. **niri 的浮动窗口永远有 75px 留在屏内**：`src/layout/floating.rs:138-178 recompute_logical_pos`
    按 Mutter 口径钳制，`min_on_screen_hor = clamp(w/4, 10, 75)`、`max_off_screen_hor = w - min_on_screen_hor`。
    900 宽的窗口 x 最大只能到 2485（=3385-900），右侧恒有 75px 在屏内——之前「park 到 x=2600」其实被
    钳回 2485，屏右边缘一直露着一条 UE 画面。**别指望挪出屏幕，用第 10 条的 opacity。**

12. **编辑器窗口 id 会变，早期抓到的可能是 splash 窗**：启动期的 splash 也是 `app_id=UnrealEditor`、同一个 pid，
    先出现后销毁。脚本原先只采样一次就记住 id，等真正 `scoped-target` 时那个 id 已经没了 →
    `error: scoped target: no window with id N`，而编辑器其实活得好好的（2026-11-29 实测：抓到 35，真窗口 34）。
    `ue-smoke.sh` 现在用 `resolve_win()` 每次使用前重新解析，并要求同一个 id 连采两次不变。

13. **控制台输入框首点只让 Slate 激活窗口，不吃字符**：单击一次再打字，字落在视口/丢空，日志里没有
    `Cmd: ...`；隔 1 秒点第二次就正常（2026-11-29 实测）。`ue-smoke.sh` 的 `focus_console()` 点两次，
    `run_cmd()` 还带 3 轮重发。另：`niri msg action focus-window` 只是保险，投递本身按 scoped pin 走（第 9 条）。

14. **嵌套窗口相关的 niri 命令备忘**：

    ```bash
    # 改完 config.kdl 让生产合成器重新读配置（reload-config 会报 unrecognized subcommand）
    NIRI_SOCKET=$PROD_NIRI_SOCKET niri msg action load-config-file
    # 改之前先校验 KDL
    niri validate -c /home/sx/.config/niri/config.kdl
    # 单窗临时开关 opacity 规则（只有这个名字，带 --id；-by-id 后缀不存在）
    NIRI_SOCKET=$PROD_NIRI_SOCKET niri msg action toggle-window-rule-opacity --id <窗口 id>
    ```

    语义：初始 state 记的是「rule 生效（画 0 alpha）」，toggle 一次变 `ignore_opacity_window_rule=true`
    （画 1 alpha）→ 可见。`PROD_NIRI_SOCKET` 由 `~/.dsh/agent-desktops/<key>/env.sh` 导出。