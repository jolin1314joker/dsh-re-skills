# wx-flow-05 · 案例夹（DNGuard HVM）

> **档位**：本槽位 H 盘**无 DNGuard 一手样本**。`Huo` 是「未混淆 .NET」对照组，已收工。


> 触发条件：**A04 硬指纹** —— `DNGuardRTHVM.dll` / `hvmruntm.dll` / `NativeRuntime` / `.NET + 加密 IL` / HVM II。

## ⚠ 先做的否定检查：是不是 DNGuard

> `.NET` ≠ `.NET + DNGuard`。**dnSpy 能正常打开并读出 IL，就不是 DNGuard**，立刻回 `wx-flow-01`，别在这浪费轮次。

三步否定：

```
1. dnSpyEx 打开目标 → 能读方法体？      → 是 = 无 DNGuard，回 flow-01
2. 看同目录伴随 DLL 名                  → 有 DNGuardRTHVM.dll / hvmruntm.dll 才是
3. 看是否有 HVM II / NativeRuntime 字样 → 有 = L4/5 原生 VM，别做全量去虚化
```

## 本槽位的 H 盘样本状况

| 标识 | 判定 | 用途 |
|---|---|---|
| `逆向\Windows\Huo` | **E03 .NET 4.6.2 WPF + Costura，未混淆** | **对照组**：dnSpy 直接可读 AssemblyRef、程序集名 `Huo` v1.0.1.8、`costura.*` 资源 → 证明"是 .NET"完全不等于"要进 flow-05" |

> 本槽位 H 盘**无 DNGuard 一手案例**。知识来自 wx-flow-05 SKILL 与 2.2 分支手册。

## 分级路线（判完等级再动手）

| 等级 | 特征 | 打法 | 边界 |
|---|---|---|---|
| **≤L3 加密 IL** | IL 被加密但仍是 IL | **JIT-hook dump**（hook `compileMethod`，运行时把解密后的 IL 落盘）→ dnSpy 读授权逻辑 | 可做到全量可读 |
| **L4/5 原生 VM** | HVM II / NativeRuntime，方法体在原生 VM 里 | **只冲授权门**（定位 license 判定点，拿判定结果），不做全量去虚化 | 全量去虚化 = 跑偏，立刻收束 |

## 反制要处理的三件

```
① 反调试：附着检测 / 调试器窗口枚举
② 反 dump：dump 后自校验、时间差检测
③ 双 JIT-hook 检测：hook compileMethod 会被发现 → 需要多点冗余或改 hook 时机
```

## 坑

- **hook 时机**：太早（CLR 未初始化）hook 会失败；太晚（目标方法已 JIT）就拿不到。目标方法**首次调用前**是最佳窗口。
- **dump 出来的 IL 需要修元数据**才能被 dnSpy 正常解析，别拿裸 dump 直接判断"没解出来"。
- **Costura/Fody 打包的 .NET** 依赖在资源里，dump 时要把 `costura.*` 一并处理，否则引用解析失败。
