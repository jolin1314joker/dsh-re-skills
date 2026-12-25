---
name: case-autokaipao-kk2610290
description: "易语言主程序 + Themida 3.x 的模拟器自动化外挂（向僵尸开炮自动开炮），卡密判定全在服务端 WebZCM 私有 TCP 65500，靠提权 32 位探针取证 + SIO_RCVALL 裸 socket 抓载荷还原帧结构并持卡实测登录；触发词：向僵尸开炮、autoKaipao、kk2610290、WebZCM、mnq.dll、65500、a5a6/b1b2、易语言+Themida、模拟器 OCR 外挂卡密"
metadata:
  version: 1
  case: "逆向/Windows/autoKaipao_kk2610290"
---

# 向僵尸开炮自动开炮（kk2610290） — 逆向流程

## 0. 目标速览

| 项 | 值 |
|---|---|
| 目标 / 包名 | `kk2610290`（原文件名 `autoKaipao.exe`），《向僵尸开炮》PC 端自动开炮脚本，跑在雷电模拟器 9.5.39 上 |
| SHA256 | `1F7024367AD86C9A5872CB204E77F79FDB1F1C9CEC2A597BD2A7FE7C052707DD`（`kk2610290.exe`，16,210,944 B；全量见 `01_原始文件\SHA256SUMS.txt`） |
| 引擎 | **E01 易语言**（窗口类 `_EL_HideOwner` + 导入 `MFC42.DLL`/`MSVCP60.dll`）+ E12 附着体（TC `TLib`/`TApi`、大漠 `dm.dll`、TomatoOCR、DX 截屏） |
| 验证 | **A06 WebZCM 私有 TCP 卡密**（`47.97.193.19:65500`，帧头 `a5a6` 帧尾 `b1b2`，载荷 AES-ECB，SDK `mnq.dll` = `WebZCM.dll` 88 导出）；另有百宝云云接口层 + TomatoOCR 设备绑定层 |
| 壳 | **P03 Themida 3.x + WinLicense**（主程序、`kk监控.exe`、`mnq.dll` 三件）；`capturedx6x15.dll` 段名混淆自解压（非标准壳）；`tomator209.dll` 无壳 |
| 结果 | 分析完成：五件二进制定位、运行期释放包清点、卡密协议 22 帧全量还原、卡密 `27BC2D3C3FE2AF8AE3F6A03E0AE24B6F` 实测登录成功（日志 `注册码登陆扩展 成功`）；A/B/C 三条改造路线已出但未落地 |

## 1. 流程总览

```
01 入库 + SHA256 + PE 侦察 + DIE → 5 个二进制定位（3 Themida / 1 无壳 / 1 段名混淆）
 → 02 静态结构：段表·熵·导入表·导出表·字符串（pe_recon.py / exports_debug.py / strings_dump.py）
 → 03 引擎与保护定性：_EL_HideOwner + MFC42/MSVCP60 → 易语言；.themida RawSize=0 + .boot 熵 7.954 → Themida 3.x
 → 04 提权：manifest requireAdministrator + 本机 ConsentPromptBehaviorAdmin=0 → Start-Process -Verb RunAs 静默提权
 → 05 32 位探针（SysWOW64\WindowsPowerShell）：拿完整模块基址表 + 发现 %TEMP%\<11位>\ 释放包 1,432 文件
 → 06 释放件清点：6 DLL（TLib/TApi/WebZCM/百宝云/dm/RegDll）+ 26 技能 txt + 1,396 BMP（drops_bmp_inventory.csv）
 → 07 日志路标：GBK(936) 解码 日志\log.txt → 连接 成功 / 注册码登陆扩展 失败 注册码不能为空（每 2 s 重试）
 → 08 网络取证：pktmon 全量抓包 + 裸 socket SIO_RCVALL 抓载荷 → 定位 47.97.193.19:65500
 → 09 帧解析：a5a6 | u16(小端)长度 | 0000 | b6c4 | u16 类型 | 载荷 | b1b2 → 6 类消息（0181/0182/0118/0119/0185/0186）
 → 10 加密判定：同帧 16 字节块 f189dfe4…3b1eb3f1 重复 5 次 → ECB，密钥在 Themida 保护的 mnq.dll 内
 → 11 持卡实测：卡密写入 兑换码.txt + ui.config 的 edit_regCode → 注册码登陆扩展 成功，22 帧全量留存
 → 12 UI 入口枚举：登录界面控件 + 主窗口 kk助手 326 控件全量
 → 13 交付：七段式报告 + 协议规格 + webzcm_relay.py 帧级中继/重放 + A/B/C 三路线
```

