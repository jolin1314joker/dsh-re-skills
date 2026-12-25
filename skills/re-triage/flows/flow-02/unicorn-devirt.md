# unicorn-devirt.md — wx-unicorn 模拟去虚化专项 (VMP 3.9.x 实战验证)

> 神兵 (插件) + 大脑 (本文件)。2026-09-14 以 VMP 3.9.4 实战样本验证通关 (方法适用于 VMP 3.8/3.9 家族)。
> 合法范围: 自有程序/授权样本/CTF/安全研究。

## 何时读本文件

- 目标 = VMP 3.8/3.9.x 壳, 用户态调试器 (含 ScyllaHide) 被识别/模拟执行需求
- 需要把壳 init **在 unicorn 模拟器里跑通** (不碰真 CPU, 检测全伪造)
- 授权位置还原前置: 壳跑通 → 原程序解密 → OEP → 明文采集

## 阶段 -1: 环境净化 (每次新目标必做, 第一件事)

> 插件冲突是隐形杀手: 无关插件 (ScyllaHide/其他模拟器/反反调试工具) 会 hook 同样的 API、改同样的内存、抢 DR 槽 — 副作用让"机关应答"全部失真。**净化后环境 = 1 个 x64dbg + 只有我们的模拟器插件。**

0. **干扰驱动残留检测 (最前, 先于一切)**: 之前的反反调试驱动 (keep-alive/拦截钩/PTE hook 类) 残留 = 内核态污染, **会毒化所有检测应答的观测**。检查: `mcp__wx-dbg__xstatus` (有 MCP 时) 或 `sc query <驱动服务名>` + `driverquery | findstr /i "<关键词>"`。→ **在运行: 先 stop**; **stop 失败/停不掉 = 让用户重启电脑** (内核残留重启即清), 重启回来重新走本流程 — 带着活驱动开战 = 观测全废。
1. **询问用户 x64dbg 安装目录** (如 `C:\Users\<user>\Desktop\x64\release\x64`)
2. **扫描插件目录**: `<x64目录>\plugins\*.dp64` — 列出全部已装插件
3. **删除无关插件**: 保留 x64dbg 自带链 + 我们的 wx-unicorn.dp64, **其余全删** (ScyllaHide/Toy/各种 — 每个都有 hook 副作用; 需要时用户可再装回)
4. **装我们的插件 (skill 自带)**: 拷贝本 skill 目录下 `tools/unicorn/wx-unicorn.dp64` 进 plugins → md5 校验 → **提醒用户: 先开 x64dbg, 再重启 VSCode (顺序不能反, VSCode 要在 x64dbg 之后启动/重启, MCP 才能连上)** → 日志确认插件加载 (`plugsetup called, worker thread started`)
5. 清 db 断点库: `<x64目录>\db\<目标>.dd64*` 全删 (残库断点 = 假阳性之源)

## 核心铁律 (每条都是血泪换的, 违反 = 死循环)

1. **零交接原则 (最高优先)**: 壳把 TSC 参与路径选择、地址计算、探测参数随机化。**模拟与真跑的栈布局永远对不齐 → 任何跨越模拟/真执行边界的交接都会被 stub 的 ret 槽野值毒死**。rdtsc/syscall/API 全部模拟内应答, 零交接。
2. **学习表 key = 纯 syscall 号**。VMP 每轮随机化探测参数, arg-hash 永不命中。
3. **x64dbg bphws (硬件断点) DR 武装随机失败** (表里有 hit_count=0 线程穿过)。全线软件断点 (bp/swbp)。
4. swbp 的 0xCC 会被壳自校验恢复 → 交接点每轮重挂 + 原生 RPM 验证/WPM 补种 (v2.23)。
5. DEADC0DE = 壳正常哨兵值 (作者日志也有); RSP 被壳征用为计算寄存器 (mutation 惯技) — **别把壳的正常行为当 bug 修**。
6. **编译前先推演代码路径** (低级错三连教训)。

## 插件命令全集 (wx-unicorn v2.36, 经 x64dbg MCP script_execute 驱动)

