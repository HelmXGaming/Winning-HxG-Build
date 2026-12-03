# Recommended on RTX 4070 Ti SUPER

2026-12-01 04:11 UTC · *Jason's Neighborhood plus light combat*

[All runs](../README.md) · [raw report](../reports/2026-12-01_0411_desktop-rtx-4070-ti-super_recommended_0a9876.json)

## Result

| | |
|---|---|
| **Rendered fps** | **12.9** median · 8.8 slowest tenth · 15.8 fastest tenth |
| Shown fps (with frame generation) | 25.8 |
| A frame takes | 77.6 ms, of it 44.3 ms preparing on the CPU (copies 19.4, textures 1.8) |
| Draws a frame | 7925 |
| Draws dropped a frame | 252.8 (pipelines still being made at the end: 0) |
| Measured | 246 s, after leaving out the first 60 s |

```mermaid
xychart-beta
    title "Rendered fps over the run"
    x-axis "minutes" 0 --> 4
    y-axis "fps" 0 --> 24
    line [15.8, 8.5, 12.1, 8.9, 14.5, 15.4, 13.3, 13.2, 14.8, 15.7, 15.5, 15.8, 13.5, 8.6, 16.4, 17.6, 12.9, 12.8, 14.2, 12.9, 8.6, 13.8, 13.4, 12.8, 14.9, 13.1, 5.5, 9.9, 11.9, 11.4, 11.2, 18.9, 20.5, 12.1, 12.6, 16.4, 7.8, 14.5, 13.0, 11.4, 12.5, 12.9, 8.8, 11.7, 12.3, 12.2, 12.2]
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
