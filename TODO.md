# Personal Best: agent TODO

Updated 16 November 2026. Only outstanding work an agent can do alone belongs
here: bug fixes, required improvements and next steps. Player observation
sessions, listening and publishing are left out on purpose. Remove a task
when it is done. The evidence behind sections 2 to 4 is in
[NEXT_STEPS](NEXT_STEPS.md); the wider plan is in
[FULL_GAME_PLAN](FULL_GAME_PLAN.md).

Review basis (16 November): `parse_all`, the headless editor import and
`season_sim` all run clean. The section 1 bugs (week-12 orders, reopening a
finished season, failed saves, save validation, the headless save check) were
fixed on 25 November; `tools/save_check.gd` covers them.

## 2. Required improvements

Section 2 is done (25 November).

## 3. Verification an agent can do

- [ ] **Pad and rebound keys through a whole season** by scripted input in
  the capture tour, including the chart explanations. `tools/input_tour.gd`
  exists; it has not yet finished a whole season cleanly.

Browser pass done 25 November (startup, save and reload in Chrome; the
console shows no audio warnings, but audio was not listened to). The exercise
copy is sourced in `docs/EXERCISE_SOURCES.md`.

## 4. Next steps (the roster)

Done 25 November: roster selection (`scripts/core/roster_rules.gd`, the roster
screen), eight clients, compact multi-client planner, week and finale layouts,
and `season_sim` across five rosters with goals per client and policy.

## Screen fit: a real 1920x1080 layout (from spiritwright, 18 Nov 2026)

Spiritwright (commit `4a335a1`) now lays out at 1920x1080 on a 1080p screen
instead of stretching a 1280x720 layout by 1.5x, so bigger screens show more
room, not bigger text. How it works: `project.godot` has a 1920x1080 viewport
with `stretch/mode="canvas_items"` and `stretch/aspect="expand"`, and
`scripts/ui/screen_fit.gd` (started from `main.gd`'s `_ready` with
`ScreenFit.watch(get_tree().root)`) sets `root.content_scale_size` on every
resize. Windows between 1280x720 and 1920x1080 get one layout unit per
pixel. Larger screens are scaled up so the layout stays at least 1920x1080
(4K doubles), and smaller ones are shrunk to a 1280x720 layout. The Interface
size setting (`content_scale_factor`) still multiplies on top. Use the
toolkit's `res://addons/hatchery/settings/screen_fit.gd` (it also handles
high-DPI screens and takes the smallest layout as an argument) rather than
copying spiritwright's file.

Done 25 November: a 1920x1080 viewport with `expand`, the toolkit's
`ScreenFit` mounted in `main.gd` with a 1280x800 floor, `shed_kit.gd`
reads no fixed size, the settings panel reads fine at 1920, and every screen
was captured and looked at in 1920x1080, 1600x900, 1280x720 and 1280x800
(`docs/verification/size_*`). Resizing mid-screen follows (no layout reads
its size once).

The web build was played in Chrome on 25 November in a maximised 1920-wide
window and a 900x600 frame: both lay out, the small one shrinks to the
1280x800 floor.

## Rules that still hold

- One shared sliding-bar input; no second coaching system.
- Rules stay in `scripts/core/` and `data/`; saves validate before use.
- Files stay under 800 lines. See `AGENTS.md`.
