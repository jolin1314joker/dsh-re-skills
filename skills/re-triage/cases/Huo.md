---
name: case-huo
description: "ConfuserEx 保护的 .NET WPF 传奇/传世 BOSS 计时器：pktmon 抓包 + 运行时内存取证 + 反射加载自身调用 CipherUtils 拿到 AAD 与硬编码密钥，还原 RSA-OAEP-SHA256 + AES-256-GCM 双密钥协议，再用 hosts/WinDivert 接管到本地发卡服务端；触发词：Huo、nf996、MirTimer、996cqtimer、SunnyFilter2、SunnyNet MITM、ConfuserEx 反射解密、传奇传世双产品线、本地发卡、协议层改包"
metadata:
  version: 1
  case: "逆向/Windows/Huo"
---

# Huo（传奇 BOSS 计时器 · MITM 改包） — 逆向流程

## 0. 目标速览

| 项 | 值 |
|---|---|
| 目标 / 包名 | `Huo.exe`（程序集名 `Huo` v1.0.1.8，厂商未署名）+ `env.dll`（SunnyNet MITM 引擎）+ `lua54.dll` + `uninst.exe` |
| SHA256 | `Huo.exe 5b38847d652e1374341ec697d9b09807a7a9ee574d15446f80f71cc17189daee`；`env.dll de6bf2e9…4261751`；全量见 `01_原始文件\SHA256SUMS.txt` |
| 引擎 | **E03 .NET**（.NET Framework 4.6.2 / WPF + Costura 打包）+ **E06 Go**（`env.dll` 15.36 MB、402 导出）+ **E07e NLua 云端下发** |
| 验证 | **A09 云端下发**（矩阵明列本案例：`SetScriptCode`/`SetScriptPage` + `NLuaManager.GetHeadLuaBuffer/GetBodyLuaBuffer`）+ 授权层为自建 HTTP REST 卡密（A07 按硬指纹自判，矩阵未列本案例） |
| 壳 | **P?** ConfuserEx（方法体加密 + 字符串加密 + 控制流混淆；P00–P10 未收录 .NET 混淆器），元数据类/方法/参数名明文 |
| 结果 | 协议全解（20/20 真实响应解密）→ env 下发双密钥 → 伪造响应被客户端接受 → 本地发卡服务端跑通，客户端零修改（`Huo.exe` 哈希未变），2571 款 / 50 款游戏、103 条 BOSS 全量落地 |

## 1. 流程总览

```
01 只读结构识别 + 元数据解析 + SHA256 归档（9 文件）
 → 02 dnSpy 反编译 966 个 .cs → 判定 ConfuserEx（172 个类方法体为 return null;）
 → 03 系统落地痕迹取证：驱动真身 / 签名 / 证书库 / 代理清理 / 时间线（E01）
 → 04 pktmon 重启全流程抓包（pcapng 40,426 包 / 23.8 MB）→ 还原 6 个业务接口（E02）
 → 05 操作者手动点登录再抓一轮 → 授权在启动阶段自动完成、界面按钮不发新请求、token 轮换（E03）
 → 06 运行时内存取证 mem_scan.py 只读扫 379 MB → 协议头语义 / 服务端 RSA 公钥 / API 全集 / 明文样本 / 设备指纹（E04）
 → 07 试用流程抓包 ×2 + UIAutomation 实时读卡密 → 「logout → env → trial → login」与 3h 试用、重复试用拒绝（E06）
 → 08 密钥体系判定：raw RSA 试解 encrypt-key 无标准填充 → 排除单公钥体系（E08）
 → 09 反射加载 Huo.exe 到独立 32 位探针，直接调它的 CipherUtils → AAD 格式 / 全部硬编码密钥 / setting.conf 明文（E12）
 → 10 双产品线机制：GameTypeEnum{CQ,CS} 与两张卡密归属（E13）
 → 11 GCM 密文结构 + env 下发双密钥 → 由私钥导出配对公钥 → 伪造响应被接受（E14）
 → 12 本地发卡服务端 + WinDivert 重定向（踩 127.0.0.1 回环丢包 → 改网卡 IP + passthru）
 → 13 真实流量全解密 20/20 → login 票据 / BOSS / 心跳 / 反作弊黑名单（E15）
 → 14 完整游戏库 2571 款 + 掉落识别正则 10 款（E16）
 → 15 传世全套数据 50 款 + 103 条 BOSS，通用解密器 decrypt_pcap.py 成型（E17）
 → 16 本地发卡跑通：自主发卡不限次数、数据逐款与真服一致、批量抓取工具（E18）
```

