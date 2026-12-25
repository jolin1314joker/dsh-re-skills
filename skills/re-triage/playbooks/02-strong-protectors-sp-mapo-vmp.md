# Playbook 02 · 强壳与私有验证（SP A02 / MAPO A03 / VMP / Themida / WebZCM A06）

> 提炼自案例：`SP`、`YonghengZhengban_Huiyue`、`autoKaipao_kk2610290`、`XG_AutoActive`。

## 1. 风控红线（动手前必看）
> [!CAUTION]
> **SP / SVMProtect（A02 / P02）严禁直接用 `ig5_dbg` / x64dbg 附加主程序！**
> SProtect 服务端带 `DbgBanCard` / `DbgBanPCSign` / `DbgBanIP` / `AutoBanSecond`，附加可能触发封卡封机。
> 动作顺序：**先黑洞验证域名或全程断网 → 用外部内存 `pe-sieve` / `MiniDumpWithFullMemory` dump → 静态分析 dump 件**。

## 2. 硬指纹识别
| 类型 | 硬指纹（不靠 DIE 单一结论） | 判定点层级 | 首选路线 |
|---|---|---|---|
| **SP 双壳 (A02 / P02)** | `.svmp1`–`.svmp5`、`RawSize=0`、入口落 `.svmp3`、熵 7.7–8.0；`CardInfo`/`ForbidLogin`/`UnBindCount`；内嵌 `SProtect_Update` | 服务端 + 壳内 | **先 dump 再静态读**（不附加调试器） |
| **MAPO 麻婆 (A03 / P04)** | DIE 常**零命中**！靠 `.mapo`×2 + `.mapo2`、`.text RawSize=0`、`.rsrc` 明文 `MapoEngine Professional v2.2.0`、`licvip*.maposafe.com` | VM 内单函数虚拟化 | 有真卡走轨迹录制；无真卡做定性后及时止损 |
| **Themida 3.x (P03)** | `.themida` `RawSize=0` + `.boot` 熵 ~7.95 + 每 DLL 导入表仅剩 1 项 | 壳内 | 先看是否套了服务端验证（如 WebZCM），有则跳过脱壳直取协议 |
| **WebZCM (A06)** | 私有 TCP `:65500`、帧头 `a5a6` + `u16 小端长度` + `0000 b6c4` + `u16 类型` + 载荷 + 帧尾 `b1b2`、`mnq.dll`（即改名 `WebZCM.dll`，88 导出） | **100% 服务端** | **绝对不要 patch 客户端**；走协议抓帧、中继/重放或换导出桩 |
| **QP 量子 (A01)** | `VMProtectBeginUltraLockByKey` + `VMProtectSetSerialNumber` + RSA4096/8192 + `VMPSerialData` | 本地授权锁 | 攻坚点是 VMP 授权锁，不是网络层（参见 `../flows/flow-04/`） |

## 3. 实战战术要点
1. **“先 dump 再谈脱壳”**：`pe-sieve` realigned dump（可产 20–100 MB 可静态读镜像）配合 `MiniDumpWithFullMemory`，比反复跑动态省一个量级且避开反调试。
2. **扫“明文结果码目录”**：很多商用验证 SDK 把结果码→界面文案映射留在内存 GB18030/UTF-16 明文区（如 SP 的 35 条文案），扫出来等于直接拿到全部分支（到期/封停/换绑/在线上限/试用/心跳掉线）。
3. **归属判定交叉三路**：**服务端表结构字段名** ↔ **协议 JSON/字段名** ↔ **UI 控件名**，三路对齐才下归属结论。
4. **私有协议识别两板斧**：
   - **裸 IP 无 TLS 流量**：用 `pktmon` 或 `AF_INET SOCK_RAW + SIO_RCVALL` 抓载荷；长度字段要同时解释多条不同长度帧才算自洽（如小端 `58 01`=344=`352-8`、`48 00`=72=`80-8`）。
   - **ECB 指纹**：同帧内出现重复的 16 字节密文块 → 必为 ECB（或固定 XOR），CBC/CTR 正常不会重复。
5. **MAPO v2.2.0 止损判据**：若发现 `MessageBoxW` 返回地址前 5 字节非 `call`（VM 伪造压栈）、`VirtualAlloc` RWX 工作区同进程/RPM 读取均挂死且弹窗后变 `MEM_FREE`、且无真卡 → 明确记录“三条硬约束叠加”，转为持卡轨迹路线或诚实报告阻塞。
6. **VMP 3.12.0 `File corrupted!` 自校验绕过（4 字节 CRC32 线性补偿）**：
   - 适用场景：仅修改**未虚拟化区域**的少量字节（如 URL/明文跳转/字符串），但一改就触发 `File corrupted!` 弹窗。
   - 硬特征：256 项查表按 `stored[i] = std_table[i] ^ mask` 加盐存储，运行时查表后再 `xor reg, mask` 抵消；核验 `table[0] ^ mask == 0` 且 `table[0x80] ^ mask == 0xEDB88320`，说明底层仍是标准 IEEE 802.3 反射 CRC32。
   - 最短路径：**不用追进 VM 找比较分支**，直接在同一个校验窗口的 4 字节空闲冗余区（如 DOS stub / 段尾 padding）用 GF(2) 高斯消元算出 4 字节补偿值，一次性骗过所有同时覆盖修改点与补偿区的 CRC32 暗桩（完整脚本见 `../flows/flow-02/vmp.md`）。
   - **边界**：只绕过固定窗口标准 CRC32，**不涉及脱壳或核心逻辑去虚拟化**；若存在不含补偿区的局部校验或 SHA/签名校验仍会触发。
