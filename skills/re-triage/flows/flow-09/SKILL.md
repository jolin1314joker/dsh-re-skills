---
name: wx-flow-9
description: "内核底座专项 (wanxu-x64/x32mcp 调试器 MCP 插件 + EfiGuard 关 PatchGuard)。定位: wx 体系的内核级基础设施技能 — 把 DSH 包 (wanxu-win-deepseek) 的内核底座合并进 wx 体系。作用: ①安装 x32/x64 MCP 调试器插件 (mcp__wanxu-dbg__*, 端口 9095/9094) + WanxuHide.dp64/dp32 调试器隐藏插件 (用户态, 不含 .sys 内核驱动) ②EfiGuard 关 PatchGuard (SSDT 钩子/live 调试的前提)。**内核驱动已移除** (WanxuHide.sys sc start 报 1168/NtLoadDriver STATUS_NOT_FOUND, 整根链排查为有效结论 2026-10-27; 内核层升级统一走 wx-flow-2 的 wx-dbg.sys)。**禁止自主调用**: 只能由 wx-flow-1 首次加载时按需交接 (检不出内核底座→交接本技能→装完回 wx-flow-1 续作)。触发词: wanxu-hide/WanxuHide/EfiGuard/PatchGuard/HVCI/testsigning/调试器插件/wanxu-dbg/内核底座。碰壁回退 wx-flow-2 读锚点接力。"
metadata:
  compatibility: "Windows only。插件安装无需内核前置; EfiGuard 路线才需要: HVCI(内存完整性)关 + UEFI + 管理员 + 重启。改引导 (EfiGuard) 有风险: 默认只检查, -Apply 才动, -Rollback 可撤。GUI (调试器本体) 用户开。"
---

# wx-flow-9 — 内核底座专项 (MCP 插件 + EfiGuard)

> 语言: 中文。授权逆向专用。
> **来源**: 本技能的 vendor 资产合并自 DSH 智能体包 (wanxu-win-deepseek v1.4.3 / wanxu-quke), sha256 与包内 provenance.json 核对一致后收录 (2026-10-27 合并)。逻辑未改, 只改了脚本的包内相对路径。
> **2026-10-27 裁剪**: 内核驱动 WanxuHide.sys 及其部署链 (`install_wanxu_hide_service.ps1` / `hide_safe.py` / `-WithDriver`) 已整体移除 — 该驱动 `sc start` 报 1168 (NtLoadDriver → STATUS_NOT_FOUND), 排查实证不是签名/183 僵尸链接问题, 是驱动自身缺陷 (manifest `live_acceptance: pending_debugger_handoff` = 从未实测验收)。MCP 插件链路完全独立可用, 不受影响。**内核级反反调试需求 → wx-flow-2 的 wx-dbg.sys (wx-dbg.md), 它是实战验收过的。**

## 定位 (与 wx 体系其他技能的分工)

| 技能 | 手段 | 关系 |
|---|---|---|
| **wx-flow-9 (本技能)** | wanxu-x64mcp/x32mcp MCP 插件 + WanxuHide.dp64/dp32 隐藏插件 (用户态) + EfiGuard | 底座: 装基础设施, 不参与具体脱壳 |
| wx-flow-2 | wx-dbg.sys (SSDT/PTE 级钩+谎言+守护) + ScyllaHide | **内核反反调试的唯一通道** (wx-dbg.md 专项) |

- **调用契约**: 本技能不做分析、不碰目标 — 只装底座。装完立即回交。

## 触发条件 (wx-flow-1 首次加载时检查)

wx-flow-1 分诊时若出现以下任一情况 → 交接本技能:

1. 会话工具列表出现 `mcp__wanxu-dbg__*` 但本机没装对应插件 (跨机器迁移场景)
2. 用户明确要求装 wanxu MCP 插件 / EfiGuard / 调试器插件
3. wx-flow-2 需要关 PatchGuard (SSDT 钩子/live 调试前置) 且 EfiGuard 未部署

交接格式 (同 wx 体系):
```
Skill(skill: "wx-flow-9", args: "<诉求: mcp-plugins | efiguard | all> | 备注")
```
装完回 wx-flow-1 续作, 结果记目标锚点。

## 部署顺序

### 第 1 步: 调试器插件 (wanxu-x64mcp / WanxuHide 插件)

```powershell
# 先看计划, 不动任何东西
powershell -NoProfile -ExecutionPolicy Bypass -File <wx-flow-9>\tools\install-debugger-plugins.ps1 -DryRun
# 真装 (调试器要先关掉; 本脚本不杀进程, x64dbg 在跑会拒装)
powershell -NoProfile -ExecutionPolicy Bypass -File <wx-flow-9>\tools\install-debugger-plugins.ps1 -EnablePermissions
```

