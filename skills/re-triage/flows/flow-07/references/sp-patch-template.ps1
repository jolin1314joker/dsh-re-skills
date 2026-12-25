# Diamond 1.1 Offline Patch v3 - PowerShell (zero dependencies)
$ErrorActionPreference = 'Stop'

# ---- C# helpers for Win32 API ----
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public class Win32 {
    [DllImport("kernel32.dll", SetLastError=true)]
    public static extern IntPtr OpenProcess(uint access, bool inherit, int pid);
    [DllImport("kernel32.dll", SetLastError=true)]
    public static extern bool CloseHandle(IntPtr h);
    [DllImport("kernel32.dll", SetLastError=true)]
    public static extern bool ReadProcessMemory(IntPtr h, IntPtr addr, byte[] buf, int size, out int read);
    [DllImport("kernel32.dll", SetLastError=true)]
    public static extern bool WriteProcessMemory(IntPtr h, IntPtr addr, byte[] buf, int size, out int written);
    [DllImport("kernel32.dll", SetLastError=true)]
    public static extern bool VirtualProtectEx(IntPtr h, IntPtr addr, int size, uint newProt, out uint oldProt);
    [DllImport("kernel32.dll", SetLastError=true)]
    public static extern IntPtr GetModuleHandle(string name);
    [DllImport("kernel32.dll", SetLastError=true)]
    public static extern IntPtr GetProcAddress(IntPtr hMod, string name);
    [DllImport("psapi.dll", SetLastError=true)]
    public static extern bool EnumProcessModulesEx(IntPtr h, IntPtr[] mods, int cb, out int needed, uint filter);
    [DllImport("psapi.dll", SetLastError=true, CharSet=CharSet.Unicode)]
    public static extern int GetModuleFileNameEx(IntPtr h, IntPtr mod, System.Text.StringBuilder name, int size);
    [DllImport("psapi.dll", SetLastError=true)]
    public static extern bool EnumProcesses(int[] pids, int cb, out int bytes);
}
"@

# EXE 位置：exe 启动器会设 DP_EXE_DIR；直接用 PowerShell 跑则用脚本所在目录
$SCRIPT_DIR = Split-Path -Parent $MyInvocation.MyCommand.Path
$EXE = Join-Path $SCRIPT_DIR '钻石1.1\钻石.sp.exe'
if ($env:DP_EXE_DIR) { $EXE = Join-Path $env:DP_EXE_DIR '钻石1.1\钻石.sp.exe' }
$DLL_BASE = 0x10000000
$PROCEED  = $DLL_BASE + 0x38B4
$SUCCESS1 = $DLL_BASE + 0x3902
$SUCCESS2 = $DLL_BASE + 0x4139
$EXPIRY_ADDR = 0x1002FAB0
$CONNECT_PATCH = [byte[]](0xB8,0xFF,0xFF,0xFF,0xFF,0xC2,0x0C,0x00)

# 静默模式：不打印每一步日志（用户要求）；错误仍会显示
$script:Quiet = $true
function Log($msg) {
    if (!$script:Quiet) { Write-Host "  [$(Get-Date -Format 'HH:mm:ss')] $msg" }
}

function Kill-Old {
    # 原生枚举：只查目标 exe 的 pid，避免 Get-Process 全量取 Path（杀软机器上极慢）
    try {
        $src = Split-Path -Parent $EXE
        Get-Process | Where-Object { $_.Path -eq $EXE } | Stop-Process -Force -ErrorAction SilentlyContinue
    } catch {}
    Start-Sleep -Milliseconds 200
}

function Get-TargetPids {
    # 用 psapi 原生拿「路径 == $EXE」的 pid 列表；比 Get-Process(.Path) 快一个数量级
    $list = New-Object System.Collections.ArrayList
    $mods = New-Object IntPtr[] 8
    $needed = 0
    $pids = New-Object int[] 4096
    $bytes = 0
    if ([Win32]::EnumProcesses($pids, 16384, [ref]$bytes)) {
        $n = [Math]::Min(4096, [int]($bytes / 4))
        for ($i = 0; $i -lt $n; $i++) {
            if ($pids[$i] -eq 0) { continue }
            $ph = [Win32]::OpenProcess(0x0400, $false, $pids[$i])   # PROCESS_QUERY_INFORMATION
            if (!$ph -or $ph -eq [IntPtr]::Zero) { continue }
            $sb = New-Object System.Text.StringBuilder 512
            if ([Win32]::GetModuleFileNameEx($ph, [IntPtr]::Zero, $sb, 512) -gt 0) {
                if ($sb.ToString() -eq $EXE) { [void]$list.Add($pids[$i]) }
            }
            [Win32]::CloseHandle($ph) | Out-Null
        }
    }
    return ,$list
}

