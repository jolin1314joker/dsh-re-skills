---
name: re-triage
description: "逆向工程前置双轴分诊与实战战术路由（IG5 协同补充）：识别引擎（易语言/Delphi/.NET/Nuitka/PyInstaller/Go/Lua容器 懒人精灵·按键精灵·Auto.js/Unity IL2CPP/Electron/Android）、验证厂商（QP量子/SP/MAPO麻婆/DNGuard/万捷/WebZCM/自建HTTP/裸TCP/云下发）、壳型（VMP/SE/Themida/UPX/加固），给出风控红线、推荐 playbook 与 IG5 工具链调用路线。遇卡密、网络验证、仿制服务器、查壳、国产软件/脚本容器逆向时优先使用。"
---

# `re-triage` · 前置双轴分诊与实战战术路由（IG5 协同版）

> 定位：**`dsh-infinite-gen-5`（IG5）是重型执行工具底座；`re-triage` 是前置战术大脑与避坑指南。**
> 先用本技能完成双轴分诊、确认风控红线和打法路线，再指挥 IG5 工具链落地执行。

---

## 0. IG5 优先协同契约（零冲突分工）

1. **优先使用已安装的 IG5 工具链**：
   - 静态分析/反编译：`ig5_open`、`ig5_funcs`、`ig5_strings`、`ig5_decompile`、`ig5_xrefs`、`ig5_ir`、`ig5_scan`、`ig5_fingerprint`
   - 加密/协议/解包：`ig5_crypto`、`ig5_protocol`、`ig5_package`、`ig5_emulate`
   - 受控动态调试与调查记录：`ig5_dbg`（x64dbg 无头）、`ig5_workspace`
2. **什么时候必须听 `re-triage` 的（覆盖默认通用流程）**：
   - 命中**风控红线**（如 **A02 SP 双壳**：严禁直接附加 x64dbg，先断网/黑洞域名 + pe-sieve dump）；
   - 判定**服务端强验证**（如 **A06 WebZCM**：本地无明文判定点，直接切协议重放/中继，不要在客户端耗时间）；
   - 判定**特殊引擎**（如 **E04 Nuitka** 找 `.pyc` 是死路，改读常量池记录；**E10 Electron** 优先 `ig5_package js_app` / CDP）；
   - 判定**无真卡云下发**（**A09** 必须先确认有真卡，否则停下说明缺口，不猜数据）。
3. **本插件自带工具**：首次启动已自动解压至 `~/.dsh/dsh-re-skills/tools/`（精确路径见文末自动注入区块），可直接调用 `diec.exe` 查壳，或在需要时取用 `wx-dbg`/`wx-unicorn`、`kernel-vendor`（EfiGuard / 调试器插件）与 `scripts/android-lua/`（懒人精灵 Frida dump 脚本）。**优先用 `ig5_dbg` 与 `diec.exe`；仅在 IG5 无法覆盖的场景才使用随包内核/专用组件。**
4. **锚点记录**：调查状态可写入 IG5 `ig5_workspace`，或同步记录在目标工作区 `.re-anchor.md`（成功证据）与 `attempts.md`（失败与弯路），避免跨轮重复踩坑。

---

## 1. 第一步：双轴分诊（先引擎，后验证，再看壳）

**引擎决定方法，验证决定路线，壳只决定顺序。** 详细指纹表见：
- 引擎轴 E01–E12：[references/engine-matrix.md](references/engine-matrix.md)
- 验证轴 A00–A11 & 壳轴 P00–P10：[references/auth-vendor-matrix.md](references/auth-vendor-matrix.md)
- 冲突仲裁、五种最贵误判与止损规则：[references/triage-decision.md](references/triage-decision.md)

### 开工三问（答完再改字节/开调试）
1. **判定点在哪一层？**（本地 / 内嵌 VM / 服务端 / 内核）
2. **判据是什么？**（序列号 / 卡密+机器码 / 会话对象 / 心跳 / 云端下发数据）
3. **服务端能不能仿？**（盐/密钥是否硬编码？是否校验来源 IP？是否有真卡？）