| 命令 | 作用 | 关键点 |
|---|---|---|
| `setpid <pid十进制>` | 绑定目标进程 | init 后必须重查 PID |
| `tracebuf 30D40` | 分配 200000 条 trace 环 (0x30D40=200000 hex) | 每次 systrace 前设 |
| `autoarm <rip>` | EP 软件断点 + 命中自动起模拟 (零人工延迟) | swbp, 一次命中 |
| `systrace [期望rip]` | 手动从当前态起模拟; 带 rip = 错线程防护 (regdump 不匹配时扫线程取真 CONTEXT) | **从真态黄金快照起跑必带** |
| `steptrace <count>` | 真跑侧单步 RIP 采集器 → steptrace.bin (vtrace 同格式) | **count 是 hex!** 500000→`7A120`; 事件驱动 (CBSTEPPED 续发) |
| `xstatus` | 插件状态 (stop_reason/waitApiRet/表大小) | |
| `target <addr>` | 停止目标 (模拟到这 = reason 4, 寄存器即 payload) | 判决点采集用 |
| `xclose` | 释放驱动句柄 | 换驱动时用 |

## 标准作战流程 (五阶段, 一步不跳)

### 阶段 0: 环境
1. x64dbg 开 + 载入目标 (用户) → MCP 链路验证 (debug_get_state)
2. **三清断点**: `bpc` + `bphwc` + breakpoint_list 核对
3. **PEB 清** (脚本): `memset $peb+2, 0, 1` + `memset $peb+0xBC, 0, 4` (BeingDebugged + NtGlobalFlag)
4. **换轮前删 db 断点库**: `x64/release/x64/db/<目标>.dd64*` (残库断点 = 假阳性之源!)

### 阶段 1: EP 接管
- `autoarm <EP>` → `debug_run` → 命中自动起模拟
- init 后首 run 常停 ntdll 系统断点 → 再 run 即过

### 阶段 2: 机关盘点 (撞一个修一个)
- 模拟跑 → xlog 看停在什么 (`fatal`/`api-stop`/`syscall at`)
- 对照下文「机关破解手册」逐个应答
- 每改一版: 编译 → 关 x64dbg → 部署 (md5 双端校验) → 开 x64dbg + 重启 VSCode → 重跑

### 阶段 3: 零交接闭环
- 目标态: rdtsc/syscall/API **全部模拟内应答**, xlog 无 handoff
- 判据: `fatal: 0` 持续, INIT-RETURN (模拟流进 BaseThreadInitThunk) 出现

### 阶段 4: 壳跑穿判定
- INIT-RETURN = 模拟流进 `kernel32!BaseThreadInitThunk+0x40` 内 = 壳线程函数完成事件 (reason 7 优雅停止)
- **注意判定缺陷**: INIT-RETURN ×N 可能 = 壳反复提前退出 (fake 应答连锁), **≠ 壳正确完成**。真判定 = **对照正常跑基准** (双击目标正常跑看行为 + RPM 读原程序段解密态) — 正常跑 .text 非零 = 原程序已解密, 模拟的 .text 全零 = 还有阶段没走到

### 阶段 5: OEP/dump (脱壳交付)
- 正常跑基准 + 全映像 RPM dump (`VirtualQueryEx` 逐段, MBI=48B `struct 'QQI4xQIII4x'`) → PE 重建 (EP 修 OEP, SizeOfRawData=VirtualSize, FileAlignment=SectionAlignment)
- OEP 定位: .text 解密后头部找 MSVC 序言 (`405557 4881EC...`) 或 `cccc` 填充后的函数头
- 验证: .text 非零率 / MSVC 运行时字符串 / 反汇编质量

## 机关破解手册 (壳的招 → 我们的应答)

