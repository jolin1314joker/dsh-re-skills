---
name: wx-flow-2
description: 【兜底技能 — 禁止主动调用, 只能由 wx-flow-1 交接】带壳软件的授权位置脱壳+还原明文总技能 (VMP/Safengine 等全壳型; 目标 = 定位授权校验位置→壳对抗→还原明文算法→完成"卡密有效"级闭环)。核心手段 = wx-unicorn 模拟器 (VMP 3.9.x 壳 init 模拟零交接跑通, 实战通关) + x64dbg/IDA MCP 驱动调试 + 授权位置锁步采集 + Triton 去虚化。唯一交付 = "授权进门处"脱成明文产物(≥2/4验证+provenance); 黑盒hook只作侦察; 进场即建/复用 <目标目录>/.claude/CLAUDE.md 账本。专项: VMProtect(vmp.md + unicorn-devirt.md 模拟去虚化/机关破解手册/学习表/受控TSC/零交接原则)、Safengine系(sprotect.md)、反调试(anti-debug.md 13类)、内核驱动(wx-dbg.md, MCP mcp__wx-dbg__*)。触发词: 脱壳/unpack/去壳/壳/OEP/dump/IAT/VMProtect/VMP/Safengine/SE/反调试/检测到调试器/时间差检测/反VM/去虚拟化/devirtualize/授权位置/卡密/模拟器/unicorn/一步到位/一把梭哈。**双重角色: ①wx-flow-1 交接的默认壳技能(其余任何壳) ②wx-flow-3~7 专项碰壁的自动回退兜底 — 回退时必须先读目标锚点 .claude/CLAUDE.md + attempts.md 接力, 不从头重做**。
---

# wx-flow-2 — 脱壳与壳对抗总技能 (兜底)

> **⚠️ 调用契约 (硬性, 完全禁止自主调用)**: 本技能是**兜底技能, 完全禁止自主调用**。激活路径只有两条:
> 1. **wx-flow-1 交接进入** — 用户直接要求脱壳/壳对抗时, 不直接开工, 指引先走 wx-flow-1 分诊。
> 2. **专项技能碰壁自动回退** — wx-flow-3~7 处理失败/碰壁/STOP-LOSS 触发时自动激活; **回退进场第一动作 = 读目标锚点 `<目标目录>/.claude/CLAUDE.md` + attempts.md**(前序技能已试手段/卡点/证伪记录全在里面), 基于锚点接力续作, 禁止从头重做、禁止重复已证伪的手段。
> 用户绕过 wx-flow-1 直接点名本技能 → 说明契约, 停下等交接。

> 语言: 中文。授权逆向专用(自有程序/授权样本/CTF/安全研究)。
> **唯一目标: 把"卡在授权进门处"的那层壳脱成明文产物。不管功能逻辑 -- 功能分析回主线; 黑盒绕行不作交付(只许当侦察手段)。**
> **还原范围裁剪 (总原则): 脱壳和还原虚拟化都只冲"重要位置" = 软件授权位置 (verify/许可校验/卡密判定/到期检查)。授权位置必须真还原; 授权之外的代码黑盒跑通即可 — 全量脱壳/全程序去虚拟化 = 跑偏, 立即收束。**
> 全部规则继承 `wx-flow-1`: GUI 工具用户开(Rule 8) / 目标用户驱动(Rule 9) / 工具缺失给来源等用户装、不自动探测(Rule 5) / 搜壳走 ddgs(Rule 29) / 未脱壳禁用 IDA(Rule 30) / 每次动作记 attempts.md(Rule 7)。
> 深细节库: `wx-flow-1/references/hard-target-playbook.md`(Sec.0 SOP / Sec.1 分层 / Sec.2 反检测)。

## 交接契约(与主技能 wx-flow-1 的分工)

