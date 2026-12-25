# Workflow

## 1. Confirm the outer container

Start from the APK resource layer.

Look for:

- `assets/script.lrj`
- an `entry.json`-like manifest after extraction
- `脚本/X.lua`, `资源/X.rc`, `界面/X.ui`

Interpretation:

```text
script.lrj exists
→ verify file header
→ if outer file is ZIP, extract it first
→ treat extracted X.lua as an intermediate artifact, not final source
```

## 2. Identify the Java → JNI bridge

Find the Java class that declares the native entry points.

In this sample family it is:

```text
com.core.app.Native
```

Key methods:

```java
public static native int unZip(String str, String str2);
public static native int unZipFd(int i, String str);
public static native String lg(String str);
public static native String clg(String str);
public static native String unlg(String str);
public static native String getResult(String str, String str2, String str3);
public static native boolean sendEvent(int i, int i2, String str, String str2);
```

## 3. Confirm the outer extraction class

Search JADX for `Native.unZip(` and `Native.unZipFd(`.

In this sample family the decisive class is:

```text
ILil.p030iILLL1.IL1Iii.RunnableC0083lL
/* compiled from: CoreScript.java */
```

Reason:

```text
CoreScript thread starts
→ Native.unZip / Native.unZipFd extracts the packed script bundle
→ Engine.loadImgUI loads UI resources
→ Engine.start launches the script runtime
```

This is the static proof that the script container is processed there.

## 4. Separate outer extraction from VM loading

Do not mix these two layers:

- `libnative.so`
  - handles outer extraction and several JNI bridges
- `libengine.so`
  - handles actual Lua loading, reader callback flow, and Proto parsing

Use this rule:

```text
file gets extracted to disk
→ still not plain source
→ switch to libengine.so runtime tracing
```

## 5. Dump runtime Lua chunks

Hook the `libengine.so` loader/reader chain.

The goal is:

```text
capture what the reader callback returns
→ dump the actual chunk fed to the VM
```

This is the first stage dynamic validation.

## 6. Dump Proto tree

If the runtime dumped chunk is still not directly decompilable, dump the Proto tree from the parse function.

Reason:

```text
runtime chunk header may look standard
→ function/Proto layout may still be custom
→ VM internal Proto tree is the stable source of truth
```

## 7. Rebuild a standard chunk

Use exported `meta/code/const/upvalue/child/source` blobs to reconstruct a standard Lua 5.3 stripped chunk.

Then decompile that rebuilt chunk.

## 8. End condition

Stop when:

```text
x_rebuilt.lua exists
or
wslogin_rebuilt.lua exists
```

That is the source-restore boundary for this skill.

