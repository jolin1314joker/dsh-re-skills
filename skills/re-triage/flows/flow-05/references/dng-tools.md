# DNGuard 工具清单 + 配置(按需读)

> 海外 GitHub 需代理。用户自行下载/安装,你只报名字+来源(Rule 5)。
> **每个工具用前 SEARCH FIRST 确认对 DNGuard HVM 4.9 的支持** —— DNG 版本迭代常破坏旧工具。

## §识别工具

| 工具 | 用途 | 来源 |
|---|---|---|
| Detect It Easy (DIE/diec) | 判壳种/.NET/段特征 | github.com/horsicq/Detect-It-Easy |
| Exeinfo PE | DIE 命不出名时补判 | exeinfo.byethost18.com |
| dnSpy / dnSpyEx | 打开 .NET 看方法体形态(判加密IL vs 虚化 vs 明文) | github.com/dnSpyEx/dnSpy |

## §JIT-hook dump 工具(§1A 核心)

| 工具 | 机理 | 对 DNG 备注 | 来源 |
|---|---|---|---|
| **wwh1004/JitUnpacker-Framework** | JIT hook + unpacker 框架 | 国内作者,历史覆盖 DNGuard;**首选,须确认 4.9** | github.com/wwh1004/JitUnpacker-Framework |
| mandiant/jitm | hook `compileMethod()`,运行时把加密 MSIL 换回明文,自动重建 | 通用反 JIT-hooking;对 DNG 反JIT-hook自检可能需调整 | github.com/mandiant/jitm |
| imperva/frida-jit-unpacker | Frida 注入 CLR,拦 compileMethod 取原始 IL | Frida 路线,灵活;需自己重建程序集 | github.com/imperva/frida-jit-unpacker |
| HFAsif/JitDumperEx | 离线 JIT dump + 重建,.NET FW 2.0-4.8(CLR2/CLR4) | 覆盖运行时广;兜底 | github.com/HFAsif/JitDumperEx |
| ExtremeDumper / MegaDumper | 内存 dump 已解密模块 | 最后兜底,拿到模块再手工修 PE/IAT | github 搜 |

**选择顺序**: 先试 JitUnpacker-Framework(专业框架)→ 不覆盖 4.9 则 jitm/frida-jit-unpacker(通用反JIT-hook)→ 仍不行用 JitDumperEx 离线 → 内存 dumper 兜底手工修。

**DNG 反 JIT-hook 的坑**: DNG 自己 hook 了 compileMethod 并自检指针/CRC。脱壳机的 hook 若被检出 → 进程崩或走假分支。对策:
- 用能"链在 DNG hook 之后/之前"的 unpacker(看工具 issue 里 DNG 专项讨论)。
- 或在 DNG 已解密、写回前的窗口下断抠明文(手工 x64dbg 路线)。
- 或物理机 + 关掉会触发反VM的环境。

## §反调试 / 反dump 抑制(§2)

**x64dbg + ScyllaHide**(attach/dump 前必开):
- ScyllaHide 勾选(基础全开):PEB masking、NtSetInformationThread、NtQueryInformationProcess、NtQuerySystemInformation、时序补偿(GetTickCount/QueryPerformanceCounter)、OutputDebugString、Hardware breakpoint 保护。
- .NET 托管层反调试(`Debugger.IsAttached`/`CheckRemoteDebuggerPresent`)→ dnSpy 里 patch,或 hook 返回。
- 反 dump:PE 头被抹 → Scylla/pe-sieve 重建头 + 修 IAT;section 校验 → dump 内存不改文件。
- CRC 完整性自检线程 → 定位后中和(参考 wx-flow-2/anti-debug.md 的 CRC 线程处置)。

**归因清单**(出异常先自查,再赖壳):
1. 是不是我的调试器/hook 触发了检测?→ 关掉重跑对照。
2. L0 裸跑(无调试器)基线什么行为?→ 裸跑即死 = 程序逻辑/死开关,不是反调试。
3. 裸跑OK 而裸调死 = 真活反调试 → 才值得全套抑制。

## §dump 后处理

1. **重建程序集**: JIT dump = 逐方法明文 IL → 工具重组 PE(自动);手工则补方法体 RVA + 修 metadata 表。
2. **修元数据**: DNG 毁名称堆(乱名) —— 能读逻辑即可,不追符号名还原。
3. **解字符串**: blob/字符串堆加密 → 找 DNG 字符串解密 stub,批量解(参考 ConfuserEx StringDecryptor 思路,DNG 需按其算法)。
4. **验证 ≥2 项**: 能被 dnSpy/ILSpy 打开 + 关键方法体可读 + (可选)重编能加载。
5. **re-triage**: 明文程序集 → dnSpy 读 → §3 定位授权门。
