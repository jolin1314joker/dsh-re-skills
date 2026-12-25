---
name: case-XG_Huoyue
description: "XG 系列「全自动活跃」同族目标，仅入库建档，无逆向流程。触发词：XG、Huoyue、活跃。"
metadata:
  version: 1
  case: "逆向/Windows/XG_Huoyue"
---

# XG_Huoyue — 逆向流程

## 0. 目标速览

| 项 | 值 |
|---|---|
| 目标 | （XG 系列工具，与 XG_AutoActive 同族） |
| SHA256 | 见 01_原始文件\SHA256SUMS.txt（未登记） |
| 引擎 | ? |
| 验证 | ? |
| 壳 | ? |
| 结果 | ⛔ 仅入库，无逆向流程 |

## 1. 流程总览

```
①建项目（2026-11-04，脚手架生成）
→ 之后无任何分析动作
```

## 2. 分步详解

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 1 | 建项目 | 脚手架 | — | README 索引卡 |
| 2 | — | — | **无后续** | — |

**工作日志原文**
```
| 2026-11-04 | 建立项目目录 | 脚手架生成 |
```

目录规模：24 文件 / 44.8 MB；`03_分析记录\` 20 文件；`05_报告\` **0 份**。

## 3. 关键判据

**只能说一句**：属于 XG 系列（同族目录还有 `XG_AutoActive` / `XG_RuntimeBroker` / `XG_WeGame_protocol_RuntimeBroker`）。
其中 `XG_AutoActive` 已确认是「易语言加载器 + overlay 内藏 Safengine 内层 PE」，可作为本目录分诊的**起点假设**，但不能直接套用。

## 4. 卡点与弯路

| 弯路 | 真相 |
|---|---|
| 按 XG_AutoActive 的结论直接套 | 同族 ≠ 同壳。XG 系列已有 E01 易语言、按键精灵、C2 载荷三种完全不同的形态 |

## 分诊提醒

XG 系列四个目录里，只有 `XG_AutoActive`（静态判定完成）和 `XG_WeGame_protocol_RuntimeBroker`（18 KB 报告）有实质结论，其余两个是空账。**先看那两份再决定做什么。**

## 5. 下一步唯一动作

**第一步：`wx-flow-01` 分诊，补 E/A/P 三编号。** 在此之前读 `XG_AutoActive` 与 `XG_WeGame_protocol_RuntimeBroker` 的结论，避免重复。

## 6. 产物清单

```
01_原始文件\（原件）
03_分析记录\（20 文件）
05_报告\（空）
```