---
name: wx-flow-4
description: "QP 量子网络验证 (QProtect) 专项技能。核心情报: QP 不是自写壳, 验证部分套 VMProtect, 强项是 **VMProtect 本地授权锁 (VMProtectBeginUltraLockByKey + VMProtectSetSerialNumber, RSA-4096/8192 序列号锁定代码)** — 真正的攻坚点 = VMP 授权锁而非网络验证层(验证部分社区共识'没有分析的必要, ret 掉即可')。双路线: ①有真实卡 → 持卡动态路线: 用卡正常登录, 运行中定位 EnterRVA/TEB+0x100 序列号槽/授权锁保护标记, 禁 x64dbg 附加防风控拉黑; ②无卡 → 硬路线: VMP 授权锁 keygen(patch 模数)/patch 解密结果(VMPSerialData 重生成) + dll 辅助注入 (RtlAllocateHeap Hook + salt 提取 + 大数解密)。触发词: QP/量子/QProtect/授权锁/UltraLockByKey/SetSerialNumber/VMPSerialData/ProductCode/keygen/序列号。前置: wx-flow-1 交接; 壳对抗沿用 wx-flow-2 (vmp.md); 碰壁自动回退 wx-flow-2 读锚点接力。"
metadata:
  compatibility: "Windows only, x32/x64 皆可(QP 双架构)。目标特征: QProtect 客户端 = VMProtect 加壳 + 本地授权锁 + HPSocket 通讯; 易语言/C++ 样本常见, 加密后有 dllbox(VMP 的授权锁辅助 DLL, 可干掉)。**禁 x64dbg 附加主程序登录环境**(风控拉黑, 同 wx-flow-7); 调试只在测试机副本/明文 dump 上做。GUI 工具用户开, 缺工具不自动装。"
---

# wx-flow-4 — QP 量子网络验证 (QProtect) 专项

> 定位: wx 体系专项技能。wx-flow-1 分诊检出 **QP 特征** (QProtect/量子网络验证 SDK / VMP 授权锁标记 / dllbox / HPSocket 通讯) → 交接本技能。
> 壳对抗铁律沿用 wx-flow-2 (尤其 vmp.md — 本技能的核心战场就是 VMP); 碰壁/STOP-LOSS → 自动回退 wx-flow-2 读锚点接力。
> **锚点账本**: 复用 wx-flow-1 建的 `<目标目录>/.claude/CLAUDE.md`, 进场追加「wx-flow-4」小节。

## ★ 每步写锚点 (硬性, wx 体系统一纪律)

- 每走一步 (定位/patch/dump/采集/验证), 同回合把**成功的结果**写进目标锚点 `<目标目录>/.claude/CLAUDE.md` 的本技能小节 — 只记成功的 (地址/常量/判据/产物), 失败与试错记 attempts.md。
- 锚点 = 回退接力的唯一依据 (wx-flow-2 兜底时按锚点续作) + 压缩恢复的唯一状态。


## ⚠️ 第一问: 有没有真实卡? (进场必问, 同 wx-flow-7)

| 路线 | 前提 | 速度 |
|---|---|---|
| **A. 持卡动态路线** | 有真实卡 | 快 |
| **B. 硬路线: 授权锁 keygen / patch 解密结果** | 无卡 | 慢 (需逆向 VMP 大数解密) |

## 核心情报 (决定整条路线, 先读懂再动手)

1. **QP 的壳 = VMProtect, 不是自研壳**。网络验证层本身"没有分析的必要"(社区共识) — 真正的锁是 **VMP 本地授权锁**: 被保护的函数用 `VMProtectBeginUltraLockByKey` 标记, **必须有一组能通过 `VMProtectSetSerialNumber` 解密的序列号才能运行**。所以:
   - **不要去啃网络验证协议** — 过掉授权锁, 网络验证部分 ret 掉即可
   - **不要做完整去虚化** — 授权锁的虚拟化标记数量可以很多, 硬啃 = 月级; 攻它的**序列号解密流程**才是正道
