# vmp.md — VMProtect 专项(L2 脱壳 + L3 去虚化 + VMP 反调试 + 样本)

> 从 vmp-re 技能并入本技能。语言中文。合法范围: 自有程序/授权样本/CTF。
> 总纲(GSOP/置信度/OEP三板斧/成功标准/provenance)在本技能 `SKILL.md`; 反调试通用打法在 `anti-debug.md` -- 本文件只放 VMP 特有内容。

## 何时读本文件

- `scan.ps1`/DIE/Exeinfo 报告 VMProtect (`.vmp0/.vmp1/.vmp2` section, 高熵 packed, `vmp/VMProtect` 字符串)
- 需要还原 VM 虚拟化代码 / 脱非虚拟化壳区段 / 绕 VMP 反调试 / 找练习样本

## 识别信号(确认是 VMP 而非别的, 详表见 `wx-flow-1/references/tool-registry.md Sec.1.5`)

- PE section `.vmp0/.vmp1/.vmp2`; `strings|grep -i vmp`
- VM 入口 = push/pop 重型序言(保存全部寄存器); handler 表 = 大间接跳转 `jmp [reg+imm]`
- **同 opcode 每 build 不同 handler (Mutation 引擎)** — 确认 "mutated" 而非仅 packed
- 熵 > ~7.5 (packed)

## ⚡ 决策树 (30秒内路由)

```
VMProtect 栈 = 壳区段(解包) + 原生Mutation混淆 + 虚拟化(L3) + 反调试
                │
                ├─ 目标逻辑被虚拟化 (VMENTER 存在)?
                │     ├─ YES 纯函数(1基本块/无副作用)  → 去虚化: Triton-VMP / MogVMP (静态CFG)
                │     ├─ YES 非纯函数(CFG/外部调用/net) → mogvmp --continue / handler手动 / black-box边界hook
                │     └─ NO 只是 packed/轻Mutation      → L2脱壳: OEP→dump→Scylla IAT(下文)
                │
                ├─ 反调试触发?  → 下文「VMP 反调试」+ anti-debug.md 梯子(ScyllaHide→VMPHide(内核)→VT)
                │
                └─ 分不清是什么壳 → SKILL.md 快速识别表; 不确定 → 对照 sprotect.md 的 SE-vs-VMP 表
```

## L2 脱壳 (未虚拟化 / 仅 packed / 轻 Mutation)

四步: 查壳确认 → 定位 OEP → dump → 修复 IAT。反调试先行(下文 + anti-debug.md)。

### 1. 查壳/确认
- DIE / Exeinfo PE / `scan.ps1` 确认 VMP 版本与打包选项。
- 看 section: `.vmp0/.vmp1/.vmp2`; 熵>7.5 通常 packed。

### 2. 定位 OEP (三板斧, 按优先级)
| 方法 | 原理 | 注意 |
|---|---|---|
| **ESP 定律** | 壳入口第一条 push 后, 对 ESP 下硬件访问断点, 第一次断下近 OEP | VMP 3 常不标准, 备选 |
| **VirtualAlloc 硬件写断点** | 壳解压必然分配内存 → 断下后回退 .text | 3.x 常用 |
| **.text 内存执行断点** | 壳跳回原代码区执行时命中 | 需先定位原代码段 |

OEP 判断: 附近应有 `push ebp; mov ebp,esp` 或 CRT 初始化(IDA 自动分析确认非壳 stub)。

### 3. Dump
- **Scylla** (首选) / LordPE / pe-sieve 抓内存映像。
- VMP 3.x: `VMPDump` (动态 dump + IAT 修复, 0xnobody/vmpdump)。

### 4. 修复 IAT
- Scylla: `IAT Autosearch → Get Imports → Fix Dump`。
- VMP 3.x IAT 加密严重 → `VMPStatic`(Go, 1.x-3.x 重建 PE) / `VMP.NET-Kill`(.NET)。
- IAT 修完跑不起来 → 查重定位表 + 区段权限(RWX)。

> 关键认知: **IAT 修复不难, VM 代码还原才难**。脱壳后仍遇虚拟化函数 → 转下文「L3 去虚化」。