7. **VMP 3.12.0 纯外壳 OEP 与脱壳跨机崩溃排查**：
   - **找 OEP**：x64 `NtProtectVirtualMemory` SSN=`0x50`，但 VMP 3.12.0 大量使用手写 **direct syscall** 绕过 `ntdll` 入口断点；需采用两层观察（`ntdll` 入口未命中时，监测代码内容变化 + 页面转为 `PAGE_EXECUTE_*` + 在恢复范围设执行停点抓首次执行 `RIP`）。
   - **脱壳后“本机能跑、换机/重启就崩”二分法**：先记四要素（实际基址、故障 `RIP`、访问类型、被访问地址）——指向旧基址 **EXE 内部地址槽** = 缺/坏 **`.reloc`（`DIR64`）**；指向旧进程**外部 DLL 函数地址**（如 `FlsGetValue`）= 漏修 **IAT**。
   - **边界**：仅针对纯外壳层（不含 VM OEP、不含 SDK 源码虚拟化与去虚拟化）。
8. **VMP 3.12.0 IAT 跳板仿真归因与虚化入口 Native Shim 接管**：
   - **IAT 跳板本质**：`FF 25 <iat>` 被替换为 5 字节 `E8 rel32`，内部是短前缀（保存现场 → `add [esp], off` 读运行期已解密表项 → `± const` 得真实 API → 还原栈与寄存器跳转）；注意其中 `test`/`lea` 写标志位供 `jge` 使用，不能盲删。
   - **批量归因**：对 `.text` 落在保护代码区的 `E8 rel32`，用 **Unicorn 3 组带种子合成寄存器 + 独立合成栈 + 返回哨兵** 离线仿真归因（避免原进程上下文干扰或全 0 走错分支）。**避坑**：PyInstaller 冻结 Unicorn 易在 `mem_map` 附近报 `0xC0000409`，重仿真 worker 交给本机原生 CPython。
   - **虚化辅助入口**：遇少量被虚拟化的系统调用入口（如 `FindResourceExW` / `LoadResource`），不硬拆 VM，在 `.vmpfix` 放 **Native Shim**（5 字节相对 `JMP` 接管 + 运行时重算新 IAT `disp32`）。
   - **边界**：属于运行态外层重建（不翻译核心 VM handler），跨样本需重新分析保护代码范围与样本指纹。

## 4. 高频踩坑与避坑清单
| 踩坑现象 | 真实原因与正解 |
|---|---|
| `diec.exe` 报告“无壳”就当明文程序 | MapoEngine v2.2.0 不在老版 DIE 库中；必须人工核对**段名 + `.text RawSize=0` + 熵 + `.rsrc` 版本串** |
| 把 `FF 24 85`（`jmp [eax*4+disp32]`）全当 VM handler 调度器 | OpenSSL 错误码查表（如 68 项 `mov eax, imm32; ret`）高度撞脸；必须反汇编检查表项语义和 `disp32` 是否落在已映射段 |
| 抓包抓到明文 JSON 心跳（如 `Python-urllib`）当成样本通道 | 可能是机器上旁路进程流量；务必按进程/端口/PID 归属核对 |
| 坐标点击登录按钮无效，或看到「禁止登陆」以为是登录键 | 可能被前景背景层控件遮挡，改用 `SendMessage(btn, BM_CLICK=0xF5)`；「禁止登陆」常为禁用态提示控件 |
| `MemoryAccessMonitor` 监控整个加密段导致目标挂死 | page guard 风暴；缩小页范围或改钩具体 API |
| 对 WebZCM 改 `ui.config` 或 hosts 指本地 | `ui.config` 只影响回填；裸 IP `:65500` 无 DNS，hosts 无效；改走 WinDivert DNAT 或虚拟机 iptables |

## 5. 深入案例参考
- `../cases/SP.md`（pe-sieve dump + 明文结果码目录 + 内嵌 `SProtect_Update` + 破坏性缺失 API 评估）
- `../cases/YonghengZhengban_Huiyue.md`（MapoEngine v2.2.0 定性 + OpenSSL 误判证伪 + 止损）
- `../cases/autoKaipao_kk2610290.md`（Themida 3.x + WebZCM 65500 协议还原 + ECB 判定）
