# 案例库索引（每个逆向一个目录）

> 每个目录 = 一个真实逆向案例，`.md` 写的是**这个目标是怎么逆向的、流程一步步是什么**。
> 一级手底稿：`本地历史归档（未随包分发） 行工作日志原文）、`../references/case-index.md`、各项目 `05_报告\`。
> 判定维度：引擎编号 E__ / 验证编号 A__ / 壳编号 P__，定义见 `../references/engine-matrix.md`、`auth-vendor-matrix.md`。

## 按流程丰富度排序

| # | 目录 | 平台 | 引擎 | 验证 | 壳 | 流程步数 | 结果 |
|---|---|---|---|---|---|---|---|
| 1 | `~~com.xingchennzhu~~ (已剔除空目录)shou` | Android | E07a 懒人精灵 | A07 合鑫云 | P09 LRJ | **~64** | ✅ 卡密伪造 + 8/8 chunk 出 27,414 行 Lua |
| 2 | `FishingOrange` | Win | E01 易语言+大漠 | A00/A07 | 无 | **~33** | ✅ 交付 2.86（4 字符串 + 1 处 NOP） |
| 3 | `xigua0702` | Win | E01 易语言 | 网络验证库静默回调 | P06 整文件加密 | **~28** | ⚠️ 静态判定 + 动态脱壳完成；HAP 冲突未解 |
| 4 | `QY` | Win | E05 PyInstaller(3.12→3.13) | A07 自建 | 6 层加密 | **~28** | ✅ 卡密全废 + 插件在游戏内生效 |
| 5 | `chaoke-baipiao-client` | Win | E01+E05 | **A05 万捷** | — | **~30** | ✅ 万捷 RC4+Up 链全复现 + 交付 v51 |
| 6 | `Huo` | Win | E03 .NET+E06 Go | A07+A09 | — | **22** | ✅ 全流量解密 20/20 + 伪造响应成功 |
| 7 | `com.heifeng.wulinwaizhuanlvse` | Android | E07a 懒人精灵 | — | P09 LRJ | **20** | ✅ 15 chunk / 14 反编译 / 1.59 MB |
| 8 | `xuz6.com` | Web | E10 JS | A11 | — | **12** | ✅ 8 项修复验证 + 白屏闭环 |
| 9 | `FishingCat_自研` | Win | **E04 Nuitka** | A09 | — | **11** | ✅ 17 模块/13 类/337 方法复原 |
| 10 | `SP` | Win | E01 易语言 | **A02 SP** | **P02 .svmp1-5** | **10** | ⚠️ 壳定性 + 103 MB dump，卡登录链 |
| 11 | `87_Freeman` | Win | E01+E02+E10 | A07 | P07 UPX | **9** | ✅ 机器码算法 + AES256-ECB 全解 |
| 12 | `chaoke-quanneng-wudao` | Win | E01 | A08 MySQL 协议 | 加密壳 | **9** | ⚠️ 同族定位完成，待抓 daima |
| 13 | `com.wlwzsnzy.tt_v1.0.3` | Android | E08 IL2CPP | A08+A09 | — | **8** | ⚠️ iptables NAT 接管成功，应答未实现 |
| 14 | `lieyanjuexing.ziyuanjia.cc` | Web | E10 JS | A11 | — | **7** | ✅ 51 端点 + 5 项实证 |
| 15 | `com.tencent.mmi` | Android | E11 | A07 路亚 | **P08 360+灵犀双加固** | **7** | ✅ 仿制服务器端到端跑通 |
| 16 | `YonghengZhengban_Huiyue` | Win | E01 | **A03 MAPO** | **P04 MapoEngine v2.2.0** | **6** | ⚠️ 壳定性 + 段 dump，等卡密 |
| 17 | `autoKaipao_kk2610290` | Win | E01+E12 | **A06 WebZCM** | **P03 Themida** | **5** | ✅ 协议 22 帧全留存 |
| 18 | `JiangHu_KaiPian_GEE` | Win | E02 Delphi | — | — | 见 README | ⚠️ PAK 全解，索引表未解 |
| 19 | `rensan_anjian-xiaojingling` | Win | **E07c mymacro** | — | P06+P09 | 见 README | ✅ 脚本 + 403 模板全还原 |
| 20 | `FishingCat_GeekCat` | Win | E04 Nuitka | A07 | P07 UPX | 见 README | ✅ 脱壳 + 4 处等长替换 |
| 21 | `com.youdao.dict` | Android | **E07d Auto.js Pro** | — | P09 | 见 README | ✅ 可用版产出 |
| 22 | `com.hhsw.lswl` | Android | **E07b elfin** | — | P09 `.lc` | 见 README | ❌ `.lc` 一字节未破（已裁决收工） |
| 23 | `XG_AutoActive` | Win | E01+E09 | — | P06+P02 | 见 README | ⚠️ 静态判定完成 |
| 24 | `35-38_.sp` / `Tongzhan_sp` | Win | E01 | A02 | P02 | 仅入库 | 重复建档，合并至 `SP` |
| 25 | `XG_Huoyue` / `XG_RuntimeBroker` / `XG_WeGame_protocol_RuntimeBroker` / `Yujian_Miaokai` | Win | ? | ? | ? | 仅入库 / 少量 | 待分诊（`XG_RuntimeBroker` 有 414 py 载荷） |
| 26 | `~~118-ops~~ (非逆向，已剔除)` | — | — | — | — | — | 非逆向（运维），改归开发 |
| — | `~~com.xingchennzhu~~ (已剔除空目录)` | Android | — | — | — | 0 | ⛔ **空目录（0 条目）**，误建；台账/交付索引/历史快照三处搜 `xingchennzhu` 全 0 命中，判为 `~~com.xingchennzhu~~ (已剔除空目录)shou` 手误 |

**合计 31 个目录 = 30 个真实案例 + 1 个空目录记录。**

## 每个目录的 `.md` 固定结构

```
0. 目标速览        平台 / SHA256 / 引擎 E__ / 验证 A__ / 壳 P__ / 结果
1. 流程总览        一张编号流程图 —— 先看这个
2. 分步详解        每步：动作 → 方法工具 → 判据 → 产物
3. 关键判据        怎么确认的（硬证据，不是"看起来像"）
4. 卡点与弯路      真实的失败、推翻过的结论
5. 可复用到别处    方法提炼
6. 产物清单        能直接拿去用的东西
```

## 三条使用纪律

1. **先看第 1 节流程图** —— 需要的是路径，不是细节。
2. **第 3 节关键判据不可跳** —— 每个案例最有价值的不是"做了什么"，是"怎么确认做对了"。
3. **第 4 节的弯路要读** —— 那里面全是踩过的坑，比成功步骤省时间。
