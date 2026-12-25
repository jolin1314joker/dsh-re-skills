# anti-debug.md — 反调试检测与绕过(壳无关)

> 从 anti-debug-re 技能并入本技能。独立于壳类型: 任何壳/无壳程序的反调试都走本文件。
> 细节知识库(检测手法逐条+代码): `wx-flow-1/references/frida-win/references/anti-debug-db/`(CheckPoint 分类: debug-flags/process-memory/timing/exceptions/object-handles/interactive/misc/assembly)。

## Stage 0 专项工具清单(反调试升级/验证/练习用; 基础工具见 SKILL.md)

> 规则同总纲: 直接报"用什么工具、打开什么"; 用户没有 → 会开口要装, 再给来源(Rule 5)。不做机器探测。

| 工具 | 打开什么 / 怎么用 |
|---|---|
| al-khaser | 打开 `al-khaser.exe` = 反向验证: 它检测什么, 说明这类手法在野(测试你的隐藏是否生效) |
| GH_AntiDebug_Bypass | 练习靶场(338★), 逐项练绕过 |
| TitanHide | 内核驱动, 命令行/TitanHideGUI 勾选后起调试器 |
| VMPHide (EbloDDG) | 驱动 + x64dbg 插件 + CLI 三件套 |
| ShowStopper | `showstopper.exe` 对目标进程跑检测枚举 |
| pte-dbg | `gui.exe`+`pte-dbg.sys`+`dbghelp.dll`+`symsrv.dll` 同目录管理员运行; 调试器/被调试进程 PID 填入 debugger/debuggee 栏 |
| XAntiDebug (strivexjun) | 检测库(演示), 展示 VMP 3.9 检测能力(含 CRC/反硬件断点) — 学习检测原理用 |

## ⚡ 检测类别 → 绕过路由表

| 检测类别(症状/手法) | 典型 API/特征 | 首选绕过 | 升级绕过 |
|---|---|---|---|
| **标志位** | `PEB.BeingDebugged`/`NtGlobalFlag`/Heap Flags、`IsDebuggerPresent`、`CheckRemoteDebuggerPresent` | ScyllaHide 全勾 | 手动清 PEB(Frida) |
| **系统查询** | `NtQueryInformationProcess`(DebugPort/DebugObjectHandle/DebugFlags) | ScyllaHide | TitanHide(内核拦) |
| **线程隐藏** | `NtSetInformationThread(ThreadHideFromDebugger)`、`NtClose(0xDEADC0DE)` | ScyllaHide 对应项 | VMPHide |
| **断点扫描** | 扫 `0xCC`; **内存 CRC 自检**(SE/SProtect: 改字节≈166s后死) | **硬件断点 + 绝不改壳字节** | dump 后静态分析 |
| **反硬件断点** | `GetThreadContext` 读 DR0-DR7 + VM 内构造异常检查 DRx | **弃用 HW 断点** → 内存访问断点 | HyperHide/VT 调试器 |
| **API 调用断点检测** | 对 `VirtualAlloc`/`GetVersion`/`NtQuerySystemInformation` 下断被察觉 | 硬件断点精准定位, 别泛滥下断 | 换观察点位(内存断点/边界hook) |
| **时间差** | `rdtsc`/`GetTickCount`/`QueryPerformanceCounter` 前后差值、Sleep 加速检测 | 硬件断点单步替代软单步; IDA patch 时钟调用 | hook 时钟 API 返回定值 |
| **异常陷阱** | `int 2d`/`int 3`/SEH/VEH 链检测(调试器吞异常=暴露) | ScyllaHide(KiUserExceptionDispatcher) | VEH 调试器 / 异常路由改写 |
| **反VM** | cpuid hypervisor bit、`NtQuerySystemInformation(SystemFirmwareTable)`、注册表/MAC/磁盘指纹 | VMware: VmwareHardenedLoader; QEMU: qemu-anti-detection; `.vmx` 加 `hypervisor.cpuid.v0="FALSE"` | 物理机分析(最省事) |
| **父进程/会话** | 检查父进程是否 explorer、`STARTUPINFO`、窗口标题含"调试" | ScyllaHide(StartupInfo) | 从 explorer 启动目标 |
| **自完整性** | ntoskrnl/代码段 CRC32(XAntiDebug 模式) | 只读不动内存 | 内核级隐藏(驱动层拦) |
| **调试器自身特征**(x64dbg/Frida 被点名) | EnumWindows 查窗口标题含 "x64dbg"、CreateToolhelp32Snapshot 查父/系统进程名、检测 `ScyllaHide*HookLibrary*.dll` 模块名、%APPDATA% 路径 | 见下方「x64dbg 伪装清单」 | 换 VEH/VT 调试器(特征不存在) |
| **反Frida** | 检测 gum-js-loop/gmain 线程名、27042 端口、内存签名 | Frida 改线程名/Gadget 模式 | Stalker 内联(见 frida-win stalker.md) |

