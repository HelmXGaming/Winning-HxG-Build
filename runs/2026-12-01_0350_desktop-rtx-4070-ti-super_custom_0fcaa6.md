# Custom on RTX 4070 Ti SUPER

2026-12-01 03:50 UTC · *Prison intro sequence*

[All runs](../README.md) · [raw report](../reports/2026-12-01_0350_desktop-rtx-4070-ti-super_custom_0fcaa6.json)

## Result

| | |
|---|---|
| **Rendered fps** | **23.6** median · 18.4 slowest tenth · 30.5 fastest tenth |
| Shown fps (with frame generation) | 47.2 |
| A frame takes | 42.4 ms, of it 28.5 ms preparing on the CPU (copies 11.8, textures 0.6) |
| Draws a frame | 4649 |
| Draws dropped a frame | 697.7 (pipelines still being made at the end: 0) |
| Measured | 260 s, after leaving out the first 60 s |

```mermaid
xychart-beta
    title "Rendered fps over the run (cut at 46)"
    x-axis "minutes" 0 --> 4
    y-axis "fps" 0 --> 46
    line [46.0, 46.0, 46.0, 46.0, 46.0, 8.4, 25.6, 11.9, 28.2, 30.5, 26.3, 27.6, 21.5, 24.0, 25.6, 21.7, 23.7, 22.4, 16.1, 26.5, 25.1, 23.2, 18.0, 17.6, 20.4, 25.5, 24.8, 23.0, 22.5, 22.3, 23.9, 23.6, 22.2, 22.3, 21.4, 21.6, 22.4, 22.8, 23.6, 24.7, 22.4, 18.4, 22.0, 20.8, 24.3, 24.3, 23.6, 23.6, 25.1, 25.9, 25.2]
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
| Preset | Custom |
| Picture | Series S, DLSS Ultraperformance, 2x FG |
| Frame cap | 60 |

<details><summary>All switches of the run (93)</summary>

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
| `VICTORY_DISCORD_STATE` | `Custom preset, 2x frame gen` |
| `VICTORY_DLSS` | `1` |
| `VICTORY_DLSS_MODE` | `ultraperformance` |
| `VICTORY_DLSS_RR` | `1` |
| `VICTORY_EARLY_DEPTH` | `1` |
| `VICTORY_FILES_BUFFERED` | `1` |
| `VICTORY_FRAMEGEN` | `1` |
| `VICTORY_FRAMEGEN_ROOM_RESERVE` | `1` |
| `VICTORY_FRAMEGEN_X` | `2` |
| `VICTORY_FRAME_INTERVAL_US` | `16667` |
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
| `VICTORY_MENU_CONSOLE` | `series-s` |
| `VICTORY_MENU_DLSS` | `ultraperformance` |
| `VICTORY_MENU_FG_TYPE` | `dlss` |
| `VICTORY_MENU_FPS` | `60` |
| `VICTORY_MENU_FRAMEGEN` | `2` |
| `VICTORY_MENU_RES` | `1440` |
| `VICTORY_MENU_S_RES` | `360` |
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
