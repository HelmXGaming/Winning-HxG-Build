> This is the README of Kemerd's Broadside-RT / VIctory-NVIDIA-RT (https://github.com/Kemerd/VIctory-NVIDIA-RT) as this build carries it, kept for its details. The
> current README of this build is [../README.md](../README.md).

# Broadside-RT

> **A developer tool.** Broadside-RT is for developers who want to run and test Xbox Series builds they built or
> dumped themselves, on their own PC. **No game files are included**: no game code, assets, keys or dumps, and none
> are provided or linked. It is not affiliated with or endorsed by Microsoft, NVIDIA or any publisher.
>
> **No titles, anywhere.** No file, commit message, issue or pull request in this project may name a copyrighted
> title, its publisher, its characters or its places. Contributions that do are not accepted. See
> [AGENTS.md](../AGENTS.md) and [docs/asset-policy.md](../docs/asset-policy.md).

The best performing NVIDIA native Xbox Series builds with ray-tracing, ray-reconstruction, 32:9 ultrawide, Nvidia
Reflex, HDR10, DLSS, frame generation up to 6x, a one-click launcher, and real crash reports.

Based on VIctory-NVIDIA (https://github.com/trustno1-coder/VIctory-NVIDIA), GPL-3.0.

![PLAY.cmd, the launcher: resolution, window, console, DLSS, frame generation, Reflex, HDR10, frame cap, wide interface and speed on one screen](https://github.com/Kemerd/Broadside-RT/releases/download/rt-test-7/launcher.png)

**Download:** [latest test build](https://github.com/Kemerd/Broadside-RT/releases) (`victory.exe`, `victory-win10.exe`, `PLAY.cmd`, `LaunchAMD.bat` and `PRECOMPILE.cmd`).
Put them next to your own `random_xbox_game.exe` and double-click `PLAY.cmd`, or `LaunchAMD.bat` on an AMD or Intel card.

## Ray tracing on the RTX cores. The real kind.

The game was written for a console, and it never calls a ray tracing API. It walks its own acceleration structures in
compute shaders, one loop per ray, built around the console GPU's box and triangle test instruction. Port that the
obvious way and you get software ray tracing: the same loops, translated, the test done in shader maths, and your RT
cores sitting idle. That is the **emulated** mode here, and it works.

The **native** modes put the RT cores to work:

- **Real DXR structures.** The game's own builder calls are caught, its compressed meshes decoded, and bottom and top
  level acceleration structures are built on the card from them, rebuilt as the game rebuilds its own.
- **Real hardware traversal.** The game's per-ray trace programs are rewritten when they are translated, so each of
  those rays is an inline `RayQuery` trace: the RTX cores walk the structure, and no shader loop walks its boxes.
  The game's wave walks are the exception, below.
- **Two ways to decide a hit.** Launcher speed choice **7** (native): the card hands over each triangle the ray
  crosses and the game's own test decides it, so the picture follows the game's rules. Choice **2** (native with the
  card's triangle): the card decides that too. In a counted run its answer differed from the game's own test on
  about 6.5% of the triangles handed over, so its picture can differ, and as shipped it drives fewer walks than 7.
  Use 7 unless you are comparing.
- **How much is native today.** In a counted run of choice 7's walk, about 93% of the game's per-ray walks were
  driven by the RTX cores.
  The rest fall back to the game's own loop. Its wave walks (the shadow traces among them) keep their own loop too,
  with the card ending the misses early and cutting the distance of the rest.

What it is not yet: much faster. Tracing costs the card about what the emulated walk costs (24 to 27 fps native
against 22 emulated in our runs). This release gets the rays onto the hardware. Making that pay is the next work.
Details: [docs/fork-ray-tracing.md](../docs/fork-ray-tracing.md).

## Frame rates (test 14)

RTX 5090 and i9-14900K, 2560x1440, DLSS Quality with Ray Reconstruction, standing in the open world. Each row is the
**best run** we measured for that mode, not an average of runs.

| | median | best | median with frame generation 6x | best with frame generation 6x |
|---|---|---|---|---|
| Ray tracing off, as shipped | 29.3 fps | 31.2 fps | about 176 | about 187 |
| Ray tracing off, two pacing lines | **35.5 fps** | **37.4 fps** | **219, measured** | **228, measured** |
| Native ray tracing on the RTX cores (choice 7), two pacing lines | **27.4 fps** | **29.3 fps** | about 164 | about 176 |

- Median and best are rendered frames: the median frame of the run, and its fastest 5 seconds.
- "Measured" is what frame generation 6x showed in that run: 219 frames a second on average, 228 at most. "About" is
  the rendered rate times 6, not a measurement.
- The two pacing lines are `VICTORY_REFLEX_ORIGIN_SLEEP=0` and `VICTORY_IMAGE=1` in
  `%LOCALAPPDATA%\victory\victory-settings.txt`. They are off as shipped: they can add up to a frame of latency, and
  they have not had long runs yet.
- Native ray tracing without the two lines measured 18.6 fps on an earlier build. Other native runs with them came in
  at 24.0 fps.
- For scale: upstream's official settings measured 11.8 fps median and 18.3 best on this PC, on another day and
  without frame generation.

## Precompile: every shader in about half a minute

`PRECOMPILE.cmd` translates every shader of the game and builds its pipelines before you play. One run of the current
build, measured, start to finish in **1 minute 13 seconds**:

| `PRECOMPILE.cmd` choice 1 on an i9-14900K and an RTX 5090 | how many | time | a second | a minute |
|---|---|---|---|---|
| shaders translated, every one from scratch | **28,121** | **34 s** | about 817 | about **49,000** |
| pipelines made | **9,384** | **25 s** | about 375 | about **22,500** |
| pipelines stored in the library | 8,636 | 13 s | about 664 | about 39,900 |

- The shader time runs from the first translation written to the cache to the last (890 MB of them); finding the
  shaders in the game's files and the start come on top, and are inside the 1 minute 13 seconds.
- The pipelines are the ones earlier runs drew with. How fast they go depends on what your graphics driver has already
  compiled: the first time a driver meets these shaders it takes longer.
- Why it is quick: every core translates from one shared list, and translations are cached by the translator's own
  source, not by `victory.exe`. A new build that leaves the translator alone keeps every translation and asks for no
  precompile at all.

## Bug ##
1. If faces invisible restart game once
2. If low FPS turn down DLSS, or turn off RT
3. If crash post .dmp and .log
4. If the crash says `DXGI_ERROR_...` (device removed, device hung, driver reset), the card stopped answering.
   This layer pushes the GPU harder and longer than most games do, so:
   - **Take off any GPU overclock or undervolt first** (MSI Afterburner, the NVIDIA app's auto-tune). Settings that
     are stable in other games often aren't here. Test at stock clocks.
   - **Give Windows more time before it resets the GPU (TDR).** Long shader and BVH work can pass Windows' 2-second
     limit. In `regedit`, open `HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\GraphicsDrivers`, add a
     `DWORD (32-bit)` named `TdrDelay` with the value `10` (decimal), and reboot. Delete it to go back.
   - Still crashing at stock clocks with `TdrDelay`? Post the `.dmp` and `.log` as an issue.

## The launcher, `PLAY.cmd`

Enter starts with the recommended settings, or with your last ones. **C** walks through ten choices:

1. **Resolution:** 2560x1440, 1920x1080 upscaled to 1440, 3840x2160, **5120x1440 (32:9)**, **3440x1440 (21:9)**, or any width from 2560 to 7680 at 1440 high. (The game's output can only be patched at 1440 high so far: 16:10 and 2560x1080 are not possible yet.)
2. **Window:** fullscreen with no border (default) or in a window.
3. **Console profile:** Series X, the default and the one to use. Series S (1280x720 inside, much softer) is only for weaker cards.
4. **DLSS:** Quality, Balanced, Performance, DLAA or off. With DLSS on, also **DLSS Ray Reconstruction** on or off (on by default with DLSS; off with the answer, with RAY RECONSTRUCTION in F1, or with `VICTORY_DLSS_RR=0`; NVIDIA's two files for it, 46 MB, are downloaded at the first start, and where they do not arrive Super Resolution draws). Reflections and shadows still need a person's eyes for ghosting and smearing.
5. **Frame generation:** ready to switch on in F1, **2x to 6x** from the start (3x and up need an RTX 50), or not loaded.
6. **NVIDIA Reflex:** on + boost (default), on, or off (frame generation turns it on anyway).
7. **HDR10** on or off (turn Windows HDR on first), and when on its **paper white**: how bright the menus, text and
   any SDR picture sit, 203 nits unless you pick 80 to 1000. On a display without Windows HDR the game stays SDR and
   says so at the top of the picture.
8. **Frame cap:** none, 30, 60, 120, 144 or any.
9. **Interface on ultrawide screens:** kept 16:9 in the middle, or stretched.
10. **Speed:** fast (recommended), plain (only the sampler tables, none of the fast switches), or fast with the title's own ray tracing: emulated (experimental, 14-17 fps at 2560x1440 on an RTX 5090 with its card stamps on; the switch alone is still to be measured), guided or bound only on the RTX cores (experimental), or native on the RTX cores (the RTX cores trace every ray and the game decides each triangle) or native with the card's triangle (the RTX cores trace every ray and the card decides each triangle).

The choices are remembered; `PLAY.cmd last` starts with no questions. What the F1 menu saved for these (picture,
console, DLSS, Ray Reconstruction, frame generation, frame cap, window, Reflex, HDR, HDR paper white, interface,
native ray tracing) is taken over by the launcher at its next start and shown on its first screen; changing them
there (C) replaces them. Every other F1 choice is kept as F1 saved it.

### AMD and Intel cards, `LaunchAMD.bat`

`LaunchAMD.bat` is `PLAY.cmd` for a card without NVIDIA's features. It never asks for or downloads an NVIDIA file:
DLSS, Ray Reconstruction, DLSS frame generation and Reflex are always off, and the game's own upscaling runs. It asks
eight things: resolution (the same sizes, ultrawide and any width from 2560 to 7680), window, console profile, frame
generation, HDR10 and its paper white, frame cap, the interface on ultrawide screens, and speed (fast, plain, or fast
with the game's own ray tracing, emulated; the RTX cores' modes are NVIDIA only and not offered).

- **Frame generation** is off, or **AMD FSR 4, 2x** (experimental, Series X only, `--fg-type fsr4`). FSR 3 frame
  generation needs DLSS's upscaling, so it is not offered. FSR 4 needs AMD's loader, frame generation and upscaler DLLs
  in one folder (`VICTORY_FIDELITYFX_DIR`, `%LOCALAPPDATA%\victory\amd-fidelityfx`, `fidelityfx` beside `victory.exe`,
  or `amd-sdk\FidelityFX\bin` there): `victory.exe get-fsr` fetches the first two into
  `%LOCALAPPDATA%\victory\amd-fidelityfx`, and the upscaler's `amd_fidelityfx_upscaler_dx12.dll` is AMD's and goes into
  that same folder from AMD's own SDK (in a repository checkout, `Get-AMD-FSR.cmd` is the script route). With a file missing the start says which and runs without frame generation.
- `LaunchAMD.bat last` starts with the last choices, no questions. They are kept in `launcher-amd-last.cmd` under
  `%LOCALAPPDATA%\victory`, apart from `PLAY.cmd`'s `launcher-last.cmd`.
- What the F1 menu saved for the rows it asks (picture, console, frame cap, window, HDR, HDR paper white, interface,
  native ray tracing) is taken over as in `PLAY.cmd`. F1's DLSS, Ray Reconstruction, frame generation, frame generation
  type, Reflex and RTX-core rows are taken out of F1's file at each start of this launcher, so a row saved on another
  card cannot turn DLSS back on. The frame generation unlocker rows stay in F1's file for `PLAY.cmd`; this launcher
  starts with them off.
- Not here: the precompile (`PRECOMPILE.cmd` runs `PLAY.cmd`'s choices).

F1 has three HDR rows, each applied at the next start: **HDR10 OUTPUT** (on or off), **HDR PAPER WHITE (NITS)**, and
**HDR PICTURE** (the game renders HDR itself, or its SDR picture is placed at paper white). While one is picked, the
lines under the list say what the output is now and why. HDR10+ is HDR10 with per-scene metadata the game does not
make, so HDR10 is what is sent. How HDR works here, its switches and log lines: [docs/hdr.md](../docs/hdr.md).

### Shaders ahead of the first launch, `PRECOMPILE.cmd`

`PRECOMPILE.cmd` translates the game's shaders and makes its pipelines before you play, with your `PLAY.cmd`
choices, so the first launch stutters far less and leaves far less undrawn. The game is not started. It takes every
core at normal priority (the line `VICTORY_PRECOMPILE_IDLE=1` in `victory-settings.txt` gives idle priority, which keeps
the PC usable but lets anything else that is busy starve it), shows done / total, percent, shaders a second, elapsed and an ETA, and
ends with what it translated, what was already cached, what could not be translated and how long it took. Choice 1
makes the pipelines your earlier runs drew with; choice 2 (or `PRECOMPILE.cmd all`) makes every pipeline the game
ever created on this PC, which takes much longer.

- `PLAY.cmd` offers it once when the shader translator or one of its settings changes (a new `victory.exe` that
  leaves the translator alone asks for nothing), and **P** on its first screen runs it right before the start.
- Before the game has run once on this PC it knows the shaders in the game's files and the compute pipelines they
  make. The shaders this layer builds from pieces and the graphics pipelines are only known once the game has run:
  play once, then run `PRECOMPILE.cmd` again and those are covered too.
- After a new version or a new graphics driver it brings back everything your earlier runs used. A new version
  comes with the offer; after a driver update, run it by hand.
- Stop it any time (Ctrl+C or close the window): what is done is kept, and the next run goes on from there.
- Do not start the game while it runs: both write the same cache. Started while the game runs, it stops at once.

## What this fork adds

- **Pipelines from pieces.** The title builds many pipelines from loose pieces (console code, metadata and
  register packets) instead of finished containers. They are now assembled and translated, so those draws happen.
  A stage that does not translate refuses its pipeline when it is created and the title falls back, so it is never
  worse than before. Graphics only for now; compute from pieces is being fixed.
- **The submitting thread in parallel:** one refresh step per list instead of about 52,000 single steps a frame,
  title writes that clear only the refreshes they overlap, merges that read only the 4 KiB parts written, and
  `ExecuteCommandLists` on a thread of its own.
- **Faster loading:** pipelines with static samplers are stored as a sampler table and kept in the pipeline
  library, instead of about 1,100 being made again by the driver every run (1.4 s each).
- **32:9 and HDR10.** The display mode is patched wider, so the camera, culling and motion vectors are made for
  the wide picture; the interface stays 16:9 in the middle. The upload memory that crashed 32:9 runs is fixed.
- **NVIDIA Reflex.** Low latency mode is on by itself whenever frame generation is on, which takes back much of the delay generated frames add. The launcher turns it on with boost by default.
- **Ray tracing (emulated, guided and bound only: experimental).** The title's own builder calls are interposed (`VICTORY_RT_NATIVE=1`) and its
  structures are built and traced in place on the card. It reaches the world and keeps going at 14-17 fps at
  2560x1440 on an RTX 5090 (59.4-70.9 ms a frame against 39.0 without it, measured with the card stamps of
  `VICTORY_BVH_STATS=1` on, against an off run that drew fewer draws; the switch alone is still to be measured);
  fifteen-minute, 21:9 and 32:9 runs are still to come. Of its ray-tracing work the card spends 18 ms a frame on the title's traces, 2.5 on the builds.
  `VICTORY_RT_HW=1` (F1: RAY TRACING HARDWARE (RTX), ON) puts the RTX cores in front of the title's walks: DXR
  structures built from the title's own builder calls and an inline trace per ray. A walk whose trace misses ends on
  the card at once (the shadow programs and the other hit-or-miss traces end there); a lane walk whose trace hits is
  guided to the title's own leaf, through a table of the title's leaves the card fills after each of its builds, and
  the title's own triangle test answers. Wave walks that hit, and every walk the guide cannot take, run bounded: the
  title's own walk starting just short of the card's nearest hit. `VICTORY_RT_HW=bound` (BOUND ONLY) is that bound
  alone, as ON first shipped, kept to measure ON against; `check` and `check-guided` (CHECK, CHECK GUIDED) count the
  bound's and the guided walk's answers against the title's whole walk. Built, not yet measured in the game. The
  launcher's ray tracing choice (speed screen) starts emulated (4); 5 is the RTX cores (ON, guided) and 6 is BOUND ONLY, both
  opt-in. The title's compressed meshes are now decoded for the RTX cores, so the world's scenes are built whole on
  them, but ON is still slower than emulated in the world (13.8 against 17.7 fps over six minutes on an RTX 5090):
  the title's own walk still runs after the card's hit.
  Next: compacted sizes known on the CPU at the call (the race behind the lost accesses), from a builder of our own;
  then DLSS Ray Reconstruction. Shadow rays on RayQuery would save at most about 1.6 ms a frame.
  The native modes (launcher choices 7 and 2) trace every ray on the RTX cores: in native the title still decides
  each triangle, in native with the card's triangle the card decides. Measured, their card time is the same as the
  emulated walk's.
  Details: `docs/fork-ray-tracing.md`.

## How the frame pipeline was rebuilt

The title was written for a console where the CPU and the GPU share one memory. A PC with an RTX card has two, with
a bus between them. Almost every slow frame came down to that, so the path from the title's draw calls to the picture
on your screen was rebuilt stage by stage. Each stage is behind its own `VICTORY_*` switch, so it can be compared
against the old path, and `PLAY.cmd` turns on the set that measured fastest.

1. **Recording: the title's command lists are written down, not run.** On the console the title records straight
   into GPU memory. Here each list call is noted in a compact list of words (`VICTORY_THIN=1`), and threads of ours
   turn those words into D3D12 calls, in parallel with the title's own threads. The title's recording threads never
   wait for D3D12.
2. **Shaders: console GPU code becomes DXIL.** Every program the title has (vertex, pixel, compute, mesh) is decoded
   from the console's own machine code and translated to DXIL for the RTX card. Wave64 code runs on NVIDIA's 32-lane
   waves. The translated programs are cached on disk, and the host pipelines go into the driver's pipeline library,
   so a second start loads fast.
3. **Pipelines from pieces.** Many of the title's pipelines are not finished containers but loose pieces: a stage's
   code, its metadata and raw register packets. Those are now assembled, the registers read (blend, depth, cull,
   export formats), and the result translated into one host pipeline. A piece that does not translate refuses its
   pipeline when it is made, so the title takes its own fallback instead of drawing garbage.
4. **Memory: where the bytes are, and who moves them.** A title buffer can exist in four places: its own memory, our
   copy in PC memory, an upload heap, and the card. The rebuilt path moves each byte at most once:
   - the title's writes are watched page by page, and only the 4 KiB pages it touched are copied;
   - a buffer the card wrote and the card reads stays on the card (`VICTORY_CARD_STEPS`, the relay), without a trip
     back through the CPU;
   - shaders that read memory by address (the console's 40-bit pointers) find it through a directory of title
     memory on the card, kept in step frame by frame;
   - textures go up in order of use, with room held back for DLSS and frame generation.
5. **Submitting: one thread used to do everything; now it prepares, and others send.** The submitting thread was the
   limit at 32:9. It now takes one refresh step per list instead of about 52,000 single steps a frame, merges only
   the parts that changed, and hands `ExecuteCommandLists` and the fence signals to a thread of their own
   (`VICTORY_SEND_THREAD=1`). It moves straight on to the next submission.
6. **Presenting.** The frame, the interface plane and HDR10 are composed into the swap chain's buffer on the card.
   NVIDIA Streamline adds DLSS Super Resolution, Frame Generation (2x-6x) and Reflex there, before the present.
   Since test 8 the present also waits for the send thread, so the frame's last copy always reaches the card first.

The numbers behind each choice are in [docs/findings.md](../docs/findings.md). How the parts fit together is in
[docs/architecture.md](../docs/architecture.md).

## Building it

**Which branch:** `main` is the last build that was run in the game and released; build from it if you
want something that works. `dev` takes every change as it lands and can be broken on any given hour:
`git checkout dev` only if you want the newest work and will report what breaks.

```powershell
git clone https://github.com/Kemerd/Broadside-RT
cd Broadside-RT
.\Get-NVIDIA-DLSS.cmd
powershell -ExecutionPolicy Bypass -File scripts\play-nvidia.ps1 -Exe 'D:\Games\MyDump\game_scarlett_master.exe' -Fast
```