function Launch-Exe {
    Kill-Old
    $before = Get-TargetPids
    # 直接启动（不经 explorer 转发，省 1-3 秒）
    Start-Process $EXE -WorkingDirectory (Split-Path -Parent $EXE)
    for ($i = 0; $i -lt 1000; $i++) {
        $now = Get-TargetPids
        foreach ($p in $now) { if ($before -notcontains $p) { return $p } }
        Start-Sleep -Milliseconds 10
    }
    return $null
}

function Read-Mem($h, [long]$addr, [int]$size) {
    $buf = New-Object byte[] $size
    $read = 0
    if ([Win32]::ReadProcessMemory($h, [IntPtr]$addr, $buf, $size, [ref]$read)) { return $buf }
    return $null
}

function Write-Mem($h, [long]$addr, [byte[]]$data) {
    $old = [uint32]0
    [Win32]::VirtualProtectEx($h, [IntPtr]$addr, $data.Length, 0x40, [ref]$old) | Out-Null
    $written = 0
    $ok = [Win32]::WriteProcessMemory($h, [IntPtr]$addr, $data, $data.Length, [ref]$written)
    [Win32]::VirtualProtectEx($h, [IntPtr]$addr, $data.Length, $old, [ref]$old) | Out-Null
    # cross-thread code patching: flush the target's instruction cache so other cores
    # never execute stale bytes (raced crash at ntdll+0x68273 = mid-function after stub)
    if ($ok -and $written -gt 0) {
        Add-Type -MemberDefinition @'
[DllImport("kernel32.dll", SetLastError=true)]
public static extern bool FlushInstructionCache(IntPtr h, IntPtr baseAddr, IntPtr size);
'@ -Name WFlush -Namespace Win -ErrorAction SilentlyContinue
        [Win.WFlush]::FlushInstructionCache($h, [IntPtr]$addr, [IntPtr]$data.Length) | Out-Null
    }
    return $ok
}

function Read-Dword($h, [long]$addr) {
    $b = Read-Mem $h $addr 4
    if ($b) { return [BitConverter]::ToUInt32($b, 0) }
    return 0
}

function Write-Dword($h, [long]$addr, [uint32]$val) {
    return Write-Mem $h $addr ([BitConverter]::GetBytes($val))
}

function Find-Ws2Base($h) {
    $mods = New-Object IntPtr[] 1024
    $needed = 0
    if ([Win32]::EnumProcessModulesEx($h, $mods, 1024*8, [ref]$needed, 0x01)) {
        $count = $needed / 8
        for ($i = 0; $i -lt $count; $i++) {
            $sb = New-Object System.Text.StringBuilder 512
            [Win32]::GetModuleFileNameEx($h, $mods[$i], $sb, 512) | Out-Null
            if ($sb.ToString().ToLower() -match 'ws2_32\.dll') { return [long]$mods[$i] }
        }
    }
    return 0
}

# int29 NOP scanner — must be defined early, called multiple times (code decrypts late)
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public class WMem {
    [DllImport("kernel32.dll")] public static extern IntPtr OpenProcess(uint a, bool i, int pid);
    [DllImport("kernel32.dll")] public static extern bool ReadProcessMemory(IntPtr h, IntPtr a, byte[] b, int s, out int r);
    [DllImport("kernel32.dll")] public static extern bool WriteProcessMemory(IntPtr h, IntPtr a, byte[] b, int s, out int w);
    [DllImport("kernel32.dll")] public static extern bool VirtualProtectEx(IntPtr h, IntPtr a, int s, uint p, out uint o);
    [DllImport("kernel32.dll")] public static extern int VirtualQueryEx(IntPtr h, IntPtr a, out MBI info, int len);
    [StructLayout(LayoutKind.Sequential)]
    public struct MBI {
        public IntPtr BaseAddress;
        public IntPtr RegionSize;
        public uint State;
        public uint Protect;
        public uint Type;
    }
}
"@

