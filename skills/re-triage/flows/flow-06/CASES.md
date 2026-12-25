# wx-flow-06 · 案例夹（MAPO 麻婆）

> **档位**：A 收工 0 个 / **B 半成品 1 个** + **恢复区线索 1 个**。见 `wip-ledger.md` **B04 YonghengZhengban_Huiyue**（做到壳定性与段 dump，卡在等卡密）与 **R01 狂魔 kuangmo**（`H:\_恢复_H盘_20261004` 里的麻婆壳深度逆向，正文已 TRIM，只剩文档名与偏移表线索）。


> 触发条件：**A03 硬指纹** —— `MapoEngine` / `.mapo` `.mapo2` 段 / `.text` 磁盘 0 字节 / `MapoSDK.h` / `MAPO_PROTECT_START` / `mapoSafeApi`。

## 本槽位的一手案例（资料全仓最稀缺）

### 恢复区线索 · 狂魔 kuangmo —— 已知 H 盘上做过「麻婆壳深度逆向」

> 来源：`H:\_恢复_H盘_20261004`（2026-10-03 批量删除事故的残骸）。**正文已被 SSD TRIM 抹除，只有文档名、体积与偏移表线索存活。**
> 详见 `..\references\recovery-h-20261004.md` 第 3 节。

| 项 | 内容 |
|---|---|
| 壳 | **MAPO 麻婆壳**（恢复总结原文：`_狂魔-麻婆壳深度逆向.md`） |
| 存活线索（文件名确证，正文未恢复） | `_狂魔-麻婆壳深度逆向.md` · `_狂魔偏移表_20260916.txt` · `_狂魔-架构图.md` · `_狂魔技术栈定论_20260916.md` · `_狂魔中文锚点上下文.txt` · `_狂魔API声明池.txt` · `_狂魔244控件_逐项判定_20260916.md` · `_对照表_狂魔vs海鸥.md` |
| 反编译产物（正文已丢） | `_kuangmo_imports.exe-d50219` **decompiled.c 17.76 MB** + functions.json 3.75 MB · `_kuangmo_unpacked.exe-1cb1e0` 7.56 MB · `_kuangmo_run2.exe-2f7d57` 7.40 MB |
| 另有函数表（路径确证） | `报告\函数\ghidra\ali\_kuangmo_oep.exe-1a3293.functions.md` |
| 可复用产出 | `_狂魔偏移表_20260916.txt` 是**偏移表**，`_狂魔244控件_逐项判定` 是**控件逐个判定**法——这两个正是 MAPO 攻坚最缺的东西 |
| 待挖 | 台账 `_全部被删文件台账.csv`（91,626 条）搜「狂魔」；`_雕刻清单.csv` 按 offset 追雕刻件 |
| ⚠ 误命中提醒 | `10_白票归档_专项恢复\_已清洗\_狂魔-身份修正与主功能清单.md` **文件名骗人**，内容是 After Effects 帮助文档索引 |

**对 `B04` 的增益**：`YonghengZhengban_Huiyue` 卡在"等卡密"，而狂魔那边已经走到"偏移表 + 244 控件逐项判定"。
两条线合起来看，MAPO 的关键可能不在卡密而在**控件级逐项判定**——先按 `_狂魔244控件_逐项判定` 的思路做，再谈授权。

### `逆向\Windows\YonghengZhengban_Huiyue` — 永恒正版(无敌版) / `game.exe` 1.5.2.0

| 字段 | 值 |
|---|---|
| 厂商 | 杭州慧跃网络科技有限公司 |
| SHA256 | `28702E1271AB6FB219B522228CC7A065E8FCF93FBE42FFCAAB573F4B655A542D` |
| 判定 | PE32 / ImageBase `0x400000` / Entry `0x1441EBF`（**在壳内**） |
| 壳 | `MapoEngine Professional v2.2.0`：`.mapo`×2 + `.mapo2`；**`.text` 磁盘 0 字节**；`.rsrc` 里直接有版本串 |
| 附加 | 2.99 MB 加密嵌入 DLL 资源 `E2EE_IDR_DLL` |
| 状态 | 进行中（静态定性完成，等卡密/运行态配合） |

**判定过程本身可复用**：`DIE 认不出这个壳`。靠三件事确认 ——
① 段名 `.mapo`/`.mapo2`；② `.rsrc` 里的 `MapoEngine Professional v2.2.0` 版本串；③ `.text` 磁盘 0 字节 + 入口落在壳内。
> **教训**：DIE 沉默不等于没壳。段名 + 版本资源 + 段体积异常，三样一起看。

## 双路线

| 路线 | 前提 | 做法 |
|---|---|---|
| **有卡：轨迹录制** | 真实有效卡 + 用户已实战过的功能 | 持卡态录 API 调用轨迹 → 无卡态重放 / 过滤，让功能在无授权下重演 |
| **无卡：提取 DLL 曲线救国** | 无卡 | `mapoSafeApi` 提取法：`mapo_GetProcAddress` / `mapo_encApiTable` 特征码定位 → DLL 注入 → 导出 `mapoSafeApi.txt` |
| **无卡：三段 dump** | 无卡 | dump1（压缩壳后）→ dump2（EncApi 特征 patch 后）→ dump3（完整）→ Miasm 符号执行去虚拟化 → `mapoSafe.exe` 修 IAT |

## MapoEngine 自研 VM 的形态（跟 VMP 的区别）

```
解码循环：jmp [eax*4 + 表基址]         ← 37 个 handler 循环
特点    ：比 VMP 简单，无寄存器轮换，无 vm_key
所以    ：Miasm 符号执行比打 VMP 便宜，但也别指望全量还原 —— 只还原授权位置
```

## 为什么这一类最难

- **不是 VMP 也不是 Safengine**，市面流通的脱壳脚本对它全无效。
- 网上案例极少（跟 SP / QP 完全不同），没有可抄的 writeup。
- 云授权 + 自研 VM 叠在一起：本地没有完整判定逻辑可读。
- `E2EE_IDR_DLL` 这类"加密嵌入 DLL 资源"是常见第二层，别只处理主 exe。

## 本槽位执行纪律

> **资料稀缺 → 每个新发现立刻回写锚点。**
> 你可能是在给这个 skill 攒第一手案例。地址、handler 编号、EncApi 特征、dump 段边界 —— 全部写进
> `<目标目录>\.claude\CLAUDE.md`。踩到的坑写 `attempts.md`，别只存在脑子里。
