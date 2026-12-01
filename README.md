# VIctory-HxG

The **HxG Build** of [Kemerd's VIctory-NVIDIA-RT](https://github.com/Kemerd/VIctory-NVIDIA-RT): an Xbox Series
emulator build for NVIDIA RTX cards, with a one-window launcher, keyboard and mouse like GTA V on PC, and
performance reports. It also runs on AMD cards.

No game files are included: you need your own dump of the title's Xbox Series build v1.0.2.1.

**[Download the newest release](https://github.com/HelmXGaming/VIctory-HxG/releases)**

## Quick start

1. Download the newest release's zip (not the `source` one) and unzip it anywhere.
2. Double-click **`RT Launcher.exe`**.
3. **Game folder:** pick the folder with your dump (a folder one or two levels above it is fine too).
4. **Preset:** Recommended suits most RTX cards; the launcher fits the list to your card.
5. Press **Play**. For less stutter, press **Precompile, then play** once after each new release.

Everything the launcher and the game keep (settings, saves, logs, shader caches) is in
`%LOCALAPPDATA%\victory-nvidia-rt`.

### In the zip

| | |
|---|---|
| `RT Launcher.exe` | The launcher. |
| `README.txt` | What is new in this release. |
| `app\` | The game (`victory.exe`), the launcher's script, and the Perf Logger. |
| `LICENSE.txt` | GPL-3.0. |

## The launcher

- **Preset** dropdown with seven presets. Each setting also has its own dropdown: console (Series X or S), resolution,
  DLSS mode, frame generation (off, 2x, 3x, 4x), frame cap, Reflex, window, speed and controls. Changing one makes
  the preset Custom.
- **Fitted to your PC:** it shows your card, processor and RAM, and offers frame generation up to 4x on RTX 50, 2x on
  RTX 40, none on RTX 20 and 30. It warns when memory is low.
- **Export save / Import save:** a save zip you can keep or move to another PC. An import is put in place at the next
  start, and the save it replaces is zipped first.
- **Stop game:** while the game runs, a small window can end it at once.
- **Performance report:** a toggle. After each run the launcher offers that run's report (Upload or Don't upload).
- **Theme:** System, Light or Dark.

## Controls

The launcher's **Controls** setting picks **Keyboard & mouse**, **Controller**, or **Auto** (keyboard and mouse unless a
controller is plugged in when the game starts).

**Keyboard and mouse** follow GTA V on PC:

| On foot | | In a vehicle | |
|---|---|---|---|
| Move | `W` `A` `S` `D` | Gas / brake | `W` / `S` |
| Camera | mouse | Steer | `A` / `D` |
| Aim / shoot | right / left click | Handbrake | `Space` |
| Sprint | `Shift` | Horn | `E` |
| Jump | `Space` | Get out | `F` |
| Get in a vehicle | `F` | Look behind | `C` or middle click |
| Reload | `R` | | |
| Cover | `Q` | | |
| Weapon wheel | `Tab` (pick with the mouse) | | |
| Crouch | `Ctrl` | | |
| Look behind | `C` or middle click | | |
| Camera view | `V` | | |
| Action | `E` | | |
| Pause | `Esc` or `P` | | |
| Phone / D-pad | arrow keys | | |

Every key can be changed in the game's **F1** menu (the KEY rows). **Controllers:** Xbox pads, PlayStation 4 and 5
pads, and most USB pads.

### Keys in the game

| Key | |
|---|---|
| `F1` | Settings menu: DLSS, frame generation, frame cap, key bindings and more. |
| `F3` | Stats panel: frame rate, frame generation, GPU and memory. |
| `F11` or `Alt`+`Enter` | Borderless fullscreen and back. |
| `F9` | Frees or captures the mouse cursor. |
| `[` / `]` | Mouse sensitivity down / up. |

## Frame rates

Frames a second in the prison area at the start of the game. Rendered is what the game draws; shown includes frame
generation.

| PC | Settings | Rendered | Shown |
|---|---|---|---|
| RTX 4070 Ti SUPER, Ryzen 7 7800X3D | Series S, DLSS Ultra Performance, 2x frame generation | ~24 | ~47 |
| RTX 4070 Ti SUPER, Ryzen 7 7800X3D | **Recommended:** Series X 1440p, DLSS Performance, 2x frame generation | ~22 | ~43 |
| RTX 5070 Laptop, Ryzen 7 7840HS | Series S, DLSS Performance, 2x frame generation | ~19 | ~38 |
| RTX 5070 Laptop, Ryzen 7 7840HS | **Recommended:** Series X 1440p, DLSS Performance, 2x frame generation | ~18 | ~36 |
| RTX 5070 Laptop, Ryzen 7 7840HS | Series X 1440p, DLSS Quality, no frame generation | ~15 | ~15 |

The processor is the limit (the card is often only about half busy), so a lower resolution adds little; frame
generation is what doubles what you see. More runs, from more PCs, are on the
[performance reports page](https://github.com/HelmXGaming/VIctory-HxG/tree/perf-reports).

**Known issues:** some clothing glitches in the opening cutscene, and the first minutes of a new preset stutter while
its shaders are made (Precompile, then play avoids most of it).

## Performance reports

With the launcher's **Performance report** toggle on, each run's report is offered when the game closes. It holds only
numbers, hardware names and settings: no paths, names or accounts. Uploads go through the project's relay (no GitHub
account needed) to the [`perf-reports`](https://github.com/HelmXGaming/VIctory-HxG/tree/perf-reports) branch, where
each report also names the build it was made with. `app\Perf Logger.cmd` makes a report from any earlier run's log.

## If something goes wrong

- **The game won't close:** use **Stop game** in the launcher's small window.
- **A crash:** the logs are in `%LOCALAPPDATA%\victory-nvidia-rt\logs` (paste that into File Explorer's address bar).
  Please include the newest one with any report.
- More help: [docs/troubleshooting.md](docs/troubleshooting.md).

## What this build adds to Kemerd's

- The RT Launcher (window, presets, save import and export, Stop game, themes) and its exe, `tools/rt-launcher`.
- Keyboard and mouse like GTA V on PC, and the Controls setting.
- Perf Logger and the report relay (`perf-relay/`), with the report pages on `perf-reports`.
- The menu redesign and shader fixes from trustno1-coder's VIctory-NVIDIA, and fixes from foxhound.
- F11 / Alt+Enter borderless fullscreen with the picture kept 16:9, a sharp window on scaled displays, and a Discord
  status.

From Kemerd's build: ray tracing on the RTX cores, DLSS and frame generation, Reflex and HDR10. Its README is kept in
[docs/README-kemerd.md](docs/README-kemerd.md), and trustno1-coder's (the many `VICTORY_` settings, pads, building
details) in [docs/README-trustno1.md](docs/README-trustno1.md).

## Building it

You need Rust (stable) and Visual Studio's C++ build tools.

```powershell
git clone https://github.com/HelmXGaming/VIctory-HxG
cd VIctory-HxG
cargo build --release -p victory
```

The game is `target\release\victory.exe`. The launcher's exe is made with `tools\rt-launcher\build.ps1`.

## Credits

Built on the work of [Kemerd](https://github.com/Kemerd/VIctory-NVIDIA-RT),
[trustno1-coder](https://github.com/trustno1-coder/VIctory-NVIDIA), [foxhound](https://github.com/readmet3xt-lab/foxhound),
[fxceless](https://github.com/fxceless/victory-fork), [Marvisak](https://github.com/Marvisak/VIctory) and everyone whose
pull requests they carry. Each one's full credits are in their README under `docs/`.

## License

GPL-3.0-or-later, as the projects it comes from. See [LICENSE](LICENSE).
