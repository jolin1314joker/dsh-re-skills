# DNGuard 机理 + 联网出处 + 版本笔记

> 采集自 2025 联网搜索(ddgs/web)。GitHub 链接需代理访问。

## §机理详解

**DNGuard HVM 是什么**: .NET 代码保护产品,官网 dnguard.net。提供反逆向、方法体加密、元数据混淆、native VM(HVM/HVM II)虚拟化、反调试/反dump/反篡改。

**核心保护技术分层**:
- **方法体加密 + JIT hook 解密**: 方法 IL 加密存放,运行时 hook CLR `ICorJitCompiler::compileMethod`,JIT 编译前把加密 IL 换成明文。—— 这是所有等级的基础。
- **HVM(High-performance Virtual Machine)**: 把方法转成自带 VM 执行。
- **HVM II**: 更强的原生 VM,方法 → native VM 字节码,**IL 不复存在**。
- **元数据混淆**: 名称堆销毁、自动重命名、字符串/资源/blob heap 加密、proxy method、动态控制流混淆。
- **运行时防护**: 反调试、反dump(内存 catch methodbody 阻断、in-memory dump 阻断)、反JIT-hook、反篡改 CRC。

**脱壳核心思路(公论)**:
> 拦截底层 JIT 请求然后中断。此时程序集已完全解密,直接 PE dump。
> —— .Net加密保护工具分析介绍 (cnblogs.com/lhws/p/3533431.html)

> 通过反射/JIT 拦截 dump 一个程序集中所有类型和方法的 IL 源代码。
> —— 某壳对.Net程序加密的原理及解密探讨 (cnblogs.com/rick/p/517603.html)

**JIT hooking 定义(mandiant/jitm)**:
> JIT Hooking = sample hooks compileMethod(). With the hook in place, the sample can replace the MSIL with a decrypted/deobfuscated version at run time. JITM 自动化绕过这层。

**为何 HVM II 无自动脱壳机**: 方法被转为非标准架构的 native VM 字节码,等同 VMProtect 保护 native 代码 —— 需逐 handler 还原 VM 语义,无通用自动器。tuts4you 的 "DNGuard HVM Enterprise" UnPackMe 靶子长期无自动解 = 佐证。

## §联网出处(全部走 markdown 链接)

**技法/原理**:
- [.Net加密保护工具分析介绍 — JIT拦截脱壳](https://www.cnblogs.com/lhws/p/3533431.html)
- [某壳对.Net程序加密的原理及解密探讨(实例)](https://www.cnblogs.com/rick/p/517603.html)
- [.Net 代码安全保护产品 DNGuard HVM 使用](https://www.cnblogs.com/sczw-maqing/p/3343697.html)
- [DNGuard 官网](https://dnguard.net/)
- [.NET Internals and Code Injection (ntcore)](https://www.ntcore.com/files/netint_injection.htm)

**工具**:
- [wwh1004/JitUnpacker-Framework — JIT hook + unpacker 框架](https://github.com/wwh1004/JitUnpacker-Framework)
- [mandiant/jitm — 自动绕过 JIT Hooking](https://github.com/mandiant/jitm)
- [imperva/frida-jit-unpacker — Frida 注入 CLR 拦 compileMethod](https://github.com/imperva/frida-jit-unpacker)
- [HFAsif/JitDumperEx — 离线 JIT dump(FW 2.0-4.8)](https://github.com/HFAsif/JitDumperEx)
- [NotPrab/.NET-Deobfuscator — 开源脱壳机索引](https://github.com/NotPrab/.NET-Deobfuscator)
- [Patrick979/.NET-Deobfuscator — 含 eazdevirt 等去虚化器](https://github.com/Patrick979/.NET-Deobfuscator)
- [dnSpyEx — .NET 反编译/调试/patch](https://github.com/dnSpyEx/dnSpy)

**靶子/样本(练手 + 对照)**:
- [tuts4you UnPackMe (.NET) 版块 — DNGuard HVM Enterprise 靶子](https://forum.tuts4you.com/forum/155-unpackme-net/)
- [DNGuard HVM v4.94 样本](https://forum.tuts4you.com/files/file/2528-dnguard-hvm-v494/)
- [DNGuard HVM v3.97 样本](https://forum.tuts4you.com/files/file/2175-dnguard-hvm-v397/)

**反调试参考**:
- [hsheric0210/AntiDebug.NET — .NET 反调试/反VM技法(反向参考)](https://github.com/hsheric0210/AntiDebug.NET/)

## §版本笔记(4.9x)

- 4.9x 属较新版本;HVM + HVM II 均在,L5 默认叠加 proxy method + 运行时防护 + 元数据混淆 + 名称堆销毁 + 自动重命名 + 动态控制流混淆(参 4.94 说明)。
- **旧脱壳机/JIT-dumper 未必覆盖 4.9x** —— 用前必搜确认;不覆盖则退到通用 JIT-hook(jitm/frida)+ 手工重建。
- 若 exe 外层还有 native 壳(先 native packer 再 .NET)→ 先脱外层(移交 wx-flow-2),再对 .NET 层走本技能。

## §待验证清单(实战中补,别当已证)

- [ ] JitUnpacker-Framework 是否直接吃 DNGuard HVM 4.9(哪个 commit/config)
- [ ] 4.9 反JIT-hook自检的具体触发点(compileMethod 指针校验 or CRC or both)
- [ ] 目标授权门实际在"加密IL"还是"HVM II 虚化"(dnSpy 方法体形态判)
- [ ] 字符串解密算法(4.9 用的 stub 入口)
