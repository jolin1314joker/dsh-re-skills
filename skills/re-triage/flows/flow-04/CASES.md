# wx-flow-04 · 案例夹（QP 量子 / QProtect）

> **档位**：本槽位 H 盘**无 QP 一手样本**。下表六个 Android 案例全部**不是 QP**，作用是排除法——把「卡密被误当 QP」的六种典型形态各摆一个。


> 触发条件：**A01 硬指纹** —— `VMProtectBeginUltraLockByKey` / `VMProtectSetSerialNumber` / `VMPSerialData` / RSA-4096·8192 序列号锁定 / `dllbox`。

## ⚠ 最重要的一条：别把"卡密"当 QP

> **QP 的验证层就是 VMProtect。** 真正的攻坚点是 **VMP 本地授权锁**，不是网络验证层 ——
> 验证部分社区共识"没多少分析的必要，ret 掉即可"。
> 判定 QP 看的是 **VMP 序列号锁特征**，不是"有登录框 / 有卡密 / 有网络请求"。

实测教训：在 H 盘 56 个项目里 grep `QP`，**几乎每个项目都命中**（两字母串到处撞）。
裸串只能当候选，判定必须靠上面那组结构指纹。

## 本槽位的 H 盘样本状况

| 标识 | 实际判定 | 说明 |
|---|---|---|
| `逆向\Android\com.hhsw.lswl` | **E07b elfin + P09 脚本容器**，非 QP | 按键精灵「小精灵」；`script.lc` 魔数 `eflc` 熵 7.91 未破；UI 是 GBK 明文 JSON |
| `逆向\Android\com.tencent.mmi` | **A07 自建 HTTP**，非 QP | 卡密走 `wy.llua.cn/api/`（appId 75021 / MD5 盐 `ffI56hT92z2XXDXg` / RC4 key `bGe233BJ72v75021`）；仿制服务器端到端跑通 |
| `逆向\Android\com.xingchennzhushou` | **E07a 懒人精灵 + A07**，非 QP | 卡密伪造链路（断网登录+心跳+后台发卡）；8/8 chunk 出 27,414 行 Lua |
| `逆向\Android\com.heifeng.wulinwaizhuanlvse` | E07a | `libengine.so` 与星辰助手字节相同（md5 `149b006a…`） |
| `逆向\Android\com.youdao.dict` | **E07d Auto.js Pro** | `encryptLevel=3`；`iv=MD5(buildId+name)[0:16]`；mKey 硬编码 |
| `逆向\Android\com.wlwzsnzy.tt_v1.0.3` | **E08 Unity IL2CPP** | 不是 QP；裸 IP 无 DNS + iptables NAT 重定向 |
| `逆向\Android\com.xingchennzhu` | 空目录 | 疑为 `com.xingchennzhushou` 误建，建议合并 |

**结论：H 盘没有 QP 一手样本。** 本槽位知识来自 wx-flow-04 SKILL 与 2.2 分支手册。遇到真 QP 目标，跑完回填本表。

## 双路线（进槽位后第一问：有没有真卡）

| 路线 | 前提 | 做法 | 禁区 |
|---|---|---|---|
| **持卡动态** | 有真实有效卡 | 卡正常登录 → 运行中定位 `EnterRVA` / `TEB+0x100` 序列号槽 / 授权锁保护标记 | **禁 x64dbg 附加主程序登录环境**（风控拉黑封机） |
| **无卡硬路线** | 无卡 | VMP 授权锁 keygen（patch 模数）+ patch 解密结果（`VMPSerialData` 重新生成）+ DLL 辅助注入（`RtlAllocateHeap` Hook + salt 提取 + 大数解密） | 别指望 ret 掉网络层就完事 —— 锁在本地 |

## 坑

- **`dllbox` 是可干接的辅助 DLL**，优先级高于直接啃主程序 VMP 段。
- **RSA 位数决定难度**：4096 起，patch 模数比暴力分解现实得多。
- **验证层 ret 掉 ≠ 授权通过**。序列号锁会在后续功能调用处二次校验，必须把 `VMPSerialData` 补成合法结构。