### VMP 脱壳工具清单
| 工具 | 适用 | 状态 |
|---|---|---|
| Scylla / ImportREC | 通用 IAT | 必装 |
| VMPDump (0xnobody/vmpdump) | VMP 3.x x64 dump+IAT | 2020 老但成熟 |
| VMPStatic (notsnakesilent) | VMP 1.x-3.x 静态重建 PE | 2026 活跃 |
| YuroGod/VMPStaticUnpacker | VMP 3.9.5 静态(无 IAT 修) | 2026 |
| keowu/birosca | VMP 1.x-1.9x 动态(找 vmexit 上下文切换) | 老但特定版本唯一 |

### 驱动 (.sys) 注意
- VMP 壳内核驱动(EasyAntiCheat.sys 等) → 只进隔离 VM; 内核脱壳看 `wx-flow-1/references/ida-re` 驱动流程。

## L3 去虚化 (核心)

> **目标**: 把 VM 字节码还原回可读的原始语义。手段: 符号执行(Triton) / 静态提升(MogVMP, Remill+LLVM)。
>
> **原则 (范围裁剪 — 2026-09-13 强化, 还原重要位置优先)**:
> - **只还原软件授权位置**: 首要 = verify/许可校验/卡密判定/到期检查函数; 其次 = 授权直接依赖的加密/比较/字符串校验函数。定位法 = 授权进门处(卡密输入/激活请求)回溯到 VM 入口, 或判决点 (如 test1 的 HARDERR caller RVA 0xACFD / zenith 的判决点 0x141018C4B) 向上游追。
> - **不做全程序去虚拟化** — 全量还原是时间黑洞 (月级工程), 且 99% 业务逻辑不需要还原 (black-box 跑通即可)。全量倾向 = 跑偏, 立即收束回授权位置。
> - **交付标准**: 授权位置的明文语义 — 可读 IR / 伪码 / 逻辑说明三选一 + provenance (VM 入口 RVA → 还原产物对应关系)。授权位置之外的 VM 代码保持黑盒 = 合格交付, 不算未完成。
> - **顺序铁律**: 先黑盒边界实验确认"授权位置在哪、输入输出是什么", 再决定还原哪几个函数 — 直接全量上工具 = 乱枪打鸟。

### 工具矩阵 (2026-09 核实的活跃度/适用性)

| 工具 | 技术路线 | 适用 | 状态/限制 |
|---|---|---|---|
| **MogVMP** (eversinc33/MogVMP, 2026-05, C++) | Remill 提升 VM handler 到 LLVM IR → LLVM passes 去虚层 | **VMP 3.0-3.5 x86** 静态, 无需 trace; 支持 CFG 分叉恢复 | PoC 质量, 多 VM 用 `--continue`; 目标是**可读 IR** 而非重编译 |
| **NoVmp** (can1357/NoVmp) | 静态解析 VM 字节码 → VTIL | VMP 3.0-3.5 x64 | 成熟, 输出 VTIL / x64 |
| **Triton-VMP** (JonathanSalwan/VMProtect-devirtualization) | Pin trace + Triton 符号执行 | 纯函数单基本块 100%, 2块实验性 | 需 trace; 输出 LLVM IR → 可重编译 |
| **VMPDump** (0xnobody/vmpdump) | 动态 dump + IAT 修复 | VMP 3.x x64 非虚/轻虚 | 2020 老但成熟 |
| **Titan** (archercreat/titan) | Triton 符号执行去虚 | VMP x64 | 2026-09 仍活跃 |
| VMPStatic (notsnakesilent) | Go 静态 unpack 1.x-3.x | unpack 用 | 2026 活跃 |
| de4vmp / VMP-Devirtualizer.NET | .NET 版 VMP | .NET 目标 | 2026 活跃 |

### 首选流程: MogVMP (静态, 免 trace)

