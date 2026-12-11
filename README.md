# Larp-Fox (Personal Performance Fork of `larpcity/larp`)

> [!WARNING]
> **Hardware & Testing Disclaimer:** This fork (**Larp-Fox v4.0**) was developed and tested **ONLY on my own laptop** (`AMD Ryzen 7 H 255`, `16 GB RAM`, `NVIDIA GeForce RTX 5050 Laptop GPU 8 GB` with Resizable BAR / `GPU_UPLOAD`, `Windows 11 x64`, `1080p`).
> It has **not** been tested on AMD Radeon, Intel Arc, non-ReBAR GPUs, Linux/Proton, or other hardware configurations. On **8 GB VRAM** GPUs, **`series-s.cmd`** is strongly recommended for locked 30 FPS (`med 30.0 fps`, `avg 28.6 fps`, `VRAM peak 6,790 MB` with `stream_budget = 1700` + `vrs_enabled = on` + `LARP_REFLEX_SLEEP = 0`); **`series-x.cmd`** runs the heavier Series X profile (`6,000–7,600 draws/frame`). Use at your own risk — Direct BAR1 `GPU_UPLOAD` paths fall back automatically to `DEFAULT` heaps if unsupported and can be disabled individually via `LARP_HEAP_DIRECT=0` and `LARP_BUFOBJ_DIRECT=0`.

