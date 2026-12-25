# sprotect.md — Safengine/SProtect(SE) 壳专项

> 从 sprotect-re 技能并入本技能。SE = Safengine Shielden = SProtect(对外叫法不同, 内核同源)。全保护 = 反调试 + 代码加密 + VM 虚拟化(内核版更多)。
> 总纲(GSOP/置信度/OEP三板斧/成功标准/provenance)在本技能 `SKILL.md`; 反调试通用打法在 `anti-debug.md` -- 本文件只放 SE 特有内容。

## 何时读本文件

- DIE/Exeinfo/特征命中 SE: `.sedata`/`.se` section、`Safengine`/`Shielden`/`SPBegin`/`SPEnd` 字符串、同目录 `sprotect.sys`
- SE 2.3.8/2.4 有成熟 UnSafengine64 路线

## 识别 (与 VMP 区分)

| 特征 | SE(Safengine/Shielden) | VMP |
|---|---|---|
| section | `.sedata` / `.se` 前缀 | `.vmp0/.vmp1/.vmp2` |
| 导入 | **只保留极少导入**(GetModuleHandle/LoadLibrary 动态) | 有完整 IAT 或加密 IAT |
| 字符串 | `Safengine` / `Shielden` / `SPBegin`/`SPEnd` | `vmp/VMProtect` |
| 反调试标志 | **anti 断点**(扫描 0xCC + 内存自检) | PEB/NtQuery/时间/硬件断点 CRC |
| 内核版 | SE 驱动: DriverSection 遍历 PsLoadedModuleList 修 IAT | VMP .sys |

**区分要点**: SE 的 IAT 几乎为空 + `.sedata` 区段; VMP 有 `.vmp0` 且导入被 VM 接管。不确定 → 看 `wx-flow-1/references/tool-registry.md Sec.1.5` 或投吾爱/看雪贴。

## 反调试 (核心难点 = anti 断点)

SE 2.3.x 已知最大反调试: **anti 断点** —— 扫描并自毁 INT3, 且代码自检 CRC。
- **对策**: x64dbg + ScyllaHide 全隐藏(PEB/NtQuery/NtSet)。
- **别用软断点**: 软断点(0xCC)会被扫 → 用硬件断点/内存断点。
- **永不 patch 壳字节**: CRC 线程会在 ≈166s 后杀掉改动(inline hook/byte-patch 在 CRC 壳必死)。
- 若硬件断点也被检测 → **直接 dump 后静态分析**(SE 脱壳后 IDA, 反调试只在 packed 阶段活跃)。
- pte-dbg 理论适配(SE 的 CRC 检测改字节, PTE hook 不改壳内存) -- **作者只实测 VMP, SE 场景先在废样本上验证再用**(见 anti-debug.md)。

## 脱壳路线 (UnSafengine64 是 SE 2.3-2.4 专用成熟工具)

### 首选: UnSafengine64 (holycall / sctnightcore)
```sh
# 前置: Intel Pin 3.18 (Windows MSVC) 解压到 C:\pin
# 编译两个工程(pintool dll + CUI exe), 产物到 C:\pintool
UnSafengine64.exe -deob .\mb64_se.exe
```
- 适用于 Safengine 2.3.x ~ 2.4.0 x64。
- **注意**: Pin 版本必须 3.18(工具按 3.18 编译); 高版本 Pin 代差会崩 → 不用新 Pin。
- **主技能侧同样提醒**: 别对 SE 目标默认上 Intel Pin/UnSafengine64 -- 先核对版本匹配再上(wx-flow-1 案例: Pin 3.31 vs 工具 3.18 代差崩溃; ScyllaHide+x64dbg dump 才是通用可靠路线)。

### 手动 SE 脱壳 (看雪/吾爱成熟流程)
1. x64dbg + ScyllaHide, 硬件断点。
2. 定位 OEP: SE 壳入口 `pushad` → 下硬件断点 → 第一次断下近 OEP。
3. dump: Scylla / pe-sieve。
4. IAT 修复: SE 是 **加密壳 IAT 几乎为空** → 用暴力搜索式 IAT 修复脚本(搜所有 `call` 特征, 生成 ignore 表)。参考:
   - 看雪「Safengine Shielden 2.3.8.0 脱壳之修复IAT」(zhihu 有转载)
   - 吾爱「Safengine Shielden v2.40 IAT修复及脚本编写(x64dbg)」(thread-1232936)
5. 驱动版 SE 脱壳: DriverObject→DriverSection 遍历 PsLoadedModuleList 修复导入表(看雪帖「使用模拟器进行x64驱动的Safengine脱壳+导入表修复」)。

### 脱壳完成标准
≥2 条满足才算 `[OK]`(与 SKILL.md 成功标准一致): strings 增量 / imports 变真实 / capa 上升 / 修复后能跑。dump 必记 provenance(原hash→产物hash→产生方式→复现)。细节: `wx-flow-1/references/hard-target-playbook.md` Sec.0.2/0.3。

## 工具清单
| 工具 | 用途 | 备注 |
|---|---|---|
| UnSafengine64 | SE 2.3-2.4 x64 一键脱壳 | 需 Pin 3.18 |
| ScyllaHide + x64dbg | 过 anti 断点/反调试 | 必装 |
| Scylla / pe-sieve | dump + IAT | 通用 |
| 暴力搜索 IAT 修复脚本 | SE 加密 IAT | 看雪/吾爱脚本 |
| Safengine 官方 demo | 练习样本 | safengine.com/downloads/get-demo |

## 链接
- 吾爱: 浅谈 Safengine 系列脱壳 (L4Nce) thread-383781
- 看雪: SE 2.3.8.0 为了能下断 thread-216959 / 修复 IAT thread-216958
- 吾爱: Safengine 通用破解补丁 thread-162916