```sh
# 1. clone (含子模块 remill)
git clone --recurse-submodules https://github.com/eversinc33/MogVMP
cmake --preset default && cmake --build build

# 2. 找 VMENTER 地址 (用附带的 PIN 工具跑 trace 抓入口)
#    或静态: 搜 VM 分发循环特征 pushad/大间接跳转 jmp [reg+imm]

# 3. 还原一个 VM 入口
lifter --vmenter 0x004040ED ./target.vmp.exe out.ll
#    多 VM / 外部调用
lifter --vmenter 0x0040C890 --continue 0x4312d7,0x41F618 ./devirtualize-me.exe devirt.ll

# 4. 验证: opt -O3 后对照原始逻辑 / 运行等价性
```

### 备选: Triton-VMP 七步 (field-verified, 需 trace, 纯函数)

1. 确认纯函数(单/双基本块, 无 I/O 副作用, 输入→单输出)
2. `git clone https://github.com/JonathanSalwan/VMProtect-devirtualization`
3. 给样本加壳(VMProtectSDK 或正版, 选 Virtualization)
4. Pin 采集 trace: `pin.exe -t MyPinTool.dll -o trace.json -- target.vmp.exe args`
5. `attack_vmp.py` 逐条喂 trace, Triton 将 VM 状态替换为符号表达式
6. 符号化简吞掉 VM 分发/解密循环 → 得到原始轨迹语义
7. LLVM IR → `opt -O3` 重编译 → 对照原版输出验证

**实证**: sample1 `int x+y`(15KB→3MB 膨胀) → 还原 `add i32 %SymVar_0, %SymVar_1`; sample4 双块还原完整 MBA 链。

### CTF 侧重
> 往往 trace 单个 crypto/比较操作 比全程序去虚便宜: Frida/Stalker 挂钩 VM dispatch jump, 记 handler 索引+操作数。

## VMP 反调试 (VMP 特有; 通用 13 类检测→绕过表见 anti-debug.md)

> VMP 反调试贯穿始终: 入口序言 + VM handler 内部都有检测。绕过按层: usermode(ScyllaHide) / 内核(VMPHide 驱动)。

**VMP 3.x 实测检测点**(通用表已覆盖 PEB/NtQuery/ThreadHide/断点扫描/时间差/反硬件断点/CRC 完整性, 此处只列 VMP 特有):
| 检测 | 绕过 |
|---|---|
| **API 调用断点检测**(`VirtualAlloc`/`GetVersion`/`NtQuerySystemInformation` 被断点) | 硬件断点精准定位, 别泛滥下断 |
| VM handler 内嵌 debugger/VM 检测(不只是入口) | 见 anti-debug.md「反VM」行 + VMPHide 的 anti-VM 项 |

**动手顺序 (x64dbg + ScyllaHide)**:
1. x64dbg 插件目录放 ScyllaHide, 勾选全部 NtQuery/NtSet/PEB 隐藏项(高隐蔽模式)。
2. **用硬件断点或内存断点**定位(软断点会被 0xCC 扫描抓)。
3. VMP 3.9+ 若 Handler 内部自检 CRC → 打开 VMPHide 驱动版 / 或直接 dump 后静态分析(不碰反调试)。
4. anti-VM (cpuid) → VMPHide 的 .vmx `hypervisor.cpuid.v0="FALSE"` 或 qemu-anti-detection 补丁。

升级梯(ScyllaHide→TitanHide/VMPHide→HyperHide/VT)与 stop-loss 见 `anti-debug.md`。

## 实战解剖记: VMP 3.9.6 (zenith 活样本, 2026-09-12, 全程实证)

> 首个 3.9.x 无工具版活体解剖记录。目标: verify 虚拟化函数。工具: x64dbg + 内核驱动 (判定绕过) + x64dbg 原生 script。

### VMENTER 全链 (实测, 基址 0x140000000)
```
verify thunk  0x140B63010  mov rcx,rdx(卡密指针); jmp 0x140001460
跳板表        0x140001460  每 8 字节一个 jmp+3nop, 密集数组, 全指向 VMP 段 (0x26xxxxx)
VMENTER stub  0x142652B90  push r15/pushfq + mutation 垃圾链 + call 0x14294DA28
stub 尾       0x14294DA28  popfq 恢复 + call 链 → 进入 handler 网
handler 网    0x1438xxxxx-0x143Axxxxx  链式块, 无集中 dispatch 循环
```