## 分层工具矩阵(特权级递增 = 隐蔽性递增)

| 层 | 工具 | 原理 | 什么时候用 |
|---|---|---|---|
| **L1 usermode** | **ScyllaHide**(x64dbg/IDA/Olly 插件) | hook Nt* 系列隐藏调试痕迹 | 一切起点; VMP/SE/Themida 全适用 |
| **L2 kernel** | **TitanHide**(驱动) | 内核态拦截 NtQuery/NtSet | ScyllaHide 被识破; WinDbg 场景 |
| **L2 kernel** | **VMPHide**(驱动+插件) | PEB/DebugPort/NtClose/ThreadHide + anti-VM | VMP 3.9+ 组合拳 |
| **L2.5** | **HyperHide** | 虚拟化文件系统/对象隐藏 | 深度完整性校验 |
| **L2.7 PTE-hook** | **pte-dbg**(Qmeimei10086, 2026-09 活跃) | 内核 PTE hook 保护调试器: 隐藏调试状态+隐形内存断点, **实测 VMP 全版本创建+附加调试通过** | TitanHide 仍被检测时、不想上 VT 的首选; ⚠️ 反作弊面前裸奔(仅限壳, 非游戏), 驱动需自编(见 Stage 0), **内核强写 → 只在隔离 VM(关虚拟化CPU, 防 CR4.CET)** |
| **L3 hypervisor** | **UnrealDbg-VT-engine**(2026活) / **PowerVM**(2026-08) | Intel VT-x + EPT 违例实现调试, OS 层完全无痕 | 反作弊/强壳(DRx/CRC 全免疫) |
| **L3 alt** | **veh-debugger**(2026-07, DAP+MCP) | VEH 调试器 + AI agent 集成 | 异常陷阱类壳; 需要工具化对接时 |
| **绕行** | dump-then-static / black-box hook | 根本不调试 | 反调试太凶时(经常是性价比最高的) |

## x64dbg 自身伪装清单(调试器被点名时,按序做)

1. **改名**: 整个 x64dbg 目录别叫 x64dbg -- `release/x64/x64dbg.exe` 改成普通名(如 `tool/app.exe`); x64dbg.ini 里的窗口标题同步改。壳最常见的检测就是进程名+窗口标题字面匹配。
2. **改加载方式**: 用「附加(attach)」代替「启动(open)」-- 父进程检查直接失效; 或从 explorer/cmd 启动目标后 attach。
3. **插件 DLL 改名**: `ScyllaHideHookLibraryx64.dll` 等模块名被内存枚举检测 → 模块名通用化(需同步 hook 库注入名)。
4. **ScyllaHide 全勾**(含 NtQuerySystemInformation -- 过滤进程枚举结果) + x64dbg 选项「事件→TLS 回调断下」(壳在 TLS 先于 OEP 检测时用)。
5. 还被点名 → 换不带 x64dbg 特征的武器: **Cheat Engine 的 VEH 调试器**(不走 Debug API, 大量壳不识别) / **veh-debugger**(DAP+MCP) / **VT 调试器**(UnrealDbg-VT / PowerVM, OS 层无痕) / **Frida attach**(先改 gum-js-loop 线程名、27042 端口等特征)。
6. 全不行 → **不调了**: 运行中 dump(Scylla/pe-sieve) 后静态分析, 或黑盒 hook 边界 -- 反调试的终极答案经常是绕开调试器。

## pte-dbg × 本体系工作流(调试器保护开起来后, MCP 全链路照常)

**角色**: pte-dbg 不是调试器, 是 x64dbg 的护盾 -- 它让 VMP/SE 杀不掉 x64dbg, 而 x64dbg MCP(`mcp__x64dbg__*`)照常驱动下断/单步/trace/dump。配合即"它管能不能调, MCP 管怎么自动调"。

**开机顺序(创建调试)**:
1. 隔离 VM(关虚拟化CPU, 4-8核/≥4G) → 管理员运行 gui.exe
2. debugger 栏填 x64dbg 的 PID(pml4e 高位继承 → 之后从 x64dbg 启动的目标自动继承保护)
3. 正常走 wx-flow-1: scan 查壳 → 进 wx-flow-2 对应专项(`vmp.md`/`sprotect.md`) → x64dbg 定位 OEP → dump → IAT
4. 附加调试: 再把被调试进程 PID 填入 debuggee 栏

**各专项受益点**:
- `vmp.md` L2 脱壳: VMP 反调试不再杀 x64dbg → ESP定律/VirtualAlloc断点/.text执行断点 顺滑命中 → OEP → dump
- `vmp.md` L3 去虚化: MogVMP 要的 VMENTER 地址可用受保护 x64dbg 动态找; trace 日志(test1 模式)不再被时间差检测污染
- `sprotect.md`: 理论适配(SE 的 CRC 检测改字节, PTE hook 不改壳内存) -- **作者只实测 VMP, SE 场景先在废样本上验证再用**
- Pin/Frida 路线用不到它: Pin 是 DBI 不是调试器; Frida 有自己的特征对抗(见反Frida行)

