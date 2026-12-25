# Expected Artifacts

## Outer extraction

Typical outer extraction outputs:

```text
restored_artifacts\
lrj_extract_py\
runtime_bin\
runtime_bin_tar\bin\
```

Entry manifest examples:

```text
restored_artifacts\entry.json
runtime_bin_tar\bin\entry.json
```

## Runtime chunk dump

Expected directory:

```text
frida_dump\
```

Expected files:

```text
001_X.lua.luac
...
016_ws_login.lua.luac
```

## Proto tree dump

Expected directories:

```text
x_tree\
wslogin_tree\
```

Typical files:

```text
main.meta.json
main.code.bin
main.const.bin
main.upvalue.bin
main.source_obj.bin
main_child_00.meta.json
...
```

## Rebuild outputs

Expected files:

```text
x_rebuilt.luac
x_rebuilt.lua
wslogin_rebuilt.luac
wslogin_rebuilt.lua
```

## Skill-local workspace

If this skill is shared as a standalone zip, the default script workspace is:

```text
<skill-folder>\workspace\
```

Wrappers accept overrides:

```text
python run_frida_dump.py <pkg> <workspace> [adb]
python run_dump_x_tree.py <pkg> <workspace> [adb]
python run_dump_wslogin_tree.py <pkg> <workspace> [adb]
python rebuild_x_chunk.py <workspace>
python rebuild_wslogin_chunk.py <workspace>
```