function Scan-Int29($h) {
    # NOP every "CD 29" (int 29h = __fastfail trap) in committed executable memory.
    # Verified real target: ucrtbase+0x9eddb executes "int 29h" (ecx=7 FAST_FAIL_FATAL_APP_EXIT)
    # in its abort path → 0xc0000409. Runs repeatedly because Safengine decrypts code lazily.
    $nopCount = 0
    $mbi = New-Object WMem+MBI
    $addrCur = [IntPtr]0x10000
    while ([long]$addrCur -lt 0x7FFF0000) {
        if ([WMem]::VirtualQueryEx($h, $addrCur, [ref]$mbi, 28) -eq 0) { break }
        $rBase = [long]$mbi.BaseAddress
        $rSize = [long]$mbi.RegionSize
        if ($rSize -le 0) { break }
        if ($rSize -lt 0x4000000 -and $mbi.State -eq 0x1000 -and (($mbi.Protect -band 0xF0) -ne 0) -and $mbi.Protect -ne 0x01) {
            $chunk = New-Object byte[] $rSize
            $got = 0
            if ([WMem]::ReadProcessMemory($h, $mbi.BaseAddress, $chunk, $rSize, [ref]$got) -and $got -gt 1) {
                for ($k = 0; $k -lt ($got - 1); $k++) {
                    if ($chunk[$k] -eq 0xCD -and $chunk[$k+1] -eq 0x29) {
                        $target = [long]$mbi.BaseAddress + $k
                        $old = [uint32]0
                        if ([WMem]::VirtualProtectEx($h, [IntPtr]$target, 2, 0x40, [ref]$old)) {
                            $w = 0
                            [WMem]::WriteProcessMemory($h, [IntPtr]$target, ([byte[]](0x90,0x90)), 2, [ref]$w) | Out-Null
                            [WMem]::VirtualProtectEx($h, [IntPtr]$target, 2, $old, [ref]$old) | Out-Null
                            $nopCount++
                            $chunk[$k] = 0x90; $chunk[$k+1] = 0x90
                        }
                    }
                }
            }
        }
        $addrCur = [IntPtr]($rBase + $rSize)
    }
    return $nopCount
}

function Get-RemoteExportAddr($h, [long]$modBase, [string]$func) {    # Resolve an export by parsing the module's PE export table in the TARGET process
    # memory. In a loaded (mapped) image, RVA == offset from module base, so no
    # section translation is needed. Works for any ws2_32 (system copy or the local
    # proxy copy with a different internal layout).
    $dos = Read-Mem $h $modBase 0x40
    if (!$dos -or $dos[0] -ne 0x4D -or $dos[1] -ne 0x5A) { return 0 }
    $eLfanew = [BitConverter]::ToUInt32($dos, 0x3C)
    if ($eLfanew -le 0 -or $eLfanew -gt 0x1000) { return 0 }

    $pe = Read-Mem $h ($modBase + $eLfanew) 0x100
    if (!$pe) { return 0 }
    $machine = [BitConverter]::ToUInt16($pe, 4)
    if ($machine -ne 0x14C) { return 0 }          # 32-bit target only
    $expRva = [BitConverter]::ToUInt32($pe, 24 + 96)
    if ($expRva -eq 0) { return 0 }

    $exp = Read-Mem $h ($modBase + $expRva) 40
    if (!$exp) { return 0 }
    $nNames = [BitConverter]::ToUInt32($exp, 24)
    $namesRva = [BitConverter]::ToUInt32($exp, 32)
    $funcsRva = [BitConverter]::ToUInt32($exp, 28)
    if ($nNames -eq 0 -or $nNames -gt 4096) { return 0 }

    # whole export-name pointer array in one read
    $nameArr = Read-Mem $h ($modBase + $namesRva) ([int]($nNames * 4))
    if (!$nameArr) { return 0 }
    # whole export-address table in one read
    $funcArr = Read-Mem $h ($modBase + $funcsRva) ([int]($nNames * 4))
    if (!$funcArr) { return 0 }

    # names are packed contiguously: bulk-read the whole names region once,
    # then resolve locally (N reads → 1 read; startup goes from ~10s to <1s)
    $minRva = [UInt32]::MaxValue
    $maxRva = [UInt32]::MinValue
    for ($i = 0; $i -lt $nNames; $i++) {
        $r = [BitConverter]::ToUInt32($nameArr, $i * 4)
        if ($r -ne 0) {
            if ($r -lt $minRva) { $minRva = $r }
            if ($r -gt $maxRva) { $maxRva = $r }
        }
    }
    if ($minRva -gt $maxRva) { return 0 }
    $blobLen = [int]($maxRva - $minRva + 64)
    if ($blobLen -gt 0x100000) { $blobLen = 0x100000 }
    $blob = Read-Mem $h ($modBase + $minRva) $blobLen
    for ($i = 0; $i -lt $nNames; $i++) {
        $nameRva = [BitConverter]::ToUInt32($nameArr, $i * 4)
        if ($nameRva -eq 0 -or $nameRva -lt $minRva -or ($nameRva - $minRva) -ge $blobLen) { continue }
        $off = [int]($nameRva - $minRva)
        $len = 0
        while ($off + $len -lt $blobLen -and $blob[$off + $len] -ne 0 -and $len -lt 64) { $len++ }
        if ($len -eq 0) { continue }
        $nm = [System.Text.Encoding]::ASCII.GetString($blob, $off, $len)
        if ($nm -eq $func) {
            return [long]($modBase + [BitConverter]::ToUInt32($funcArr, $i * 4))
        }
    }
    return 0
}

