# Personal Best project guidance

Personal Best is a 2D coaching game: the player is a personal trainer working out of a backyard shed, preparing clients for a marathon. `docs/GAME_DESIGN.md` is the design document; `docs/DECISIONS.md` records every choice made where the design was silent or had to be adapted, and is the list to review after playtesting. Read both before changing rules. The shared standards at the end of this file apply as well as everything here.

## Product invariants

- The coached session is the heart of the game. Every coaching minigame uses the one coach button (Space, left click, pad A). Decisions (check-in, encouragement, technique, effort, peaks) and runs use the sliding bar (`scripts/ui/slide_bar.gd`); skill exercises use a skill game on that button instead (rhythm, hold, balance, tempo: `scripts/core/skill_beats.gd`, `scripts/ui/skill_*.gd`). A new minigame reuses one of these styles with new data where it can; each reports one number the session grades with zones.
- Pushing harder is not always right. Holding back must stay a winning decision whenever the client signals red, and clients always show a readable signal (meter colour, face and a body-language line) before a push or hold-back choice.
- Every result explains itself: session wrap-up, mini goals and the marathon say what caused the outcome in plain words. Do not add a number the player cannot trace back to a choice.
- Session fees are never reduced by a missed goal; only bonuses are lost.
- This is a fitness game: screens show before they tell. Prefer a ring, bar, radar, icon or time line to a sentence (`scripts/ui/charts.gd`), keep the full explanation in a tooltip, and spell out in words only what went wrong. Do not bring paragraphs back.
- Age, gender and body size never set ability on their own. Starting attributes come from the intake assessment shown to the player.

## Project engineering

- **Compatibility** renderer, a 1920×1080 viewport with `canvas_items` stretch and `expand` aspect; `ScreenFit` (toolkit, mounted in `main.gd`) lays out one unit per screen point between 1280×800 and 1920×1080, so bigger screens show more room, not bigger text. Layouts follow `resized`, never a size read once. All UI is built in code from `scripts/ui/style.gd` (the toolkit `UiKit` and one warm palette); figures and the gym are drawn with `_draw`.
- The shared WebHatchery Godot toolkit (`../godot_toolkit`) is linked in as `res://addons/hatchery/` by `..\godot_toolkit\tools\Link-Toolkit.ps1 -ProjectDir .` (a junction, ignored by Git). Personal Best uses its balance facade, JSON and data-rule helpers, `Det` for seeded picks, `JsonSave`, the screen switcher, and the UI kit. Change toolkit code in `../godot_toolkit` under its own AGENTS.md.
- Rules live in `scripts/core/` (no scene tree, all randomness from seeded generators forked per week and client). Screens live in `scripts/ui/`; they read state and call core functions, never change state any other way.
- Balance numbers live in `data/balance.json`; clients, exercises and the shop live in `data/clients.json`, `data/exercises.json` and `data/shop.json` with stable ids. `scripts/core/catalog.gd` validates all of them at startup.
- The campaign is saved at the weekly planner only (`user://personal_best_save.json`). A purchase is refused if saving it fails.
- Who can be picked for a roster beyond Peg and Amara comes from the coach's race-result achievements and the kit in the shed (`scripts/core/unlocks.gd`, `balance.json` `achievements`, each client's `unlock`). Achievements, kit bought (kept for every later season) and welcomed clients live in `user://personal_best_career.json` (`career_save.gd`), rebuilt from the season save at launch; the title's New coach deletes both. Tours and captures start as a new coach and never write it.

## Project checks

- `tools/season_sim.gd` plays whole seasons headlessly with scripted coaching (good, average and careless) and prints readiness at each milestone and the event results. Run it after a balance change:
  `& "C:\Program Files\Godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://tools/season_sim.gd`
- `tools/save_check.gd` checks the season save on its own files under `user://checks/` (seconds, headless): a season round-trips to the same next week, a finished season reopens without paying again, malformed saves are refused, a damaged file recovers from its backup, a write failure loses and spends nothing, last-week orders are refused, and the coaching record keeps what race results earned. Run it after touching `save_game.gd`, `game_state.gd` or the shop.
- `tools/input_tour.gd` plays a whole season through input events only (d-pad focus, pad A, the coach key rebound to K and the coach pad button to X), reaches chart explanations by focus, and exits 1 on any step it could not do by input. It needs a window and takes about 25 minutes: `--path . --audio-driver Dummy --script res://tools/input_tour.gd -- docs/verification/input`.
- `tools/parse_all.gd` compiles every script (`--headless --script res://tools/parse_all.gd`), and the parse/import check is `--headless --editor --quit`.
- `tools/capture.gd` drives the real game through every screen and saves PNGs (needs a window, not `--headless`): `--path . --script res://tools/capture.gd`; shots are written flat to `docs/verification/`.
- Analytics: the toolkit's `telemetry/signals_client.gd` (see `GODOT_TOOLKIT.md`), started in `scripts/main.gd`'s `_ready`, sends anonymous play stats to Hatchery Signals (`apps/game_analytics`, live at `https://webhatchery.au/game_analytics`, the same endpoint for every build; the source is tagged per build). Config and the build's intake key are in `data/analytics.json`; the key is the one registered for `personal_best` on the portal's Games page (`https://webhatchery.au/game_analytics/games`); rotating it there means rebuilding with the new key. A season (twelve weeks to the marathon) is a run: `run_started` at a new season (`{}` on Continue), `run_ended` at the marathon (`completed`, also `game_completed`) or when a new season replaces one under way (`abandoned`), built by `scripts/ui/run_report.gd` from client ids, counts and flags only, never names or goal text. Milestones (`milestone_once`) are in `main.gd`. It is off headless, in capture tours, with `--no-save`/`--no-analytics`, and when the player switches off "Share anonymous play stats" (Settings, Display). `tools/analytics_check.gd` checks the config, milestone names and reports from a scripted season (seconds; `-- --endpoint=http://127.0.0.1:<port>/events` also sends a batch to a local server and expects 202; never point it at the live portal).
- Verify anything visual by running the game (`Run.ps1`).

