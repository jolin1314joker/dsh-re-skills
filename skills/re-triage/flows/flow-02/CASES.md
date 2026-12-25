# wx-flow-02 · 案例夹（全壳兜底脱壳）

> **档位**：A 收工 2 个 / **B 半成品 4 个**。见 `wip-ledger.md`：**B05 xigua0702**（脱壳未做）、**B06 XG_AutoActive**（内层未脱）、**B01 SP**、**B02 35-38_.sp**。


> 本槽位是**兜底**：任何壳 + 反调试，剥到"能看见授权位"即停，不全量还原。
> ⚠ 禁止自主调用。只能由 `wx-flow-01` 交接，或 flow-03~8 碰壁回退进入。
> **回退进场第一动作**：读 `<目标目录>\.claude\CLAUDE.md` + `attempts.md`，按锚点接力，不从头重做。

## 命中本槽位的 7 个案例

| 标识 | 壳 | 关键事实 | 状态 |
|---|---|---|---|
| `逆向\Windows\xigua0702` | **P06 自研整文件加密** | 48.7 MB 里 **32 MB 纯随机**（重合指数 = 理论随机值 1/256）、13.94 MB 另一段；易语言（RT_VERSION `Comments=http://www.eyuyan.com`）；REA 报 `not-managed`、`executable: False`、`analyze→provider_timeout`（`list_documents` 330 s 硬上限） | 归档，脱壳未做 |
| `逆向\Windows\XG_AutoActive` | **P02 Safengine 内层** | 外层易语言加载器（PE32 4 节）overlay 36.8 MB 里藏 Safengine 内层 PE（7 节）；`Map\*.scs` 321 个整文件加密 31.6 MB，熵 7.997–7.999 | 静态判定完成 |
| `逆向\其他\SP` | **P02 SVMProtect** | `.svmp1`–`.svmp5`；已有 pesieve 进程内存 realigned dump 103 MB 可复用；**禁 x64dbg 附加**，动态只能外部读写 | 进行中（卡密登录链待触发） |
| `逆向\Windows\autoKaipao_kk2610290` | **P03 Themida 3.x + WinLicense** | 主程序 + 看门狗 + 卡密 SDK 三件套全 Themida；判定被推到服务端（→ 转 A06） | 完成 |
| `逆向\Windows\FishingCat_GeekCat` | **P07 UPX** | 加壳 2,552,832 B → 脱壳 8,924,160 B；脱完即可做等长替换 | 完成 |
| `逆向\Windows\rensan_anjian-xiaojingling` | **P06 自研 6 个 RWX 节** | 77 MB 主程序；内存切出 43.4 MB ZIP（内含 qmcfile） | 完成 |
| `研究\协议\chchat.icu` | ? | 无 README，待分诊 | — |

## 从案例沉淀的脱壳判断

1. **先判"值不值得脱"**。自研整文件加密（xigua0702 32 MB 纯随机、XG 的 321 个 .scs）往往是**每次更新重做**，成本不划算时要明说，让操作者裁决，别闷头干三天。
2. **单文件加密 vs 循环加密分开判**。重合指数 ≈ 1/256 = 纯随机流（可能是压缩或流密码），不是分组密码的固定块特征；321 个头全不同说明每文件独立密钥/独立 IV。
3. **壳分内外层**。XG 那类"易语言加载器 overlay 里藏内层 PE"的结构，先按 overlay 偏移切出内层，再对内层 DIE，别对外层下结论。
4. **Themida 出现时先查判定层位置**。WinLicense 常把卡密判定推到服务端，客户端根本没有明文判定点 —— 这时候脱壳是白干，转协议还原。
5. **UPX 别过度设计**。5 分钟的事，脱完立刻做等长字节替换验证功能。
6. **内核级反反调试走 `wx-dbg.sys`**（见 `wx-flow-02\wx-dbg.md`）。`WanxuHide.sys` 已确认驱动自身缺陷（`sc start` → 1168 / `NtLoadDriver` → `STATUS_NOT_FOUND`），别在那上面耗。

## 回退契约（从 flow-03~8 进来时）

```
1. 读 <目标目录>\.claude\CLAUDE.md —— 前面槽位已确证的地址/常量/判据全在里面
2. 读 attempts.md —— 已试过什么、怎么失败的
3. 从"最后一个成功锚点"往后接，禁止从 OEP 重新走一遍
4. 只在"授权位置"上做功；授权之外保持黑盒即合格
5. 穷尽仍不动 → 报"卡在第几层 / 什么机制 / 已试工具清单"（这是有效结论，不是失败）
```