2. **授权锁原理**: RSA 序列号 → 解密出 `VMPSerialData` (含 8 字节 **ProductCode**, 没有它锁定代码无法解密) → ProductCode 参与 VM 字节码解密。序列号有 CRC + SHA1 校验, 不能直接改字节。
3. **破解 = 二选一**: ① **keygen 路线** — 提取 mod 模数, 替换成自己的 RSA, 自己生成序列号 (3.5 及以前容易; 3.6+ 模数乱序存储, 需硬件写断点, 难) ② **patch 解密结果路线** — hook RtlAllocateHeap, 在解密完成的时机把自制的无限制 `VMPSerialData` 写进 tmp1 区 (全版本可行, **推荐**)。

## 路线 A — 持卡动态路线 (有卡, 优先)

1. **采集环境**: 同 wx-flow-7 — 外部内存读写 (RPM/WPM, 无调试器特征), 全程不开 x64dbg; 测试机与登录机隔离。
2. **持卡登录成功态采集**:
   - **序列号槽**: 点击登录后, **主线程 `TEB+0x100` 处 = 序列号存放地址** (实测特征, 32/64 位皆然)
   - **EnterRVA**: `VMProtectSetSerialNumber` 调用 `RtlEnterCriticalSection` 的返回地址 RVA (dll 辅助 patch 的配置项)
   - **KeySize**: 序列号 base64 解码后长度 × 8, 取最接近的密钥长度档位
   - **dllbox**: VMP 加密后自带的辅助 DLL, 拿到序列号后即可干掉 (入口写 `mov eax,1; retn 0xC`)
   - **授权锁保护标记数量/位置**: 哪些函数被 UltraLockByKey 锁定 (patch 后必须全过, 少一个 = 功能残缺)
3. **无卡复用**: 采集完 → 走路线 B 的 dll patch 流程, 但 VMPSerialData 已经从真卡序列号解出 (跳过 keygen) — **这是持卡路线的最大红利: 真卡解密出的 VMPSerialData 可以去限制字段(机器码/到期)后重签 SHA1, 永久复用**。
   - 重签注意: VMPSerialData 尾部 20 字节 SHA1 校验必须按新内容重算 (参考 VMP 2.x keygen 的 VMProtectGenerateSerialNumber 实现)

## 路线 B — 硬路线 (无卡: 授权锁 keygen / patch 解密结果)

### B0. 前置确认
- 确认授权锁存在: 找 `VMProtectBeginUltraLockByKey` 特征 / dllbox / 登录后序列号解密流程
- 确认 VMP 版本 (3.5/3.6/3.7/3.8 大数解密算法有差异, 见 B2)

### B1. 定位解密流程 (关键三分配)
在**测试机副本**上 x64dbg 分析 (登录机隔离):
1. `RtlEnterCriticalSection` 下断 → 判断返回地址属主模块 + 寄存器/堆栈出现序列号 → 记 **EnterRVA** (32 位看 ecx/ebp, 64 位看 rdx/rsp+78)
2. `RtlAllocateHeap` 断点, 按分配大小识别阶段:
   - 第 1 次 (序列号长度): base64 解码结果
   - 第 2 次 (**0x202**): RSA 大数结构 (数据加密存放, salt 在堆栈 = 搜 0x202 地址即得 20 字节 salt)
   - 第 3 次 (**0xC04** = 64位 / 混合区): 公钥(0x4) + mod 模数(0x200) + msg(0x200) + tmp1/tmp2(0x400×2), **乱序随机存放**
   - 第 4 次 (**0x20** = 64位 / 0x10 = 32位): 解密完成标记
3. **tmp1 识别**: 0x200 个 00 开头 + 数据区 `00 02` 特征 = VMPSerialData (tmp2 同样 0x200 个 00 但无 `00 02`, 丢弃)

