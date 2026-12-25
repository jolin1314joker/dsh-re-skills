---
name: case-jianghu-kaipian-gee
description: "GEE/V8M2 引擎传奇客户端的 Pak 逆向：Delphi ShortString 头 + 长度异或 0x60606060 的 zlib 块流，不解索引表按流顺序导出 3282 块（319 MB）；触发词 GEEPAK、GEEM2、V8M2、传奇客户端、Pak 解包、微端下载"
metadata:
  version: 1
  case: "逆向/Windows/JiangHu_KaiPian_GEE"
---

# 新江湖·开篇（GEE / V8M2 引擎）— 逆向流程

## 0. 目标速览

| 项 | 值 |
|---|---|
| 目标 / 包名 | `G:\江湖\新江湖·开篇.exe`（V8M2 / GEE 引擎传奇客户端），数据包 `XKOL\Data\*.pak` |
| SHA256 | 见 SHA256SUMS.txt（`01_原始文件/` 现为空，原件待补） |
| 引擎 | E02 Delphi / VCL（32 位 Delphi，`.0a` 段明文，5 路 switch 分派 5 种 pak 格式） |
| 验证 | A?（README 定位到 SMProtect 授权校验；矩阵内无 SMProtect 条目，指纹未取） |
| 壳 | P00（`.0a` 段明文可静态读，无壳特征） |
| 结果 | 部分成功：块体全量可解（3282 块 / 319 MB），**索引表未解** → 块无文件名与宽高 |

## 1. 流程总览

```
01 建目录 + README 索引卡（2026-10-31，状态：进行中）
 → 02 侦察：G:\江湖，XKOL\Data\*.pak，V8M2/GEE 引擎
 → 03 读 pak 头：1B 长度 + magic（07"GEEPAK3"/05"GEEM2"/07"GEEPAK2"）+ 20B 字段
 → 04 判"加密还是压缩"：NewopUI.Pak 内 78 9C 命中 577 处 → zlib，不是加密
 → 05 定块结构：60 60 60 60 + (compLen ^ 0x60606060) + zlib + F1 8F 49 48|49 + tag
 → 06 全量扫块（pak_extract.py，按流顺序）→ pak_blockmap.json（3282 块 / 319 MB）
 → 07 NewopUI 556 块导出 .raw，名 = 包名_序号_解压长
 → 08 引擎侧定位：.0a 段 0xd9be6a 五路 switch；分支 0xd9d924/0xd9d984/0xd9d9e4 调 0xb13a40/0xb13b2c
 → 09 08 处定性：SMProtect 授权校验（128 B + 20 B 材料，RSA/SHA1 尺寸），不是数据解密
 → 10 索引表混淆未解 → 绕开索引，行相似度枚举 16bpp 宽高（guess_w.py）
 → 11 raw → BMP（raw2bmp.py）；_preview 5 张，90600 B → 453×100 印证 16bpp
 → 12 微端抓包（pcapstat.py / pcapflows.ps1）：43.226.57.20:48165 + 9660 共 12 条长连接
 → 13 还原 40 字节请求帧与响应帧（zlib 载荷，path 含 XKOL\Data\*.pak）
 → 14 直连 48165 复现失败（10061）→ 端口需游戏会话授权，下载器未完成
```

## 2. 分步详解