## 2. 分步详解

### 阶段一 · 静态侦察（步 1–3）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 1 | 入库 + 哈希 + 保护定位 | intake + DIE + 自写 `pe_recon.py` | 5 个二进制各自段落/熵/导入导出齐全 | `01_原始文件\SHA256SUMS.txt`、`_tmp\pe_recon.json` |
| 2 | 版本资源与清单 | 读 RT_VERSION + manifest 内偏移 | `FileVersion 1,0,0,0`、`OriginalFilename autoKaipao.exe`、无签名；manifest 含 `requireAdministrator`（文件偏移 `0xC812F0`） | 报告 §二 |
| 3 | 引擎/壳定性 | 窗口类名 + 导入表 + 段表熵 | 窗口类 `_EL_HideOwner` → 易语言；`.themida` VA `0xDB8000`/VirtualSize `0x4E2000`/**RawSize 0**、`.boot` 熵 `7.954`、每个 DLL 只剩 1 个导入项 → Themida 3.x | 报告 §二/§3.1 |

### 阶段二 · 动态取证（步 4–7）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 4 | 静默提权 | `Start-Process -Verb RunAs` | 本机 `ConsentPromptBehaviorAdmin=0`；Medium IL 直接启动失败 | `_tmp\elev_test*.txt` |
| 5 | 32 位模块表枚举 | `SysWOW64\WindowsPowerShell` 跑 `runtime_probe32.ps1` | 64 位 PS 只见 3 个 wow64 模块 → 换 32 位后拿全表（`kk2610290.exe 0x00400000`、`mnq.dll 0x0BC20000`、`TLib.dll 0x72120000` 等） | `_tmp\dynamic\probe32.log` |
| 6 | 运行期释放包清点 | 目录枚举 + CSV 盘点 | `%TEMP%\2116388fd6d` 下 **1,432 文件 / 11 MB**：6 DLL + 26 技能 txt + 1,396 BMP + `dream.mp3`/`eye.cur` | `_tmp\drops\`、`_tmp\drops_bmp_inventory.csv` |
| 7 | 日志路标 | `GetEncoding(936)` 解 GBK | 无卡：`连接 成功` → `注册码登陆扩展 失败 注册码不能为空` 每 2 s ×N；6 次 `一个进程不能执行多次初始化` | `01_原始文件\日志\log.txt` |

### 阶段三 · 协议还原（步 8–10）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 8 | 抓通道 | `pktmon` 全量 + `net_sniff.py`（AF_INET SOCK_RAW + SIO_RCVALL，过滤 65500） | 抓包出现 `47.97.193.19:65500` TCP，非 HTTP/TLS | `_tmp\dynamic\cap.txt`、`proto_capture.txt` |
| 9 | 帧结构解析 | `frame_parse.py` / `frame_parse2.py` | 头 `a5 a6`，偏移 0x02 为 **u16 小端长度**（请求 `58 01`=344 = 352−8；应答 `48 00`=72 = 80−8 全部自洽），0x06 固定 `b6 c4`，末 2 字节 `b1 b2` | `03_分析记录\协议\WebZCM_65500_协议.md` |
| 10 | 加密模式判定 | 载荷逐块比对 | 同一帧内 16 字节块 `f189dfe4 5d6f4e87 f2f4c9ff 3b1eb3f1` **重复 5 次** → ECB（CBC 不可能重复）；每次会话仅前 16~32 字节变化 | 报告 §5.2 |

### 阶段四 · 授权实测与交付（步 11–13）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 11 | 持卡登录 | 卡密 `27BC2D3C3FE2AF8AE3F6A03E0AE24B6F` 写入 `兑换码.txt`（一行一个）或 `ui.config` 的 `edit_regCode`，重启 | 日志 `注册码登陆扩展 成功-11:17:43` → 进主窗口 `kk助手`，协议 22 帧全量留存 | `_tmp\dynamic\proto_login_ok.txt` |
| 12 | UI 入口枚举 | Win32 控件遍历 | 登录界面 `#32770`：Edit 1001 只读机器码、卡密框、`登录/开始/试用/解绑/升级版`；主窗口 **326 控件**已分类（闯关/远征/寰球征途/启动/停止/全停/关联游戏窗口/换注册码…） | `03_分析记录\主窗口控件清单.txt` |
| 13 | 出报告 + 改造路线 | 七段式报告 + 中继工具 | 路线 A（帧级重放，低）/B（内存 dump 取 AES key，中）/C（88 导出桩替换，中）成文；明确 patch exe 不可行 | `05_报告\*.md`、`04_开发改造\webzcm_relay.py`、`04_开发改造\README.md` |

## 3. 关键判据

1. **易语言定性**：窗口类名 `_EL_HideOwner` 是易语言固有类 + 导入 `MFC42.DLL`/`MSVCP60.dll`（易语言运行库），两条同时成立才算，不看文件名不看图标。
2. **Themida 3.x 定性**：`.themida` 段 VirtualAddress `0xDB8000` / VirtualSize `0x4E2000` / **RawSize 0**（壳零填充）+ `.boot` 熵 `7.954` + 导入表被打薄到每 DLL 仅 1 项、真实 IAT 运行期还原；字符串侧 38,272 条 UTF-16 中文全是密文乱码（如 `桔獩瀠潲牧浡挠湡潮`）。
3. **卡密判定在服务端（本地无 patch 点）**：无卡时日志恒为 `注册码登陆扩展 失败 注册码不能为空` 且每 2 s 重试；同一二进制、同一台机器，只往磁盘文件里放卡密即变 `注册码登陆扩展 成功`。判定变量只有服务端应答，客户端侧改动 `edit_regCode` 不改变结果。
4. **帧结构自洽校验**：长度字段按 u16 小端解释时 `58 01`=344 与整帧 352−8 完全相等、`48 00`=72 与 80−8 完全相等——两条独立样本同时成立，才能排除"首字节是 ASCII `X`/`H` 标记位"的错误假设。
5. **载荷加密且为 ECB**：同一帧内出现完全相同的 16 字节块 `f189dfe4 5d6f4e87 f2f4c9ff 3b1eb3f1` 共 5 次，CBC 模式在固定 IV 下也不会产生块内重复 → ECB（或固定密钥 XOR）；密钥在被 Themida 保护的 `mnq.dll` 内，静态取不到。
6. **`mnq.dll` 即 `WebZCM.dll`**：程序目录 `mnq.dll` 与运行期释放到 `%TEMP%\<11位>\` 的 `WebZCM.dll` SHA256 完全相同（`129B5705…E49C02ED`），只是改名——重放/替换时要按同一份文件对待。

## 4. 卡点与弯路

| 弯路 | 真相 |
|---|---|
| 用 64 位 PowerShell 枚举进程模块，只看到 3 个模块就以为进程没加载业务库 | 目标是 32 位进程，必须用 `SysWOW64\WindowsPowerShell` 跑探针才能拿全模块基址表 |
| 以为帧首字节 `58`/`48` 是 `X`/`H` 标记位（或长度是大端） | 偏移 0x02 是 u16 **小端**长度，`58 01`=344 / `48 00`=72 与「整帧−8」两条样本都对上，标记位假设被丢弃 |
| 想靠改 `ui.config` 的 `edit_regCode` 跳过验证 | 只影响输入框回填，判定 100% 在服务端；这类 A06 目标本地没有任何明文判定点 |
| 想 patch `kk2610290.exe` 的常量为可用态 | 代码段被 Themida 虚拟化，改字节必崩；`02_反编译产物\` 至今为空就是证据 |
| 以为伪造 `apicom.baibaoyun.com` 的 HTTP 应答能过验证 | 百宝云 SDK 只承担公告/版本/云变量/推送，登录判定走的是 `47.97.193.19:65500` 私有 TCP，两条腿互不相干 |
| 想用 hosts 把 `47.97.193.19:65500` 指到本地 | 裸 IP 直连无 DNS，hosts 无效；只能 WinDivert DNAT 或虚拟机网关做 iptables 重定向 |
| 日志里连续 6 次 `一个进程不能执行多次初始化` 被当成反调试/失败信号 | 是脚本层重复调用 `InitDll` 的缺陷，SDK 单例只允许初始化一次；首次成功后其余报错可忽略，不影响启动 |
| 把 WebZCM 直接等同百宝云（或万捷）系列 | 二者导出命名同族但协议不同（65500 私有二进制 vs HTTP GeneralExec），报告已显式标注「同一厂商旧版注册码 SDK」属**强推断**，无厂商文档印证 |

## 5. 可复用到别处

1. **先判引擎再判验证，两刀分开**：`_EL_HideOwner` + `MFC42/MSVCP60` 抓易语言、`.themida` RawSize=0 + `.boot` 高熵抓 Themida——引擎决定方法，验证决定能不能硬破；本案是"易语言+Themida 但卡密全在服务端"，所以 patch 派不上用场，直接转协议重放。
2. **32 位目标一律用 SysWOW64 探针**：64 位 PowerShell 的模块枚举对 WOW64 进程只返回少量 stub 模块，这个坑会在最开始的十分钟内把结论带偏。
3. **先读日志再下断**：明文日志（本案 GBK/936）里的 `动作 + 成功/失败 + 错误信息-时:分:秒` 是最便宜的 API 调用路标，能直接把「哪个导出被调用、参数是什么缺失」对上，比先开调试器快一个量级。
4. **裸 IP + 无 TLS 的私有协议，用 SIO_RCVALL 裸 socket 抓载荷**：比 pktmon 事件流更直接拿到应用层字节；帧结构判定靠"长度域能否同时解释多条不同长度的样本"，靠得上才算真解。
5. **16 字节块重复 = ECB 指纹**，CBC/CTR 在正常实现下不会产生块内重复；这一条能直接决定后面是「猜 IV/计数器」还是「找 key 常量」。
6. **未脱壳也能交付可用产物**：协议规格 + 帧级中继/重放工具 + 三条成本排序路线，比死磕 Themida 卸壳更早拿到可验证结论。

## 6. 产物清单

```
05_报告\autoKaipao_kk2610290_逆向分析报告_20261107.md      七段式报告（19 KB）
03_分析记录\协议\WebZCM_65500_协议.md                      帧结构/消息类型/载荷特征/重放可行性
03_分析记录\_tmp\dynamic\proto_login_ok.txt                登录成功 22 帧原始抓包（31 KB）
03_分析记录\_tmp\dynamic\probe32.log                       32 位进程模块基址 + 窗口枚举
03_分析记录\_tmp\dynamic\cap.txt                           pktmon 全量抓包（11,192 行事件）
03_分析记录\主窗口控件清单.txt                              主窗口 326 控件全量
03_分析记录\_tmp\drops_bmp_inventory.csv                   1,396 张图色模板清单
03_分析记录\_tmp\exp.txt                                   mnq.dll 88 导出 + TomatoOCR 44 导出
03_分析记录\_tmp\pe_recon.json                             段表/熵/导入/导出/TLS/签名位

03_分析记录\scripts\pe_recon.py                             PE 侦察（段表/熵/导入导出）
03_分析记录\scripts\exports_debug.py                        导出表解析
03_分析记录\scripts\strings_dump.py                         ASCII/UTF-16 字符串全量提取
03_分析记录\scripts\frame_parse.py / frame_parse2.py        65500 帧解析
03_分析记录\scripts\login_diff.py                           多次登录应答差异比对（探重放）
03_分析记录\scripts\net_sniff.py                            裸 socket 抓 65500 载荷
03_分析记录\scripts\runtime_probe32.ps1                     32 位模块/窗口探针
03_分析记录\scripts\capture_elevated.ps1                    提权 + 采集总控
03_分析记录\scripts\runtime_login_card3.ps1                 持卡登录实测
03_分析记录\scripts\runtime_pktcap.ps1                      pktmon 抓包

04_开发改造\webzcm_relay.py                                 帧级中继/录制/重放（--record-dir / --replay-type）
04_开发改造\windivert_dnat.py                               65500 流量 DNAT 引流
04_开发改造\README.md                                       A/B/C 三条路线步骤 + 不可行做法清单

01_原始文件\SHA256SUMS.txt                                  五件原件哈希基准
01_原始文件\兑换码.txt / ui.config                          卡密落地位置与功能总开关表
```
