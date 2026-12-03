# Recommended on RTX 4070 Ti SUPER

2026-12-01 03:59 UTC · *Prison intro sequence*

[All runs](../README.md) · [raw report](../reports/2026-12-01_0359_desktop-rtx-4070-ti-super_recommended_7ef01a.json)

## Result

| | |
|---|---|
| **Rendered fps** | **21.6** median · 17.1 slowest tenth · 25.7 fastest tenth |
| Shown fps (with frame generation) | 43.2 |
| A frame takes | 46.3 ms, of it 31.2 ms preparing on the CPU (copies 11.6, textures 0.7) |
| Draws a frame | 5108 |
| Draws dropped a frame | 405.1 (pipelines still being made at the end: 0) |
| Measured | 284 s, after leaving out the first 60 s |

```mermaid
xychart-beta
    title "Rendered fps over the run (cut at 39)"
    x-axis "minutes" 0 --> 5
    y-axis "fps" 0 --> 39
    line [39.0, 24.4, 18.2, 18.9, 25.7, 23.7, 24.4, 14.6, 19.7, 23.3, 17.0, 25.6, 24.7, 17.1, 22.0, 21.9, 20.7, 21.1, 21.2, 21.5, 22.1, 21.6, 20.5, 14.7, 22.6, 20.6, 22.0, 20.8, 1.5, 17.4, 19.6, 20.4, 20.0, 20.6, 23.1, 21.9, 21.6, 21.7, 19.1, 19.4, 19.0, 27.3, 17.4, 17.1, 22.7, 23.7, 19.7, 22.4, 25.7, 24.5, 24.1, 25.2, 25.8, 25.9, 24.4, 4.9]
```

## PC

| | |
|---|---|
| Graphics | NVIDIA GeForce RTX 4070 Ti SUPER, 16 GB, driver 621.14 |
| Processor | AMD Ryzen 7 7800X3D 8-Core Processor, 8 cores / 16 threads |
| Memory | 47 GB |
| Kind | desktop |
| Windows build | 26200 |

## Settings

| | |
|---|---|
| Build | probably [nvidia-rt-71750a0](https://github.com/HelmXGaming/Winning-HxG-Build/releases/tag/nvidia-rt-71750a0) (the newest release before the run; this report does not say) |
| Preset | Recommended |
| Picture | Series X, 1440p, DLSS Performance, 2x FG |
| Frame cap | none |

<details><summary>All switches of the run (94)</summary>

| Switch | Value |
|---|---|
| `VICTORY_ALLOCATOR_TRIM` | `1` |
| `VICTORY_AMBIENT` | `0.8` |
| `VICTORY_AMBIENT_AIR` | `1.5` |
| `VICTORY_AMBIENT_SPECULAR` | `1` |
| `VICTORY_BUDGET_PACK` | `1` |
| `VICTORY_CARD_AWAKE` | `1` |
| `VICTORY_CARD_BUFFERS_MIN_KB` | `64` |
| `VICTORY_CARD_REHASH_RUNS` | `1` |
| `VICTORY_CARD_STEPS` | `2` |
| `VICTORY_DECLARE_ACROSS_LISTS` | `1` |
| `VICTORY_DISCORD` | `1` |
| `VICTORY_DISCORD_STATE` | `Recommended preset, 2x frame gen` |
| `VICTORY_DLSS` | `1` |
| `VICTORY_DLSS_MODE` | `performance` |
| `VICTORY_DLSS_RR` | `1` |
| `VICTORY_EARLY_DEPTH` | `1` |
| `VICTORY_FILES_BUFFERED` | `1` |
| `VICTORY_FRAMEGEN` | `1` |
| `VICTORY_FRAMEGEN_ROOM_RESERVE` | `1` |
| `VICTORY_FRAMEGEN_X` | `2` |
| `VICTORY_FRAME_INTERVAL_US` | `1000` |
| `VICTORY_FULLSCREEN` | `1` |
| `VICTORY_HEAP_SYNC_AT_SUBMIT` | `1` |
| `VICTORY_HEAP_SYNC_FIRST` | `1` |
| `VICTORY_HELPER_PRIORITY` | `1` |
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
| `VICTORY_MENU_FG_TYPE` | `dlss` |
| `VICTORY_MENU_FPS` | `1000` |
| `VICTORY_MENU_FRAMEGEN` | `2` |
| `VICTORY_MENU_RES` | `1440` |
| `VICTORY_MENU_S_RES` | `360` |
| `VICTORY_NATIVE_1440P` | `1` |
| `VICTORY_PASSES_HOT` | `1` |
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
| `VICTORY_SLOT_EVICT` | `1` |
| `VICTORY_SOFT_VIEWS` | `copies` |
| `VICTORY_SPANS_QUICK` | `1` |
| `VICTORY_STAGING_NO_ZERO` | `1` |
| `VICTORY_SYNC_FINE` | `1` |
| `VICTORY_SYNC_IN_PLACE` | `1` |
| `VICTORY_TABLED_REREAD` | `1` |
| `VICTORY_TEXSPK_PASS_MS` | `8` |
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
