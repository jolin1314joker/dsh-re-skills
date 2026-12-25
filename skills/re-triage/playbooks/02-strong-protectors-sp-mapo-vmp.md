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