### 3.9.x 结构判定 (60 步执行流采样实证)
- **无集中 dispatch 循环** — handler A 尾部直接跳 handler B 的链式结构 (jmp-spaghetti), 找"循环顶"=白费; 想定位取指点要找 VIP 推进指令 (字节码驻堆, VIP=堆指针)
- **mutation 密度极高**: 60 步采样 >80% 为填充指令 (lea 自乘/bswap/rol/xadd/sbb/setl 算着玩), 夹杂 push 保存寄存器 — 手工逐指令还原 = 月级工程, skill 判决"非纯函数→black-box 边界 hook"在 3.9.x 依然正确
- 字节码驻堆 + 每 build handler 变异 = NoVmp/Titan/MogVMP 全失效的结构性原因

### ★ x64dbg 原生 script 执行流采样法 (通用技巧, MCP/插件全崩时的兜底)
单步 MCP 往返不稳定 (超时=程序跑飞) 时, 用 x64dbg 内部脚本一次采完:
```asm
// vmstep.txt — 断在目标点后: scriptload → scriptrun, 毫秒级
alloc 1000            // scratch 内存, $result=地址
var buf
mov buf, $result
var start
mov start, buf
var i
mov i, 0
vmloop:
sti                   // step into
mov [buf], cip        // 记录每步 RIP
add buf, 8
add i, 1
cmp i, 60
jl vmloop
log "VMSTEP DONE buf={start}"
```
跑完 `eval "$start"` 拿地址 → memory_read 拉 RIP 数组 → 静态反汇编各块。**零插件依赖, 不受 MCP 单步 bug 影响** — 执行流采样的首选稳定方案。大步数 (1000+) 同理, 采样窗口加深。

### 语义还原的现实路径评估 (3.9.x)
| 路径 | 实测结论 |
|---|---|
| 静态工具 (NoVmp/Titan/MogVMP) | 全失效 (版本+堆驻字节码) |
| 手工 handler 还原 | 月级, mutation 密度使然 |
| x64dbg script 大步数采样 + 喂符号执行 | 可行但需大量采样点拼接, 当前未走完 |
| 边界黑盒 (寄存器翻转/换输入观察) | 只能拿判决布尔 (rax), 拿不到内部语义 — **翻转成功≠业务闭环** (会话/到期数据为空, 程序照退) |
| 插件锁步仿真 (wx-unicorn) | **✅ 2026-09-14 test1 (VMP 3.9.4) 实战通关**: 壳 init 探测+mutation 循环模拟无人值守跑穿 (fatal=0), 脱壳产物已交付 (test1_unpacked.exe)。**核心 = 零交接原则 + 全模拟内应答框架**, 机关手册/坑清单/标准流程 → `unicorn-devirt.md` (专项) |

## 练习样本/版本对照