- 装什么: `wanxu-x64mcp.dp64`(端口 9094) + `wanxu-x32mcp.dp32`(9095) + `WanxuHide.dp64/dp32`(调试器隐藏插件, 用户态) 进 x64dbg/x32dbg 的 `plugins\`; 开 `-EnablePermissions` 时写 config.json 放开 trace/内存写/断点权限。
- **WanxuHide 插件缺驱动时只是"隐藏不生效", 不报错不挡调试** — 用户态 ScyllaHide 仍是主力 (wx-flow-2)。
- 脚本内置防护: vendor sha256 逐件校验 (对 provenance.json, 不符拒装) / 覆盖前备份到 `%LOCALAPPDATA%\wanxu\debugger-plugins\backup\<时间戳>\` / 退役 TitanHide 等旧件。
- 调试器根目录探测顺序: 环境变量 `WANXU_X64DBG_ROOT` → 常见路径 → 问用户 (GUI 由用户开, Rule 8)。
- 装完生成 WANXU_MCP_TOKEN (用户级环境变量); **调试器必须从新开的终端/资源管理器启动才能继承**。

### 第 2 步 (可选, 高风险): EfiGuard 关 PatchGuard

```powershell
# 只检查 + 打印计划 (推荐先跑)
powershell -NoProfile -ExecutionPolicy Bypass -File <wx-flow-9>\tools\deploy-efiguard.ps1
# 真部署 (管理员 + UEFI; 改 ESP + 固件启动项)
powershell -NoProfile -ExecutionPolicy Bypass -File <wx-flow-9>\tools\deploy-efiguard.ps1 -Apply
# 撤销
powershell -NoProfile -ExecutionPolicy Bypass -File <wx-flow-9>\tools\deploy-efiguard.ps1 -Rollback
```

- 原理: PatchGuard 不关, SSDT 钩子/live 调试整条路不成立。EfiGuard = EFI 引导阶段 DXE 驱动, 让 DSEFix 在内核里放行未签名驱动。
- 前置: UEFI 固件 + HVCI 已关 (安全中心 → 内核隔离 → 关"内存完整性" → 重启)。**改引导前必须把风险讲给用户听, 用户点头才 -Apply。**
- 自查: `bcdedit /enum {fwbootmgr}` 看固件启动项有没有 EfiGuard。

## 产物清单 (本技能自带, 已随 wx 分发)

```
wx-flow-9/
|- SKILL.md                       本文件
|- tools/
|  |- install-debugger-plugins.ps1   插件安装器 (原 wanxu-quke, 路径已适配 wx 布局; 驱动部署已移除)
|  `- deploy-efiguard.ps1           EfiGuard 部署/回滚
`- vendor/
   |- debugger-plugins/            mcp(x86/x64) + hide 插件(x86/x64, 无 .sys) + config 模板 + provenance.json (sha256 台账)
   `- efiguard/                    EfiGuardDxe.efi + Loader.efi + EfiDSEFix.exe + provenance.json
```

关键 sha256 (与 provenance.json 核对过):
- `WanxuHide.dp64` = `5300554f955b81b884208c2d99e6905e02d9c88e80adeb16ef69843f9fb4d410`
- `wanxu-x64mcp.dp64` = `be93dc6edc57fa89bec456921267eb991ba9719e0e4470a9a3da98c7230ced8e`

## 铁律 (本技能专属)

1. **不装任何 .sys 内核驱动** — WanxuHide.sys 已实证装不上 (1168), 内核层需求一律走 wx-flow-2 的 wx-dbg.sys。
2. **改引导 (EfiGuard) 前先给用户看计划** (默认无参 = 只检查), 用户点头才 -Apply。
3. 装完**写目标锚点** `.claude/CLAUDE.md` (装了什么/日期), 碰壁回退 wx-flow-2 读锚点接力。

## 碰壁/回退

- EfiGuard 路线走不通 (HVCI 关不掉 / 非 UEFI / testsigning 被策略锁) → 如实报告卡点, 退回 wx-flow-1, 走用户态 anti-debug 阶梯 (wx-flow-2 anti-debug.md, ScyllaHide 系)。
- 用户态隐藏不够用 → 回 wx-flow-2, 升级到 wx-dbg.sys (wx-dbg.md) 内核层 — 这是体系内唯一内核反反调试通道。