| 机关 | 壳的招 | 我们的应答 (v2.36 参数) |
|---|---|---|
| **rdtsc** | 读时间戳参与路径/地址计算 + 防单步 | UC_HOOK_INSN (UC_X86_INS_RDTSC=608): 受控 TSC = 基线 `__rdtsc()` + `g_insnTotal×4` 周期。**系数必须 ≤ 真实 CPI** (×64 会被时间差检查抓 → 死路分支) |
| **CPUID** | 机器指纹/hypervisor 检测 | UC_HOOK_INSN (UC_X86_INS_CPUID=113): leaf0="GenuineIntel"/leaf1 清 hypervisor bit/0x40000000 叶全零 |
| **syscall 探测** | NtOpenSection/NtOpenFile(\??\TitanHide)/QIP×3/SIT/NtClose 按号查表应答 | 学习表 (key=纯 syscall 号): 预填 0x37→C000000D / 0x33→C0000034 / 0x169→C0000005; **未知→C0000005 零交接**; QIP/SIT/NtClose 精确 fake 沿用 |
| **API 调用 (kernelbase/k32)** | 依赖真实副作用 | 模拟内返回 0 (读栈顶返回址, rsp+=8); 特殊 API 逐个补精确语义 |
| **自校验完整性** | CRC 扫描代码段 (mov eax,88BAC810 处 ×5 次) | swbp 会被恢复 — 靠"每轮重挂"+不长期驻留; 无 hwbp = 硬断检测天然免疫 |
| **触发单步异常检测硬断** (末关) | int1 + 查 DR | 全线无 hwbp = 天然免疫 |
| **SEH/guard 页** | 访问 MEM_FREE 页探测 | reason 6 交接真执行单条 (DisasmFast 取长度) — **能不交接就不交接** |
| **NtCreateDebugObject→ZwQueryObject→NtClose 链** | 调试对象探测链 | NtClose invalid→C0000008 已有; 链上其余按号补 |

## 错误认知黑名单 (证伪记录, 别再犯)

| 曾经以为 | 证伪证据 |
|---|---|
| bphws 硬件断点可靠 | 三轮 hit_count=0 线程穿过; v2.22 交接 hwbp 首战即败 |
| fake 应答让壳走错 = 模拟器 bug | 路径一致 80330 条, 分叉点 = TSC 差值检查条件跳转 (校准后消失) |
| DEADC0DE = 数据空洞 bug | 作者日志 (sins7 图4) 同样出现 = 壳正常哨兵值 |
| 栈 ret 弹野值 = 栈不平衡 | RSP 被壳征用为计算寄存器 (图6: 作者场景 RSP=-8) — "栈不平衡"分析前提常不成立 |
| INIT-RETURN = 通关 | 用户纠正: INIT-RETURN ×27 实为壳反复提前退出 (fake 连锁); **真通关 = 对照正常跑基准 (原程序行为/明文出现)** |
| arg-hash 学习表 | VMP 每轮随机化探测参数, hash 永不命中 → 纯 syscall 号 |
| 墙钟 __rdtsc() 每次读 | 轮间差 = 模拟墙钟秒级 vs 真跑毫秒 → 时间差检查死路 → 受控时钟 |

## 采样对比方法论 (定位分叉的标准化流程)

1. **真态黄金快照**: restart → 三清 → PEB 清 → bp <循环入口> → 裸跑命中 → 读全 16 寄存器 (跨进程一致可验证确定性)
2. **真跑侧**: bpc → `steptrace 7A120` (50万条 ~3 分钟, count=hex) → steptrace.bin
3. **模拟侧**: 同起点 systrace <rip> → vtrace_NN.bin
4. **逐指令 diff**: python 读两文件, 找第一分叉 index → 反汇编分叉点 → 判条件来源 (TSC? fake 应答?) → 修
5. 实战战绩: 80330 条一致后分叉 = TSC 差值检查 (校准 64→4 解决)

## VMP 3.9.x 反调试完整清单 (sins7 作者 12 图情报)

peb / SIP(防syscall挂钩,rdx=0x28) / NtOpenFile `\??\TitanHide`→C0000034 / QIP DebugPort→0 / QIP DebugObjectHandle→C0000353 / NtCreateDebugObject→ZwQueryObject→NtClose 链 / SIT hidefromdebugger→rdx=0 / **校验完整性 (mov eax,88BAC810 ×5次)** / QIP DebugPort 二次 / SIT 二次 / NtClose 无效句柄→C0000008 直接ret / **触发单步异常检测硬断 (末关)**

其他情报: ntdll!NtClose stub 含 `test [0x7FFE0308],1` (KUSER_SHARED_DATA!SystemCall); 壳 syscall 包装器自管栈帧 (pushfq/popfq + [rsp+8] 写魔数 0x3970DDBC); 壳 init 会创建 TppWorkerThread (错线程问题); 实战样本段布局参考: 原程序主段 18MB + VMP 段 29MB (段名随机, 以 VirtualQuery 实测为准)

## 授权位置还原全流程 (带 VMP 壳快速闭环, 每步的产出与判定)

