# Ball Sort: Classic Timed

Timed bead-sort puzzle for Android. Sort every string to one colour before the clock runs out.

- **Engine:** Godot 4.8 (GDScript)
- **Package:** `com.snugpuzzle.ballsort`
- **Live Ops id:** `ballsort` (not connected yet)

## Status (prototype)

- [x] Puzzle rules (`scripts/SortLogic.gd`), one bead per move
- [x] Levels from a seeded scramble, so each level is the same every time and always solvable
- [x] Self-test: 103 checks (rules, level repeatability, solver on levels 1–2, economy, board replay)
- [x] Integration test: runs the real Main scene, taps, drags, undo booster, timer (10 checks)
- [x] Implemented from the Bead Sort Master design: beads with patterns, cords, boosters, timer, win/fail screens, level map, shop
- [x] Tap-to-move screen with countdown bar (yellow under 40 %, red under 20 %)
- [x] Win panel (1–3 stars) and fail panel with a simulated +15 s video
- [ ] Solver-based par and timer (today: par = scramble length, timer = par × 2.5 s + 12 s)
- [ ] Real AdMob ads, Play Billing purchases, in-app review prompt (simulated for now)
- [ ] Firebase A/B tests (timer length), Live Ops connection
- [ ] Daily challenge and rewards
- [ ] Real art (drawn shapes for now)

## Controls

Tap a string to pick it up, then tap another string to drop the top bead on it. A bead can only go onto an empty string or onto the same colour.

## Build and test

- Self-test: `godot --headless --path . res://tests/SelfTest.tscn`
- Integration test: `godot --headless --path . res://tests/IntegrationTest.tscn`
- Both must exit 0 with no `SCRIPT ERROR` or `FAIL` lines. CI enforces this. Tests are scenes because autoloads (GameManager, Feedback) are not visible to `-s` scripts.
- Test APK: push a tag, e.g. `git tag v0.1.0 && git push origin v0.1.0`. The workflow runs the self-test, exports the APK, and attaches it to that tag's release. Builds never run on ordinary pushes, to save private-repo minutes.
- `keys/debug.keystore` is a public test key, committed on purpose so test installs can update each other. It is not the Play upload key.