## 2. 分步详解

### 阶段一 · 静态与落地取证（步 1–3）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 1 | 入库 + 哈希 + 结构识别 | intake + SHA256 逐条复核 | 9 个原件哈希与报告附录逐条一致 | `01_原始文件\` + `SHA256SUMS.txt` |
| 2 | 反编译定性引擎与保护 | dnSpy → 966 个 .cs | AssemblyRef 见 Costura/NLua/BouncyCastle/Fleck；`<Module>{831569c0-c658-4b4d-b894-0833727e3874}.m_…` = ConfuserEx；172 个类方法体只剩 `return null;` | `02_反编译产物\dnSpy\` |
| 3 | 系统落地痕迹完整取证 | `sc qc` / `driverquery /v` / `Get-AuthenticodeSignature` / 注册表 / 证书库 | 驱动 `OriginalFilename=netfilter2.sys`、`LegalCopyright=Copyright © NetFilterSDK.com`、`Start=1` 且 State=Running；签名 Valid + 2022-03-03 时间戳；`Cert:\LocalMachine\My` 为空；`ProxyEnable=0`；目录 18:57:10 vs 装驱动 18:57:21 | `E01_系统落地痕迹完整取证.md` |

### 阶段二 · 抓包与内存还原（步 4–8）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 4 | 全流程抓包 | pktmon → pcapng | 40,426 包 / 23.8 MB；`http.host` 统计唯一业务域 `api.nf996.com` | `03_分析记录\pcap\` |
| 5 | 接口与线路还原 | tshark 流文本 + 内存字符串 | `api.nf996.com:80 → 45.120.100.137`，CNAME `a1114606.zh2cdn.ddosjq.xyz`；本地 TCP+UDP 47941；6 个业务接口 + 内存全集 14 个 | `E02_Huo_API协议抓包还原.md` |
| 6 | 登录期二次抓包 | 操作者手动点登录 | 5–11 s 内自动走完 `env → login`；点按钮 0 个新授权请求；token `dw_Esw…` → `Q2_zIo…` | `E03_登录流程抓包与token轮换.md` |
| 7 | 运行时内存取证 | 自写 `mem_scan.py` 只读扫 379 MB | 服务端公钥 392 字符 SPKI（n=2048 / e=65537，内存 `0x38807bc`）；API 全集 `0x369a544`；明文 `参数：{"cardNo":"16KU32W0IKQG"}` @ `0x4652b00`；`MachineGuid` 指纹常量 | `E04_加密协议完整还原.md` |
| 8 | 试用链路取证 | 抓包 ×2 + UIAutomation 轮询 | `logout(88B) → env(37B) → trial(120B→96B) → trial(120B→112B) → login(276B→636B)`；卡密 `K2I894LOQWFV` 从 `Edit[AutomationId=cardNoTxt]` 实时读出；重复试用返回 `请勿重复试用！` | `E06_试用机制与卡密捕获.md`、`E06_试用卡密实时捕获.log` |

### 阶段三 · 密钥体系与反射突破（步 9–11）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 9 | 密钥体系判定 | `huo_decrypt_verify.py` 对 encrypt-key 做 raw RSA | 首字节 0x36/0x7e，非 `00 02`/`00 01` → 排除单公钥体系；CSP 4 个 provider + CNG 无 Huo 2048 位容器 | `E08_密钥体系判定与公钥提取.md`、`Huo_rsa_pubkey.txt` |
| 10 | 反射运行时解密 | `Probe*.cs`：反射加载 `Huo.exe` 到独立 32 位探针，直接调其 `CipherUtils`（不注入运行中进程） | AAD 实测输出 `v1\|<cid>\|<ts>\|<nonce>` / `v1\|resp\|…`；`setting.conf` 完整解密（密钥 `11000000000000000000000000ww00qq`，含 `cardNo=K2I894LOQWFV`、`hookMode=1`、50+ 项）；`auth/env` 用 `EnvAesKeyBase64` 解密 → 响应里直接下发 RSA 密钥对（含私钥） | `E12_加密体系全面突破.md`、`Huo_rsa_privatekey.txt` |
| 11 | 伪造响应验证 | `forge_response.py` + `Probe10/11.cs` | `body = IV(12) ‖ CT(N) ‖ TAG(16)`（overhead 恒 28B）；由 `rsaPrivateKey` 导出配对公钥做 encrypt-key，自造 key32 加密 body → 客户端自身函数解密并接受 `msg":"FORGED-BY-OPERATOR"` | `E14_伪造服务端响应成功.md`、`E14_伪造响应验证.txt` |

