# Recommended on RTX 5070 Laptop GPU

2026-11-27 17:18 UTC · *TEST laptop baseline, older build*

[All runs](../README.md) · [raw report](../reports/2026-11-27_1718_laptop-rtx-5070-laptop-gpu_recommended_1bc5b7.json)

## Result

| | |
|---|---|
| **Rendered fps** | **17.3** median · 11.6 slowest tenth · 53.8 fastest tenth |
| Shown fps (with frame generation) | 34.6 |
| A frame takes | 57.7 ms, of it 42.3 ms preparing on the CPU (copies 14.3, textures 0.4) |
| Draws a frame | 4764 |
| Draws dropped a frame | 266.1 (pipelines still being made at the end: 0) |
| Measured | 1335 s, after leaving out the first 60 s |

```mermaid
xychart-beta
    title "Rendered fps over the run (cut at 81)"
    x-axis "minutes" 0 --> 22
    y-axis "fps" 0 --> 81
    line [81.0, 81.0, 11.6, 13.5, 15.6, 17.1, 17.1, 17.5, 17.3, 17.5, 15.9, 17.6, 18.3, 18.1, 18.0, 15.9, 18.5, 19.3, 19.5, 18.9, 18.7, 17.6, 18.5, 17.8, 15.3, 16.6, 16.7, 16.9, 17.9, 17.8, 7.9, 14.6, 9.9, 17.0, 17.2, 13.5, 9.6, 12.7, 12.2, 52.0, 49.2, 52.3, 48.6, 52.7, 51.2, 53.0, 53.7, 53.5, 53.5, 51.9, 56.4, 57.2]
```

## PC

| | |
|---|---|
| Graphics | NVIDIA GeForce RTX 5070 Laptop GPU, 12 GB, driver 621.01 |
| Processor | AMD Ryzen 7 7840HS w Radeon 780M Graphics, 8 cores / 16 threads |
| Memory | 62 GB |
| Kind | laptop |
| Windows build | - |

## Settings

| | |
|---|---|
| Build | unknown (the report does not say, and no release came before it) |
| Preset | Recommended |
| Picture | Series X, 1440p, DLSS Performance, 2x FG |
| Frame cap | none |

<details><summary>All switches of the run (83)</summary>

