# Reusable Snippets

## JADX snippet: Native bridge

```java
public class Native {
    public static native int unZip(String str, String str2);
    public static native int unZipFd(int i, String str);
    public static native String lg(String str);
    public static native String clg(String str);
    public static native String unlg(String str);
    public static native String getResult(String str, String str2, String str3);
    public static native boolean sendEvent(int i, int i2, String str, String str2);
}
```

## JADX snippet: outer extraction + startup

```java
if (Native.unZip(new File(this.f411iILLL1).getAbsolutePath(), this.ILL.getAbsolutePath()) != 0) {
    throw new Exception(...);
}
m926il(10, 14, 0, "");
String strM926il = m926il(11, 63, 0, "");
m927();
Engine.start(0L, this.f407IiL, this.ILL.getAbsolutePath(), file2.getAbsolutePath(), strM926il);
```

## Frida dump wrapper roles

### Runtime chunk dump

```text
frida_dump_libengine_chunks.js
run_frida_dump.py
```

### X.lua Proto tree dump

```text
frida_dump_x_tree.js
run_dump_x_tree.py
```

### ws_login.lua Proto tree dump

```text
frida_dump_wslogin_tree.js
run_dump_wslogin_tree.py
```

## Rebuild scripts

```text
rebuild_x_chunk.py
rebuild_wslogin_chunk.py
```

