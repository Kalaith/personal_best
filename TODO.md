# Personal Best: agent TODO

Roster selection, the full-season input tour and save recovery are in place. Focus on
compatibility across revisions and process restarts.

## Next agent tasks for Steam

- [ ] Verify pre-roster seasons still load. Generate an isolated planner save using
  `b9dc228^`, open it with the current game and advance one week. Check Jordan and Peg
  retain their IDs, routines, cash and week. Cover any compatibility fix in
  `tools/save_check.gd`.

- [ ] Exercise a custom roster across a desktop restart. The full-season input tour
  switches saving off. Drive a maximum-size legal roster through the first planner
  checkpoint in the extracted Windows build, close the process, then Continue. Confirm
  every selected client returns in order with the same plan and the next coaching session
  names the right client.

- [ ] Verify the packaged finale pays once. From a disposable final-week save, complete
  the marathon, record each result and the cash balance, quit and reopen the finale.
  Compare those values after Continue and capture the result screen. Record the build hash
  and observed results in `docs/NEXT_STEPS.md`.

## Rules that still hold

- One shared sliding-bar input; no second coaching system.
- Rules stay in `scripts/core/` and `data/`; saves validate before use.
- Files stay under 800 lines. See `AGENTS.md`.