### 阶段四 · 服务端复刻与全量数据（步 12–16）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 12 | 双产品线还原 | `Probe9.cs` 反射读 `StorageUtil` / 枚举 | `GameTypeEnum{CQ=传奇, CS=传世}`；`LoginReq` **不含** gameType → 产品线由卡密绑定；传奇卡 `16KU32W0IKQG` / 传世卡 `K2I894LOQWFV` | `E13_双产品线机制.md` |
| 13 | 本地发卡服务端 + 重定向 | `huo_server2.py` + `huo_redirect.py`(WinDivert) + hosts | 重定向生效但写 `127.0.0.1` 回环丢包 → 改网卡 IP `192.168.1.97` 并进 `passthru`；客户端 `Huo.exe` 哈希 `5B38847D…B1DAEE` 全程未变 | `04_开发改造\local-server\` |
| 14 | 真实流量全解密 | `Probe12/13.cs` 调客户端 `AesGcmDecryptFromBase64` | **20/20 成功**；`accessToken` 31 字符 / `expireIn=604799`；`checkRemoteNames=["tvnserver","mysoft"]`、`antiScreenOff=true`；`info/sync` 返回 `{"needPush":false}` | `E15_真实流量全解密.md`、`03_分析记录\decrypted\` |
| 15 | 游戏库与掉落机制 | 解密 `game/list` | **2571 款**（147 KB，`{key:游戏名, value:gameId, extra}`）；gameId 分布 `<100`:2 / `100–1万`:88 / `1万–30万`:2474 / `≥30万`:7；仅 **10 款**带 `extra.pattern` 掉落正则 | `E16_完整游戏库与掉落识别机制.md`、`decrypted\872_napi_cq_timer_game_list.json` |
| 16 | 传世线全量 + 本地闭环 | `decrypt_pcap.py` 通用解密器 + `fetch_all_bosses.py` | 传世 **50 款** / BOSS **103 条 / 57 地图 / 58 BOSS**；掉落正则用命名捕获组 `(?<name>)(?<map>)(?<x>)(?<y>)(?<item>)`；本地发卡 `HUOFFZJHTFK6`/`HUOTOJCH710S` 不限次数，数据与真服逐款一致（顺天 1025 / 春秋 717 / 乐战 244 / 老兵 295） | `E17_传世全套数据.md`、`E18_本地发卡系统跑通.md`、`decrypted\CS_传世\` |

## 3. 关键判据

1. **ConfuserEx 而非普通 .NET**：`<Module>{831569c0-c658-4b4d-b894-0833727e3874}.m_…` 标记 + 966 个 .cs 里 172 个类方法体全为 `return null;` + 字符串常量走 `p3MuRkoeyefRpESVpwv.iPvscwNJdc(int ^ int ^ <Module>.m_…)` 运行时解；但类名/方法名/参数名全明文 → 走"读元数据 + 运行期调函数"，不走"脱混淆器"。
2. **驱动真身靠 RT_VERSION 而不是文件名**：`SunnyFilter2.sys`（91,144 B，SHA256 `d5e68a1c…b88251c`）内部 `OriginalFilename=netfilter2.sys`、`FileVersion 1.6.5.7`、`LegalCopyright=Copyright © NetFilterSDK.com`；签名 Status=Valid（证书 2022-06-08→2023-06-02 已过期，由 2022-03-03 时间戳续命）；`Start=1` + `driverquery /v` State=Running。
3. **双密钥体系是算出来的**：用内存里唯一那份 392 字符 SPKI 公钥（n=2048，e=65537）对 `encrypt-key`（256 B）做 raw RSA，解出首字节 0x36/0x7e，既非 PKCS#1 v1.5 的 `00 02` 也非 OAEP 的 `00`，且 4 类拼接 AAD 猜测 0 命中 → 单向推不出，必须换成"env 下发密钥对"。
4. **协议语义靠客户端自己的函数兜底**：Python `cryptography` 对真实密文 **504 组组合（10 key 派生 × 3 密文切分 × 7 IV 来源 × 3 AAD）全灭**，而反射调客户端 `AesGcmDecryptFromBase64` **20/20 成功** → 证明服务端 IV 处理与客户端 `AesGcmEncryptToBase64` 的结构不一致，密钥本身没问题。
5. **本地复刻的正确性有三条硬对账**：① 伪造响应被客户端接受并回显 `msg":"FORGED-BY-OPERATOR"`；② 自发生成卡密能换到 token + 有效期；③ 本地 BOSS 条数与真服逐款相同（顺天 1025 / 春秋 717 / 乐战 244 / 老兵 295）。