> 本地已有大量真实样本, clone 在 `c:\6月\学习案例\VMP案例\`。

### 版本矩阵 (usernombre/VMProtect-Demo-Samples)
`VMP案例/VMProtect-Demo-Samples/samples/`
- `original/`: conditional/math/printf 未加壳原版(先逆这些)
- `3.0.0 / 3.2.0 / 3.4.0 / 3.10.0/`: 每版 pack/virt/antidbg 三件套
- 练法: 原版逆逻辑 → 虚拟化版找同一函数 → 跨版本对比 VM 结构

### Triton 六样本 (JonathanSalwan/VMProtect-devirtualization)
`VMP案例/VMProtect-devirtualization/vmp_binaries/`
- 每样本四件套: 源码 .c / 未加壳 .bin / 加壳 .vmp.bin / trace + devirt/*.ll
- sample1: `x+y`(add), sample2: 位操作, sample4: 双基本块 MBA, sample5/6: 分支
- 最完整对照: 还原结果 `.ll` 直接看

### 带 trace 的实战 (vmp-samples/test1)
`VMP案例/vmp-samples/test1/`
- test.vmp.cpp 一句 `IsDebuggerPresent()` 被虚拟化
- x64dbg_trace.log: VIP→opcode→handler 逐条, 理解 VMP 三要素
- JMP算法跟踪.log: 分发伪码; test.vmp.exe.i64: 现成 IDA 数据库

### 真实 CTF 赛题
- `VMP案例/adworld.xctf-REVERSE/052-mfc逆向-200/`: VMP 1.6-2.05 壳 MFC, 自带解题步骤+答案 code.cpp+截图 (案例: 环境接口优先, 用 SendMessage(0x464) 触发程序自解密, 不硬脱)

### 内核驱动样本 (⚠️ 只进 VM)
- `VMP案例/vmp-samples/EasyAntiCheat.sys` / `wxcliker64.sys` — VMP 壳内核驱动

### 社区/在线
- [DevirtualizeMe - VMProtect 3.0.9](https://forum.tuts4you.com/topic/39481-devirtualizeme-vmprotect-309/): MogVMP 官方测试样本
- 吾爱/看雪 CrackMe 板块: 搜 `vmprotect` 关键词

## 铁律 (继承 wx-flow-1)
- **未脱壳 = 禁用 IDA**(packed bytes 是 stub/0/VM, 死路)。先 dump 明文再 IDA。
- 不 fake 结果、不 fake-server 替代攻击真壳、不 patch 无授权。
- 工具缺失 ≠ 装, 给出工具+来源+等用户(bochs/hyperhide/whatever)。
- 每次动作记录 attempts.md (shell名/版本/层/结果)。
- 硬件断点被检测(崩溃/自毁) → 立即降级为内存访问断点或改用 dump 后静态分析。
- 一切 .sys 驱动样本只在隔离 VM 里做。

## VMP 3.12.0 纯外壳脱壳要点（Direct Syscall OEP + 跨机崩溃排查）

> 适用范围：仅外壳层（Packer，不含 VM OEP、不含 SDK 虚拟化/去虚拟化）。

### 1. 两层 OEP 观察（应对 direct syscall）
- Windows x64 下 `NtProtectVirtualMemory` SSN = `0x50`。VMP 3.12.0 大量使用手写 **direct syscall**，只在 `ntdll!NtProtectVirtualMemory` 入口下断会完全漏抓。
- **第一层**：观察 `ntdll!NtProtectVirtualMemory`。
- **第二层**：若第一层未命中，但主模块出现「代码内容发生变化 + 页面最终转为可执行（`PAGE_EXECUTE_READ` / `PAGE_EXECUTE_READWRITE`）+ 随后被首次执行」，则改盯 direct syscall 路径或在刚恢复为可执行的范围下执行停点，暂停后读取首次执行的 `RIP`。
- Dump 期间全程保持目标进程暂停，避免非原子快照；64 位目标务必使用原生 64 位工具枚举模块。

### 2. 脱壳产物“本机能跑、换机/重启就崩”二分排查
发生崩溃时先记录四要素：**实际加载基址、故障 `RIP`、访问类型、被访问地址**：
- **指向旧基址 EXE 内部地址槽** → 映像未随 ASLR 移动，补 **`.reloc`**（AMD64 `DIR64` 槽位）；
- **指向旧进程外部 DLL 函数地址**（如 `FlsGetValue`）→ 残留硬编码运行时地址，补 **IAT** 交由 Windows 加载器解析。
- 验收必须包含 **ASLR 变基址或跨机启动测试**。

## VMP 3.12.0 CRC32 自校验绕过（4 字节 GF(2) 线性补偿）

> 适用范围：对未虚拟化区域做小范围 Patch 时绕过 `File corrupted!` 弹窗；**不涉及脱壳或 VM 去虚拟化**。

### 1. 硬指纹与多项式核验
- 256 项 `u32` CRC 查找表按固定掩码异或存储：`stored[i] = std_table[i] ^ mask`（如 `0x26BED02E`），运行时查表后再次 `xor r8d, mask` 抵消。
- 核验捷径：`stored[0] ^ mask == 0` 且 `stored[0x80] ^ mask == 0xEDB88320`（标准 IEEE 802.3 反射多项式），并核对 256/256 项一致。

### 2. 最小 GF(2) 4 字节补偿求解器
```python
import zlib

