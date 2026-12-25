# wx-flow-07 · 案例夹（SP 网络验证 · VMP+Safengine 双壳）

> **档位**：A 收工 0 个 / **B 半成品 3 个**，且三份是**同一目标重复建档**。见 `wip-ledger.md` **B01 SP**（主线，已有 103 MB dump）、**B02 35-38_.sp**、**B03 Tongzhan_sp**——先比 SHA256 合并，再谈推进。


> 触发条件：**A02 硬指纹** —— `SProtect`/`SVMProtect` / `.svmp1`–`.svmp5` / VMP+SE 双壳 / 登录跳转表 + 心跳踢人 / `int29`。

## ⚠ 一条硬禁令（这不是建议，是风控现实）

> **禁止用 x64dbg 附加目标主程序。**
> SP 系客户端会拉黑登录入口（封机 / 封卡），代价是真实的。允许对**副本**做只读内存扫描。
> 外部 patch 走 PowerShell / C# Win32：`WriteProcessMemory` + `VirtualProtectEx` + `FlushInstructionCache`
> 模板：`references\sp-patch-template.ps1`（28 KB，已含完整 API 序列）。

## 命中本槽位的案例

| 标识 | 事实 | 状态 |
|---|---|---|
| `逆向\其他\SP` | `35-38统战.sp.exe`，SHA256 `883259A9C5415DF9…`；**易语言 + SVMProtect（`.svmp1-5`）**；网络验证走加密私有协议 `121.11.204.21:8815` + `hackerinvasion.f3322.net` | 进行中（卡密登录链待触发） |
| `逆向\Windows\35-38_.sp` | 同一目标的散件入口（`35-38统战.sp.exe`，同 SHA256） | 进行中（只有工作日志，无分析） |
| `逆向\Windows\Tongzhan_sp` | 统战系同族，2026-11-04 建档 | 待分析 |

**三份账要合并**：`SP`、`35-38_.sp`、`Tongzhan_sp` 是同一个目标的三次建档。锚点统一放在 `逆向\其他\SP\.claude\CLAUDE.md`。

## 已有可复用资产

| 资产 | 位置 | 说明 |
|---|---|---|
| pesieve 内存 dump | `逆向\其他\SP\02_反编译产物\pesieve_dump_20261020\` | 进程内存 realigned dump，**103 MB**，可直接静态分析不用再跑动态 |
| 采集脚本组 | `逆向\其他\SP\03_分析记录\scripts\` | `pe_report.py` / `strings_dump.py` / `strings_rva.py` / `tcp_streams.py` / `dump_rsrc_text.py` / `launch_and_snap.ps1` / `cap_window.ps1` / `enum_windows.ps1` / `capture_attrib.ps1` |
| 抓包 | `03_分析记录\_tmp\dynamic\cap_*.pcapng` | 已有动态流量留底 |
| patch 模板 | `references\sp-patch-template.ps1` | 外部 WPM 打补丁 |

## 双路线（进槽位第一问：有没有真卡）

```
① 有卡 → 持卡动态
   ├ 卡正常登录（不用调试器附加）
   ├ 外部内存读写 loader 挂上去，采关键入口节点：登录跳转表 / 心跳判决 / 踢人链
   ├ 定位到节点后，外部 patch 或协议侧处理
   └ 全程不触发风控（不附加、不改主程序磁盘文件、在跑的是副本）

② 无卡 → 硬路线
   ├ 剥双壳（VMP + SE 顺序剥离，顺序错会连锁失败）
   ├ 去虚拟化（→ wx-flow-02 的 unicorn-devirt / Triton）
   └ 静态找关键入口节点
```

## 坑

- **心跳踢人比登录校验更难缠**。登录过了不等于能一直用，踢人链会周期性重新验证。定位顺序：先抓踢人周期，再定判决点。
- **`int29` 是反调试的一环**，x64dbg 下会被触发 → 又回到"不许附加"这条。
- **双壳剥离顺序**：先剥外层（一般是 SE 的特征段），再处理 VMP。顺序反了会把 VMP 段的完整性校验全激活。
- **风控是状态机**。一次附加导致的拉黑可能不是永久的，但会污染后续所有测试结论 —— 所以禁止试错式附加。