- **主 → 本技能(何时进来)**: 主技能 scan.ps1/DIE/Exeinfo 命名了**任何**壳, 或反调试行为确认触发(附加即死/自毁退出/CRC杀/时间差/反VM), 或用户诉求就是"脱壳/去壳" → 调用本技能。**移交时指明目标壳层: scan [P] 里带壳的授权/SDK 模块优先, 主 exe 壳层次之** -- 本技能只对"授权进门处的壳"负责。主技能只保留: 壳识别定性、auth 边界定位、Rule 30。
- **本技能 → 主(何时回去)**: 授权壳层脱壳验证 ≥2/4 通过(见下文成功标准) + 对明文产物 re-triage 定型 → 带着产物 provenance 回主技能。**黑盒 hook 边界只许当侦察**(确认自解密完成/拿断点时机/找 VMENTER), **不许当交付** -- L3 虚拟化的"真脱" = **还原授权位置的真语义**(去虚化器/手动 handler 还原/专项工具/自写修复脚本, 范围裁剪原则见 vmp.md L3: 只还原 verify/许可校验等重要位置, 授权之外的 VM 保持黑盒 = 合格交付)。全部手段穷尽仍脱不动 → 如实报告"卡在第几层/什么机制/已试工具清单"(这是有效结论); 拿绕行冒充脱壳交付 = fake 结果, 禁止。
- **本技能不管**: 功能逻辑分析/auth 绕过打法定案/hardening(主技能的活); hook-vs-capture 打法选择(Rule 28, 主技能的活)。

## 锚点账本: `<目标目录>/.claude/CLAUDE.md` (进场第一动作, 有路径就建)

- **复用优先**: 从主技能进来的锚点已存在(wx-flow-1 FIRST ACTION 建过) → 直接追加「脱壳」小节, 并把本技能绝对路径填进锚点「wx-flow-2 skill 绝对路径」栏(压缩恢复后主技能可按此交回), 不覆盖已有内容。
- **直接进本技能且无锚点** → 从 `wx-flow-1/templates/target-claude-md-template.md` 复制骨架, 填目标路径 + 本技能绝对路径 + "重激活 wx-flow-2"指令。
- **必记三类**: ① 踩的坑(现象 + 错误做法 + 代价) ② 新发现(工具参数/断点时机/版本差异/section·字符串特征/IAT 修复脚本效果) ③ 壳层地图(哪层壳/哪个模块/当前进度/下一步)。
- **证伪必改写**: 发现账本里已有结论是错的 → **同回合**改写该条: 原结论标 `[X 已证伪 <证据/日期>]`, 紧跟修正结论 `[OK ...]`。不删旧条目(留教训), 也不许两个矛盾结论并排都像真的。
- **写回时机(机械触发, 回复用户前自检)**: 得出/证伪任一结论、换了脱壳层或工具、dump 落地、反调试对策升级、发现新特征 → 立即写锚点 + attempts.md, 再回复。

## Stage 0 核心工具清单(进流程先报给用户, 不检测)

> 规则: 第一次进入本技能, 直接把下表报给用户 -- "用什么工具, 打开什么文件"。用户有 → 按路径打开; 用户没有 → 会开口要装, 到时再给来源(Rule 5)。专项工具在各专项文件里(VMP 去虚化→vmp.md / UnSafengine64→sprotect.md / 反调试升级梯→anti-debug.md)。工具之间怎么配合、谁开谁驱动 → 下节「MCP 协作」。

