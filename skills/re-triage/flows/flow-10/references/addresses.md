# Verified Addresses And Class Names

These values came from the analyzed sample and are useful as a model for similar samples.

## Java / JADX side

### Native bridge

```text
com.core.app.Native
```

### Outer extraction / script startup

```text
ILil.p030iILLL1.IL1Iii.RunnableC0083lL
/* compiled from: CoreScript.java */
```

Key behavior:

```text
Native.unZip(...)
→ Engine.loadImgUI(...)
→ Engine.start(...)
```

### Card window

```text
ILil.p030iILLL1.IL1Iii.lIlii
/* compiled from: CardWindow.java */
```

## libnative.so

### Outer unzip implementation

```text
sub_172134
```

### JNI exports

```text
Java_com_core_app_Native_unZip      @ 0x171f60
Java_com_core_app_Native_getResult  @ 0x17307c
Java_com_core_app_Native_sendEvent  @ 0x1750a8
Java_com_core_app_Native_lg         @ 0x175a9c
Java_com_core_app_Native_unlg       @ 0x176338
Java_com_core_app_Native_clg        @ 0x1769a4
Java_com_core_app_Native_recharge   @ 0x177088
```

## libengine.so

### String anchor

```text
0x737B95 = \"\\x1bLua\"
```

### Loader chain

```text
sub_20AB60
sub_4F6154
sub_4F87BC
sub_50E488
sub_50E9A4
sub_516080
```

Interpretation:

```text
sub_50E488 = file/load wrapper
sub_50E9A4 = reader callback
sub_4F6154 = chunk load wrapper
sub_4F87BC = standard Lua header/undump stage
sub_516080 = Proto parse function
```

