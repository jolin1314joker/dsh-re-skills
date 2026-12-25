---
name: case-xg-runtimebroker
description: "XG 系列「全自动秒开」目标的 PE 侦察阶段记录 —— 侦察已做完（76 个 PE 产物 + 85 KB Frida 网络日志 + 14 个分析脚本），但没出报告、没定引擎/验证/壳。本卡片同时记录一次误判纠正：`_tmp\\venv\\` 的 897 个 .py 是 frida 依赖不是目标载荷。触发词：XG、RuntimeBroker、秒开、PE 侦察、frida 网络监控、误判纠正。"
metadata:
  version: 1
  case: "逆向/Windows/XG_RuntimeBroker"
---

# XG_全自动秒开.exe — 逆向流程（侦察阶段，未出结论）

## 0. 目标速览

| 项 | 值 |
|---|---|
| 目标 | `XG_全自动秒开.exe` |
| SHA256 | `87ABE6C5A07A3D26A69B4B5D47144F36947BC0B83FF86C09CC811B29DB5428CF` |
| 引擎 | **?**（侦察产物未定结论） |
| 验证 | **?** |
| 壳 | **?**（`overlay_probe.txt` 已做 overlay 探测，但无结论） |
| 结果 | ⚠️ **侦察做完、报告没写**（`05_报告\` 空，`notes\` 空） |

## 1. 流程总览

```
① 入库（2026-10-27）
② PE 侦察（pe_triage.py → _tmp\pe\ 76 个产物）
③ 深层探测（deep_probe.py / probe_overlay.py / scan_kw.py）
④ 内嵌资源提取（emb_res.py / parse_res.py → emb_res_list.txt 21 KB + BITMAP）
⑤ 字符串提取（strings_gbk 136 KB / strings_utf16 / utf8_cjk）
⑥ Frida 网络监控（frida_run.py / hook_net.js / netwatch.ps1 → frida_net.log 85 KB）
→ ✗ 到此停住，没写报告，没定 E/A/P 三编号
```

## 2. 分步详解

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 1 | 入库 | intake | SHA256 登记 | `01_原始文件\` |
| 2 | PE 结构侦察 | `pe_triage.py` | — | `_tmp\pe\pe_summary.json`（3.1 KB） |
| 3 | 导入表 / 资源 / overlay 探测 | `deep_probe.py` / `probe_overlay.py` | — | `imports.txt`(6.7 KB) · `resources.txt`(9.7 KB) · `overlay_probe.txt`(8.9 KB) · `deep.txt`(8.6 KB) · `r_exe_detail.txt`(10.9 KB) |
| 4 | **内嵌资源清单提取** | `emb_res.py` / `parse_res.py` | — | `emb_res_list.txt` **21 KB** · BITMAP_10xx_2052.bin ×N · `X.ico` |
| 5 | 字符串提取 | `scan_kw.py` | — | `strings_gbk.txt` **136.8 KB** · `strings_utf16.txt` 4.5 KB · `utf8_cjk.txt` 1.3 KB · `dropped_strings.txt` 10 KB |
| 6 | **Frida 网络监控** | `frida_run.py` / `frida_one.py` / `hook_net.js` / `netwatch.ps1` / `netwatch2.ps1` | — | `_tmp\dropped\frida_net.log` **85 KB** |

**工作日志原文**：`(无工作日志表)`；README 状态"进行中"，只有两行入库记录。

## 3. 关键判据

**这一节现在是空的** —— 侦察产物齐了，但**没有任何一条被写成判据**。下一步该做的事就是把 `emb_res_list.txt`、`strings_gbk.txt`、`frida_net.log` 三份读出来，产出：

1. 引擎编号 E__（看 `strings_gbk.txt` 里有没有 `系统核心支持库` / `eyuyan.com` / `Borland` / `mscoree` / `NUITKA` / `MEIPASS` / `Go build ID`）
2. 验证编号 A__（看 `frida_net.log` 里连了哪些域名/IP，对照 `auth-vendor-matrix.md` 的硬指纹）
3. 壳编号 P__（看 `overlay_probe.txt` + `deep.txt` 的熵与段表）

## 4. 卡点与弯路

| 弯路 | 真相 |
|---|---|
| **我把文件数当成了证据** | `03_分析记录\` 有 989 个文件，我据此判"C2/远控载荷本体"。实际 `_tmp\venv\` 那 **897 个是 frida Python 包依赖**（`aio.py` / `__init__.py` / pip 相关）。**真正的分析产物只有 `_tmp\pe\` 的 76 个 + `scripts\` 的 14 个。** |
| 索引卡写"待分析" | 不完全准：侦察确实做了一大堆，只是**没出报告**。 |
| 没写报告就搁置 | 76 个产物的价值全压在这三份上：`strings_gbk.txt`(136 KB) / `emb_res_list.txt`(21 KB) / `frida_net.log`(85 KB) |

**这条教训的普遍性**（已写进 `triage-decision.md` 与 `case-index.md`）：
> **文件数不是证据，必须看内容。** 一个 `venv` 目录能让"897 个 .py"看起来像重大发现。

## 5. 下一步唯一动作

**读三份文件，出三编号：**

```
1. strings_gbk.txt (136 KB)  → 找语言/框架指纹 → 定 E 编号
2. frida_net.log   (85 KB)  → 找连接目标与协议特征 → 定 A 编号
3. overlay_probe.txt + deep.txt → 熵/段表/overlay → 定 P 编号
```

三编号定完，按 `triage-decision.md` 的仲裁规则落槽位；若落 `wx-flow-01`，直接进 Fast path。

## 6. 产物清单

```
03_分析记录\scripts\                14 个脚本
  pe_triage.py / deep_probe.py / probe_overlay.py / scan_kw.py
  emb_res.py / parse_res.py
  frida_run.py / frida_one.py / hook_net.js
  netwatch.ps1 / netwatch2.ps1 / run_probe.ps1 / run_probe2.ps1 / run_probe3.ps1
03_分析记录\_tmp\pe\                76 个 PE 侦察产物
  pe_summary.json / imports.txt / resources.txt / overlay_probe.txt / deep.txt
  emb_res_list.txt (21 KB) / strings_gbk.txt (136.8 KB) / strings_utf16.txt / utf8_cjk.txt
03_分析记录\_tmp\dropped\           X.ico + frida_net.log (85 KB)
03_分析记录\_tmp\venv\              ⚠ 897 个文件是 frida 依赖，不是目标载荷
05_报告\                            （空）
```

## 附：本卡片为什么存在

它证明一件事：**一个项目可以"看起来做了很多"（989 个文件）而实际只有 76 个分析产物**。
盘点和定档时必须落到具体文件类型和内容上，不能数目录大小。
