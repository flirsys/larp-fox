# Larp-Fox Changelog (v2.1 – v4.0)

**Authors (Larp-Fox fork):** [flirsys](https://github.com/flirsys) & **Gemini / Antigravity (made by Fox)** (forked from [larpcity/larp](https://github.com/larpcity/larp) / [Marvisak/VIctory](https://github.com/Marvisak/VIctory), with selected GPL-3.0-or-later ports from [skuza-oss/vodka](https://github.com/skuza-oss/vodka)).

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
| `v3.1` | `6.23 ms` (`p95 54.95 ms`, `p99 70.22 ms`, `d50 1.86 ms`) | `1.15 ms` | `~90` (`h=0, o=0`) | Background `larp-alloc-reset` worker + merged `mips_send`+`texture_drain` list + cached `list7` + lock-free `Shadow::whole_due` + `#4477` `WaitOnAddress` + `#4014` realtime `dstorage` + `LARP_REFLEX_SLEEP=0` |
| `v3.2` | `5.22 ms` (`p95 48.41 ms`, `p99 59.60 ms`, `sent_obj 0.01 ms`) | `0.80 ms` | `~85` (`h=0, o=0`) | Async overlapped DLSS-G / FG (`InputCopyRing` + `eval_fg` split), lockless `workers::schedule` + double-buffered `Queue` Vec reuse, lock-free `HostList::has_open_uses` |
| `v3.3` | **`3.23 ms`** (`max 4.9 ms`, `back.open 0.00 ms`, `behind_us 0.80 ms`) | **`0.60 ms`** | `~85` (`h=0, o=0`) | Background `PreOpened` helper command-list pool (`allocator.Reset()` + `list.Reset()` off submit thread, reaped from `relay_worker`) |
| `v3.4`–`v3.5` | `3.87 ms` @ 7,412 draws (`p95 51.15 ms`, `p99 64.59 ms`, `VRAM 7,435 MB`) | `0.78 ms` | `~85` (`h=0, o=0`) | **Cache: NONE!** Zero-alloc `<=48B` inline `enum Op` queue, deferred `BeginQuery`/`EndQuery`, urgent submit-path drain, 8 defer workers, `draw.rs` `last_list_view` + `Scratch` reuse, `#3951` 4x NVMe `dstorage`, `#3986` incremental stage sweep |
| **`v3.6`** | **`3.29 ms`** (`fps 27.49`, **`p95 44.98 ms`**, **`p99 54.89 ms`**, **`VRAM 6,009 MB`**) | `0.78 ms` | `~85` (`h=0, o=0`) | **Cache: NONE!** Frame-pacer title `Present()` (`#4495 d3f4f39`), WDDM residency priorities (`#3288`), AVX2/BMI2 BCPack (`#4764`), AVX2+FMA DSP/XMA (`#4649`), `#4219` skip `State::clear`, `#4495` fast `texevents` + single-lock mip send (`8e8af78`, `2c2f518`), `#4447` quiet audio shutdown |
| `v3.7`–`v3.8` | `3.1 ms` | `0.68 ms` | `~80` (`h=0, o=0`) | **Cache: NONE!** `#4991` `QueryWorkingSetEx` fast-path, `#4495` 4 KiB BAR1 stripe locks + parallel `larp-drain-mirrors`, `#5071`/`#4362`, Smart Preload + 12t dynamic `CompileGate`, `#5497`/`#5401` root-sig opts, copy-queue batching, `#5522`, `#5484`, opt-in `#3813` |
| **`v3.9`** | **`1.8–3.0 ms`** (`0` dropped PSOs, `25 s` warm menu preload) | **`0.59–0.70 ms`** | `~66–105` (`h=0, o=0`) | **Cache: NONE!** Wave-1 Smart Preload, `#1816` `poolheap` RT/DS split fix, DLSS CNN `E`/`C`/`F` + 16× AF on all upscalers, `#5498` static BLAS fast-trace, `#1485` barrier dedup (sync + deferred worker), `#5501` scoped depth-twin Enhanced Barriers, `#2335`+`#995` VRAM RT counts & stripped release atomics, `#5603` 40.7 KB structured `-O3` shadow shader, `#1025` `finals.rs`, plus 13 upstream stability/race fixes |
| **`v4.0`** | **`2.5 ms`** (`med 30.0 fps`, `avg 28.6 fps`, `p10 25.4 fps`, `VRAM max 6,790 MB`) | **`0.60 ms`** | `~75–95` (`h=0, o=0`) | **Partial Cache (~5–7%):** Ported VODKA 5 compute replacement shaders, `drivercache.rs` DXCache RAM trimmer, `cullfirst.rs` culling PSO guard, `slfg.rs` 8 GB VRAM `eWarnOutOfVRAM` fix, physical RAM compile guard, `#2563` live `crowd_density`/`traffic_density` sliders, APU/DSP MXCSR `FTZ+DAZ`, atomic 64-bit `(dx, dy)` mouse pair, and `#3260`/`#3261` mirror makeup shader fix |

---

## Release Notes

### `v4.0` — VODKA Port Suite (5 Compute Shaders, DXCache RAM Trimmer, `cullfirst`, 8 GB DLSS-G, Live Population Sliders & `#3260/#3261` Mirror Makeup Fix)
- **5 New Compute Replacement Shaders (`shaders/replace/`, ported from `skuza-oss/vodka`):**
  - `0908c3a85098c08c.compute.hlsl` (`CS_CloudDensityField`), `940c2635dc1312f4.compute.hlsl` (`Screen-Space Radiance Probe GI` SSS/translucent tile pass), `a25ed0e3d4d521ba.compute.hlsl` (`CS_ProjectionIteration`), `eae3498e6553afa8.compute.hlsl` (`CS_CalcRasterClassificationListCounts`), and `f0c91b4d2578f5bf.compute.hlsl` (`CS_GenerateMaterialMasks`). All 5 compile cleanly via DXC (`usable=114, refused=0`, `318` total `.dxil` files).
- **NVIDIA DXCache Working-Set Trimmer (`crates/larp-gpu/src/drivercache.rs`, `host.rs`):**
  - Background `THREAD_PRIORITY_IDLE` worker with O(log N) `skip_allocation` trims cold `\NVIDIA\DXCache\*.nvph` file views from the process working set (`LARP_DRIVER_CACHE_TRIM`), freeing 2–3 GB of system RAM on 16 GB laptops.
- **Culling-Chain Residency Guard (`crates/larp-gpu/src/cullfirst.rs`, `pipeline.rs`, `pipeline/make.rs`):**
  - Marks culling and depth-pyramid compute/pixel shaders as lasting (`LARP_CULL_FIRST=1` default) so they are never skipped or evicted, preventing flickering trees/geometry.
- **8 GB VRAM DLSS-G Fix & Physical RAM Compile Guard (`slfg.rs`, `pipeline/make.rs`):**
  - Treats Streamline `eWarnOutOfVRAM (39)` as non-fatal in `slDLSSGGetState` so DLSS-G stays running past ~7 GB VRAM.
  - Extends `SystemCommit` with `PhysicalAvailable` (`compile_headroom()`) so cold shader compiles throttle before exhausting physical RAM on 16 GB systems.
- **Live Crowd & Traffic Density Sliders (`crates/larp-hle/src/population.rs`, `apps/larp/src/hooks.rs`, `settings.rs`, `#2563`):**
  - Installs 5 verified 1.0.2.1 population density getter detours and exposes live `crowd_density` / `traffic_density` (`0%`–`150%`, `LARP_CROWD_DENSITY` / `LARP_TRAFFIC_DENSITY`) in the `F10` menu and `settings.ini`.
- **Audio Denormal Flushing & Tear-Free Mouse Input (`apu.rs`, `dsp.rs`, `mousehook.rs`):**
  - Sets x86_64 MXCSR `FTZ+DAZ` (`0x8040`) on APU and DSP worker threads to avoid denormal CPU spikes.
  - Packs `(dx, dy)` mouse deltas into a single 64-bit `AtomicPair(AtomicU64)` to eliminate diagonal X/Y tearing.
- **Mirror Makeup & Compact MRT Export Fix (`#3260`/`#3261`, `crates/larp-shader`):**
  - Parses `PS_CB_SHADER_MASK` (`0x13c`) in `native.rs`, maps hardware color outputs cleanly in `lower.rs`, and adds `bounded_scalar_reads.rs` (`0xfd67_a8f1_ed9d_bd52`, `0x99c7_7b68_6a2d_332c`). Triggers a one-time partial recompile (~5–7% of pipelines; ~93% of existing D3D12 PSO cache stays valid).
- **8 GB Locked-30 FPS Config Tuning (`launch.ps1`, `options.ini`, `settings.ini`):**
  - Enabled `LARP_REFLEX_SLEEP = '0'` + `reflex = on` (cuts `3.2–4.4 ms/frame` GPU title idle wait at 90% load), `stream_budget = 1700` (eliminates `8,448 MB` VRAM spillover -> `6,790 MB` peak under `7,009 MB` budget), `vrs_enabled = on`, and `crowd_density`/`traffic_density = 85%`.
  - Measured on the test laptop (14.6 min in-world Series S 1080p, DLSS Performance Preset E, FG off): **median `30.0 fps`** (`avg 28.6 fps`, `p10 25.4 fps`, `CPU prep 2.5 ms`, `0` dropped PSOs; `1,339` workspace tests passed).

### `v3.9` — Wave-1 Smart Preload, DLSS CNN `E`/`C`/`F`, `#1816` Poolheap Fix, GPU Perf Suite & Upstream Stability (`Cache: NONE`)
- **Wave-1 Smart Preload (`crates/larp-gpu/src/pipeline/make.rs`):**
  - Upgrades `v3.8` Smart Preload so every Wave-1 unique shader primer (`~14k` shaders) is queued once at the menu to warm NVIDIA's driver cache while skipping `~76k` redundant Wave-2 sibling PSOs (`~25 s` warm startup, **0** in-play compile freezes vs `178.5 s` in `v3.8`).
- **Night Water Red-Blue Outline Fix (`#1816`, `crates/larp-gpu/src/poolheap.rs`):**
  - Splits RT/DS targets, non-RT textures, and buffers into separate heaps (`one_heap = false`) and disables RT/DS target aliasing by default (`LARP_ALIAS_RT_SHARE=1` opt-in), eliminating `#1816` night water outlines while preserving non-RT/buffer VRAM savings.
- **DLSS CNN Presets `E`/`C`/`F` & Visual Hygiene (`crates/larp-game/src/settings.rs`, `crates/larp-gpu/src/sampler.rs`, `bin/launch.ps1`, `settings.ini`):**
  - Exposes NVIDIA's classic CNN presets `E` (default — crisp non-generative image, faster than Transformer `K`/`M`), `C`, and `F` in `F10` / `settings.ini`.
  - Unlocks `LARP_ANISO_16=1` (16× anisotropic filtering) across all upscalers including native `OWN`.
  - Switches to `LARP_MIP_BIAS=auto-soft` and disables `LARP_DLSS_BIAS_MASK` to eliminate NGX shimmer.
  - Explicit `resolution = 1920x1080` in `settings.ini` prevents `series-x.cmd` from accidentally rendering 4K (`3840x2160`) on 1080p 8 GB laptops; **`series-s.cmd`** remains recommended on 8 GB VRAM for locked 30 FPS.
- **GPU Performance Bundle (`Cache: NONE`, zero changes in `crates/larp-shader`):**
  - `#5498` (`rt.rs`): forces `PREFER_FAST_TRACE` on static and rehydrated world BLASes while keeping `LARP_RT_FAST_BUILD_DYNAMIC_BLAS=1` for moving BLASes.
  - `#1485` + deferred-worker fix (`barriers.rs`): adds `Global::subsumes` and `Read::coalesce_globals` to **both** `title_groups` and `title_groups_read` (`LARP_DEFER_RECORD=worker`).
  - `#5501` (`barriers.rs`, `host.rs`, `list.rs`, `resource.rs`): creates depth-UAV colour/plane twins via `ID3D12Device10::CreateCommittedResource3` and synchronizes them with scoped Enhanced Texture barriers instead of global pipeline flushes.
  - `#2335` + `#995` (`rt.rs`, `apps/larp/build.rs`, 6 RT V-buffer `.hlsl` replacements): moves `Ready::counts` (`u252`) to `DEFAULT` VRAM and strips `rt_count` atomics from release `.dxil` builds (`-DLARP_RT_COUNTS` only under `diagnostics`) + targeted `uav_barrier_for` in `rt::give_sizes`.
  - `#5603` (`shaders/replace/191ecaed66eea3b1.compute.hlsl`, `shader_replace.rs`): structured `-O3` `CS_ShadowRenderTiledCascades` (`40,712 B` / `269` PHIs vs `173 KB` / `5,182` PHIs), enabled natively on Blackwell 616–620 drivers (`STRUCTURED_O3_MAX_BYTES = 80_000`).
- **CPU Hygiene & Upstream Stability Rollup:**
  - `#1025` (`finals.rs`): `O(|H|)` `Held::retain`, `SmallFinals` inline storage, and batched marks.
  - `apps/larp/src/hooks.rs`: raises `wait_on_address` fallback timeout `1 ms -> 16 ms` (-90% spurious 1 kHz kernel wakeups).
  - Upstream fixes: `#5464` (`rt.rs` `PERFORM_UPDATE` validation & intra-batch overlap UAV barriers), `#5507` (`host.rs`/`rt.rs` cross-queue RT ordering in `Touch::meet`), `#5470` (`shadow.rs` retire outside `BUFFERS.write()`), `#5399` (`host.rs`/`texevents.rs` batched `slots_showing_batch` & dedup upload retirement), `#5504` (`draw.rs` `HeapPass` release ordering), `#5488` (`descriptor/host.rs` `Shifts` backing buffer lifetime), `#5145` (`descriptor/stage.rs` clear retired staged descriptors), `#5557` (`HostTexture::stated` bounds saturation), `#5556` (`tablefill`), `#5538` (`streamed`), `#5466` (`wcheap`), `#5323` (`primitive` f16 ties-to-even + NaN), `#4499` (`retain_built_graphics` commit guard).

### `v3.7`–`v3.8` — `QueryWorkingSetEx`, 4 KiB BAR1 Stripes, Parallel Mirror Drains, Root-Sig Opts & Smart Preload (`Cache: NONE`)
- **Loader & Memory (`v3.7`):** `#4991` `QueryWorkingSetEx` fast-path in `writable_end` (`6 us` vs `1–18 ms` `VirtualQuery` stall), `#4495` `47e7d732` zero-alloc 4 KiB piece-by-piece BAR1 stripe locks over 256 stripes, `#4495` `5712c2c9` parallel `larp-drain-mirrors` worker, `#5071` skip untouched pre-reset heap-pass slots overlapping GPU-taken buffers, `#4362` next-page cache decay.
- **GPU & Reflections (`v3.8`):** `#5497` `DATA_STATIC_WHILE_SET_AT_EXECUTE` on `SLOT_STRIDES`/`SLOT_SHIFTS`, `#5401` unused shader stage `DENY_*` root-signature flags, batched `copy_queue` `ExecuteCommandLists` in `signal_copies` (`copy_exec` `-41%`), `#5522` 4 KiB typed buffer view slack, `#5484` pre-copy RT AS & positions-pool UAV barriers, and made `#3813` `nvidia-opaque/` builds opt-in (`LARP_OPAQUE_RAYS=1`) to preserve alpha-tested RT reflections on glass/foliage/fences.

### `v3.6` — Pacer Present, WDDM VRAM Priorities, AVX2 SIMD & Fast `texevents` (`Cache: NONE`)
- **Frame-Pacer Title `Present()` (`#4495` `d3f4f39`, `crates/larp-gpu/src/dlssfg.rs`):**
  - Offloads the title's DXGI `Present()` onto the `pacer` thread so the title thread stops blocking inside `Present()` while keeping `v3.2` async overlapped `eval_fg` (`InputCopyRing` + `reads_title=false`).
- **WDDM Residency Priorities for 8 GB VRAM (`#3288`, `d3d12ma/shim.cpp`, `poolheap.rs`, `ownedslab.rs`, `texheap.rs`, `residency.rs`):**
  - Tags D3D12MA RT/DS pool (`pools[1]`), oversized RT/DS committed heaps, `alias pool` heaps, and `ownedslab` heaps with WDDM `HIGH`/`Critical`/`Elevated` residency priority while keeping streamed textures at `NORMAL`, eliminating WDDM active-target evictions on long sessions (`MAX_VRAM` `7,435 -> 6,009 MB`, worst spike `3,039 -> 255 ms` `-91.6%`, `<20 fps` windows `18 -> 1`).
- **AVX2/BMI2 BCPack Texture Decoder (`#4764`, `crates/larp-formats/src/bcpack/`):**
  - 256-bit SIMD decoding for BC1/BC3/BC5/BC7 + dedicated `bc7_fast` path with full scalar-equivalence tests.
- **AVX2+FMA DSP/FFT & Bit-Exact AVX2 XMA2 Audio (`#4649`, `crates/larp-formats/src/xma.rs`, `crates/larp-hle/src/modules/dsp/`):**
  - Reduces CPU audio decode overhead and frees CPU TDP headroom for laptop GPU Dynamic Boost.
- **Submission & Recording Micro-Optimizations (`#4219`, `#4495` `8e8af78` & `2c2f518`, `#4447`):**
  - Skips redundant `State::clear()` on untouched recycled `SPARE_STATES` command lists (`draw.rs`, `list.rs`).
  - Uses fast hash maps for `texevents` registry slot lookups and takes registry/handles locks once per mip send (`texevents.rs`, `mips.rs`, `host.rs`).
  - Silences spurious audio output warnings during title shutdown (`#4447`).
- **Launcher & 8 GB Turbo Preset:**
  - Re-enabled Reflex pre-tick sleep (commented out `LARP_REFLEX_SLEEP=0` in `bin\launch.ps1`) + `reflex = boost` to eliminate 2–3 frame render-queue latency when GPU-bound at 95–100%.
  - Paired with `stream_budget = 3000` (`options.ini`) and `dlss_preset = E` / `frame_generator = fsr` option (`-3.5..4 ms` pure GPU/TDP savings while keeping console-locked `30 fps` cadence!).

### `v3.5` (includes `v3.2`–`v3.4`) — Zero-Alloc Inline Command Queue, Async DLSS-G, PreOpened Lists & 4x NVMe Streaming (`Cache: NONE`)
- **Zero-Allocation Inline `enum Op` Command Queue (`crates/larp-gpu/src/list.rs`):**
  - Replaced `type Op = Box<dyn FnOnce(...)>` with a compact `<=48`-byte inline `enum Op` covering all high-frequency D3D12 recording commands (`SetPipeline`, `SetTable`, `SetConstant1`, `SetConstantsInline` <= 8 dwords, `SetConstantsBox`, `SetView`, `UploadBlock`, `SetTopology`, `SetViewport1`, `SetScissor1`, `SetBlendFactor`, `SetStencilRef`, `SetDepthBounds`, `SetQuadMask`, `SetIndexBuffer`, `SetVertexBuffer1`, `ClearVertexBuffers`, `SetTargetsInline` <= 4 RTVs + DSV, `Draw`, `DrawIndexed`, `Dispatch`, `DispatchMesh`, `BeginQuery`, `EndQuery`, `DeferWrite`, `CopyBufferRegion`, `CopyResource`, `Close`, plus `Other` fallback).
  - Eliminates ~95%+ of ~100,000+ per-frame `Box`/`Vec` heap allocations and dynamic vtable indirect dispatches across the recording and worker threads.
- **Deferred Occlusion Queries + Urgent Submit-Path Drain (`crates/larp-gpu/src/list.rs`, `queue.rs`):**
  - Queued `BeginQuery`/`EndQuery` inline (`Op::BeginQuery`/`Op::EndQuery`), removing ~51 synchronous `drain()` stalls/frame from title recording threads.
  - Added `workers::schedule_urgent` (`push_front`) + `list::prepare_submit` cooperative non-blocking `Queue::try_run` at the top of `queue::submit_cut`, preventing submitted lists from sitting behind next-frame work or stalling serially behind the first in-flight worker.
  - Added atomic `WAITED_ANY` fast-path on `list::waited()` and scaled `LARP_DEFER_WORKERS=8` in `bin\launch.ps1` to match `subrender`'s 8 title recording threads 1:1.
- **Hot-Path Descriptor Binding Caches (`crates/larp-gpu/src/draw.rs`):**
  - Added `State::last_list_view` last-hit cache (~30,000+ fewer `FastMap` lookups/frame in `place()` and `stage_lists()`) and reusable `Scratch::viewed` / `Scratch::kinds` buffers (zero per-bind temporary `Vec` allocs).
- **Background `PreOpened` Helper Command-List Pool (`v3.3`, `crates/larp-gpu/src/allocators.rs`, `host.rs`, `copyback.rs`):**
  - Offloaded `allocator.Reset()` + `list.Reset()` onto the `ABOVE_NORMAL` `larp-alloc-reset` worker for `copyback::behind`, `small_list`, and `copy_list`, reaped directly in `relay_worker` as `FINISHED` advances (`back.open 1.22 -> 0.00 ms`, `card clock behind_us 5.51 -> 0.33 ms`!).
- **Async Overlapped DLSS-G / Frame Generation (`v3.2`, `crates/larp-gpu/src/dlssfg.rs`, `host.rs`, `manifest.rs`):**
  - Upgraded `COPIES` to a 3-slot `InputCopyRing` and split `dlssfg::present` on `present_queue` into a `~0.1 ms` `reads_title=true` copy list (unblocking `GRAPHICS` immediately) + `reads_title=false` neural FG evaluation running concurrently with Frame `N+1` (`LARP_FG_ASYNC_EVAL=0` opt-out), plus lock-free `HostList::has_open_uses`.
- **Upstream `Cache: NONE` Performance Ports:**
  - `#3951` (`crates/larp-hle/src/modules/dstorage.rs`): per-worker reopened NVMe file handles (~4x faster archive reads, p99 `329 -> 89 ms`).
  - `#3986` (`crates/larp-gpu/src/descriptor/stage.rs`, `host.rs`): incremental quarter-page descriptor stage table sweep outside `submitted.lock()`.
- **Smart High-Visuals `settings.ini` Preset (`v3.5`):**
  - Preserves crisp DLSS `Balanced` + `Preset K`, `LOD/grass 0.75`, `medium` reflections/volumetrics/trees/imposters/soft-shadows/water lighting, while disabling `vrs_enabled` (stops wasted VRS compute passes since `RSSetShadingRate` is ignored on host) and matching Xbox Series X's own `low`/`256` defaults for invisible GPU killers (`tessellation`, `water_tessellation`, `shadow_grass_shadows`, `shadow_alpha_shadow_quality`, `volumetrics_lighting_quality`, `water_reflection_res_y=256`, `ssro_sample_count=1`).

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
