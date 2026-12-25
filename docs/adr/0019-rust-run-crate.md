# ADR-0019 · 空白模式只留一枚 `run_rust`，程序常驻在 `~/.dsh/rust_run`

- 日期：2026-12-12
- 状态：已废止（2026-12-25，彻底移除 dsh-tool-rust-ptc 与 rust_run 体系）
- 废止说明：随 2026-12-25 架构收敛与零引用孤儿清理（见 [ADR-0021](0021-unified-task-manager-v3-prefix-cache-and-skill-evo.md)），`dsh-extensions/plugins/dsh-tool-rust-ptc` 与 `~/.dsh/rust_run` 体系已彻底移除；下文仅作历史决策归档。
- 相关（历史）：`dsh-extensions/plugins/dsh-tool-rust-ptc`、`~/.dsh/profiles/web/cordis.patch.toml` 的 `preset-blank`

## 要回答的问题

空白模式（预设 `blank`）需要一个工具，让模型在**一轮里**完成：编辑/新建/读取/列举文件、以及编译运行自己的 Rust 程序，出错就把错误原文返回。
上一版每次调用都把整段源码覆盖写进 `<工作区>/.dsh/rsptc/src/main.rs` 再编译运行：单文件、无状态、不能增量改、不能一次做多件事。

## 决定

| 项 | 决定 | 理由 |
|---|---|---|
| 程序驻留 | 全局唯一、常驻 cargo crate，固定 `~/.dsh/rust_run/`，跨轮次/跨会话共用 | 用户要求「进入模式就在 .dsh 下建 rust_run 程序」；一份程序才是可累积的工作台 |
| 工具面 | 仍是一枚 `run_rust`，参数 `ops: [...]`，顺序执行、**失败即停** | 预设只挂一个工具，模型不必在多个工具间选择；批量语义明确 |
| op 面 | `read` / `write` / `edit` / `list` / `run` 五种，够用且封闭 | 少一种就多一次往返，多一种就多一条没人用的路径 |
| 相对路径基准（文件 op） | `~/.dsh/rust_run/` | 用户的原话是「这个 rust 程序下的所有文件和目录」 |
| `run` 的工作目录 | 会话工作区 | 程序里写 `src/foo.rs` 要命中项目，而不是 crate 自己 |
| 沙箱 | 不设。程序里 `std::fs` / `std::process` 可以碰整机 | 用户明确选「整机可碰」；PTC 的价值就是一次运行做完整批活 |
| 出错 | 编译错、panic、非零退出、超时、op 参数不合法都以**工具结果文本**返回（带 `exit=` 与 rustc 诊断），不抛异常 | 抛异常打断整轮，与「出错就报错接着干」相反 |
| 护栏 | build 240s / run 600s / 单次输出 64 KiB 截断 | 共享 crate 会被并发 `cargo` 锁等待吃掉时间，build 预算从 180s 抬到 240s |
| 构建产物 | `~/.cache/rust_run/target` | `~/.dsh` 是 dsh-home git 仓库，target 会污染它 |
| 创建时机 | 预设挂载时幂等补缺：`Cargo.toml`、`src/main.rs` 不存在才写（`fn main() {}`），存在则一个字节都不动 | 用户要求「进模式就建」；只补缺保证模型改过的程序不会被重启重置 |
| 多文件与依赖 | 放开。`write` 可写 crate 下任意路径，`Cargo.toml` 由模型自己改 | 单文件写不下稍微像样的程序 |

## 备选与取舍

- **每工作区一份 crate**：隔离干净，但程序与经验被切碎，换目录就得重写；且用户要的是 `.dsh` 下那一个。
- **每次调用临时 crate**：无状态、无并发问题，但每次冷编译，且上一轮写的程序消失。
- **拆成 read/write/run 多枚工具**：回到多工具面，与空白模式「只留一枚」的设计冲突。

## 后果与风险

- 共享 crate 意味着两个空白会话同时改同一个 `src/main.rs` 时**后写覆盖前写**。不额外造并发控制（用户 2026-12-12 接受）。
- 并发 `run` 靠 cargo 对 target 目录自己的锁排队，不会写坏，但等待可能吃掉 build 超时。
- `~/.dsh/.gitignore` 必须加 `rust_run/`，否则 dsh-home 仓库会被构建中间文件污染。

## 2026-12-12 追加：大输出投影与提示词收敛

- **`run` 的输出投影**：完整输出落 `rust_run/out/run.log`，工具结果只给前 40 行 + 后 60 行 + 总行数；`read` 加 `from`/`to` 行段取回被省略的中间。理由：宿主 `tool-result-pruner` 只在压缩触发时才裁剪，平日大输出原价进上下文。
- **提示词一句、schema 两句**：系统提示加「把整件事排进一次调用的 ops 里，不要挤牙膏」；参数面提示「写 Rust 时每个双引号都要转义」与「一次 edit 别塞一大段，整段重写改用 write」。目标都是降单次载荷与轮次。
- **不做的**：`out/run.log` 只保留最后一次运行，共享 crate 两会话并行会互相覆盖（同「后果与风险」首条）。