### 三条铁律
1. **只认硬指纹，不认裸串**：`QP`、`a5a6` 等短串极易碰撞，必须靠段名 / 导出表 / 帧格式+抓包 / `RT_VERSION` 多路交叉。
2. **有字符串 ≠ 被调用，有导入 ≠ 会执行**：易语言 IAT 自带文件/注册表/运行库，先插计数或看调用点。
3. **先证伪“加密”与“死数据”假设**：看到中文缺失先查 GBK/UTF-16LE/十六进制；看到静态零引用先加对照组确认不是索引表间接寻址；**穷尽就如实报阻塞层级与已试手段，禁止拿绕行冒充交付。**

### 首轮分诊输出格式
```text
引擎编号：E__（硬依据：____）
验证编号：A__（硬依据：____）
壳编号：  P__（硬依据：____）
判定点层级：本地 / 内嵌VM / 服务端 / 内核
风控红线 / 有无真卡：____
推荐 Playbook：playbooks/__.md（如需细查再看 flows/flow-__ 与 cases/__.md）
IG5 下一步唯一动作：____
```

---

## 2. 按场景直达实战速查卡（Tier 1 · `playbooks/`）

| 命中特征 | 先读速查卡 | 对应详细流程（按需） |
|---|---|---|
| 易语言 / 大漠 / 万捷 A05 / 超克 / 自建 HTTP A07 | [playbooks/01-elang-and-domestic-auth.md](playbooks/01-elang-and-domestic-auth.md) | `flows/flow-01/`, `flows/flow-03/` |
| SP 双壳 A02 / MAPO 麻婆 A03 / VMP / Themida / WebZCM A06 | [playbooks/02-strong-protectors-sp-mapo-vmp.md](playbooks/02-strong-protectors-sp-mapo-vmp.md) | `flows/flow-02/`, `flows/flow-04/`, `flows/flow-06/`, `flows/flow-07/` |
| Nuitka / PyInstaller / .NET / ConfuserEx / DNGuard / Delphi / Electron | [playbooks/03-python-dotnet-delphi-electron.md](playbooks/03-python-dotnet-delphi-electron.md) | `flows/flow-05/` |
| Android APK / 懒人精灵 LRJ / 按键精灵 `.lc` / Auto.js / IL2CPP / 双加固 | [playbooks/04-android-lua-and-hardening.md](playbooks/04-android-lua-and-hardening.md) | `flows/flow-10/` |
| 云端下发 A09 / 裸 TCP 无 DNS A08 / 透明重定向 / 协议仿制服务器 | [playbooks/05-cloud-payload-and-server-emulation.md](playbooks/05-cloud-payload-and-server-emulation.md) | `flows/flow-08/` |

---

## 3. 二级深度参考（按需读取，勿一次性全量加载）

- **实战速查总索引**：[playbooks/README.md](playbooks/README.md)
- **29 份真实案例细档（Tier 2）**：[cases/INDEX.md](cases/INDEX.md)（查具体案例的偏移、脚本思路、卡点复盘）
- **10 条执行槽位原文档（含 Frida Windows 百科与反调试库）**：`flows/flow-01/` ~ `flows/flow-10/`
  - `flow-01`：分诊与通用侦察（含 `references/frida-win/` 完整参考库）
  - `flow-02`：全壳兜底 / Unicorn 去虚化 / 反调试
  - `flow-03`：易语言 + VMP 客户端信任型窗口劫持
  - `flow-04`：QP 量子 / QProtect（VMP 本地授权锁）
  - `flow-05`：DNGuard HVM（.NET）
  - `flow-06`：MAPO 麻婆（MapoEngine）
  - `flow-07`：SP 网络验证（VMP+SE 双壳）
  - `flow-08`：云下发数据固定（硬前置：有真卡）
  - `flow-09`：内核底座（EfiGuard / 调试器插件）
  - `flow-10`：Android Lua 容器还原
