# Performance reports

One file per run in `reports/`, uploaded by `Perf Logger` (in the release zip, beside the RT Launcher)
when the game closes. Each is `<date>_<machine>_<preset>.json`: the PC's graphics card, processor and
memory, Windows' build, the run's settings, and what was measured after the first minute (rendered
frames a second: median, slowest and fastest tenth; the time a frame takes and how much of it is
preparing on the CPU), with every 5-second line.

No log text, folder paths or user names are uploaded.