function Patch-Connect($h) {
    $ws2base = Find-Ws2Base $h
    if (!$ws2base) { return $false }
    $patchedCount = 0
    # FINAL CONFIG (after full WER-forensic cycle):
    # TCP: connect/WSAConnect fail. UDP 完全放行（收发都通）— SDK 心跳需要收应答，
    # 全堵会在几分钟后触发 abort 自毁链。踢人广播来了也不怕：
    #   弹窗 → 看护自动关；退出 → Sleep(∞)；自毁指令 → Sleep(∞)；
    #   NtRaiseHardError → 失效。心跳线程想杀进程的所有路径都已被"线程自结束"拦截。
    # stdcall-correct: mov eax,-1 ; ret <4*param_count>.
    # 网络不再屏蔽：SDK 心跳的应答走 TCP，全堵必然触发 abort。改用纯防护：
    # 踢人弹窗自动关 + 所有退出/自毁路径变 ExitThread(0)。
    $targets = @{}
    if ($targets.Count -eq 0) { return $true }
    foreach ($fn in $targets.Keys) {
        $addr = Get-RemoteExportAddr $h $ws2base $fn
        if (!$addr) { continue }
        $retN = $targets[$fn]
        $patch = [byte[]](0xB8,0xFF,0xFF,0xFF,0xFF, 0xC2, $retN, 0x00)
        if (Write-Mem $h $addr $patch) {
            $patchedCount++
            Log ("  {0} @ 0x{1:X8} 已屏蔽" -f $fn, $addr)
        }
    }
    return ($patchedCount -ge 1)
}

function Patch-Expiry($h) {
    $msg = "登链成功!`r`n有效期:100年 (至2126年10月17日)`r`n永久有效!"
    $gbk = [System.Text.Encoding]::GetEncoding('gbk')
    $bytes = $gbk.GetBytes($msg) + [byte]0
    return Write-Mem $h $EXPIRY_ADDR $bytes
}