### B2. 大数解密算法 (按 VMP 版本, 实战已提取)
全部 = 大数内存地址 + 随机 20 字节 salt 的流式加解密, salt 在堆栈:
- **3.5**: `offset = (addr + (addr>>7)) % 16; salt = salt_[offset] + 0x37 + (addr>>4)`
- **3.6/3.7**: `offset = ((uint16)addr + ((uint16)addr>>7)) % 10; salt = salt_[offset] + 0x73 + ((uint16)addr>>4)`
- **3.8**: `idx = offset ^ ((uint16)addr>>5); salt = salt_[offset] + (_rotl(0xFACE001E, idx%8) & 0xFFFF)`
- 解密式: `plain[i] = (cipher[i] - addr) ^ salt` (uint16 步进); 加密反之
- msg 区数据两字节间隔前后互换, 整理后明文可查

### B3. keygen 路线 (VMP ≤3.5 推荐)
1. 解密第 2 次 0x202 分配 = mod 模数
2. 自己生成 RSA 对, 加密覆盖 mod
3. 用 VMP 2.x keygen (VMProtectGenerateSerialNumber) + 提取的 ProductCode 生成序列号 → 完成
- **3.6+ 不推荐**: 模数乱序存 0xC04 混合区, patch 时机需硬件写断点, 成本高

### B4. patch 解密结果路线 (全版本, 推荐)
**双 DLL 注入方案** (社区已验证):
1. **VMPGetKey.dll**: hook RtlAllocateHeap → 按 B1 识别阶段 → 解密 tmp1 → 导出 VMPSerialData.data (去掉限制字段: 机器码/到期/运行时间, 重算 SHA1)
2. **VMPKeyPatcher.dll**: 重开程序, 伪造同长度序列号 → 同流程找 tmp1 → 把自制的 VMPSerialData 加密写回 → 授权锁全开 (锁定按钮全可点)
3. 配置进 `InjectConfig.ini`: EnterRVA / KeySize / LoadMode (0=drv 自动 / 1=GetKey / 2=Patcher)
4. **winspool.drv 劫持补丁**做免调试加载器: 自动查找 EnterRVA (输出 EnterLog.log) + 设置序列号到 TEB+0x100 + 干掉 dllbox + 按模式加载 DLL
5. 交付形态优化: 成品 = drv 补丁 + 2 DLL + ini, PyInstaller/打包方式同 wx-flow-7 步骤 7 (onefile/noconsole/uac-admin/_MEIPASS 坑全继承)

### B5. 停损
- 大数解密算法跟踪 2 次零证据 → 回退 wx-flow-2 (vmp.md 去虚化资产接力)
- 加密样本带反调试无法在测试机调试 → wx-flow-2 anti-debug.md 梯子; 内核级 → wx-dbg MCP 体系
- 授权锁标记数量过多且 patch 路线失败 → 如实报告卡点 (授权锁为强防御, "打不开"是有效结论)

## 风控规避 (同 wx-flow-7 全表)

x64dbg 附加登录环境 = ❌; 测试机副本/明文 dump 调试 = ✅; 外部 RPM/WPM = ✅; dll 注入 = ✅ (QProtect 自带检测第三方模块: OD/x32|64dbg/CE/劫持补丁/抓包 — **注入器避免叫 *dbg*/CE 相关名字**, drv 劫持补丁需过其第三方模块检测, 实战用 winspool.drv 白名单 DLL); wow64 反调试模拟 = QP 官方检测手段, 注入方案比调试方案稳。

## 交付判定

`[gate]` 授权锁打开(锁定按钮可点) < `[alive]` 主界面存活 < `[OK]` 用户亲见"无卡 → 主界面 → 全部功能真跑"。`[OK]` 后写加固: 授权锁换 PIC 盾思路(社区公认未破, 见下) / 防脱壳 AntiDump / 序列号服务端化 / VMPSerialData 服务端下发。

## 强制写回触发器