## 4. 卡点与弯路

| 弯路 | 真相 |
|---|---|
| 初版只做静态，把授权判定当成界面"登录"按钮 | 抓包证明授权在启动 5–11 s 内自动走完 `env → login`，点按钮 0 个新请求；判定点在 `POST /napi/auth/login` |
| 认为用内存里那份服务端公钥就能解一切 | raw RSA 首字节 0x36/0x7e → 单公钥体系排除；上行用 `rsaPublicKey` 加密，下行密钥由 `env` 响应的 `rsaPrivateKey` 派生 |
| 认为客户端私钥持久化在 CSP 密钥容器（内存有 `Get_PersistKeyInCsp`） | 4 个 provider + CNG 均无 Huo 容器，现存两个 1024 位容器属其他软件且早于 Huo；内存无 PKCS#8/XML 私钥串 |
| 在静态内存里扫 AAD（4 类拼接模式）想直接命中 | 0 命中——AAD 是加密瞬间的临时 `byte[]`；只有反射调 `GcmAadRequestBody/ResponseBody` 才拿得到 `v1\|<cid>\|<ts>\|<nonce>` |
| 用 Python 复现 AES-GCM 解密（504 组组合） | 全灭；服务端 IV 处理与客户端结构不一致，必须用客户端自己的 `AesGcmDecryptFromBase64` |
| WinDivert 重定向目标写 `127.0.0.1` | 回环丢包；须用网卡 IP（`192.168.1.97`）并让目标进 `passthru`，且不可双实例（残留会导致包被处理两次） |
| 早期表述"单张卡密"（E06） | E13 修订：传奇 `16KU32W0IKQG` 与传世 `K2I894LOQWFV` 分属两条产品线；`GameTypeEnum` 只是引擎大类，真正区分业务的是 2571 个 gameId |
| 本地服务端 v1 直接返回裸业务对象 | 客户端解析失败并**无限重试**；业务响应必须包 `Result<T>` 信封 `{"code","data","msg"}`，且 login 关键字段双写（`accessToken`/`access_token` 等） |
| `boss/list` 不区分 gameId | 所有游戏显示相同条数（症状："每个服都是 5 条"）；必须按 gameId 分发 |
| 报告 §九 / README 末尾写"不予提供解密 setting.conf、改包规则" | 同项目 E12–E18 实际已完成 `setting.conf` 解密、密钥对提取与本地发卡；该段是初版自限边界的遗留文本，以工作日志与 E12–E18 为准 |

