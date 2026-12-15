#!/usr/bin/env bash
# 在 agent 桌面里跑 UE 编辑器冒烟：起编辑器 → 截图 → 控制台命令 → PIE → 停止。
# 用法: ue-smoke.sh <uproject> [日志目录]
# 前置: 生产 fork niri（scoped-input-poc）+ 可用的 agent-seat-probe 构建（见 README 第 2 条）。
set -euo pipefail

PROJECT="${1:?usage: ue-smoke.sh <uproject> [outdir]}"
OUT="${2:-/home/sx/.dsh/tmp/ue-sim}"
EDITOR=/home/sx/projects/unrealengine/ue6/Engine/Binaries/Linux/UnrealEditor
PROBE=/mnt/Storage/projects-legacy/MyAI/repos/agent-seat-probe/target/debug  # 含 --help 修复（c65a50e）
[ -x "$PROBE/agent-seat-probe" ] || PROBE=/mnt/Video2/System/repos/agent-seat-probe/target/debug  # 旧构建，只够跑投递
export PATH="$PROBE:$PATH"
PROJ_NAME=$(basename "$PROJECT" .uproject)

mkdir -p "$OUT"
rm -f "$OUT/ue-smoke.log" "$OUT/ue-smoke.out"

# 同项目已开着就先退出（输入会打进屋主的旧实例、日志却写在新文件里）。
if niri msg --json windows 2>/dev/null | grep -q '"app_id":"UnrealEditor"'; then
  echo "已有 UnrealEditor 窗口在跑；先关掉它再跑本脚本"
  exit 1
fi

# 必须 setsid：普通 nohup 会被本会话回收（父进程死 → UE 退出路径撞 LazySingleton 断言 + Signal 11）。
# 不要用 -ResX/-ResY：niri 把窗口铺满 tile，请求的分辨率被忽略（README 第 4 条）。
setsid nohup bash -c "'$EDITOR' '$PROJECT' -windowed -nosplash -abslog='$OUT/ue-smoke.log' >'$OUT/ue-smoke.out' 2>&1" >/dev/null 2>&1 &

# 按 pid 认准我们起的进程。
PID=""
for _ in $(seq 1 90); do
  sleep 2
  PID=$(pgrep -n -f "UnrealEditor $PROJECT" || true)
  [ -n "$PID" ] && break
done
[ -z "$PID" ] && { echo "编辑器进程没起来，看 $OUT/ue-smoke.out"; exit 1; }

# 窗口 id 会变：启动期的 splash 窗（也是 app_id=UnrealEditor、同一个 pid）先出现后销毁，
# 早期版本把它的 id 记下来，等真正用 scoped-target 时它已经没了 →
# 「no window with id N」而编辑器其实活得好好的（2026-11-29 实测踩到，窗口 35 vs 34）。
# 所以每次用之前都重新解析，并要求同一个 id 在两次采样里保持不变。
resolve_win() {
  local prev=0 cur=0 i
  for i in $(seq 1 40); do
    cur=$(niri msg --json windows 2>/dev/null | PID="$PID" python3 -c 'import json,os,sys
pid=int(os.environ["PID"])
w=[x for x in json.load(sys.stdin) if x.get("app_id")=="UnrealEditor" and x.get("pid")==pid]
print(w[0]["id"] if w else 0)' 2>/dev/null || echo 0)
    if [ "${cur:-0}" -gt 0 ] && [ "$cur" = "$prev" ]; then echo "$cur"; return 0; fi
    prev=${cur:-0}; sleep 3
  done
  return 1
}

# 窗口出现 ≠ 能接输入：等引擎初始化 + 资产注册表初次扫描完（否则打字会丢，2026-11-28 实测）。
for _ in $(seq 1 60); do
  grep -q 'Engine is initialized' "$OUT/ue-smoke.log" 2>/dev/null && break
  sleep 2
done
grep -q 'Engine is initialized' "$OUT/ue-smoke.log" || { echo "引擎没初始化完，看 $OUT/ue-smoke.out"; exit 1; }
for _ in $(seq 1 45); do
  grep -q 'Asset Registry is done with its initial scan' "$OUT/ue-smoke.log" 2>/dev/null && break
  sleep 2
done
sleep 3
WIN=$(resolve_win) || { echo "找不到稳定的编辑器窗口，看 $OUT/ue-smoke.out"; exit 1; }
echo "window=$WIN pid=$PID engine ready"

# 键盘/鼠标都按 scoped pin 投递，不看焦点（README 第 9 条）；focus 只是保险，只动 agent 桌面。
pin() { WIN=$(resolve_win) || { echo "窗口丢了"; exit 1; }; scoped-target "$WIN" >/dev/null; }
shot() { scoped-shot "$WIN" "$1"; }

# 刚映射出来的窗口，第一次点击只让 Slate 把键盘交给控件；真正的控件聚焦要点第二次
# （2026-11-29 实测：单击一次 + 打字，文字落在视口/丢空，控制台没进日志）。所以：点两次、隔 1 秒。
focus_console() {
  agent-seat-probe agent-0 click 589 989 >/dev/null   # 底部控制台输入框（900x1274 千分数）
  sleep 1
  agent-seat-probe agent-0 click 589 989 >/dev/null
  sleep 1
}

# 控制台命令有时要重试：第一次没落地就再点一次输入框重发（最多 3 轮）。
run_cmd() {
  local cmd="$1" marker="$2" i
  for i in 1 2 3; do
    pin
    focus_console
    agent-seat-probe agent-0 text "$cmd" >/dev/null
    sleep 1
    agent-seat-probe agent-0 keys enter >/dev/null
    for _ in $(seq 1 10); do
      grep -q "$marker" "$OUT/ue-smoke.log" 2>/dev/null && return 0
      sleep 2
    done
    echo "第 $i 次投递 $cmd 未落地，重试"
  done
  return 1
}

pin
niri msg action focus-window --id "$WIN" >/dev/null 2>&1 || true
sleep 1
shot "$OUT/smoke-01-editor.png"

run_cmd 'stat fps' 'Cmd: stat fps' || { echo "控制台命令没进日志"; exit 1; }
shot "$OUT/smoke-02-fps.png"

pin
agent-seat-probe agent-0 click 587 59 >/dev/null     # Play
for _ in $(seq 1 30); do
  grep -q 'PIE总开始时间' "$OUT/ue-smoke.log" 2>/dev/null && break
  sleep 2
done
grep -q 'PIE总开始时间' "$OUT/ue-smoke.log" || { echo "PIE 没起来"; exit 1; }
shot "$OUT/smoke-03-pie.png"

agent-seat-probe agent-0 click 300 400 >/dev/null   # 视口中心 → 鼠标捕获
agent-seat-probe agent-0 keys w >/dev/null
sleep 1
shot "$OUT/smoke-04-pie-input.png"
agent-seat-probe agent-0 keys escape >/dev/null
pin
agent-seat-probe agent-0 click 608 50 >/dev/null    # 停止 PIE
sleep 2
shot "$OUT/smoke-05-stopped.png"
echo "PASS: 截图在 $OUT（window=$WIN pid=$PID）"