def crc32(data: bytes) -> int:
    return zlib.crc32(data) & 0xFFFFFFFF

def compensate_4bytes(modified: bytearray, start: int, end: int, patch_off: int, target_crc: int) -> bytes:
    baseline = crc32(modified[start:end])
    delta = baseline ^ target_crc
    if delta == 0:
        return bytes(modified)
    basis: dict[int, tuple[int, int]] = {}
    for bit in range(32):
        probe = bytearray(modified[start:end])
        probe[patch_off - start + bit // 8] ^= 1 << (bit % 8)
        vec = crc32(probe) ^ baseline
        comb = 1 << bit
        while vec:
            piv = vec.bit_length() - 1
            if piv in basis:
                vec ^= basis[piv][0]
                comb ^= basis[piv][1]
            else:
                basis[piv] = (vec, comb)
                break
    sol = 0
    while delta:
        piv = delta.bit_length() - 1
        if piv not in basis:
            raise ValueError("32 bits cannot span target CRC delta")
        delta ^= basis[piv][0]
        sol ^= basis[piv][1]
    out = bytearray(modified)
    for bit in range(32):
        if sol & (1 << bit):
            out[patch_off + bit // 8] ^= 1 << (bit % 8)
    assert crc32(out[start:end]) == target_crc
    return bytes(out)
```

### 3. 适用边界
- 必须在**同一个固定长度 CRC32 校验区间 `[start, end)`** 内存在 **4 字节可自由修改的空闲区**（如 DOS stub / 段尾 padding）；
- 对不包含补偿区的局部校验、SHA/Authenticode 签名校验、或 VM 内部受保护逻辑**无效**。

## VMP 3.12.0 IAT 导入保护仿真归因与 Native Shim 边界接管

> 适用范围：开启导入保护的 VMP 3.12.0 运行态外层 PE 重建（x86/x64）；**不涉及核心 VM 去虚拟化**。

### 1. IAT 跳板微观结构（为何可离线仿真）
- 原版 6 字节 `FF 25 <iat>` → 5 字节 `E8 <rel32>`（`call <壳内跳板>`）。
- 跳板开头 `push edx; push ebx; pushfd` 保存现场；中间看似垃圾的 `test`/`lea` 实际为后续 `jge` 和索引计算服务，不可盲删。
- 核心计算：`add [esp], <off>` → 从保护段（如 `.O-7`）读取运行期已解密 `dword` → 减去/加上固定常数 → 得到真实 API 地址并保持 `[esp]` 返回地址与参数布局不变。

### 2. 运行态基线与 Unicorn 3 种子合成仿真归因
1. **规范基线**：程序跑到主窗后保持暂停做只读捕获；将各节改为页对齐并令 `PointerToRawData = VirtualAddress`（`FileAlignment = SectionAlignment = 0x1000`），避免旧 `raw=0` 不可加载。
2. **候选提取**：在 `.text` 扫描 `E8 rel32` 目标落入当前样本保护代码区的调用位点。
3. **3 种子合成仿真**：不直接使用原进程寄存器，也不全填 0；在隔离 Unicorn 上下文中构造 3 组带种子的合成寄存器 + 独立合成栈 + 返回哨兵，只采纳满足调用契约的导出函数命中。
4. **工程避坑**：PyInstaller 冻结的 Unicorn 子进程在 `mem_map` 附近易触发 `0xC0000409`；CPU 密集的仿真分类 worker 建议交给本机原生 CPython（如 Unicorn 2.1.4 + Capstone 5.0.7）执行。

### 3. 虚化辅助入口 Native Shim 接管
- 遇到少量被虚拟化的辅助入口（如 `FindResourceExW` / `LoadResource`），**不硬拆 VM handler**；
- 在预留节 `.vmpfix` 写入语义等价的原生 shim（按新 IAT 动态重算 `disp32`，零硬编码旧 DLL 地址），并在原入口写 5 字节相对 `JMP` 接管。
- 验收标准：除 `pefile` 结构合法外，必须实机启动验证主窗、**自加载自身 PE**、关键对话框、存活与受控退出；再单独补充 ASLR 变基址/跨机验证。