A performance-focused personal fork of [larpcity/larp](https://github.com/larpcity/larp) (itself a modified version of [VIctory](https://github.com/Marvisak/VIctory)), with selected GPL-3.0-or-later ports from [skuza-oss/vodka](https://github.com/skuza-oss/vodka), running an Xbox Series title natively on Windows from files the user supplies.

**Authors (Larp-Fox fork):** [flirsys](https://github.com/flirsys) & **Gemini / Antigravity (made by Fox)** — built on top of [larpcity/larp](https://github.com/larpcity/larp) and [Marvisak/VIctory](https://github.com/Marvisak/VIctory).

**This repository contains no game files, code, saves, or assets.** Licensed under **GPL-3.0-or-later** ([LICENSE](LICENSE)).

### What's New in Larp-Fox v4.0 (Full Details in [`LARP-FOX-CHANGES.md`](LARP-FOX-CHANGES.md))
- **VODKA High-Value Ports (`skuza-oss/vodka`, GPL-3.0-or-later) + Locked-30 FPS 8 GB Tuning (`v4.0`, Partial Cache ~5–7%):**
  - **5 New Compute Replacement Shaders (`shaders/replace/`):** adds `0908c3a85098c08c` (`CS_CloudDensityField`), `940c2635dc1312f4` (`Screen-Space Radiance Probe GI` SSS/translucent tile pass), `a25ed0e3d4d521ba` (`CS_ProjectionIteration`), `eae3498e6553afa8` (`CS_CalcRasterClassificationListCounts`), and `f0c91b4d2578f5bf` (`CS_GenerateMaterialMasks`) — bringing total active replacements to `114 usable` (`318` `.dxil` artifacts).
  - **O(log N) NVIDIA DXCache Working-Set Trimmer (`drivercache.rs`):** trims cold `NVIDIA\DXCache\*.nvph` mappings from the Windows working set on an idle thread (`LARP_DRIVER_CACHE_TRIM`), reclaiming 2–3 GB of system RAM on 16 GB PCs.
  - **Culling-Chain Residency Guard (`cullfirst.rs`):** never skips or evicts culling / depth-pyramid compute & pixel PSOs (`LARP_CULL_FIRST=1` default), eliminating flickering trees/objects.
  - **8 GB VRAM DLSS-G Hotfix (`slfg.rs`):** treats Streamline `eWarnOutOfVRAM (39)` as non-fatal so DLSS Frame Generation stays active past ~7 GB VRAM.
  - **Physical RAM Compile Guard (`pipeline/make.rs`):** `SystemCommit::compile_headroom()` bounds cold shader compile concurrency by the tighter of virtual commit headroom and `PhysicalAvailable`, preventing 16 GB pagefile thrash.
  - **Live Population Sliders (`population.rs`, `#2563`):** adds live `crowd_density` and `traffic_density` (`0%`–`150%`) to the `F10` menu and `settings.ini` via 5 title density getter detours (build 1.0.2.1).
  - **Audio MXCSR `FTZ+DAZ` & Tear-Free Atomic Mouse (`apu.rs`, `dsp.rs`, `mousehook.rs`):** flushes x86_64 denormals (`0x8040`) on APU/DSP audio workers and packs `(dx, dy)` mouse motion into a single `AtomicU64` pair to eliminate diagonal tearing.
  - **Mirror Makeup & Compact MRT Export Fix (`#3260`/`#3261`, `larp-shader`):** maps hardware color export slots through `PS_CB_SHADER_MASK` and adds `bounded_scalar_reads` for mirror makeup shaders (~93% of existing D3D12 PSO blobs stay cached; only ~5–7% recompile once).
  - **Measured on test laptop (14.6 min Series S 1080p, DLSS Performance Preset E, FG off, `stream_budget = 1700`, `vrs_enabled = on`, `LARP_REFLEX_SLEEP = 0`, `crowd/traffic = 85%`):** **median `30.0 fps`** (`avg 28.6 fps`, `p10 25.4 fps`, `CPU prep 2.5 ms`, `VRAM peak 6,790 MB / 7,009 MB`, `0` dropped PSOs).

### Previous Milestone: Larp-Fox v3.9 (includes `v3.7`–`v3.8`)
- **Wave-1 Smart Preload, Zero In-Play Shader Freezes & Visual Fixes (`v3.9`, Cache: NONE):**
  - **Wave-1 Smart Preload (`pipeline/make.rs`):** precompiles compute + drawn/quad graphics AND all Wave-1 unique shader primers once at the menu (`~25 s` warm start, skipping `~76k` redundant Wave-2 sibling PSOs) with a dynamic RAM-aware 12-thread `CompileGate` — eliminating `13 s` in-play cold-compile stalls (`dropped without host pipeline: 0`, `CPU prep 1.8–3.0 ms/frame` on the test laptop). Opt-out: `LARP_SMART_PRELOAD=0`.
  - **Fixes `#1816` Night Water Red-Blue Outline (`poolheap.rs`):** splits RT/DS, non-RT textures, and buffers into separate heaps (`one_heap = false`) and disables RT/DS target aliasing by default (`LARP_ALIAS_RT_SHARE=1` opt-in), keeping non-RT/buffer VRAM savings without corrupting night water edges.
  - **DLSS CNN Presets `E`, `C`, `F` in `F10` (`settings.rs`) + Universal 16× AF (`sampler.rs`):** exposes NVIDIA's classic CNN models (`E` default — clean non-generative image, faster than Transformer `K`/`M`) alongside `K`/`J`/`M`/`L` in the F10 menu, unlocks `LARP_ANISO_16=1` across all upscalers including native `OWN`, and switches to `LARP_MIP_BIAS=auto-soft` (disabling `LARP_DLSS_BIAS_MASK` shimmer).
  - **Zero-Cache-Rebuild GPU Optimizations (`v3.8`–`v3.9`, Cache: NONE):**
    - `#5498` (`rt.rs`): forces `PREFER_FAST_TRACE` on static & rehydrated world BLASes (keeping `PREFER_FAST_BUILD` on moving dynamic BLASes).
    - `#1485` + deferred-worker bugfix (`barriers.rs`): deduplicates & subsumes redundant global barriers in **both** sync `title_groups` and `LARP_DEFER_RECORD=worker` (`title_groups_read`).
    - `#5501` (`barriers.rs`, `host.rs`, `list.rs`, `resource.rs`): scoped Enhanced Texture barriers on `ID3D12Device10` for depth-UAV colour twins instead of global pipeline flushes.
    - `#2335` + `#995` (`rt.rs`, `build.rs`, 6 RT V-buffer shaders): moves `rt_counts` to `DEFAULT` VRAM and strips `rt_count` atomics from release `.dxil` builds + targeted `uav_barrier_for` in `rt::give_sizes`.
    - `#5603` (`191ecaed66eea3b1.compute.hlsl`, `shader_replace.rs`): structured `-O3` `CS_ShadowRenderTiledCascades` (`40,712 B` / `269` PHIs vs `173 KB` / `5,182` PHIs), running natively at `-O3` on Blackwell 616–620.
    - `#5497` + `#5401` (`pipeline`), copy-queue `ExecuteCommandLists` batching (`host.rs`), `#5522` 4 KiB typed buffer view slack, and `#5484` pre-copy RT AS & positions-pool UAV barriers.
    - Restored alpha-tested RT reflections by making `#3813` `nvidia-opaque/` builds opt-in only (`LARP_OPAQUE_RAYS=1`).
  - **CPU Hygiene & Upstream Stability Rollup (`v3.7`–`v3.9`, Cache: NONE):**
    - `#4991` `QueryWorkingSetEx` fast-path (`6 us` vs `1–18 ms` `VirtualQuery`), `#4495` zero-alloc 4 KiB BAR1 stripe locks + parallel `larp-drain-mirrors` worker, `#1025` `O(|H|)` `finals::Held::retain` + `SmallFinals`, `hooks.rs` `16 ms` `wait_on_address`, plus `#5464`, `#5507`, `#5470`, `#5399`, `#5504`, `#5488`, `#5145`, `#5557`, `#5556`, `#5538`, `#5466`, `#5323`, `#5071`, `#4499`, `#4362`.
- **Pacer Present, WDDM VRAM Priorities & AVX2 SIMD Suite (`v3.6`, Cache: NONE):**
  - **Frame-Pacer Title `Present()` (`#4495` `d3f4f39`):** moves the title's DXGI `Present()` onto the pacer thread so the title thread no longer stalls ~25 ms/frame in `Present()` while keeping our `v3.2` async overlapped `eval_fg`.
  - **WDDM Residency Priorities for 8 GB VRAM (`#3288`):** marks D3D12MA RT/DS pools, oversized RT/DS committed heaps, `alias pool`, and `ownedslab` as WDDM `HIGH`/`Critical`/`Elevated` while streamed textures stay `NORMAL` — eliminating WDDM eviction of active frame targets on long sessions (**`MAX_VRAM` `7,435 -> 6,009 MB`**, worst stutter `3,039 -> 255 ms` `-91.6%`, `p95` `51.15 -> 44.98 ms`, `p99` `64.59 -> 54.89 ms` on the test laptop!).
  - **AVX2/BMI2 BCPack Texture Decoder (`#4764`)** + **AVX2+FMA DSP/FFT & bit-exact AVX2 XMA2 Audio (`#4649`)**: faster texture streaming and lower CPU wattage (more Dynamic Boost headroom for laptop GPUs).
  - **Fast `texevents` Slot Lookup (`#4495` `8e8af78`)**, **Single-Lock Mip Send Exchanges (`#4495` `2c2f518`)**, **Skip Redundant `State::clear()` on Recycled Lists (`#4219`)**, and **Quiet Audio Shutdown (`#4447`)**.
- **Zero-Allocation Inline `enum Op` Queue & Deferred Recording Suite (`v3.4`–`v3.5`, Cache: NONE):** replaces ~100,000+/frame `Box<dyn FnOnce>` closures and secondary `to_vec()` heap allocations in `list.rs` with a `<=48`-byte inline `enum Op`, defers `BeginQuery`/`EndQuery` off title recording threads (~51 sync drains/frame eliminated), adds urgent submit-path worker promotion + cooperative parallel drain in `queue::submit_cut`, scales `LARP_DEFER_WORKERS=8` 1:1 with `subrender`'s 8 recording threads, adds `draw.rs` `last_list_view` cache (~30,000+ fewer `FastMap` lookups/frame) + `Scratch` Vec reuse, and ports upstream `#3951` (4x faster NVMe DirectStorage per-worker handles) and `#3986` (incremental descriptor stage sweep outside submit lock).
- **Background `PreOpened` Helper Command-List Pool (`v3.3`, Cache: NONE):** `larp-alloc-reset` runs both `ID3D12CommandAllocator::Reset()` and `ID3D12GraphicsCommandList::Reset()` off the submit thread for `copyback::behind`, `small_list`, and `copy_list`, reaped directly from `relay_worker` (`back.open 1.22 -> 0.00 ms`, `prep 6.23 -> 3.23 ms`, `card clock behind_us 5.51 -> 0.33 ms`, GPU busy `94–100%` on the test laptop!).
- **Async Overlapped DLSS-G / Frame Generation (`v3.2`, Cache: NONE):** upgrades `COPIES` to a 3-slot `InputCopyRing` and splits `dlssfg::present` on `present_queue` into a `~0.1 ms` `reads_title=true` copy list (unblocking `GRAPHICS` immediately) + `reads_title=false` neural FG evaluation running concurrently with Frame `N+1` (`LARP_FG_ASYNC_EVAL=0` opt-out), plus lock-free `HostList::has_open_uses` (`sent_obj 0.47 -> 0.00 ms`).
- **Async Allocator Reset & Unified Texture/Mip Submission (`v3.1`, Cache: NONE):** background `larp-alloc-reset` worker, merged `mips_send` + `texture_drain` command list, cached `ID3D12GraphicsCommandList7` in `copyback::behind`, lock-free per-`Shadow::whole_due`, `LARP_REFLEX_SLEEP=0`, upstream `#4477` (`WaitOnAddress`), `#4014` (`dstorage` realtime priority), and `#3062`/`#3772` warm-manifest hardening.
- **Direct BAR1 `GPU_UPLOAD` (ReBAR) Fast Paths (`v2.13` + `v2.15`):** both the fed graphics heap (`heapfeed`) and GPU-read-only buffer objects (`bufobj`, with single-pass in-place diff & 16 MiB `GPU_UPLOAD` slabs) write directly to VRAM via AVX2 WC stores, bypassing `Staging` and `copy_queue` (`h=0, o=0`; cuts CPU `preparing` time from `13.75 ms` -> `3.23 ms` in-world on the test laptop).
- **Faster Shader & Pipeline Recompilation (`v3.0`) + Built-in DXIL Optimizer:** `#4434` shader-compile deduplication (`GRAPHICS_SCAN=1024`) + **Two-Wave Shader-Priming Preload** + **Warm-Shader Fast Lane** + **Scoped Shader Cache** (`#3099`/`#3683`/`#3875`), keeping `#759` native SM 6.2 FP16, `#781` DXIL CFG simplification + float PHI retyping + bitcast-select folding + guarded demand, `#484` `LARP_HOST_FLOAT`, `#3825` 17-op `f32->f16`, `#2586`/`#432` exact 32-lane NVIDIA tiled sun shadows, `#2811`/`#433` `USER_ZERO`, `#3251` SSR 4×4 fix, `#2206` static-sampler tags, and `#3586` `RayQuery` `TMin` clamp.
- **Smart High-Visuals `settings.ini` Preset (`v3.5`):** keeps DLSS `Balanced` + `Preset K`, `LOD/grass 0.75`, `medium` reflections/volumetrics/trees/imposters/soft-shadows/water lighting, while turning off `vrs_enabled` (avoids wasted VRS compute passes since `RSSetShadingRate` is ignored on host) and matching Xbox Series X's own `low`/`256` defaults for invisible GPU killers (`tessellation`, `water_tessellation`, `shadow_grass_shadows`, `shadow_alpha_shadow_quality`, `volumetrics_lighting_quality`, `water_reflection_res_y=256`, `ssro_sample_count=1`).

---

## Upstream `larp` Documentation

[![License: GPL-3.0-or-later](https://img.shields.io/badge/license-GPL--3.0--or--later-blue.svg)](LICENSE)

> **Upstream Project:** [larpcity/larp](https://github.com/larpcity/larp) — please report general upstream issues there, not issues specific to this personal fork.

---

## Documentation Hub

| Guide | What It Covers |
|---|---|
| **[Releases — Which One Do I Download?](docs/releases.md)** | Stable vs AMD channels, FULL vs UPDATE zips, updating without recompiling shaders, verifying SHA-256 |
| **[Setup, Quick Start & Save Migration](docs/setup-and-quickstart.md)** | Required `Larp\` folder structure, `nv-profile`, VRAM presets (`series-s` vs `series-x`), laptop iGPU fix, save transfers, AmericasLauncher, [MFG Unlocker + Streamline](docs/setup-and-quickstart.md#6-mfg-unlocker-and-streamline-dlss-frame-generation) |
| **[Troubleshooting, Exit Codes & Crash Offsets](docs/troubleshooting-and-crashes.md)** | Instant fixes for `-2005270523`, `-1073741819` (AMD), `-1073740791` (`WaterTarget`), `-2147483645` (`+0x3e42541`, `+0x247af2d`, etc.) |
| **[Controls, Mouse & Keyboard, DualSense & Mods](docs/controls-and-input.md)** | Raw Input mouse capture, default PC action-game keys, custom [`controls.example.ini`](docs/controls.example.ini), native DualSense USB/BT, `mods\` loader |
| **[Community FAQ (Q&A)](docs/faq.md)** | Why RAM/FPS is better (UMA), Ray Tracing & resolution defaults, 5–10 min 8 GB crash fix, Profile Inspector `victory.exe` mistake, building from source |
| **[CLI & Environment Variables Reference](docs/environment-variables.md)** | Every `larp.exe` command and `LARP_*` environment switch |

---

## Original Stock Source vs. Enhanced Fork

Both the **untouched original `larp` release (`1c2a608`)** and our **Community Enhanced Fork** are preserved in this repository:

| Version | Branch / Release | Direct Source ZIP |
|---|---|---|
| **Enhanced Fork (Recommended)** | [`main`](https://github.com/gamingwithhomie/larp/tree/main) / [**Latest Release**](https://github.com/gamingwithhomie/larp/releases/latest) | [Download Enhanced Source (.zip)](https://github.com/gamingwithhomie/larp/archive/refs/heads/main.zip) |
| **Original Stock `larp` (`1c2a608`)** | [`stock-original`](https://github.com/gamingwithhomie/larp/tree/stock-original) branch / `v1c2a608-stock-original` git tag (archive — not on the Releases page) | [Download Stock Source (.zip)](https://github.com/gamingwithhomie/larp/archive/refs/tags/v1c2a608-stock-original.zip) |

---

## 5-Step Quick Start

> **Easiest:** Download the **FULL** zip from [**Releases**](https://github.com/gamingwithhomie/larp/releases/latest) (e.g. `larp-v1.1.11-windows-nvidia-FULL.zip`, or `-linux-proton-FULL.zip`; AMD Radeon users use the latest **`-amd`** pre-release such as `v1.1.11-amd`) — it is the complete ready-to-run `Larp\` folder (`configure.cmd`, `series-s.cmd`, `series-x.cmd`, `bin\larp.exe`, `bin\dlss\`, `bin\fsr\`, `bin\D3D12\`, `bin\shader-replace\`). No separate base/CNF package needed. Extract it, run `configure.cmd` once (point it at your own game folder), then `series-x.cmd` / `series-s.cmd`. The smaller **UPDATE** zip (`~15.7 MB`) is only for people who already have a working `Larp\` folder (it replaces `bin\larp.exe` and keeps saves, settings, and shader cache intact).

1. **Extract the FULL release zip** (or, if updating, extract the UPDATE zip over your existing `Larp\` folder).
2. **Run `configure.cmd`** and select your unpacked game folder (containing `game_scarlett_master.exe` and `.rpf` files).
3. **NVIDIA GPUs — Set Shader Heap once.** In File Explorer, Shift-right-click the extracted folder containing `configure.cmd` and select **Copy as path**. Open **Windows PowerShell as Administrator**, type `cd -LiteralPath ` (including the space), paste the quoted folder path, and press Enter. From that folder run:
   ```powershell
   .\bin\larp.exe nv-profile --mb 2048
   ```
   Use `--mb 1024` for 8–10 GB VRAM cards. Run `.\bin\larp.exe nv-profile` from the same folder to check the setting.
4. **Laptops / CPUs with Integrated Graphics:** Go to **Windows Settings > System > Display > Graphics**, add `Larp\bin\larp.exe`, and set it to **High Performance** (your dedicated GPU).
5. **Launch via `series-s.cmd`** (recommended for 8–12 GB VRAM) or **`series-x.cmd`** (16 GB+ VRAM). **Wait for the shader compilation counter at the top of the window to reach 100%** — keyboard, mouse, and controller input are intentionally held until compilation finishes!

---

## Fast Self-Diagnosis (Most Common Issues)

*(Full details and register/offset tables in **[docs/troubleshooting-and-crashes.md](docs/troubleshooting-and-crashes.md)**.)*

| Symptom / Error | Cause & Fix |
|---|---|
| **`exit -2005270523`** (`0x887A0005` after loading screen) | **GPU Device Removed.** On NVIDIA, run `& "C:\path\to\Larp\bin\larp.exe" nv-profile --mb 2048` (or `1024`) from **Admin PowerShell**. On 8–12 GB cards, use `series-s.cmd` and set `stream_budget = 2500` in `options.ini`. |
| **`exit -1073741819`** (`0xC0000005` on **AMD RX 9060 XT / 9070 / 9070 XT**) | If the fault is in **`amdxc64.dll`** during shader compilation, update to the newest **Windows AMD** package from the **AMD Radeon [Test]** pre-release and clear `Larp\cache` before relaunching. See [release channels](docs/releases.md#channels). |
| **`exit -1073740791`** (`WaterTarget: no host copy`) | **Wrong GPU or out of VRAM.** Force `Larp\bin\larp.exe` to **High Performance** in Windows Graphics Settings (fixes laptops/iGPUs), launch `series-s.cmd`, and set `stream_budget = 2000` in `options.ini`. |
| **`exit -2147483645`** (`+0x3e42541` in `crashes.log` after title screen) | **Missing texture DB file.** Verify `<game_dir>\data\ttdb\graphics\ttdb_graphics.ttpf` (`34,411,776` bytes) exists — incomplete game dumps sometimes omit the `graphics\` subfolder. |
| **`exit -2147483645`** (`+0x247af2d` at `System Init`, Frame 0) | **Custom output resolution assert.** **Fixed in [v4+](https://github.com/gamingwithhomie/larp/releases/latest)** (`2560x1440`, `1920x1080`, `1664x936`, `1280x720` now launch cleanly via legacy UI layout + 2 MiB-aligned UI pool sizing). On older builds, delete `resolution = ...` from `settings.ini`. |
| **`Error: no replacement shaders: none of these folders exists`** | You ran `larp.exe` outside the full Larp package. Place `larp.exe` inside **`Larp\bin\`** next to `shader-replace\`, `dlss\`, and `fsr\`, and launch via `series-s.cmd` / `series-x.cmd`. |
| **Keyboard / Mouse / Controller doesn't respond at startup** | Wait for the pipeline compilation bar at the top of the screen to finish! For DualSense/controllers, also **close Steam and DS4Windows** so they don't hijack the controller. |
| **Where is `controls.ini`? / How to transfer Darner saves?** | `controls.ini` is optional — copy [`docs/controls.example.ini`](docs/controls.example.ini) to `Larp\controls.ini` to customize keys. For saves, copy **both** `saves\` and `storage\` into `Larp\data\7952987A\` ([guide](docs/setup-and-quickstart.md#4-migrating-game-saves-darner--victory--foxhound--larp)). |
| **Missing voice audio on phone calls** | **Fixed in [`v2026.12.05-enhanced-v5`](https://github.com/gamingwithhomie/larp/releases/latest) and later releases** — ported `DECODE_CONVERT_OPUS` + `CONVERT_PCM` sample-rate conversion (`xapu.dll`) and XMA2 overlap carry/resume (`acphal.dll`). Update `Larp\bin\larp.exe` to the latest release. |

---

## Reporting Bugs (`larp zip-logs`)

If you hit an issue not covered above, generate a log archive. Before sharing, check file names and contents for personal information. The tool masks common Windows and Linux profile paths in text.

```powershell
& "C:\path\to\Larp\bin\larp.exe" zip-logs
```

Attach the generated `Larp\logs\larp-logs-*.zip` along with your GPU, driver version, CPU, RAM, and launcher (`series-s` / `series-x`) in **[GitHub Issues](https://github.com/gamingwithhomie/larp/issues)** or our **[Fluxer Community Channel](https://fluxer.gg/AIsq2bg7)**.

---

## What's Added in This Fork (Up to v1.1.11 / v1.1.11-amd)

### Recent Release Highlights
- **v1.1.11 (Current Stable — Windows NVIDIA + Linux/Proton, Cache: NONE from `v1.1.7`–`v1.1.10`):**
  - **Hot Drawn-Pipeline Residency (`drawn-pipelines.txt`):** Records only the graphics pipelines actual draws use (zero hot-path lock contention, saved every 20 s and on exit) and keeps that hot subset resident from your 2nd launch onward — eliminating first-use driving hitches on 16–32 GB PCs without needing 64 GB RAM. Includes a built-in 4 GiB Windows commit-headroom OOM guard, `LARP_PRELOAD=1` skip, and `LARP_KEEP_DRAWN_PIPELINES=0` opt-out.
- **v1.1.11-amd (AMD Radeon [Pre-release Test]):**
  - Includes everything from `v1.1.9` + `v1.1.10` + `v1.1.11` (`#819` float null UAV, `drawn-pipelines.txt`, +12% FPS speedups, direct mouse camera, Series S 4K UI cap, auto TAA bypass with FSR, since reverted) **plus**:
  - **Pixel-shader `WaveReadLaneFirst` heap-index scalarization (#906, `LARP_HEAP_FIRST_LANE=1` on Windows AMD):** targets remaining `0x887A0006` low-VA view-heap page faults on RDNA 2/3/4 (`#151`, `#636`, `#430`) without touching compute shaders.
  - **AMD `amdxc64.dll` compiler-crash survival (#669, `LARP_COMPILER_GUARD=1`):** catches parallel compiler access violations (`#208`) on worker threads, records bad keys to `warm-bad.txt`, replaces the worker, and caps default AMD workers at 8.
  - **Opt-in AMD Radeon Anti-Lag 2 (#671, `F10 -> antilag2` or `LARP_ANTILAG2=1`)** and **Windows-only `LARP_NO_LIVE_QUADS` gate (#1039)** fixing `#1087` rainbow glass/glow on RDNA 4 under Linux/Proton.
- **v1.1.10 (Cache: NONE):**
  - **Direct 1:1 mouse camera ON by default** for KBM (`LARP_MOUSE_CAMERA=stick` or `0`/`off` to restore right-stick emulation).
  - **Series S 4K UI overlay swapchain cap (#1071)**, **Series X shorthand sub-4K presets & virtual-HUD UI pool fix (#1024)**, **automatic game TAA bypass with DLSS/FSR/DittoSR (#518, `LARP_KEEP_GAME_TAA=1` opt-out)** (since reverted: under DLSS/FSR/DittoSR the title runs its FidelityFX path instead of TAA2, so there is no second temporal pass to bypass; `taa` at `default` now keeps the title's own value and `LARP_KEEP_GAME_TAA` is gone), **Series S mode 7→6 TAA2 fallback & auto-detected `dlss\`/`fsr\` folders (#444)**, **built-in RTX 40/50 MFG Unlocker `2x`–`6x` (#640)**, **F10 Streamline/larp FG pacing switch (#503)**, **opt-in warmed graphics pipeline residency (#915, `LARP_KEEP_GRAPHICS_PIPELINES=1`, 64 GB+ RAM)**, **bounded parallel DXC builds (#531)**, and 14 maintainer-merged CPU/memory/stability fixes (`#768`, `#778`, `#805`, `#809`, `#911`, `#914`, `#934`, `#939`, `#940`, `#1095`, `#1096`, `#1106`, `#1111`, `#1127`).
- **v1.1.9 (Cache: NONE):**
  - **Measured RTX 3070 Ti A/B speedup:** **+12% median FPS** (`20.9 → 23.4`), **-20% p95** (`60.3 → 48.0 ms`), **-21% p99** (`66.6 → 52.7 ms`), **-41% longest spike** (`714.5 → 420.6 ms`) via once-per-submission buffer uploads, AVX2 shadow diffing, lock-free `RangeSet`, and DirectStorage scratch reuse (`#926`, `#899`, `#820`, `#811`, `#827`, `#868`, `#866`).
  - **RTX 5090 / Blackwell world-entry crash fix (#819)** (typed null UAVs match float channel formats), **8–12 GB VRAM pressure relief (#887, #641 `LARP_KEPT_MIPS_MB=512`)**, stale DLSS history reset (`#590`), and opt-in `LARP_REFLEX_SLEEP=0` (`#871`, `#770`).
- **v1.1.8 (Cache: NONE):**
  - Progressive host RAM leak fixed (`#795`, `#826`), 5-second periodic stutters removed (`#464`, `#497`), audio stutter/crackle fixed (`#515`, `#860` `LARP_AUDIO_LOCK=1`), hybrid-GPU laptop auto-selection (`#852`), DualSense R2 stuck-trigger fix (`#875`), 240Hz+ DSC borderless fix (`#804`), native `5120×1440` (`#508`), reversible F10 performance preset (`#824`), Linux/SteamOS/Proton `#755`/`#738`/`#720`/`#498`, and `v1.1.8-amd` live-quads breakthrough (`#353`/`#430`).
- **v1.1.7:** driver/adapter/PIX-scoped Windows PSO blobs (`#376`), NVIDIA 616.x 40–139 GB `ptxas` OOM leak fix (`#249`/`#452`), RAM-aware 9/12 pipeline workers (~8% faster cold compile) + blob-writer exit flush, configurable `LARP_PIPELINE_CACHE_DIR` / `pipeline_cache_dir` (`#512`), MFG Unlocker auto-Streamline backend (`#492`/`#438`/`#473`), per-minute `memory:` diagnostics (`#468`), Agility SDK loader (`#139`), crash stack-dump/watchdog switches (`#140`), full mouse button mapping, and optional Defender cache exclusion `.bat`.
- **v1.1.3 – v1.1.6:** `#335` BRDF/LUT drop fix, `#240` d16 integer view fix, `#227` dual-heap (1M + 2M) replacement shaders across all channels, `#153` vehicle auto-center & handbrake, `#296` live ultrawide HUD placement/scale, `#247` AMD loop register reduction, `#320`/`#301`/`#306` cross-page shader/readback/hot-path perf, `#309` `LARP_SKIP_INTRO`/`LARP_SKIP_BINK`, `#211` frame-82 audio lock fix, BC7 texture decode fix, native `3440×1440`, tabbed `F10` menu + live Controls editor, black ground tiles & save safety fixes.
- **v1.0.6 – v1.1.2:** FULL ready-to-run zips, FG UI/HUD exclusion, MVFG any-GPU frame gen, Streamline FG, DittoSR, direct 1:1 mouse camera & world-map mouse, first-person view (`F7`), wave64 stall-guard retry, Wine/Proton fixes, phone-call Opus/XMA2 audio fix, custom resolutions (`1440p`/`1080p`/`936p`/`720p`), water mosaic fix, aspect-ratio pillarbox, and 9-language UI localisation.

### Core Built-in Features
- **10-Language UI Localisation (`--lang` / `LARP_LANGUAGE` / `F10` Language Menu):** English, Deutsch, Français, Español, Polski, Português (Brasil), Русский, Türkçe, 简体中文, and 繁體中文.
- **Full Mouse & Keyboard + Live `F10 → Controls` Editor (`LARP_CONTROLS=auto|mnk|pad`):** Raw Input mouse look, direct 1:1 camera, world-map mouse, full mouse-button bindings, keyboard driving toggle, and custom `controls.ini`.
- **Native DualSense / DualSense Edge / DualShock 4 HID** (USB & Bluetooth) with rumble, lightbar (`LARP_DS_LIGHTBAR`), adaptive triggers (`LARP_DS_TRIGGERS=1`), and PlayStation / PC keycap prompts (`LARP_PROMPTS=auto|playstation|keys|xbox`).
- **Upscalers & Frame Gen:** DLSS, FSR, DittoSR, MVFG, NVIDIA Streamline FG (`LARP_FG_BACKEND=streamline`, or picked automatically when `LARP_MFG_UNLOCKER=1` and the Streamline files are present), Reflex, HDR10 (`LARP_HDR=1`), live Exposure slider, and `LARP_MFG_UNLOCKER=1`. The multiplier is chosen in the MFG Unlocker menu (Backspace by default), not only in `F10`. Setup: [docs/setup-and-quickstart.md](docs/setup-and-quickstart.md#6-mfg-unlocker-and-streamline-dlss-frame-generation).
- **Built-in Tools:** `larp nv-profile` (auto NVIDIA shader heap without Profile Inspector), `larp zip-logs` (sanitized log packager), startup hardware/driver advisor, `mods\` DLL/ASI loader, and `LARP_TRAINER=1`.

---

## Building from Source

Requirements: Windows 10/11 x64, Rust (`stable`), Visual Studio 2022 C++ Build Tools, and Windows 10/11 SDK (`dxc.exe`).

```powershell
$env:RUSTUP_TOOLCHAIN = 'stable'
cargo test --workspace
cargo build --release -p larp
# Then copy target\release\larp.exe into your Larp\bin\ folder!
```

See **[CONTRIBUTING.md](CONTRIBUTING.md)** for PR rules, CI checks, and how to join our triage/reviewer team.

---

## Credits, Contributors & License

### Upstream Foundations
- **CNF (`larp` commit `1c2a608`, `GPL-3.0-or-later`)** — original `larp` base preserved untouched on the [`stock-original`](https://github.com/gamingwithhomie/larp/tree/stock-original) branch.
- **[VIctory](https://github.com/Marvisak/VIctory)** by Marvisak and contributors (`GPL-3.0-or-later`).
- **[Darner](https://github.com/tyr0nsur/Darner)** and contributors (`GPL-3.0-or-later`) for DualSense HID, button prompts, `nv-profile`, HDR10, exposure, AMD `amdxc64` fixes, phone audio, direct mouse camera, and Z-ROX controller hold.
- **[XCL](https://github.com/ivall/xcl)** by ivall and contributors (`GPL-2.0-only`) as behavioral reference.

### Community Contributors & Maintainers
Huge thanks to everyone whose PRs, debugging, DRED/RGD captures, and hardware testing made this fork possible:
- **Core Reviewers, GPU, Shaders, Memory & Stability:** `@vanya890`, `@ZerefDragnee1l`, `@Kal0s-design`, `@weidana678-star`, `@snakeed`, `@erdtreefaithful`, `@yyc160`, `@kadiratesdev`, `@ambrosia-works`, `@Lakanya`, `@smacket-dev`, `@prikhi`, `@SteamEngineAmur`, `@ExzoTikStyle`, `@unluckiestly`, `@mikakod`, `@az1111mb`, `@HolyRoses`, `@DriifterSelf`, `@Logan1h`, `@iws322112`, `@rtho782`, `@kirksw`, `@talfour`, `@Sans0001010`, `@owsware`, `@Bud-Open`, **Mitto** (`drawn-pipelines.txt` hot-PSO residency design).
- **AMD RDNA Debugging, Live-Quads Breakthrough & Community Forks:** `@Dyll-Dot`, `@Skilletz-ttv`, `@Spo7ty`, `@iceboerg00` (`larp-amd`), `@Bov3rs` (`larp-amd`), `@Zelbrad` (`VIda-LARP`), `@StormicK` (`larp-amd-linux`), `@MrStuffnStuff` ([`MrStuffnStuff/larp-amd-linux`](https://github.com/MrStuffnStuff/larp-amd-linux)).
- **Linux / SteamOS / Proton:** `@cadae`, `@r32601366`.
- **Controls, Input, Ultrawide, UI & Localisation:** `@greedtv92`, `@IndianStalker`, `@Kassadd`, `@860776819`, `@Logard0`, `@Lynat1k`, `@Wraithstalker90`, `@H-Bole`, `@Magn-coder`, `@SheppardX`, `@Omnicrash`, `@compl3xity1337`.
- **Fluxer Community Moderators:** **Xinsys** (`Xinsys#6772`) and **NotPecunia** (`9soqko#7988`).

Licensed under **GPL-3.0-or-later**. See [LICENSE](LICENSE).