**环境红线**: 内核强写驱动 + 蓝屏风险 → 永远隔离 VM; 宿主机/实体机不跑。

## 升级路线(Stop-loss: 每层最多 2 次尝试 → 联网搜专项)

```
ScyllaHide(全勾) ─2次失败→ +TitanHide/VMPHide(内核) ─2次失败→ HyperHide / VT调试器
         ↓                              ↓                       ↓
      (仍失败)                      (仍失败)                  (仍失败)
         └──────────────────────────────┴───────────────────────┘
                                        ↓
                          **联网搜索该壳的专项绕过 writeup/工具**
                          (见下节「搜索 SOP」, 外网用 ddgs, 国内论坛直连)
                                        ↓
                          无现成方案 OR 性价比不如绕路
                                        ↓
                          不调了: dump 后静态 OR 黑盒 hook 边界(Rule 27/30)
```

## 搜索 SOP(何时搜、搜什么、用什么)

### 触发条件(满足任一即搜)
1. **三层工具梯度全失败**(ScyllaHide → TitanHide/VMPHide → VT调试器 各 2 次尝试后仍被杀)
2. **未知壳**(DIE/Exeinfo 报 `Generic` 或 section 名/字符串特征查不到)
3. **未知反调试手法**(路由表 13 类都不匹配, 但确实检测到了)
4. **已知壳但版本太新/太旧**(工具版本不匹配, 如 UnSafengine64 只支持 SE 2.3-2.4, 碰到 3.0)

### 搜什么(关键词模板, 优先级递减)
按优先级顺序构造查询, 找到就停:

1. **精确特征**(最先试): `"<section名>" "<壳标志字符串>" anti-debug bypass` (verbatim 加引号, 如 `".vmp1" "VMProtect" anti-debug bypass 2025`)
2. **壳名+版本+手法**: `<壳名> <版本> anti-debug bypass ScyllaHide config` (如 `Themida 3.1.9.0 anti-debug ScyllaHide`)
3. **壳名+症状**: `<壳名> attached then crash`, `<壳名> NtSetInformationThread detection`, `<壳名> TLS callback anti-debug`
4. **工具兼容性**: `<工具名> <版本> crash <壳名>` (如 `UnSafengine64 Pin 3.31 crash Safengine`)
5. **宽泛兜底**: `<壳名> reverse engineering 2025`, `<壳名> unpacking tutorial`

### 用什么引擎(Rule 29 + Rule 2 路由)
| 内容类型 | 引擎 | 原因 |
|---|---|---|
| **海外资源**(GitHub/工具/英文 writeup) | **`ddgs`**(pip install ddgs, 走系统代理) | 多引擎聚合, 无 API key |
| **国内论坛**(看雪 bbs.kanxue.com / 吾爱 52pojie.cn) | **`curl.exe` 直连, NOT 代理** | 经过海外代理出口 TLS 会失败 |
| 看雪/吾爱资源 | ddgs 可能漏; curl 搜索页 `site:bbs.kanxue.com <关键词>` 再提取链接 | CN 论坛 ddgs 覆盖不全 |

**禁用**(Rule 29): 内置 `web_search`(非 ddgs), PS/curl 抓取 Google/Bing HTML(不稳定)。

### 搜到后怎么办
- Writeup/视频教程 → 提取工具名+配置+步骤, 按其实操
- 专项工具(如某壳专用 unpacker) → 告知用户 GitHub 链接+安装方法, 等用户装(Rule 5)
- 无现成方案 → 评估自研成本 vs dump-then-static / 黑盒 hook 成本, 选便宜的路(最小还原原则)

## 铁律(继承 wx-flow-1)
- **不改壳字节**(软断点/inline hook/byte-patch 在 CRC 壳(SE/SProtect/VMP3.9)必死)。
- 反调试检测到 ≠ 必须硬刚: dump 后静态 / 边界黑盒经常更便宜(最小还原原则)。
- 内核驱动类工具(TitanHide/VMPHide/VT调试器)只在隔离 VM 用。
- GUI 工具用户开(Rule 8); 工具缺失告知来源等用户(Rule 5), 不自动装。
- 主线程永不 freeze/sleep(防"未响应"假死, 见 wx-flow-1/references/crash-exit-handling.md)。

## 参考链接
- 检测手法百科: anti-debug.checkpoint.com (与本地 anti-debug-db/ 同源)
- 检测基准: github.com/ayoubfaouzi/al-khaser (7118★)
- 练习靶场: github.com/guidedhacking/GH_AntiDebug_Bypass_Practice_Tool
- 2025 研究: hackyboiz Anti-Debugging Part 2 (timing patch / exception manipulation)
