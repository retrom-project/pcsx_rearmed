# PCSX ReARMed Web Core Build for Retrom

This directory builds the single-threaded EmulatorJS WebAssembly bundle (`pcsx_rearmed-wasm.data`) for `retrom-runtime` with on-demand HTTP Range Content I/O support.

## What this fork adds

- Enables `-s ASYNCIFY_STACK_SIZE=65536 -s ASYNCIFY_IMPORTS=wasi_snapshot_preview1.fd_read` when linking with pinned `EmulatorJS/RetroArch` (`6dd4353937ef48b6ec0bfbdbb15d1c5992d86927`), preserving `HAVE_CHD=0` (core-owned `libchdr`) and `INITIAL_HEAP=536870912`.
- Patches `pcsx_rearmed_libretro.js` via `expose-content-io-asyncify.py` to expose `Module.retromContentIOAsyncify` and `Module.retromWhenAsyncifyDone`, suppress premature `MainLoop.resume()` while `Module.retromContentIOStartupPending` is set, and keep multi-iovec `doReadv` rewind-safe across Asyncify unwinds.

## Local commands

```bash
python3 .github/rpg-runtime/test-expose-content-io-asyncify.py
mkdir -p /tmp/pcsx-rearmed-candidate
.github/rpg-runtime/build-candidate.sh /tmp/pcsx-rearmed-candidate
```
