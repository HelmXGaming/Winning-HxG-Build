"""Builds the readable side of the perf-reports branch from the raw reports.

reports/*.json   what Perf Logger sent (through the relay); never changed here
README.md        every run in one table per PC, newest first, each linking to its page
runs/<name>.md   one page per run: the PC, the settings, the results and an fps chart

Run by .github/workflows/pages.yml after each new report; by hand: python tools/pages.py
"""
import json
import pathlib
from datetime import datetime

ROOT = pathlib.Path(__file__).resolve().parent.parent
REPORTS = ROOT / "reports"
RUNS = ROOT / "runs"
# The repository's releases ([{tagName, createdAt}]), fetched by the workflow before this runs;
# without it, builds that a report does not name are left unknown.
RELEASES = ROOT / "releases.json"
REPO_URL = "https://github.com/HelmXGaming/Winning-HxG-Build"


def load_releases():
    try:
        rows = json.loads(RELEASES.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return []
    out = []
    for r in rows:
        try:
            out.append((datetime.strptime(r["createdAt"], "%Y-%m-%dT%H:%M:%SZ"), r["tagName"]))
        except (KeyError, TypeError, ValueError):
            continue
    return sorted(out)


def build_of(r, releases):
    """The build a run was made with: (tag, exact). Exact when the report names it (Perf Logger
    since nvidia-rt-89d5373 sends it as the switch VICTORY_BUILD); else the newest NVIDIA
    release published before the run started, a guess by date; else (None, False)."""
    tag = ((r.get("run") or {}).get("switches") or {}).get("VICTORY_BUILD")
    if tag:
        return tag, True
    try:
        when = datetime.strptime(r["when"], "%Y-%m-%dT%H:%M:%SZ")
    except (KeyError, ValueError):
        return None, False
    before = [t for (at, t) in releases if at <= when and t.startswith("nvidia-rt-")]
    return (before[-1], False) if before else (None, False)


def build_cell(r, releases):
    tag, exact = build_of(r, releases)
    if not tag:
        return "-"
    short = tag.rsplit("-", 1)[-1]
    link = f"[{short}]({REPO_URL}/releases/tag/{tag})"
    return link if exact else f"≈{link}"


def build_line(r, releases):
    tag, exact = build_of(r, releases)
    if not tag:
        return "unknown (the report does not say, and no release came before it)"
    link = f"[{tag}]({REPO_URL}/releases/tag/{tag})"
    return link if exact else f"probably {link} (the newest release before the run; this report does not say)"


def cell(v):
    """A table cell: no pipes or line breaks, '-' for nothing."""
    if v is None or v == "":
        return "-"
    return str(v).replace("|", "/").replace("\n", " ")


def fmt(v, digits=1):
    if isinstance(v, bool) or not isinstance(v, (int, float)):
        return cell(v)
    return str(int(v)) if float(v).is_integer() else f"{v:.{digits}f}"


def gpu_name(g):
    return (g or "unknown").replace("NVIDIA ", "").replace("GeForce ", "")


def cpu_name(c):
    c = c or "unknown"
    for cut in (" w/ ", " with ", " w "):
        if cut in c:
            c = c.split(cut)[0]
    return c.replace("(R)", "").replace("(TM)", "").replace(" CPU", "").replace("  ", " ").strip()


def when_text(r):
    try:
        return datetime.strptime(r["when"], "%Y-%m-%dT%H:%M:%SZ").strftime("%Y-%m-%d %H:%M UTC")
    except (KeyError, ValueError):
        return cell(r.get("when"))


def settings_text(run):
    console = {"series-x": "Series X", "series-s": "Series S"}.get(run.get("console"), cell(run.get("console")))
    res = run.get("resolution") or ""
    res = {"1440": "1440p", "1080to1440": "1080p to 1440p", "4k": "4K", "wide": "32:9", "ultrawide": "21:9"}.get(res, res)
    dlss = run.get("dlss") or "off"
    dlss = "no DLSS" if dlss == "off" else f"DLSS {dlss.title()}"
    fg = run.get("frame_generation") or 1
    parts = [console] + ([res] if res and console == "Series X" else []) + [dlss] + ([f"{fg}x FG"] if fg > 1 else [])
    return ", ".join(parts)


def pc_key(r):
    m = r.get("machine", {})
    return (gpu_name(m.get("gpu")), cpu_name(m.get("cpu")), m.get("ram_gb"), m.get("kind", "desktop"))


def pc_title(key):
    gpu, cpu, ram, kind = key
    return f"{gpu} · {cpu} · {fmt(ram)} GB RAM ({kind})"


def chart(samples):
    """A Mermaid line chart of rendered fps over the run, at most 60 points. Spikes far above the
    run (loading screens and menus draw little) are cut at the top and said so."""
    if len(samples) < 2:
        return ""
    step = max(1, -(-len(samples) // 60))
    pts = samples[::step]
    fps = sorted(s[1] for s in samples)
    typical = fps[int(0.9 * (len(fps) - 1))]
    top = int(max(typical * 1.5, 10)) + 1
    cut = any(s[1] > top for s in pts)
    ys = [f"{min(s[1], top):.1f}" for s in pts]
    minutes = pts[-1][0] / 60
    title = "Rendered fps over the run" + (f" (cut at {top})" if cut else "")
    return "\n".join([
        "```mermaid",
        "xychart-beta",
        f'    title "{title}"',
        f'    x-axis "minutes" 0 --> {minutes:.0f}',
        f'    y-axis "fps" 0 --> {top}',
        f"    line [{', '.join(ys)}]",
        "```",
    ])


def run_page(r, stem, releases):
    m, run, me = r.get("machine", {}), r.get("run", {}), r.get("measured", {})
    lines = [
        f"# {cell(run.get('preset'))} on {gpu_name(m.get('gpu'))}",
        "",
        f"{when_text(r)}" + (f" · *{cell(r.get('note'))}*" if r.get("note") else ""),
        "",
        "[All runs](../README.md) · [raw report](../reports/" + stem + ".json)",
        "",
        "## Result",
        "",
        "| | |",
        "|---|---|",
        f"| **Rendered fps** | **{fmt(me.get('fps_median'))}** median · {fmt(me.get('fps_slowest_tenth'))} slowest tenth · {fmt(me.get('fps_fastest_tenth'))} fastest tenth |",
        f"| Shown fps (with frame generation) | {fmt(me.get('shown_fps_median'))} |",
        f"| A frame takes | {fmt(me.get('ms_per_frame_median'))} ms, of it {fmt(me.get('preparing_ms_median'))} ms preparing on the CPU (copies {fmt(me.get('copies_ms_median'))}, textures {fmt(me.get('textures_ms_median'))}) |",
        f"| Draws a frame | {fmt(me.get('draws_median'), 0)} |",
        f"| Draws dropped a frame | {fmt(me.get('dropped_draws_mean'))} (pipelines still being made at the end: {fmt(me.get('pipelines_being_made_at_end'))}) |",
        f"| Measured | {fmt(me.get('seconds'))} s, after leaving out the first {fmt(me.get('first_seconds_left_out'))} s |",
        "",
    ]
    c = chart(r.get("samples") or [])
    if c:
        lines += [c, ""]
    lines += [
        "## PC",
        "",
        "| | |",
        "|---|---|",
        f"| Graphics | {cell(m.get('gpu'))}" + (f", {fmt(m.get('vram_gb'))} GB" if m.get("vram_gb") else "") + (f", driver {cell(m.get('driver'))}" if m.get("driver") else "") + " |",
        f"| Processor | {cell(m.get('cpu'))}" + (f", {fmt(m.get('cores'))} cores / {fmt(m.get('threads'))} threads" if m.get("cores") else "") + " |",
        f"| Memory | {fmt(m.get('ram_gb'))} GB |",
        f"| Kind | {cell(m.get('kind'))} |",
        f"| Windows build | {cell(r.get('windows_build'))} |",
        "",
        "## Settings",
        "",
        "| | |",
        "|---|---|",
        f"| Build | {build_line(r, releases)} |",
        f"| Preset | {cell(run.get('preset'))} |",
        f"| Picture | {settings_text(run)} |",
        f"| Frame cap | {'none' if str(run.get('fps_cap')) in ('1000', '') else cell(run.get('fps_cap'))} |",
        "",
    ]
    sw = run.get("switches") or {}
    if sw:
        lines += ["<details><summary>All switches of the run (" + str(len(sw)) + ")</summary>", "", "| Switch | Value |", "|---|---|"]
        lines += [f"| `{cell(k)}` | `{cell(v)}` |" for k, v in sorted(sw.items())]
        lines += ["", "</details>", ""]
    return "\n".join(lines)


def main():
    reports = []
    for p in sorted(REPORTS.glob("*.json")):
        try:
            r = json.loads(p.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            continue
        if not isinstance(r, dict) or r.get("schema") != 1:
            continue
        reports.append((p.stem, r))

    releases = load_releases()
    RUNS.mkdir(exist_ok=True)
    keep = set()
    for stem, r in reports:
        page = RUNS / f"{stem}.md"
        page.write_text(run_page(r, stem, releases), encoding="utf-8", newline="\n")
        keep.add(page.name)
    for old in RUNS.glob("*.md"):
        if old.name not in keep:
            old.unlink()

    by_pc = {}
    for stem, r in reports:
        by_pc.setdefault(pc_key(r), []).append((stem, r))
    # PCs with the best median first; each PC's runs newest first.
    order = sorted(by_pc, key=lambda k: -max((x[1].get("measured", {}).get("fps_median") or 0) for x in by_pc[k]))

    out = [
        "# Performance reports",
        "",
        "Frame rates of Winning - HxG Build on players' PCs, sent by **Perf Logger** (the Winning Launcher's Performance report toggle, or Perf Logger.cmd).",
        "Rendered fps leave out the first minute of each run (shaders being made); *shown* adds frame generation.",
        "Build: the release the run was made with; ≈ marks a guess by date, for reports that do not name it.",
        "",
        f"**{len(reports)}** runs from **{len(by_pc)}** PCs. Updated by itself when a report comes in.",
        "",
    ]
    if not reports:
        out += ["No reports yet."]
    for key in order:
        runs = sorted(by_pc[key], key=lambda x: x[1].get("when", ""), reverse=True)
        out += [
            f"## {pc_title(key)}",
            "",
            "| Date | Build | Preset | Picture | Rendered fps | Slowest tenth | Shown fps | ms a frame | Where | |",
            "|---|---|---|---|--:|--:|--:|--:|---|---|",
        ]
        for stem, r in runs:
            run, me = r.get("run", {}), r.get("measured", {})
            note = cell(r.get("note"))
            if note.upper().startswith("TEST"):
                note = "*test*"
            out.append(
                f"| {when_text(r)[:10]} | {build_cell(r, releases)} | {cell(run.get('preset'))} | {settings_text(run)} | **{fmt(me.get('fps_median'))}** | "
                f"{fmt(me.get('fps_slowest_tenth'))} | {fmt(me.get('shown_fps_median'))} | {fmt(me.get('ms_per_frame_median'))} | {note} | "
                f"[details](runs/{stem}.md) |"
            )
        out.append("")
    out += [
        "---",
        "",
        "Raw reports are in [`reports/`](reports/); these pages are made from them by `tools/pages.py`.",
        "Only numbers, hardware names and settings are sent: no log text, folder paths or user names.",
        "",
    ]
    (ROOT / "README.md").write_text("\n".join(out), encoding="utf-8", newline="\n")
    print(f"{len(reports)} reports, {len(by_pc)} PCs")


if __name__ == "__main__":
    main()