| 工具 | 打开什么 / 怎么用 |
|---|---|
| DIE (diec) | 命令行 `diec.exe 目标.exe`(wx-flow-1 自带 tools/die/) |
| Exeinfo PE | 打开 `Exeinfo.exe` 二线查壳(DIE 报 `(Heur)Generic` 时必跑, Generic ≠ 无壳) |
| x64dbg | `<安装目录>/release/x64/x64dbg.exe`(32位目标用 x32dbg; OEP 定位/动态调试) |
| ScyllaHide | 拷三件套进 x64dbg plugins, 调试器菜单勾隐藏项(高隐蔽模式) |
| Scylla / pe-sieve | 打开 `Scylla_x64.exe`: dump + IAT 重建 |
| upx | 命令行 `upx -d`(仅 L1 UPX 壳) |
| evbunpack | L1.5 VB/Enigma 容器提取 |
| innoextract / 7z | 安装包脱壳(`innoextract` / `7z x`)→对内部真程序重新定型 |
| IDA | 打开 `ida.exe`(**只分析脱壳后的明文**, Rule 30) |
| Frida | 命令行 `frida -p <pid>`, 黑盒 hook / 反调试对抗, 不用开 GUI |
| **wx-dbg 内核系统** | 用户态手段被识别时的内核层升级: 驱动+谎言+守护+keep-alive。**开战前置流程/标准流程/铁律/取证 → `wx-dbg.md` 专项**。MCP 工具 `mcp__wx-dbg__*` (xstatus/xload/xadd/xdbg/xkeep/xobs...) 已注册时直接用; 未注册 = 走 bp_console.exe 管道模式(`printf "cmd\nq\n" \| bp_console.exe`), 逻辑同 |
| **wx-unicorn 模拟器插件 (v2.36+)** | VMP 3.8/3.9.x 壳 init 模拟执行 + 检测全伪造 (零交接)。源码 `壳\wx-unicorn\`, 部署 `x64\release\x64\plugins\wx-unicorn.dp64`。命令经 x64dbg MCP `script_execute`: `systrace <rip>`(带校验起模拟)/`autoarm <rip>`(EP接管)/`steptrace <n>`(真跑RIP采集, count=hex)/`tracebuf`/`xstatus`。**机关破解手册/零交接原则/标准流程 → `unicorn-devirt.md` 专项 (VMP 3.9.x 实战通关沉淀)** |

## MCP 协作: 人开工具, 我驱动(本体系核心分工)

> GUI 程序本体(x64dbg/Scylla/IDA/目标)一律**用户开**(Rule 8); 开好之后**调试驱动走 MCP、由我执行** -- 人只做"开工具/按一次按钮/确认弹窗", 不做重复性操作。
> **进场先查 MCP(Rule 1)**: 会话工具列表找 `mcp__x64dbg__*` / `mcp__ida__*` -- 没有 = 停, 告知用户启用 x64dbg MCP 插件(不自动装, Rule 5), 等就绪再继续。

**人机分工**:

| 环节 | 谁做 | 怎么做 |
|---|---|---|
| 开 x64dbg + 载入/附加目标 | **用户** | 给绝对路径; 附加(attach)模式优先(伪装见 anti-debug.md); 开好说一声 |
| 我确认链路 | **我** | Rule 1: 确认 `mcp__x64dbg__*` 活了(读一次寄存器/状态验证), 再开始驱动 |
| ScyllaHide 勾选 / pte-dbg·TitanHide 驱动 | 用户(一次性) | 插件菜单勾隐藏项(高隐蔽); 反调试升级梯见 anti-debug.md |
| 下断/续跑/单步/读寄存器/读写内存/反汇编/导出内存 | **我(x64dbg MCP)** | 优先用 MCP 原生工具; 不确定有哪些 → 先列工具再动手; 万能兜底 = `execute_command` 走 x64dbg 命令行 |
| Scylla 的 IAT 修复按钮(无 MCP) | 用户按我指挥 | 我给精确步骤: IAT Autosearch → Get Imports → Fix Dump, 并核对产物; 或改走 pe-sieve(我直接跑 CLI) |
| 识别/验证 CLI(diec/Exeinfo 参数/strings/capa/upx/pe-sieve) | **我(直接 Bash/PS)** | 无 GUI, 直接跑 |
| dump 后静态分析 | **我(IDA MCP)** | IDA 只开明文 dump(Rule 30); 核对 OEP 代码/导入表/跑通性 |

**GSOP ↔ x64dbg MCP 映射**(命令经 `execute_command` 通用可用):

| GSOP 步 | MCP 操作 |
|---|---|
| ④ OEP-ESP 定律 | attach 停在壳入口第一条 push 后 → `bphws esp, r` → `run` → 命中读 RIP/寄存器(近 OEP) → `bphwc` 清 |
| ④ OEP-VirtualAlloc | `bp VirtualAlloc` → `run` → 命中读 [rsp] 拿 caller 回溯 .text → 改对 .text 下硬件断点 |
| ④ OEP-.text 执行断 | 对原代码段下内存执行断点(`bpm <addr>, 0, x`) → `run` 命中即近 OEP |
| ⑤ dump | `savedata <路径>,<addr>,<size>` 逐段导出映像; 头部/区段表按「反 dump 对抗」小节修 |
| ⑤ IAT | Scylla(用户点)或 pe-sieve(我跑) |
| 反调试挡路 | anti-debug.md 梯子; pte-dbg 起来后 x64dbg MCP 照常驱动(它管能不能调, MCP 管怎么自动调) |

**x64dbg 命令速查**: `bp/bphws/bphwc/bpm/bpmc` 断点 · `run`/`g` 续跑 · `sti`/`sto` 单步 · `disasm <addr>` 反汇编 · `savedata <file>,<addr>,<size>` 导出 · 寄存器/内存用 MCP 原生读写。**CRC 壳(SE/VMP3.9)禁用软断点 `bp`, 只用 `bphws` 硬件/`bpm` 内存断点**; 每次断中先读寄存器再下结论, 结论写锚点账本。

## ⚡ 脱壳总流程(GSOP, 一步不跳)

```
① 查壳识别(DIE→Exeinfo→特征搜索, ≥2证据交叉, 带置信度)
② 搜壳专项(壳名+版本, ddgs海外/看雪吾爱直连 -- Rule 3/29, 通用做法: 先搜后动手)
③ 分层定路线(L1压缩→upx -d / L1.5容器→evbunpack / L2加密→ScyllaHide+dump / L3虚拟化→专用去虚化或黑盒)
④ 定位 OEP(ESP定律 / VirtualAlloc硬件断点 / .text内存执行断点)
⑤ dump + 修复(Scylla dump → IAT修复 → DLL还要修重定位)
⑥ 验证 ≥2/4 清单(见下) + 重新定型(re-triage) → 交接回主线
```

## 壳识别置信度(判定必须带标签)

| 标签 | 标准 | 例子 |
|---|---|---|
| `confirmed` | 工具直接输出+多特征交叉 | DIE+Exeinfo 同报某壳; section名+签名串双命中 |
| `high` | 多条间接证据一致 | 高熵+导入表只剩 LoadLibrary/GetProcAddress+反调试行为 |
| `medium` | 单类证据吻合 | 仅随机 section 名像某壳 |
| `low/contextual` | 仅文件名暗示 | **禁止据此下结论**(踩过 sprotect.sys→误判Virbox 的坑) |

## 常见壳快速识别(≥2 证据交叉才算确认, 专项详表在各文件)

| 壳 | 特征 | 专项文件 |
|---|---|---|
| VMProtect | `.vmp0/.vmp1/.vmp2` section; `vmp/VMProtect` 字符串; 熵>7.5; VM 入口 pushad 重序言+大间接跳 handler 表; 同 opcode 每 build 不同 handler(Mutation) | `vmp.md` |
| Safengine/SProtect/Shielden (SE) | `.sedata`/`.se` section; **IAT 几乎为空**; `SPBegin/SPEnd`; 同目录 `sprotect.sys`; anti断点(扫0xCC+CRC自检) | `sprotect.md` |
| Themida/WinLicense | section 名随机高熵; 反调试密集; Tampering 检测 | 本文件 L2 路线 |
| Enigma Protector | `Enigma protector` 字符串/section; **注意区分 Enigma Virtual Box(容器, L1.5)** | 本文件 L1.5/L2 |
| UPX/ASPack/MPRESS | DIE 直接报名 | 本文件 L1 `upx -d` |
| 识别不出 | DIE 报 `(Heur)Generic` ≠ 无壳 → Exeinfo PE 二线 → section名/签名串 verbatim 搜索(≥2特征交叉) | 搜壳专项(②) |

## 分层路线速查

| 层 | 典型壳 | 路线 |
|---|---|---|
| **L1 压缩** | UPX/ASPack/MPRESS | `upx -d` 或 find-oep→dump, 脱完当无壳继续 |
| **L1.5 容器** | Enigma VBox/安装包 | `evbunpack`/`innoextract`/`7z x` 提取→重定型 |
| **L2 加密/反调试** | Themida/Enigma/ASProtect/Steam DRM | 版本匹配的专用脱壳机; 否则 ScyllaHide 压反调试→跑到自解密→断外部API→dump |
| **L3 虚拟化** | VMProtect-VM/Themida-VM/Code Virtualizer | **现有去虚化器(NoVmp/Triton/MogVMP)全部仅 VMP** -- Themida-VM/CV/私有 VM 无现成工具, 只能搜专项 + 手动 handler 还原; VMP 专项→`vmp.md`; 黑盒 hook 边界只作侦察, 真脱才算交付(见交接契约) |

## OEP 定位三板斧(优先级)

1. **ESP 定律**: 壳入口 push 后对 ESP 硬件访问断点, 首次命中近 OEP
2. **VirtualAlloc 硬件写断点**: 壳解压必分配内存, 断下回溯 .text
3. **.text 内存执行断点**: 壳跳回原代码区时命中

OEP 确认: 附近有 `push ebp; mov ebp,esp` 或 CRT 初始化, IDA 自动分析非壳 stub。

## 反 dump 对抗(dump 出来修不好时, 先查这里再重脱)

| 症状 | 机制 | 处置 |
|---|---|---|
| dump 后 IDA 全灰/秒崩 | 壳抹了内存 PE 头 | 从磁盘原文件头 + 内存实测 SizeOfImage 重建: pe-sieve /datadir 自动恢复, 或 Scylla 手动贴回头部; 或直接 `wx-flow-1/references/ida-re/scripts/dump_region.py` dump 解密后区域 |
| dump 比内存映像小/导入错位 | fake SizeOfImage / 区段 VA 混淆 | 以 `VirtualQuery` 实测的区段表为准重建, 别信头部声明 |
| OEP 处是残缺跳转/半条指令 | 偷 OEP 字节(stolen bytes: 壳把原序言挪进壳体执行) | 在壳体内存里找回原 `push ebp; mov ebp,esp`... 手动补回; 找不回 → 按该入口实际行为重建并对照 CRT 初始化验证, 禁止盲贴标准序言 |
| 修完能跑但启动早期行为不对 | TLS 回调被壳劫持/插桩 | dump 前核对 TLS 目录, 手动还原原回调表 |
| 通用前置 | -- | dump 前先 `VirtualQuery` 全量核对区段表 + 与磁盘原 PE 对齐方式(diff VA/文件偏移); 修完先过 ≥2/4 再谈成功 |

## 脱壳成功标准(≥2/4 才算 [OK], "dump出来了"不算)

1. **strings 增量**(语义相关: 版本/URL/错误文案)
2. **imports 变真实**(从 LoadLibrary/GetProcAddress 两三根毛 → 分组具体 API)
3. **capa/特征命中上升**
4. **修复后能跑**(运行验证 > 静态推断, Rule 4)

## 脱壳之后做什么(下游产线)

> 拿到 `_unpacked` / `_oep` 产物后, 静态侧按 **`references/ghidra-pipeline.md`** 走四件套 + 三件套。
> 三条硬判据:
> 1. **`decompiled.c` 体积 ≈ 目标体积的 1.0–1.2 倍**。31 MB 的 dll 只出 2 MB `.c` = 反编译中途失败,
>    **先修再定位授权**, 否则会得出"某函数没被调用"的假结论。
> 2. **中文伪 C 是必要开销**。反编译原文混着 VM handler 和花指令, 直接读会误判; 真实样本里
>    主程序伪 C 重写有 7.8 MB, 说明这一层不是"贴几段代码"。
> 3. **命名即状态**: 只用 `_unpacked` / `_oep` / `_imports` / `_fixed` / `_clean` / `-<6位内容哈希>`,
>    禁止 `_new` / `_2` / `_最终版`。

## 产物 provenance(每次 dump 必记)

```
原始样本: sha256 ____ (<路径>)
产物:     sha256 ____ (<dump路径>)
产生方式: <工具+断点+时机, 一句话>
复现要点: <断哪个API/ScyllaHide哪些勾选>
验证:     上面4条命中了哪几条
```

## 内部路由(检测到什么 → 读哪个文件; 不再外转任何技能)

| 检测到 | 读 |
|---|---|
| VMProtect(任何版本/虚拟化) | `vmp.md`(30秒决策树: L2脱壳 / L3去虚化 Triton-MogVMP-NoVmp / VMP反调试 / 练习样本) |
| **VMP 3.8/3.9.x 模拟执行 / 模拟器机关 / 壳init模拟跑通 / 授权位置锁步采集 / wx-unicorn 插件** | `unicorn-devirt.md`(v2.36 插件命令全集 + 零交接原则 + 机关破解手册 + 采样对比法 + zenith 预案; 0914 test1 VMP3.9.4 实战通关沉淀) |
| Safengine/SProtect/Shielden | `sprotect.md`(anti断点对抗 + UnSafengine64 + IAT暴力修复 + SE-vs-VMP识别表) |
| 反调试挡路(任何壳/无壳目标) | `anti-debug.md`(13类检测→绕过路由 + L1→L3工具梯 + x64dbg伪装清单 + pte-dbg + 搜索SOP); 需要 wanxu MCP 插件/EfiGuard 底座而未装 → 交接 `wx-flow-9` 安装; **内核级反反调试 (wx-dbg.sys) 只有本技能有** — wx-flow-9 已移除其内核驱动 (WanxuHide.sys 实证装不上 1168, 2026-10-27) |
| 其余所有壳(Themida/Enigma/ASProtect/未知壳/L1压缩) | 本文件 GSOP 总纲; 深细节查 `wx-flow-1/references/hard-target-playbook.md` Sec.0-2 |
