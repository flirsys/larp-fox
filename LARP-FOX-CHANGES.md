# Larp-Fox Changelog (v2.1 – v3.1)

**Authors (Larp-Fox fork):** [flirsys](https://github.com/flirsys) & **Antigravity (made by Fox)** (forked from [larpcity/larp](https://github.com/larpcity/larp) / [Marvisak/VIctory](https://github.com/Marvisak/VIctory)).

> **Testing & Hardware Disclaimer:**
> Every Larp-Fox optimization in this fork was built and tested **exclusively on one laptop**:
> - **CPU:** AMD Ryzen 7 H 255 (8c/16t Zen 4)
> - **RAM:** 16 GB
> - **GPU:** NVIDIA GeForce RTX 5050 Laptop GPU (8 GB GDDR7, Resizable BAR / `D3D12_HEAP_TYPE_GPU_UPLOAD` enabled)
> - **OS:** Windows 11 x64
>
> Other GPUs (AMD Radeon, Intel Arc, non-ReBAR NVIDIA GPUs), Linux/Proton, and other RAM/VRAM configurations were **not** tested by the author. All Direct BAR1 `GPU_UPLOAD` paths fall back automatically to `DEFAULT` heaps when unsupported and provide explicit opt-out switches (`LARP_HEAP_DIRECT=0`, `LARP_BUFOBJ_DIRECT=0`).
>
> **No game files, assets, saves, or copyrighted binaries are included.** Licensed under **GPL-3.0-or-later**, forked from [larpcity/larp](https://github.com/larpcity/larp).

---

## Summary of Measured CPU `preparing` Progression (In-World Gameplay)

| Build | CPU `preparing` avg (peak) | `small` stage | `copy_queue` copies/frame | Key Milestone |
|---|---|---|---|---|
| `v2.10` | `13.75 ms` (`18.5 ms`) | `~8.5 ms` | `8,344 in / 5,785 out` | Targeted `card_before` UAV barriers, `Touch::of` cache, prep telemetry |
| `v2.11` | `8.12 ms` | `~6.0 ms` | `~7,500` | 4-worker `larp-textures`/`larp-detile` pools, async placed mip alloc, zero-thrash bufobj diff |
| `v2.13` | `~8.5 ms` | `~3.8 ms` | `177` (`h=0`) | Direct BAR1 `GPU_UPLOAD` fed graphics heap (-97.6% copy-queue volume) |
| `v2.14` | `6.85 ms` (`11.1 ms`) | `2.50 ms` | `177` (`h=0, o=68`) | Lock-free `sync_direct()` (eliminates future-frame worker livelock), async mip-downgrade tex alloc |
| `v2.15` | **`4.76 ms`** (`8.1 ms` @ 7,529 draws) | **`1.45 ms`** | **`85` (`h=0, o=0`)** | Direct BAR1 `GPU_UPLOAD` `bufobj` + in-place diff, wave-batched `mips_send` barriers |
| `v2.16` | *(deployed)* | — | — | `Readback::buffer` pool `4 -> 16`, lock-free `has_wrote`/`has_readback`, `COMPUTE` prelude coalescing, async `reap_now` for superseded textures, `pieces::UPLOAD_QUEUE` split |
| `v3.0` | `6.29 ms` (`9.2 ms` @ **12,188** draws) | `1.40 ms` | `104` (`h=0, o=0`) | Scoped shader cache + `v1.3.1` NVIDIA shader/shadow/SSR/RayQuery fixes + `#3825` 17-op `f32->f16` + **Two-Wave Shader-Priming Preload** & **Warm-Shader Fast Lane** |
| **`v3.1`** | *(current — Cache: NONE)* | — | — | Background `larp-alloc-reset` worker + merged `mips_send`+`texture_drain` list + cached `list7` in `copyback::behind` + lock-free `Shadow::whole_due` + `#4477` `WaitOnAddress` fence wait + `#4014` realtime `dstorage` + `LARP_REFLEX_SLEEP=0` |

---

## Release Notes

### `v3.1` — Zero-Recompile Submit & GPU Feeding Upgrade (`Cache: NONE`)
- **Async Background `ID3D12CommandAllocator::Reset()` (`crates/larp-gpu/src/allocators.rs`):**
  - Offloaded `Lease::drop` and frame-rollover `ID3D12CommandAllocator::Reset()` to a dedicated `larp-alloc-reset` worker thread so allocator resets no longer block the submit thread inside `copyback::behind`, `mips_send`, `texture_drain`, and `copy_send`.
  - `take()` reclaims directly from `RESET_QUEUE` before creating new allocators so steady-state pool memory never grows.
- **Merged `mips_send` + `texture_drain` Command List & Copyback Fast Path (`crates/larp-gpu/src/host.rs`, `copyback.rs`, `barriers.rs`):**
  - When `prelude_sends` coalescing is active, `mips_send` and `texture_drain` share a single open `small_list`, cutting streaming-frame command-list `Reset`/`Close` and `ExecuteCommandLists` entries in half; reused TLS `FastMap` in `mips_send`.
  - Cached `(ID3D12GraphicsCommandList, ID3D12GraphicsCommandList7)` inside `HostList::behind`, added `barriers::record_textures_7`, reused TLS bracket scratch buffers in `copyback::behind`, and released `HostList::leases` before dropping old leases and opening command lists.
- **Lock-Free Unwatched Buffer Gate (`crates/larp-gpu/src/shadow.rs`, `draw.rs`):**
  - Replaced the global `WHOLE` mutex + unbounded `FastMap` in `State::heap_buffers` with per-`Shadow::whole_at` (`AtomicU64`) + `Shadow::whole_due(frame)` (from `#4178`, while keeping our `PublishedSpans` + `OwnedBatch` + `WatchIndex`).
- **GPU Feeding & Laptop Power/Thermal Headroom:**
  - Ported upstream `#4477` (`WaitOnAddress` replacing the `+0x4FB0AD0` CPU spin-wait loop, freeing CPU watts/thermals for GPU Dynamic Boost on laptops).
  - Ported upstream `#4014` (preserves `dstorage` realtime request priority during fast traversal) and `#3062`/`#3772` (warm-manifest D3D12 content hash & diagnostic-knob preservation).
  - Enabled `LARP_REFLEX_SLEEP=0` in `bin\launch.ps1` (keeps Streamline Reflex & PCL markers active for DLSS Frame Generation while removing 11–20 ms pre-tick CPU sleeps that starved the GPU down to 83–89% busy).

### `v3.0` — Upstream `v1.3.1` Shader & Visual Upgrade + Accelerated Shader Recompilation
- **Accelerated Shader/Pipeline Recompilation (`crates/larp-gpu/src/pipeline/make.rs`):**
  - Ported `#4434` (prevent pipeline workers from compiling the same unseen shader in parallel) and widened `GRAPHICS_SCAN` from `256` to `1024`.
  - **Two-Wave Shader-Priming Preload (`make::listed`):** partitions listed pipelines into **Wave 1** (1 representative PSO per unique shader stage, ~1,100 primers) queued immediately, followed by **Wave 2** (~74,000 sibling PSOs), warming NVIDIA's driver shader cache with zero duplicate 5-second compiles.
  - **Warm-Shader Fast Lane (`Queue::finished_shaders`):** once all shader stages of a sibling PSO have finished compiling in the current run, sibling PSOs bypass the cold-compile RAM gate and link in parallel across all hold workers.
- **Scoped Shader Cache (`#3099`, `#3683`, `#3875`):** future changes to optional subsystems (`rayquery`, `sites/plan`, `perm`, `pairs`, `alike`, `own_bits`, `intersect`, `counted`) only re-translate affected shaders instead of invalidating the whole cache.
- **GPU Shader Optimizations & NVIDIA Visual Fixes (preserving `#759` native SM 6.2 FP16, `#781` CFG/PHI/guarded demand, `#484` `LARP_HOST_FLOAT`, and `RAY_FLAG_SKIP_PROCEDURAL_PRIMITIVES`):**
  - `#3825`: conversion-free 17-op `f32 -> f16` RNE narrowing (replaces 42-op bit path).
  - `#2586` + `#432`: exact 32-lane NVIDIA tiled sun shadow translation (fixes blocky/stair-stepped sun shadows).
  - `#2811` (`#433`): `USER_ZERO` fix for stale mesh-shader user data on NVIDIA (fixes black/flickering objects).
  - `#3251`: reciprocal rounding fix for 4×4 blocky SSR reflections.
  - `#2206`: static-sampler generation tag on pipeline blobs (preserving 16× anisotropic `TITLE_ANISO16` slots).
  - `#3586`: negative `TMin` clamp in `RayQuery`.
  - `00779b8`: wave32 pixel lane-number masking.

### `v2.16` — Copyback Pool, Compute Prelude Coalescing, Async Texture Reap & Pieces Lock Split
- Raised `Readback::buffer` pool cap (`MOST: 4 -> 16`) in `copyback/readbacks.rs` to eliminate per-frame `CreateCommittedResource` thrashing under 3 swapchain buffers + Frame Generation.
- Added lock-free `HostList::has_wrote` and `has_readback` flags + `copyback::behind` `[w, c, r]` sub-timers.
- Enabled `prelude_sends` coalescing on `COMPUTE` submissions (flushing all helper `GRAPHICS` lists in one `ExecuteCommandLists` before `sends_signal`).
- Offloaded superseded `Arc<Hosted>` / `Arc<Shadow>` drops in `mips_send`, `texture_drain`, and `small_list` to background `larp-reaper` via `reap_now`, and skipped empty `mips_send` command lists.
- Split `pieces::UPLOAD_QUEUE` (`copies`, `bytes`, `staging`) out of `pieces::STATE` so the submit thread's `pieces::take` never stalls behind streaming loader threads.

### `v2.15` — Direct BAR1 `GPU_UPLOAD` Buffer Objects & Wave-Batched Mip Barriers
- Added `ownedslab::place_gpu_upload` (16 MiB `D3D12_HEAP_TYPE_GPU_UPLOAD` slabs) and direct BAR1 `Shadow::uploaded_copy` writes with single-pass in-place diff for committed title heaps + AVX2 streaming WC stores (`LARP_BUFOBJ_DIRECT=0` opt-out; automatic `DEFAULT` fallback). Eliminated 100% of `bufobj` copy-queue traffic (`o=0`).
- Wave-batched `ResourceBarrier` calls in `Host::mips_send` (1 pre-barrier + 1 post-barrier per non-conflicting wave).
- Added `steps(def/prel/back)` and `mips(take/tex/rec/rem)` sub-timers to the 5-second `prep stages` log.

### `v2.13` – `v2.14` — Direct BAR1 `GPU_UPLOAD` Fed Graphics Heap & Lock-Free `sync_direct`
- Allocated the fed graphics heap in persistently mapped `D3D12_HEAP_TYPE_GPU_UPLOAD` VRAM (`LARP_HEAP_DIRECT=0` opt-out; automatic `DEFAULT` fallback), cutting `copy_queue` volume by 97.6% (`8,344 -> 177`, `h=0`).
- Eliminated `DIRECT_WRITING` livelock on future-frame worker threads via per-core `_mm_sfence()` and pre-created mip-downgrade textures off the submit thread.

### `v2.5` – `v2.12` — Multi-Threaded Texture/Detile Pools, Audio Workers & Submit-Path Optimizations
- 4-worker `larp-textures` and `larp-detile` pools + off-submit-thread placed mip texture creation.
- Two-stage multi-stream 8 KiB sub-block `heapfeed` coalescing + flat TLS `copy_stream::emit` sort.
- Dirty-span incremental `bufobj` uploads with non-shrinking scratch (`DIFF_SCRATCH`).
- Lock-free zero-alloc `wide_slice`, `Touch::of` last-hit cache, targeted `card_before` UAV barriers, `WatchIndex` 9-level interval lookup, `#3728` zero-flush sharpen/plane passes, `#3568` AVX2 Zen 4 WC copy, `#3858` async Opus/DSP audio workers, `#3366` NGX DLSS-G render-pixel jitter fix, `#2411` map/phone stall fix, and 256 MiB RT positions pool default on `<= 8 GiB` GPUs.