> 该案例**无工作日志表、无 05_报告、notes 空**，本节动作全部来自 README + 落盘脚本。

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 1–2 | 建索引卡 + 目标侦察 | 归档脚手架、目录遍历 | README 状态行「进行中（pak 数据块已可解，索引表未解）」；`XKOL\Data\` 下 30+ 个 `.Pak` | `README.md` |
| 3–4 | 头解析 + 判压缩 | `pak_analyze.py`、`pak_pwd.py`、zlib 魔数计数 | 首字节=magic 长度；`0x0a` 起 20 B 同批 pak 一致；`78 9C` 出现 **577** 处 | `pak_pwd.py show/group` 输出 |
| 5–6 | 定块结构 + 全量解块 | `pak_extract.py`（`decompressobj().unused_data` 反算消耗长度） | 33 个 pak（blockmap 现 34 条）/ **3282** 块 / 解压 **319 MB** | `03_分析记录/pak_blockmap.json` |
| 7 | 单包块导出 | 同上 | NewopUI **556** 块，`raw_len` 与 `raw_per_px2` 双记 | `02_反编译产物/pak_extract/NewopUI/*.raw` |
| 8–9 | 引擎侧定位 + 定性 | 静态反汇编 `.0a` 段 | `0xd9be6a` 五路 switch 对应 5 种头标识；128 B + 20 B 材料为 RSA/SHA1 尺寸 → SMProtect 校验，非解密 | `02_反编译产物/seg_0a.bin` |
| 10–11 | 宽高推断 + 出图 | `guess_w.py`（16bpp、行间同值率取 top6）、`raw2bmp.py` | `len(buf)=w×h×2` 且 `rowsim` 最高；`p_90600_453x100.bmp`：90600 = 453×100×2 | `02_反编译产物/_preview/`（5 个） |
| 12–13 | 微端抓包 + 帧还原 | `pcapstat.py`、`pcapflows.ps1`、`capture*.ps1`，手解 40 B | 下载服 `43.226.57.20:48165`，主链 `:9660` 12 条长连接；`11 EE DD BB｜id｜EA 03 03 00｜offset｜pathLen｜路径` | 流统计输出 |
| 14 | 直连复现 | 裸 socket 重放 | 新建连接被拒 **10061** ⇒ 端口需会话授权 | — |

## 3. 关键判据

1. **不是加密**：`NewopUI.Pak` 内 `78 9C` 命中 577 处；真加密包里该魔数不会高频命中，且 `pak_extract.py` 能连续吃完整包无残渣。
2. **块长可还原**：长度字段为 `compLen ^ 0x60606060`；导出时以 `unused_data` 反算实际消耗字节，与尾部 `F1 8F 49 48|49` 对齐 —— 两者自洽即边界正确。
3. **格式族成立**：`GEEM2` / `GEEPAK2` / `GEEPAK3` 三种 magic 共用同一块结构，同一解析器跑通 3282 块、合计 319 MB。
4. **16bpp 位图**：`_preview/p_90600_453x100.bmp` 原始长度 90600 = 453 × 100 × 2；`2` 即 16 位色深，宽高是枚举验证出来的，不是猜。
5. **端口有会话门禁**：直连 `43.226.57.20:48165` 返 WinError 10061；抓包里该连接出现在 `:9660` 授权之后。

## 4. 卡点与弯路

| 弯路 | 真相 |
|---|---|
| 把 `0x0a` 起 20 字节当"pak 密码"，以为要先解密码才能读块（`pak_pwd.py` 就按"密码字段"命名，还带 `copy/set`） | 块体**没有密码**，就是 zlib；该 20 字节只走 SMProtect 校验路径（128 B + 20 B 材料），不参与数据解密 |
| 按"加密包"去找密钥/解密函数 | 577 处 `78 9C` + `decompressobj` 一次吃完整包 ⇒ 是压缩，`pak_extract.py` 里没有解密步骤 |
| 想先解索引表拿文件名/宽高再导块 | 索引表至今未解；只能按流顺序导出，产物名退化为 `包名_序号_解压长.raw` |
| 以为能直连 48165 按 offset 拉全量 pak | 10061 拒绝；需先由 `:9660`（12 条长连接）取得会话授权 |
| 期望每块都定出宽高 | `guess_w.py` 只给 top6 候选打分，`_preview` 只落地 5 张可读图；无索引就无法全量定尺寸 |

## 5. 可复用到别处

- **先证伪"加密"**：拿到未知容器先数压缩魔数命中密度，比先找密钥便宜一个数量级 —— GEE 系 pak 就是被"PAK"名字吓出来的假加密。
- **Delphi 数据格式头认法**：`长度字节 + 大写串`（`07 "GEEPAK3"`）是 ShortString，不是加密标记；引擎侧 switch 分支数 = 头变体数。
- **块结构四件套**：固定填充 + 长度异或常量 + 压缩流 + 固定尾标。异或常量可从块首 4 字节反推，尾标用来验边界。
- **索引缺失时不要停**：块体与索引是两件事。先按流顺序导出全部块并记 `off/comp/raw`，尺寸靠 `len = w×h×深度` 枚举 + 行间相似度反推。
- **拒绝码即结论**：`10061` 说明对端有会话门禁，别再往"协议写错了"上试；回头抓主链看授权在哪一步发出。

## 6. 产物清单

```
03_分析记录/pak_blockmap.json              全 pak 块表（magic/size/blocks[off,comp,raw]）
03_分析记录/scripts/pak_extract.py         块提取器（按流顺序，data-driven）
03_分析记录/scripts/pak_analyze.py         头/块结构探针（首尾块 + 尾部 hex）
03_分析记录/scripts/pak_pwd.py             头 20 B 字段 show/group/copy/set（带 .bak）
03_分析记录/scripts/guess_w.py             16bpp 宽高枚举（行相似度打分）
03_分析记录/scripts/raw2bmp.py             raw → BMP
03_分析记录/scripts/pcapstat.py | pcapflows.ps1 | pcapngflows.ps1 | capture*.ps1   流量统计与抓包
03_分析记录/scripts/memscan.ps1 | dumpmem*.ps1 | imgscan.ps1                      内存扫描与镜像
02_反编译产物/pak_extract/NewopUI/*.raw     NewopUI 556 块原始解压数据
02_反编译产物/seg_0a.bin                    .0a 段镜像（引擎解析函数所在，1 MB）
02_反编译产物/_preview/*.bmp|png             5 张宽高还原验证图
```

**下一步唯一动作**：解索引表 —— 在 `seg_0a.bin` 的 `0xd9be6a` 分支里跟住文件名表基址，恢复条目名 + 宽高 + 偏移；拿到后 `raw2bmp.py` 才能全量出图。
