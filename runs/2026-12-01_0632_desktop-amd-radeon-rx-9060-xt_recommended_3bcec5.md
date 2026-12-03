# Recommended on AMD Radeon RX 9060 XT

2026-12-01 06:32 UTC · *Jason's House and around the Neighborhood*

[All runs](../README.md) · [raw report](../reports/2026-12-01_0632_desktop-amd-radeon-rx-9060-xt_recommended_3bcec5.json)

## Result

| | |
|---|---|
| **Rendered fps** | **11.7** median · 9.7 slowest tenth · 14.7 fastest tenth |
| Shown fps (with frame generation) | 11.7 |
| A frame takes | 85.7 ms, of it 58.5 ms preparing on the CPU (copies 27.6, textures 1) |
| Draws a frame | 10409 |
| Draws dropped a frame | 273.6 (pipelines still being made at the end: 0) |
| Measured | 578 s, after leaving out the first 60 s |

```mermaid
xychart-beta
    title "Rendered fps over the run"
    x-axis "minutes" 0 --> 10
    y-axis "fps" 0 --> 23
    line [16.9, 17.9, 15.4, 15.5, 15.2, 15.9, 15.2, 13.3, 14.3, 10.6, 11.8, 10.6, 9.7, 11.8, 10.7, 9.6, 9.9, 10.8, 10.5, 11.7, 11.1, 10.6, 10.3, 10.9, 11.6, 10.3, 11.7, 12.8, 9.5, 11.0, 11.8, 11.8, 11.4, 12.0, 11.9, 12.8, 13.4, 12.9, 12.6, 12.6, 12.7, 13.0, 12.8, 12.8, 11.9, 10.9, 11.1, 11.5, 11.9, 11.3, 9.6, 8.8, 11.1, 10.4, 5.9, 6.5]
```

## PC

| | |
|---|---|
| Graphics | AMD Radeon RX 9060 XT, driver 32.0.32029.2010 |
| Processor | AMD Ryzen 7 5800X 8-Core Processor, 8 cores / 16 threads |
| Memory | 32 GB |
| Kind | desktop |
| Windows build | 26200 |

## Settings

| | |
|---|---|
| Build | probably [nvidia-rt-45aef8c](https://github.com/HelmXGaming/Winning-HxG-Build/releases/tag/nvidia-rt-45aef8c) (the newest release before the run; this report does not say) |
| Preset | Recommended |
| Picture | Series X, 1440p, no DLSS |
| Frame cap | none |

<details><summary>All switches of the run (87)</summary>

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
| `VICTORY_DISCORD_STATE` | `Recommended preset HxG Build` |
| `VICTORY_EARLY_DEPTH` | `1` |
| `VICTORY_FILES_BUFFERED` | `1` |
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
| `VICTORY_MENU_DLSS` | `off` |
| `VICTORY_MENU_FG_TYPE` | `auto` |
| `VICTORY_MENU_FPS` | `1000` |
| `VICTORY_MENU_FRAMEGEN` | `0` |
| `VICTORY_MENU_RES` | `1440` |
| `VICTORY_MENU_S_RES` | `720` |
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
| `VICTORY_TEXTURE_STAGE_MS` | `16` |
| `VICTORY_THIN` | `1` |
| `VICTORY_TITLE_WRITE_RANGE` | `1` |
| `VICTORY_UNDER_PARTS` | `1` |
| `VICTORY_UPLOAD_AHEAD` | `1` |
| `VICTORY_WC_NO_BACK` | `1` |
| `VICTORY_WC_NO_BACK_MIN_KB` | `1024` |
| `VICTORY_WIDE_BACK` | `1` |

</details>