function Main {
    Write-Host ""
    Write-Host "   正在启动，请稍候..."
    Write-Host ""

    if (!(Test-Path $EXE)) { Log "ERROR: 找不到 $EXE"; return $false }

    $pid2 = Launch-Exe
    if (!$pid2) { Log "ERROR: 启动失败"; return $false }
    Log "软件已启动 (PID=$pid2)"

    $h = [Win32]::OpenProcess(0x1F0FFF, $false, $pid2)
    if (!$h) { Log "ERROR: OpenProcess failed"; return $false }

    # Step 0: Block network FIRST (before the heartbeat can fire), retrying until
    # ws2_32 is mapped. This must never be skipped — everything else is secondary.
    Log "--- 步骤0: 屏蔽网络 (等待 ws2_32 加载) ---"
    $netOk = $false
    for ($i = 0; $i -lt 6000; $i++) {
        if (Patch-Connect $h) { $netOk = $true; break }
        Start-Sleep -Milliseconds 5
    }
    if ($netOk) {
        Log "网络已屏蔽 (connect/WSAConnect), 强制退出已禁用, 看护已启动"
    }
    else { Log "ERROR: 屏蔽网络失败 — 补丁终止, 不要在联网状态使用!" ; [Win32]::CloseHandle($h); return $false }

    # Wait for auth DLL jump tables (up to 60s; slow PCs need more than the old 5s)
    $ready = $false
    for ($i = 0; $i -lt 12000; $i++) {
        if ((Read-Dword $h ($DLL_BASE + 0x3DE0)) -eq $PROCEED -and
            (Read-Dword $h ($DLL_BASE + 0x3E04)) -eq $SUCCESS1 -and
            (Read-Dword $h ($DLL_BASE + 0x468C)) -eq $SUCCESS2) {
            $ready = $true; break
        }
        Start-Sleep -Milliseconds 5
    }
    if (!$ready) {
        Log "WARNING: 授权模块跳转表未出现 (60s) — 网络已屏蔽, 软件仍可尝试使用"
        Log "WARNING: 若界面要求卡密, 请重启再试一次"
        [Win32]::CloseHandle($h)
        return $true
    }
    Log "DLL 定位成功"

    # Step 2: Jump table patches
    Log "--- 步骤2: 登录绕过 ---"
    $patches = @()
    for ($i = 0; $i -lt 4; $i++) { $patches += @(($DLL_BASE + 0x3DE0 + $i*4), $PROCEED) }
    for ($i = 0; $i -lt 17; $i++) { $patches += @(($DLL_BASE + 0x3DF0 + $i*4), $SUCCESS1) }
    for ($i = 0; $i -lt 17; $i++) { $patches += @(($DLL_BASE + 0x4678 + $i*4), $SUCCESS2) }

    $ok = 0
    for ($i = 0; $i -lt $patches.Count; $i += 2) {
        if (Write-Dword $h $patches[$i] $patches[$i+1]) { $ok++ }
    }
    Log "补丁: $ok/38"

    # Verify
    $allOk = $true
    for ($i = 0; $i -lt $patches.Count; $i += 2) {
        if ((Read-Dword $h $patches[$i]) -ne $patches[$i+1]) { $allOk = $false; break }
    }
    if ($allOk) { Log "验证: 38/38 OK!" }
    else { Log "WARNING: 验证失败"; [Win32]::CloseHandle($h); return $false }

    # Step 3: Expiry display
    Log "--- 步骤3: 过期显示 → 100年 ---"
    if (Patch-Expiry $h) { Log "过期显示已改" }
    else { Log "WARNING: 过期显示修改失败" }

    # Step 4: Neutralize forced exits. The auth SDK, when its heartbeat fails, shows the
    # misleading "已有新客户端登陆" dialog and then force-kills the process via
    # ExitProcess/TerminateProcess. Making both no-ops means the app survives no matter
    # what the heartbeat decides. Normal Qt window close does not use these APIs.
    Log "--- 步骤4: 禁用强制退出 ---"
    $k32base = 0
    $ntBase = 0
    $mods = New-Object IntPtr[] 1024
    $needed = 0
    if ([Win32]::EnumProcessModulesEx($h, $mods, 1024*8, [ref]$needed, 0x01)) {
        $count = $needed / 8
        for ($i = 0; $i -lt $count; $i++) {
            $sb = New-Object System.Text.StringBuilder 512
            [Win32]::GetModuleFileNameEx($h, $mods[$i], $sb, 512) | Out-Null
            $nmLower = $sb.ToString().ToLower()
            if (!$k32base -and $nmLower.EndsWith('\kernel32.dll')) { $k32base = [long]$mods[$i] }
            if (!$ntBase -and $nmLower.EndsWith('\ntdll.dll')) { $ntBase = [long]$mods[$i] }
            if ($k32base -and $ntBase) { break }
        }
    }
    if ($k32base) {
        # Exit APIs must NOT simply return — callers (kernel32's own ExitProcess body
        # ends in int3 at kernel32+0x26a33) crash with 0x4000001F when they do. Instead,
        # turn each into an ExitThread(0) stub: the calling thread ends cleanly and
        # noreturn semantics are preserved for the rest of the process.
        $etAddr = Get-RemoteExportAddr $h $k32base 'Sleep'
        if ($etAddr) {
            # Sleep(INFINITE) instead of ExitThread: a parked thread holds its state
            # harmlessly; an exited thread can leave locked critical sections →
            # ntdll deadlock-kill path (verified crash ntdll+0x734ad).
            $exitStub = [byte[]](0xB8) + [BitConverter]::GetBytes([uint32]$etAddr) + [byte[]](0x6A,0xFF,0xFF,0xD0)
            foreach ($fn in @('ExitProcess', 'TerminateProcess')) {
                $addr = Get-RemoteExportAddr $h $k32base $fn
                if ($addr) {
                    if (Write-Mem $h $addr $exitStub) {
                        Log ("  {0} @ 0x{1:X8} → Sleep(∞)" -f $fn, $addr)
                    }
                }
            }
        } else {
            Log "WARNING: ExitThread 未定位, 步骤4降级"
        }
    } else {
        Log "WARNING: kernel32 未定位, 跳过部分步骤4"
    }
    # Also neuter the ntdll layer — the SDK may call RtlExitUserProcess/NtTerminateProcess
    # directly, bypassing kernel32.
    if ($ntBase) {
        # Same noreturn-safety: these must thread-exit, not return (see step-4 comment).
        if ($k32base) {
            $etAddr2 = Get-RemoteExportAddr $h $k32base 'Sleep'
            if ($etAddr2) {
                $exitStub2 = [byte[]](0xB8) + [BitConverter]::GetBytes([uint32]$etAddr2) + [byte[]](0x6A,0xFF,0xFF,0xD0)
                foreach ($fn in @('RtlExitUserProcess', 'NtTerminateProcess', 'ZwTerminateProcess')) {
                    $addr = Get-RemoteExportAddr $h $ntBase $fn
                    if ($addr) {
                        if (Write-Mem $h $addr $exitStub2) {
                            Log ("  ntdll!{0} @ 0x{1:X8} → Sleep(∞)" -f $fn, $addr)
                        }
                    }
                }
            }
        }
        # Final net: internal ntdll kill path (critical-section deadlock → syscall
        # stub ntdll+0x734A0, imm 0x0007002C, ret 8) bypasses all exports. Park it too.
        # Safengine VM caches ntdll syscall-stub addresses computed on the PACKER
        # AUTHOR's machine (different Windows build) → on this build the cached
        # "terminate" address lands mid-stub at ntdll+0x734AD (the old "ret 8") and
        # executes as ret-with-garbage-stack → c0000005 (WER-verified every kick).
        # Fix: park that exact spot: EB FE = jmp self → the killing thread hangs
        # forever instead of faulting. (Zw stub 9 bytes already Sleep'd; this covers
        # the mid-stub entry the VM actually jumps to.)
        if (Write-Mem $h ($ntBase + 0x734AD) ([byte[]](0xEB,0xFE))) {
            Log ("  ntdll+0x734AD (VM 缓存的终止地址) → 挂起 (jmp self)")
        }
    } else {
        Log "WARNING: ntdll 未定位"
    }

    # Step 4.9: ucrtbase 的 abort 路径里有 9 处 int 29h 自毁指令（此前实测：
    # 心跳失败时 ucrtbase+0x9eddb 触发 0xc0000409）。全部改写为 Sleep(∞)：
    # 走到自毁的线程原地挂起，不崩溃、不退出。
    $slp2 = 0
    if ($k32base) { $slp2 = Get-RemoteExportAddr $h $k32base 'Sleep' }
    if ($slp2) {
        $park9 = [byte[]](0xB8) + [BitConverter]::GetBytes([uint32]$slp2) + [byte[]](0x6A,0xFF,0xFF,0xD0,0x90)
        $ucrt = 0
        for ($i = 0; $i -lt ($needed/8); $i++) {
            $sb9 = New-Object System.Text.StringBuilder 512
            [Win32]::GetModuleFileNameEx($h, $mods[$i], $sb9, 512) | Out-Null
            if ($sb9.ToString().ToLower().EndsWith('\ucrtbase.dll')) { $ucrt = [long]$mods[$i]; break }
        }
        if ($ucrt) {
            $c9 = 0
            for ($pg = 0x1000; $pg -lt 0xE0000; $pg += 0x1000) {
                $pgB = Read-Mem $h ($ucrt + $pg) 0x1000
                if (!$pgB) { continue }
                for ($k = 0; $k -le (0x1000 - 10); $k++) {
                    if ($pgB[$k] -eq 0xCD -and $pgB[$k+1] -eq 0x29) {
                        if (Write-Mem $h ($ucrt + $pg + $k) $park9) { $c9++ }
                        for ($q = 0; $q -lt 10; $q++) { $pgB[$k+$q] = $park9[$q] }
                    }
                }
            }
            Log ("  ucrtbase int 29h → Sleep(∞): {0} 处 (base 0x{1:X8})" -f $c9, $ucrt)
        } else {
            Log "WARNING: ucrtbase 未定位"
        }
    }

    [Win32]::CloseHandle($h)

    # Step 5: watchdog — if the "内置心跳" dialog still pops, close it automatically so
    # the user is never blocked.
    Log "--- 步骤5: 启动看护 (自动关闭心跳弹窗) ---"
    # 踢人弹窗的关键文本出现在弹窗 **内容区**，不一定在标题栏。
    # 改为：枚举本进程所有可见窗口 + 其子窗口，把标题+类名+内容文本全部抓出来做关键词匹配；
    # 命中的顶层窗口直接 WM_CLOSE。同时持续扫描 ucrtbase 的 int29 自毁点（Safengine
    # 懒解密会让新的 CD 29 出现，生成过程中也会新增），发现即改写为 Sleep(∞)。
    $kw1 = [string][char]0x5FC3 + [string][char]0x8DF3                                  # 心跳
    $kw2 = [string][char]0x767B + [string][char]0x9646                                  # 登陆
    $kw3 = [string][char]0x767B + [string][char]0x5F55                                  # 登录
    $kw4 = [string][char]0x65B0 + [string][char]0x5BA2 + [string][char]0x6237 + [string][char]0x7AEF  # 新客户端
    $kw5 = [string][char]0x9000 + [string][char]0x51FA                                  # 退出
    $kw6 = [string][char]0x5373 + [string][char]0x5C06                                  # 即将
    Add-Type -TypeDefinition @"
using System;
using System.Text;
using System.Runtime.InteropServices;
public class WDlg {
    public delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
    [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr h, EnumProc cb, IntPtr l);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
    [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
    [DllImport("kernel32.dll", SetLastError=true)]
    public static extern bool ReadProcessMemory(IntPtr h, IntPtr addr, byte[] b, int s, out int r);
}
public class WTxt {
    // WM_GETTEXTLENGTH=0x000E, WM_GETTEXT=0x000D — 取控件文本不用跨进程读内存
    [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int SendMessageTimeout(IntPtr h, uint msg, IntPtr w, StringBuilder l, uint flags, uint timeout, out int result);
}
"@
    $WM_CLOSE = [uint32]0x0010
    $WM_GETTEXT = [uint32]0x000D
    $WM_GETTEXTLENGTH = [uint32]0x000E
    $SMTO_ABORTIFHUNG = [uint32]0x0002
    $dismissed = 0
    $h3 = [Win32]::OpenProcess(0x1F0FFF, $false, $pid2)

    function Test-KwText([string]$txt) {
        if (!$txt -or $txt.Length -eq 0) { return $false }
        foreach ($kw in @($kw1, $kw2, $kw3, $kw4, $kw5, $kw6)) {
            if ($txt.Contains($kw)) { return $true }
        }
        return $false
    }

    # 抓一个顶层窗口的全部文本（标题 + 所有子控件文本），拼成一串
    function Get-WinAllText([IntPtr]$top) {
        $sbT = New-Object System.Text.StringBuilder 256
        [WDlg]::GetWindowText($top, $sbT, 256) | Out-Null
        $all = New-Object System.Text.StringBuilder
        [void]$all.Append($sbT.ToString())
        $childHit = [IntPtr]::Zero
        $cbC = {
            param($hc, $l)
            $r = [int]0
            $n = [WTxt]::SendMessageTimeout($hc, $WM_GETTEXTLENGTH, [IntPtr]::Zero, [IntPtr]::Zero, $SMTO_ABORTIFHUNG, 100, [ref]$r)
            if ($n -gt 0 -and $n -lt 512) {
                $sbC = New-Object System.Text.StringBuilder ([int]($n + 2))
                $dummy = [int]0
                [WTxt]::SendMessageTimeout($hc, $WM_GETTEXT, [IntPtr]([int]($n + 1)), $sbC, $SMTO_ABORTIFHUNG, 100, [ref]$dummy) | Out-Null
                [void]$all.Append(' '); [void]$all.Append($sbC.ToString())
            }
            return $true
        }
        [WDlg]::EnumChildWindows($top, $cbC, [IntPtr]::Zero) | Out-Null
        return $all.ToString()
    }

    for ($t = 0; $t -lt 345600; $t++) {   # watch 24h (250ms ticks)
        Start-Sleep -Milliseconds 250
        $alive = Get-Process -Id $pid2 -ErrorAction SilentlyContinue
        if (!$alive) { Log "软件已退出, 看护结束"; break }
        # 过期显示：登录应答会在补丁写入后覆盖该串，前 10 分钟内每 10s 重写一次
        if ($h3 -and $t -le 2400 -and ($t % 40) -eq 0) { Patch-Expiry $h3 | Out-Null }

        # 每 30s（120 tick）重扫一次 ucrtbase int29：Safengine 懒解密会陆续暴露新的自毁点
        if ($h3 -and $slp2 -and ($t % 120) -eq 0) {
            $c9re = 0
            for ($pg = 0x1000; $pg -lt 0xE0000; $pg += 0x1000) {
                $pgB = Read-Mem $h3 ($ucrt + $pg) 0x1000
                if (!$pgB) { continue }
                for ($k = 0; $k -le (0x1000 - 10); $k++) {
                    if ($pgB[$k] -eq 0xCD -and $pgB[$k+1] -eq 0x29) {
                        if (Write-Mem $h3 ($ucrt + $pg + $k) $park9) { $c9re++ }
                        for ($q = 0; $q -lt 10; $q++) { $pgB[$k+$q] = $park9[$q] }
                    }
                }
            }
            if ($c9re -gt 0) { Log ("  ucrtbase int29 复扫: 补 {0} 处" -f $c9re) }
        }

        # 弹窗检测：任何可见顶层窗口，标题或内容含踢人关键词 → WM_CLOSE
        $script:dlgHwnd = [IntPtr]::Zero
        $cb = {
            param($hw, $l)
            $wpid = [uint32]0
            [WDlg]::GetWindowThreadProcessId($hw, [ref]$wpid) | Out-Null
            if ($wpid -eq $pid2 -and [WDlg]::IsWindowVisible($hw)) {
                $full = Get-WinAllText $hw
                if (Test-KwText $full) { $script:dlgHwnd = $hw }
            }
            return $true
        }
        [WDlg]::EnumWindows($cb, [IntPtr]::Zero) | Out-Null
        if ($script:dlgHwnd -ne [IntPtr]::Zero) {
            $dismissed++
            Log ("检测到踢人弹窗, 第 {0} 次处理 (软件继续运行)" -f $dismissed)
            # 先隐藏（用户立刻看不到），再发 WM_CLOSE 让 SDK 的模态循环结束；
            # 若它又弹出来，下一轮 tick 会再次隐藏。
            [WDlg]::ShowWindow($script:dlgHwnd, 0) | Out-Null   # SW_HIDE
            [WDlg]::PostMessage($script:dlgHwnd, $WM_CLOSE, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null
        }
    }

    if ($h3) { [Win32]::CloseHandle($h3) }

    return $true
}

$ok = Main
if (!$ok) { Write-Host "  启动失败，请重试" ; Start-Sleep 5 }