# Performance reports

Frame rates of VIctory-NVIDIA-RT on players' PCs, sent by **Perf Logger** (P in the RT Launcher).
Rendered fps leave out the first minute of each run (shaders being made); *shown* adds frame generation.

**4** runs from **2** PCs. Updated by itself when a report comes in.

## RTX 4070 Ti SUPER · AMD Ryzen 7 7800X3D 8-Core Processor · 47 GB RAM (desktop)

| Date | Preset | Picture | Rendered fps | Slowest tenth | Shown fps | ms a frame | Where | |
|---|---|---|--:|--:|--:|--:|---|---|
| 2026-12-01 | Recommended | Series X, 1440p, DLSS Performance, 2x FG | **12.9** | 8.8 | 25.8 | 77.6 | Jason's Neighborhood plus light combat | [details](runs/2026-12-01_0411_desktop-rtx-4070-ti-super_recommended_0a9876.md) |
| 2026-12-01 | Recommended | Series X, 1440p, DLSS Performance, 2x FG | **21.6** | 17.1 | 43.2 | 46.3 | Prison intro sequence | [details](runs/2026-12-01_0359_desktop-rtx-4070-ti-super_recommended_7ef01a.md) |
| 2026-12-01 | Custom | Series S, DLSS Ultraperformance, 2x FG | **23.6** | 18.4 | 47.2 | 42.4 | Prison intro sequence | [details](runs/2026-12-01_0350_desktop-rtx-4070-ti-super_custom_0fcaa6.md) |

## RTX 5070 Laptop GPU · AMD Ryzen 7 7840HS · 62 GB RAM (laptop)

| Date | Preset | Picture | Rendered fps | Slowest tenth | Shown fps | ms a frame | Where | |
|---|---|---|--:|--:|--:|--:|---|---|
| 2026-11-27 | Recommended | Series X, 1440p, DLSS Performance, 2x FG | **17.3** | 11.6 | 34.6 | 57.7 | *test* | [details](runs/2026-11-27_1718_laptop-rtx-5070-laptop-gpu_recommended_1bc5b7.md) |

---

Raw reports are in [`reports/`](reports/); these pages are made from them by `tools/pages.py`.
Only numbers, hardware names and settings are sent: no log text, folder paths or user names.