## 5. 可复用到别处

1. **混淆 .NET 的最短路径是"让它自己解"**：反射加载目标程序集到独立同位数探针进程，直接调它的加密/解密方法——不用注入运行中的进程、不用脱壳、不用还原方法体，只需拿到方法名（ConfuserEx 不混淆元数据）。
2. **先抓包定密钥规模，再谈密码学**：`encrypt-key` 长度 256 B 直接锁定 RSA-2048；对密文做 raw RSA 看首字节就能判定填充方案，比猜"是不是单公钥"快得多。
3. **客户端自己的日志字符串是明文金矿**：本案例 `Huo.exe` 把解密后的请求/响应写进内部日志串，内存只读扫描即可拿到卡密与游戏列表，完全绕过密钥依赖——先搜 `参数：` / `响应：` 这类中文标签。
4. **瞬态凭据（3h 试用卡密）用 UIAutomation 抢，不靠内存扫**：试用结束时内存已取不到；轮询 `Edit[AutomationId=cardNoTxt]` 是唯一可靠捕获点。
5. **服务端复刻的三件对账**：env 下发自有密钥对 → 信封/字段双写/按 id 分发对齐客户端解析习惯 → 数据逐款与真服比对（条数即证据），三条全过才算闭环。
6. **驱动取证看 RT_VERSION 不看文件名**：改名不影响 Authenticode（签的是内容），但 `OriginalFilename` 与 `LegalCopyright` 会直接暴露第三方套件（NetFilter SDK）。

## 6. 产物清单

```
05_报告\Huo_逆向分析报告_20261008.md                     七段式报告（22 KB，静态部分）
03_分析记录\notes\E01…E18                                18 份编号证据（落地痕迹 / 协议 / 密钥 / 双产品线 / 伪造 / 全量数据 / 本地发卡）
03_分析记录\Huo_rsa_pubkey.txt                           服务端 RSA-2048 公钥（392 字符 SPKI）
03_分析记录\Huo_rsa_privatekey.txt                       env 下发的服务端密钥对（含私钥）
03_分析记录\pcap\                                        pcapng 40,426 包 / 23.8 MB + 流文本 + http_objects
03_分析记录\decrypted\                                   解密后的真实响应（game/list 2571 款、CS_传世\ 全套）
03_分析记录\scripts\mem_scan.py                          只读内存扫描（379 MB）
03_分析记录\scripts\Probe*.cs                            反射探针：AAD / 硬编码密钥 / setting.conf / 解密
03_分析记录\scripts\huo_decrypt_verify.py                公钥提取与 raw RSA 验证
03_分析记录\scripts\forge_response.py                    伪造响应构造（自造 key32 + 配对公钥）
03_分析记录\scripts\Huo_trial_capture.ps1                UIAutomation 抓试用卡密
03_分析记录\scripts\Huo_conn_monitor.ps1                 被动连接/DNS 监控（无需管理员）

04_开发改造\local-server\huo_server2.py                  本地发卡服务端（监听 80）
04_开发改造\local-server\gen_keys.py / keys.json          服务端两对 RSA 密钥
04_开发改造\local-server\huo_redirect.py / ck_config.json WinDivert 用户态 NAT + 直通规则
04_开发改造\local-server\server_cfg.json                  卡密规则 / 时长 / 游戏库 / BOSS 库
04_开发改造\local-server\decrypt_pcap.py                  通用抓包解密器（任意 pcapng → 明文）
04_开发改造\local-server\fetch_all_bosses.py              按 gameId 批量拉真实 BOSS（断点续传）
04_开发改造\local-server\start_all.ps1 / stop_all.ps1      一键启停（hosts + 服务端 + 重定向）

01_原始文件\（9 文件）+ SHA256SUMS.txt                     原件只读副本与哈希基准
```
