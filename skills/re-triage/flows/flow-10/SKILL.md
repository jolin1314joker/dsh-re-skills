---
name: rev-lrj-lua-restore
description: Analyze Android samples that pack Lua resources inside script.lrj-like containers and restore X.lua or ws_login.lua to source-level output. Use when Codex needs to identify the outer LRJ/ZIP container, locate the native unzip chain, trace libengine.so Lua loader callbacks, dump runtime Lua chunks, dump Proto trees, rebuild standard Lua 5.3 chunks, and decompile them back to readable Lua source.
---

# Rev LRJ Lua Restore

## Overview

Use this skill for APKs where Lua scripts are not shipped as plain text, but are wrapped in an outer `script.lrj`-style resource container and then transformed again before entering the Lua VM.

## Workflow

Follow this chain:

```text
APK
→ confirm script.lrj outer container
→ extract outer ZIP
→ identify entry.json and target script
→ locate Java → JNI unzip bridge
→ confirm libnative.so handles outer extraction
→ confirm libengine.so handles Lua VM loading
→ dump runtime chunk from reader callback
→ dump Proto tree from parse function
→ rebuild standard Lua chunk
→ decompile to Lua source
```

## Key Decision Rule

Do not assume the `X.lua` extracted from the outer container is the final executable script.

Use this split:

- `libnative.so` = outer resource extraction layer
- `libengine.so` = Lua loader / reader / Proto layer

If the extracted `X.lua` starts with `1B 4C 75 61` but is not plain text, stop treating it as final source and switch to runtime dump.

## Primary References

Read these in order as needed:

- `references/workflow.md` for the full analysis chain
- `references/addresses.md` for the verified addresses and class names from this sample family
- `references/artifacts.md` for expected output directories and intermediate files
- `references/snippets.md` for reusable JADX/Frida/source snippets

## Bundled Scripts

Use these bundled wrappers instead of rewriting them:

- `scripts/run_frida_dump.py` + `scripts/frida_dump_libengine_chunks.js`
  - dump runtime Lua chunks fed to the VM
- `scripts/run_dump_x_tree.py` + `scripts/frida_dump_x_tree.js`
  - dump `X.lua` Proto tree
- `scripts/run_dump_wslogin_tree.py` + `scripts/frida_dump_wslogin_tree.js`
  - dump `ws_login.lua` Proto tree
- `scripts/rebuild_x_chunk.py`
  - rebuild `x_tree` into standard `x_rebuilt.luac`
- `scripts/rebuild_wslogin_chunk.py`
  - rebuild `wslogin_tree` into standard `wslogin_rebuilt.luac`

## Output Targets

Expect these final outputs:

- `x_rebuilt.lua`
- `wslogin_rebuilt.lua`

Readable-but-still-obfuscated variants may also exist:

- `x_rebuilt.luac`
- `wslogin_rebuilt.luac`
- `wslogin_readable.lua`
- `wslogin_annotated.lua`

## Validation

Successful restoration looks like this:

```text
outer LRJ extracted
→ runtime .luac dumped from libengine reader
→ Proto tree exported
→ rebuilt .luac generated
→ readable .lua emitted
```

If runtime dump succeeds but `unluac` fails directly, continue with Proto-tree dumping and rebuild instead of forcing the original dumped chunk through stock tooling.