(a) `[OK]`/`[X]`; (b) EnterRVA/序列号槽/KeySize/dllbox 任一确认; (c) VMP 版本确认/修正; (d) salt/解密算法提取; (e) VMPSerialData 导出/patch 部署; (f) 压缩恢复 → 同轮写锚点「wx-flow-4」小节 + attempts.md 再回复。

## Pointer index

- 壳对抗(VMP 去虚化/反调试梯/内核) → `wx-flow-2` (vmp.md / anti-debug.md / unicorn-devirt.md / wx-dbg.md)
- 免调试外部 patch 模板 → `wx-flow-7/references/sp-patch-template.ps1` (外部 WPM/RPM 骨架复用; QP 的 hook 时机在 RtlAllocateHeap 而非跳转表)
- 分诊/交接 → `wx-flow-1`; 碰壁回退 → wx-flow-2 读锚点接力

## 联网情报 (ddgs 实搜沉淀, 2026-01)

**QP = QProtect 量子网络验证** (作者: 小曾; 英文 QProtect):
- 架构: HPSocket + Rocksdb + 字节流传输 + 指令授权; x32/x64 双架构; 支持 C/C++/易语言/QT/python/delphi/VB/Go 接入; 支持本地授权 + 网络授权双模式; 一键成品对接 + 自定义 UI
- 保护: **RSA-8192 指令授权** (RSA-Key 融入指令解密, 运行到虚拟指令才解码) + **算法自动机** (改 key 同时改算法, 编译原理自动生成) + 内存/文件校验 + 反虚拟机 + 反调试(**模拟 wow64 反调试**) + **自研发第三方模块检测** (OD / x32|x64dbg / CE / 劫持补丁 / 抓包)
- 源码情报: QP 修复版源码(服务端/代理端/客户端/模块生成器/加密端)在 CSDN/挂海论坛有流通 — 有源码样本 = 直接读接入逻辑, 优先找

**授权锁破解 (看雪 thread-285076, 实战全流程, 本技能 B 路线的技术母本)**:
- [VMProtect本地授权锁的分析与破解 (基于Q*量子网络验证例子) - 看雪](https://bbs.ikanxue.com/thread-285076.htm)
- 核心结论: **"该验证(网络层)没有任何分析的必要, 过掉授权锁就行"**; 授权锁强度完全依赖 VMProtectSetSerialNumber 流程
- 三次 RtlAllocateHeap 分配识别法 + salt 堆栈搜索 + 3.5/3.6-3.7/3.8 三版大数解密算法 (C 代码帖内全公开)
- VMPSerialData 结构: `00 02 [随机] | 01 01 | 02 用户名 | 03 邮箱 | 04 机器码 | 07 ProductCode(8字节, 必须) | FF CRC | SHA1(20字节)`, 后随填充
- 双 DLL 方案: VMPGetKey.dll (导出) + VMPKeyPatcher.dll (patch) + InjectConfig.ini + winspool.drv 劫持补丁 (自动 EnterRVA + TEB+0x100 设序列号 + 干 dllbox)
- **q 作者自己承认的更强方案** (打不过的方向, 加固建议引用): S* 网络验证的 **PIC 盾** (尚未见公开破解) + **防脱壳 AntiDump 算法**

**其他参考**:
- [QProtect 官方介绍页 (x-vmware.github.io)](https://x-vmware.github.io/2023/10/16/%E9%87%8F%E5%AD%90%E7%BD%91%E7%BB%9C%E9%AA%8C%E8%AF%81%E4%BB%8B%E7%BB%8D/)
- [52pojie 同文镜像](https://www.52pojie.cn/thread-1996252-1-1.html) / [sechub 镜像](https://sechub.in/view/3020286)
- QP V20 源码流通帖: CSDN 146545676 / 148570372, 挂海论坛 210048 (源码在手 = 接入逻辑直接读, 但服务端 key 权威功能仍不可客户端绕)
