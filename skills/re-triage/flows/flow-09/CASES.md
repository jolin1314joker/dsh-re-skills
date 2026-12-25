# wx-flow-09 · 案例夹（内核底座）

> **档位**：基础设施槽位，无案例档位之分。装完即回交。


> 定位：**基础设施**，不做分析。装好立即回交 `wx-flow-01`。
> 触发：`wx-flow-01` 首次加载检查到无底座；或需要内核级反反调试。

## 三件套现状（按可用性排序）

| 组件 | 状态 | 作用 |
|---|---|---|
| **wanxu-x64mcp / x32mcp 调试器插件** | ✅ 可用 | `mcp__wanxu-dbg__*`，端口 9095 / 9094 |
| **WanxuHide.dp64 / dp32** | ✅ 可用（用户态隐藏插件，**不含 .sys**） | 调试器隐藏 |
| **EfiGuard** | ✅ 可用（有风险，默认只检查，`-Apply` 才动，`-Rollback` 可撤） | 关 PatchGuard，SSDT hook / live 调试的前置；需 HVCI 关 + UEFI + 管理员 + 重启 |
| ~~WanxuHide.sys 内核驱动~~ | ❌ **已移除** | `sc start` 报 1168（`NtLoadDriver` → `STATUS_NOT_FOUND`）；排查证实**驱动自身缺陷**（manifest `live_acceptance: pending_debugger_handoff`，从未实测验收），不是签名或 183 僵尸链问题 |
| **wx-dbg.sys**（在 `wx-flow-02`） | ✅ 实战验收过 | **内核级反反调试的唯一有效通道**，见 `wx-flow-02\wx-dbg.md`（SSDT/PTE 级钩 + 膜语 + 守护） |

> **纪律**：`WanxuHide.sys` 那条线已在 2.5 裁掉。不要再试图重装/重签 —— 整根链排查的结论就是驱动本身有问题。

## 相关案例

| 标识 | 与内核的关系 |
|---|---|
| `研究\协议\nprotect-opensource` | nProtect GameGuard **用户态 DLL** 逆向代码（游戏加载的是 DLL 不是驱动）。做反作弊底座研究时是参考，但它**不提供**驱动侧视野 |
| `开发\CLI工具\c-drive-restore-sprite` | **做内核实验前的安全网**：系统还原点（秒级）+ WIM 镜像（分钟级）+ 配置导出（永久）。改注册表/hosts/驱动前先建还原点 |

> 官方说明（该工具自述）：三层防护 = 系统还原点（改注册表/hosts/驱动后回滚）+ WIM 镜像（系统起不来时灾难恢复）+ 配置基线导出（定位问题配置）。目标机 Windows 11 专业版 10.0.26100。

## 装完的自检

```
[ ] mcp__wanxu-dbg__* 在工具列表里可见（9095 x64 / 9094 x32）
[ ] WanxuHide.dp64/dp32 已就位，调试器隐藏生效
[ ] 需要 PatchGuard 时：EfiGuard 已 -Apply 且重启后生效（未 apply 则如实报"未关"）
[ ] 回到 wx-flow-01 继续原任务，锚点已记录"底座已装，用时 X 分钟"
```

## 边界

- 本槽位**不参与具体脱壳**、不碰目标进程、不做分析。
- EfiGuard 改引导有风险 → 默认只做检查，`-Apply` 需操作者明确点头。
- 内核级反反调试需求一律转 `wx-flow-02` 的 `wx-dbg.sys`，不在本槽位造轮子。