| Switch | Value |
|---|---|
| `VICTORY_AMBIENT` | `0.8` |
| `VICTORY_AMBIENT_AIR` | `1.5` |
| `VICTORY_AMBIENT_SPECULAR` | `1` |
| `VICTORY_CARD_AWAKE` | `1` |
| `VICTORY_CARD_BUFFERS_MIN_KB` | `64` |
| `VICTORY_CARD_REHASH_RUNS` | `1` |
| `VICTORY_CARD_STEPS` | `2` |
| `VICTORY_DECLARE_ACROSS_LISTS` | `1` |
| `VICTORY_DISCORD` | `0` |
| `VICTORY_DLSS` | `1` |
| `VICTORY_DLSS_MODE` | `performance` |
| `VICTORY_EARLY_DEPTH` | `1` |
| `VICTORY_FILES_BUFFERED` | `1` |
| `VICTORY_FRAMEGEN` | `1` |
| `VICTORY_FRAMEGEN_X` | `2` |
| `VICTORY_FRAME_INTERVAL_US` | `1000` |
| `VICTORY_FULLSCREEN` | `1` |
| `VICTORY_HEAP_SYNC_AT_SUBMIT` | `1` |
| `VICTORY_HEAP_SYNC_FIRST` | `1` |
| `VICTORY_INDIRECT_BATCH` | `2` |
| `VICTORY_INDIRECT_WINDOW` | `1` |
| `VICTORY_JOIN_COPIES` | `1` |
| `VICTORY_JOIN_PARTS` | `8` |
| `VICTORY_LEAVE_OUT` | `02384a60fda6f2d0,731a39171b568298` |
| `VICTORY_LEVELS_ON_DEMAND` | `0` |
| `VICTORY_MAP_THREADS` | `1` |
| `VICTORY_MEMORY_ARENAS_AHEAD` | `1` |
| `VICTORY_MEMORY_ASK_RUNS` | `1` |
| `VICTORY_MEMORY_BUFFER_FAULTS` | `1` |
| `VICTORY_MEMORY_DIRTY` | `1` |
| `VICTORY_MEMORY_FAULT_PAGES` | `40000` |
| `VICTORY_MEMORY_FRESH` | `1` |
| `VICTORY_MEMORY_LAND_SENT` | `1` |
| `VICTORY_MEMORY_LEAN` | `1` |
| `VICTORY_MEMORY_QUIET` | `1` |
| `VICTORY_MENU_CONSOLE` | `series-x` |
| `VICTORY_MENU_DLSS` | `performance` |
| `VICTORY_MENU_FPS` | `1000` |
| `VICTORY_MENU_FRAMEGEN` | `2` |
| `VICTORY_MENU_RES` | `1440` |
| `VICTORY_NATIVE_1440P` | `1` |
| `VICTORY_PIPELINE_BOOK` | `1` |
| `VICTORY_PIPELINE_PIECES` | `1` |
| `VICTORY_PIPELINE_PIECES_ONLY` | `graphics` |
| `VICTORY_PIPELINE_PIECES_REFUSE_UNTRANSLATED` | `1` |
| `VICTORY_PIPELINE_SAMPLER_TABLE` | `1` |
| `VICTORY_PIPELINE_SLOW_WORKERS` | `8` |
| `VICTORY_PIPELINE_WAIT_BACKLOG` | `64` |
| `VICTORY_PIPELINE_WAIT_ONCE` | `1` |
| `VICTORY_POOL_SMALL` | `0` |
| `VICTORY_PRELUDE_UPLOADS` | `1` |
| `VICTORY_QUEUE_HOST_TEXTURES` | `0` |
| `VICTORY_REFLEX` | `boost` |
| `VICTORY_REFRESH_PROBE_TEXTURES` | `1` |
| `VICTORY_REFRESH_PROBE_US` | `300` |
| `VICTORY_REFRESH_SET` | `1` |
| `VICTORY_RELAY` | `2` |
| `VICTORY_RELAY_COPY` | `1` |
| `VICTORY_RIPE_BLOCKS` | `0` |
| `VICTORY_SEND_COPIED_FIND` | `1` |
| `VICTORY_SEND_THREAD` | `1` |
| `VICTORY_SHOW_AFTER` | `1` |
| `VICTORY_SHOW_NEW_LATER` | `1` |
| `VICTORY_SOFT_VIEWS` | `copies` |
| `VICTORY_SPANS_QUICK` | `1` |
| `VICTORY_STAGING_NO_ZERO` | `1` |
| `VICTORY_SYNC_FINE` | `1` |
| `VICTORY_SYNC_IN_PLACE` | `1` |
| `VICTORY_TABLED_REREAD` | `1` |
| `VICTORY_TEXTURE_CATCHUP` | `0` |
| `VICTORY_TEXTURE_LOOK_ONCE` | `1` |
| `VICTORY_TEXTURE_NO_WAIT` | `1` |
| `VICTORY_TEXTURE_POOL` | `1` |
| `VICTORY_TEXTURE_READ_AHEAD` | `1` |
| `VICTORY_TEXTURE_ROOM_PERCENT` | `80` |
| `VICTORY_TEXTURE_STAGE_MS` | `16` |
| `VICTORY_THIN` | `1` |
| `VICTORY_TITLE_WRITE_RANGE` | `1` |
| `VICTORY_UNDER_PARTS` | `1` |
| `VICTORY_UPLOAD_AHEAD` | `1` |
| `VICTORY_WC_NO_BACK` | `1` |
| `VICTORY_WC_NO_BACK_MIN_KB` | `1024` |
| `VICTORY_WIDE_BACK` | `1` |

</details>