## Commit voice

Commit lines describe what changed as it is felt in the shed and by the clients.

```
Peg now tells you when her legs are sore if you ask the right question (check-in)
```

## Publishing

Publishing (`publish.ps1`, `publish-itch.ps1`) requires separate authorisation. `.\publish.ps1 -BuildOnly` (export only, no deploy) is fine for verification. Both are the shared templates from `../godot_toolkit/templates/`. Exports need the **standard (non-mono)** Godot 4.7.2 console editor; `Run.ps1` uses the installed mono editor for playing.

## Shared WebHatchery Godot standards

Identical in every WebHatchery Godot project's AGENTS.md; change all together. Project-specific rules go above.

### Working

- Stay inside this project unless the user broadens the task; preserve user changes; never overwrite original art.
- No installing/upgrading Godot, export templates, tools, plugins or GDExtensions without approval; prefer built-in features.

### Code

- Godot **4.7.2** GDScript, statically typed everywhere (variables, parameters, returns). `const X = preload("res://...")`. Tabs, LF, UTF-8, final newline.
- Simulation/rules code never touches the scene tree, `Time`, `OS` or global `randi()`/`randf()`; randomness comes from an owned `RandomNumberGenerator` (same seed, same result). Presentation reads state and sends commands, nothing else.
- Balance and catalogs (upgrades, parts, miracles, blocks, ...) live in JSON under `data/` with stable ids (and `schema_version` where present), validated at startup, holding only implemented effects. Missing or mistyped data fails fast and is reported; never default silently in code.
- Persistent state lives under `user://` with schema validation, staged writes and backup recovery. A failed save never loses progress or spends anything.

### Verification

- No `tests/` directory, frameworks or addons. Any automated checks are headless scripts in `tools/`, kept out of the export.
- Checks don't gate commits. At a major feature or milestone, run all checks (plus `--headless --editor --quit`) and fix findings.
- Headless checks can't verify visuals, audio, input or feel: run the game and look. State plainly what was and wasn't checked.
- Run headless checks with the console executable and `--headless`: in PowerShell `$godot = 'C:\Program Files\Godot\Godot_v4.7.2-stable_win64_console.exe'` then `& $godot --headless --path . --script res://tools/sim_checks.gd`; in bash `"/c/Program Files/Godot/Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script ...`. Never a bare `godot` (not on PATH) or `powershell -File Run.ps1 -GameArgs ...` from bash: that drops `--headless` and opens a game window the user must close. Output that stops after the Godot banner means a window opened: stop, don't retry the same way.

### Verification images

- Only `docs/verification/` (flat; keep its `.gdignore` and `docs/`'s). Reference art: `docs/reference/` or `docs/art/`.
- Capture via the toolkit's `testing/capture_runner.gd` or `testing/capture_paths.gd` (`CapturePaths.file(label)`); never pass an output directory or write elsewhere (`builds/`, `exports/`, OS temp, `user://`).
- Stable names `<label>.png`: no subfolders, timestamps, run/revision/size suffixes, `-final`/`-fix` variants or backups. Recapturing a screen or state overwrites; new labels only for genuinely new ones.
- One window size and UI scale per game. Look at the image before saying a visual change works.

### Size limits (hard rule)

- **Functions ≤ 400 lines; files ≤ 800 lines** (scripts, scenes, data, docs, catalogs). Check: `git ls-files -co --exclude-standard | grep -E '\.(gd|tscn|json|md)$' | xargs wc -l | sort -n | tail`.
- Split scripts by responsibility before they grow. A change that would cross a limit, or touches something already over, brings it under in the same change: split functions into named helpers; move a cohesive responsibility (HUD, settings wiring, area building, save validation, layout, a catalog section, ...) into its own file the original delegates to or loads. Keep public members other scripts use working.
- **Never shrink by deleting blank lines, joining statements, removing comments, minifying or packing entries onto one line.** Move content; don't squeeze it.

### Commits

- **ALWAYS commit each feature slice and bug fix the moment it works. Mandatory.** One slice per commit; never batch, never leave finished work uncommitted, never end a turn with an uncommitted feature or fix. Don't wait to be asked or offer instead of doing it; a later request ("also tweak X") is a new slice.
- Commit **all pending changes**, including modified, added and deleted files you didn't make: review and preserve them, include them in validation, finish with a clean tree.
- **Before the final reply of any turn that touched files:** run `git status --short`; if it prints anything, commit and rerun until empty. A dirty tree means unfinished; the closing summary says the tree is clean.
- Ignore rules still apply; never force-add ignored files or commit secrets. Don't push or publish unless asked.

Message: one present-tense line, no trailing period, under ~100 characters before the tag, saying what changed **as the player feels it** (for the toolkit, as the games using it feel it), then a plain lowercase tag in parentheses for what it technically is (the system touched, `docs`, `refactor` for structural changes, or a milestone id such as `M25`). Fixes and refactors are still described by effect. Add a body only when the reason isn't obvious.

```
The Lantern Fair opens: be more interesting than the fair (third map)
A prayer at the tree now feeds the god's Favour (shrine favour)
Builders no longer wall themselves into the cottage they are raising (site reservation fix)
No script over 800 lines: split main and the ritual screen (refactor)
Every game's saves now survive a torn write (json save)
Scribes set down the covenant: design and building plan (docs)
```
