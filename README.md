# Rooftop XI

Street cricket on a city rooftop at sunset, built in Godot 4 and playable in the
browser on a phone. Free, no ads, no accounts.

## Play

- Preview build (latest integration branch): https://rooftopxi-a6167cb728e6.surge.sh
- Live game (stable, GitHub Pages): https://ironzee.github.io/street-cricket/

The Surge link is where new work lands for testing. Nothing here replaces the
live site without an explicit go.

## Where the work is

`main` is the old stable game behind the GitHub Pages site and is untouched on
purpose. All current Rooftop XI work is on the newest numbered branch (latest:
`integration-30`). On GitHub, use the branch picker (top left, says "main") and
switch to the newest `integration-N` branch to see the current code.

## Build

Requirements: Godot 4.7.2 (Linux/macOS/Windows editor or headless binary) with
the Web export templates installed.

1. Open the project: `godot --path .` (or import `project.godot` in the editor).
2. Export the Web preset:
   `godot --headless --path . --export-release "Web" out/index.html`
   (create `out/` first; the preset is in `export_presets.cfg`)
3. Patch the export for phones (manifest, icons, safe-area CSS, iOS hints):
   `python3 web/post_export.py out/`
4. Serve `out/` over any static host and open `index.html`. A local check:
   `cd out && python3 -m http.server 8080`

Desktop test run (auto-plays a match, headless):

```
godot --headless --path . --quit-after 40000 -- --auto --fast --quit-at-result
```

Screenshots for visual checks (needs a display, e.g. xvfb):

```
mkdir -p /tmp/shots
xvfb-run -a -s "-screen 0 1140x640x24" godot --path . --resolution 1140x640 \
  --quit-after 6000 -- --auto --fast --shots=/tmp/shots --shot-times=6.0,9.0 --tod=sunset
```

Useful flags and URL params: `--tod=day|golden|sunset|dusk|night` (web: `?tod=night`),
`--bat-team=sun|kites|monsoon`, `--banner`, `--perf`, `--bowled-test`,
`--catch-test` (web: `?bowledtest=1`, `?catchtest=1`), `--ui=toss|setup|settings`.

## Branch policy

Work happens on numbered `integration-N` branches and matching tags, never on
`main`. Tags mark published builds; `integration-14` and later are kept as
rollback points. The Surge preview is published only after a build passes the
desktop regression and a web pass, and is checksum-verified after upload.
