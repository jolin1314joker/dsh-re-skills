<div align="center">
  <img src="assets/logo.svg" width="104" height="104" alt="dsh-re-skills Icon" />
  <h1>dsh-re-skills</h1>
  <p>
    <strong>DSH Reverse Skills（逆向技能与知识库）— 以 IG5 为主力的前置分诊、双层实战知识库与随包工具插件</strong><br />
    <em>IG5-first reverse engineering triage skill, distilled battle playbooks, case library, and bundled DIE/wx-dbg/EfiGuard/Frida tools for DeepSeek Harness</em>
  </p>

  <p>
    <a href="./package.json"><img src="https://img.shields.io/badge/Version-0.1.1-38BDF8.svg?style=flat-square" alt="Version 0.1.1" /></a>
    <img src="https://img.shields.io/badge/DSH-%3E%3D0.2.2--rc.1-38BDF8.svg?style=flat-square" alt="DSH >=0.2.2-rc.1" />
    <img src="https://img.shields.io/badge/Platform-Windows%20x64-0078D6.svg?style=flat-square" alt="Windows x64" />
    <a href="./LICENSE"><img src="https://img.shields.io/badge/License-MIT-22C55E.svg?style=flat-square" alt="License MIT" /></a>
  </p>
</div>

---

## 定位与协同原则

本插件面向已安装 **`dsh-infinite-gen-5`（IG5）** 的 DeepSeek Harness 用户，**完全不动 IG5，不注入全局 System Prompt**：

- **IG5 = 重型执行工具底座**：反编译、无头调试、仿真、抓包、加解密、工作台 UI。
- **`dsh-re-skills` = 前置战术大脑 + 专项补充工具箱**：只注册 **1 个**自动触发的总入口技能 `re-triage`（防止与 IG5 的 8 个 `ig5-*` 技能互相抢触发），先判「引擎 × 验证 × 壳」与风控红线（例如 SP 双壳严禁直接附加调试器），再指挥 IG5 工具链落地。

## 包含内容

### 1. 两层案例知识库（`skills/re-triage/`）
- **Tier 1 · `playbooks/`（实战速查卡）**：把 29 份真实案例提炼为 5 张精炼速查 MD（易语言与国产验证、强壳与私有验证、Python/.NET/Delphi/Electron、Android Lua 与双加固、云下发与服务端仿制），平时实战读 1 张即可。
- **Tier 2 · `cases/`（29 份脱敏案例细档）**：剔除空目录与非逆向运维项、去除个人盘符后保留，按需查具体偏移与踩坑复盘。
- **`references/` & `flows/flow-01..10/`**：双轴判别矩阵（E01–E12 / A00–A11 / P00–P10）、10 条槽位手册、Frida Windows 文档与反调试库。

### 2. 随包功能组件（`vendor/win32-x64/*.tar.gz`，共约 31 MB）
与 `dsh-niubash` 相同，全部二进制以压缩包形式随包分发，Windows 首次启动自动用系统自带 `tar.exe` 解压至 `~/.dsh/dsh-re-skills/tools/`（带 `.ready` 标记，仅解压一次）：
- `die-bundle.tar.gz` — **Detect It Easy** 完整套件（`diec.exe`、`die.exe`、Qt5 DLL、签名库、YARA 规则），自动加入进程 `PATH`
- `wx-dbg-unicorn.tar.gz` — `wx-unicorn.dp64`、`wx-dbg.sys`、`bp_console.exe`、MCP 桥与符号缓存
- `kernel-vendor.tar.gz` — `EfiGuard`、`EfiDSEFix.exe`、`wanxu-x64mcp.dp64` 与部署脚本
- `scripts-bundle.tar.gz` — 环境侦察 PowerShell 脚本 + Android 懒人精灵 Frida Lua dump 脚本

## 快捷命令 `/re`（纯只读）

```text
/re status          # 查看随包工具解压状态、Playbook 与槽位清单
/re die <样本路径>   # 调用随包 diec.exe 查壳
/re playbooks       # 列出所有实战速查卡
/re flows           # 列出 flow-01..10 槽位手册
```

## 安装方式

1. 打开 DeepSeek Harness，进入 **「插件」** → 点击「实验性插件」旁的 **「更多」** → 启用 **「自定义插件市场」**。
2. 进入 **「发现 → 添加索引源」**，填入统一插件索引源地址（详见 [dsh-plugin-index](https://github.com/jolin1314joker/dsh-plugin-index)）：

   ```text
   https://jolin1314joker.github.io/dsh-plugin-index/index.json
   ```

3. 选择 **DSH Reverse Skills（逆向技能与知识库）**，核对来源为 `jolin1314joker/dsh-re-skills` 后点击安装。
4. **完全重启 DSH** —— 插件会在首次启动时自动将随包工具解压至 `~/.dsh/dsh-re-skills/tools/` 并把 `die/` 加入进程 `PATH`，直接可用。

> [!TIP]
> 同一个索引源同时收录了 [`dsh-niubash`](https://github.com/jolin1314joker/dsh-niubash)（Windows 原生极速 Bash），添加一次索引即可按需安装多个插件。

## 配置项

| 配置 | 默认值 | 说明 |
|---|---|---|
| `autoExtractTools` | `true` | Windows 首次启动自动解压随包工具至 `~/.dsh/dsh-re-skills/tools/` |
| `prependDieToPath` | `true` | 将解压后的 `die/` 目录加入当前进程 `PATH` |
| `registerSlashCommand` | `true` | 注册 `/re` 只读快捷命令 |

## 本地测试

```powershell
npm test
npm pack --dry-run
```

## 许可协议

插件源码采用 [MIT License](./LICENSE)；随包第三方组件遵循各自上游许可，详见 [NOTICE](./NOTICE)。