> 目标 = 定位授权校验位置 → 壳对抗跑通 → 锁步采集 → 算法还原 → 伪造授权。快速完成的关键 = **每步有明确产出物 + 判定标准, 不达标不进下一步**。

```
S1 存活盘点   产出: 模拟无人值守 fatal=0 + 机关清单 (key=syscall号)
              判定: 模拟流连续跑穿壳 init 各探测, 无 handoff 死
S2 基准对照   产出: 正常跑基准 (行为+内存解密态) ← 双击正常跑, RPM 读 .text 非零率
              判定: 模拟进程的解密段状态逼近正常跑基准
S3 授权定位   产出: 授权校验函数地址 (激活输入回溯 / 判决点上游 / API 断点)
              判定: 该函数入口可稳定命中, 输入输出结构已知
S4 锁步采集   产出: 校验函数的 vtrace (systrace 从函数入口, 输入喂占位→真值两组)
              判定: trace 覆盖校验函数全路径 (输入→判决返回)
S5 算法还原   产出: 可读伪码/IR (Triton 喂 trace / 手动 handler 归并)
              判定: 同输入下还原算法输出与真执行一致 (≥2 组输入验证)
S6 伪造闭环   产出: 构造"有效"响应/授权数据的生成器 + 离线验证
              判定: 目标程序接受伪造授权且业务正常
```

**快速技巧**:
- S1 卡壳 → 查「错误认知黑名单」+「机关破解手册」, 90% 的死在这两张表已列机关
- S3 授权定位优先走**激活输入回溯** (下断字符串/网络 API, 比 VM 内部追快 10 倍)
- S4 采集**两组输入** (合法/非法各一) — S5 对比两组 trace 的分叉点 = 判决核心
- S5 不追求全量还原 — 只还原判决相关的 handler 链 (范围裁剪铁律)
- IAT 不必完美修复 — 静态分析 (IDA) 只需代码可读, 不需产物可运行

## 坑清单 (每条: 现象/根因/处置)

| 现象 | 根因 | 处置 |
|---|---|---|
| 交接后 ret 弹 0xfffffffffffeffc7 类野值 | 模拟/真跑栈布局差 (TSC 随机化) + stub ret 槽缝合炸 | **零交接**: 该 syscall 改模拟内应答, 别交接 |
| 学习表 key 永不命中 | VMP 每轮随机化探测参数 | key = 纯 syscall 号, 参数不参与 |
| 模拟时间差检查死路分支 | 受控 TSC 系数过大 (×64 = 真实 16 倍差值) | 系数 4 (真实 CPI 量级) |
| 模拟撞 cpuid 即死 | unicorn 未实现 cpuid → UC_ERR_EXCEPTION | INSN hook 伪造干净 Intel |
| hwbp 挂上但线程穿过 (hit_count=0) | x64dbg DR 武装随机失败 | 全线软件断点, 每轮重挂 |
| INIT-RETURN 反复出现但原程序没跑 | fake 应答连锁让壳提前退出 init | 对照正常跑基准找缺失阶段, 修对应应答 |
| bpc 后反复停同地址 | db 断点库持久化/DR 残留 | 删 db 文件; `mov dr0,0` + `mov dr7,0x400` |
| python RPM 扫堆全空 | ctypes 未设 argtypes / MBI 结构 56≠48 | argtypes 必设; MBI=48B `struct 'QQI4xQIII4x'`; mtype 排除 0x40000 保留 0x20000 |
| steptrace 报 bad count | count 参数是 hex (50000=0x50000=32万) | 用 hex 值 (7A120 = 500000) |

## 实战案例预案 (某 VMP 3.9.6 商业样本, base 0x140000000, 9 层判定)

- 校验 thunk 0x140B63010 (mov rcx,rdx; jmp 0x140001460); VM entry table 0x140001440-0x1400014A0; 判决点 0x141018C4B; VMENTER stub 0x142652B90; handler 网 0x1438-0x143Axxxxx
- 无集中 dispatch 循环 (链式 handler); mutation 密度 >80%; 字节码驻堆 → NoVmp/Titan/MogVMP 全失效
- 探测清单 = 3.9.4 同款 ×9 层判定; v2.35 应答框架直接平移, 新探测按号补
- 协议样本/坐标细节 → 账本 `.claude/CLAUDE.md` 关键坐标节
