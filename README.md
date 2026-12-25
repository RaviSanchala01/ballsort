# Bead Sort Master: Classic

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


## Status (24 Dec 2026)
- [x] Bead Sort Master design: beads with 10 patterns, cords, boosters, timer, win and fail screens, zigzag level path, daily challenge with login calendar, shop with Cords & Caps (7 skins), Boosters and Themes (3 backgrounds).
- [x] Difficulty: levels are DEALT AT RANDOM and then checked with a solver, so cords start properly mixed. 3 to 8 colours over the first 16 levels, always 2 free cords, a tighter clock every fifth level, 60 levels.
- Classic rules: any colour may be collected on any cord (cords are not pre-assigned a colour).
- [x] Live Ops client (fetch with 5 s timeout, offline cache, resolver ported from the guide). Game id `ballsort` must be added to the snug-liveops dashboard before it returns anything.
- [x] Rating prompt (first at level 5, then every 5 levels, after a 2-star win or better).
- [x] Ads: real AdMob via the Snug Ads Android module (admob_plugin/). Debug builds serve Google's TEST ads, release builds serve Ball Sort's real units. Banner and app-open units exist but are not placed yet.
- [~] In-app purchases: TEST purchases only. Real Play Billing needs the plugin and Play Console products.
- [ ] Firebase Remote Config A/B tests: needs the Firebase plugin and google-services.json.

## Android ad module
`admob_plugin/` is a Godot v2 Android plugin (Kotlin) wrapping the Google Mobile Ads SDK.
CI builds it to `android/plugins/SnugAds.aar` before exporting; the Android export uses a Gradle build.
The game falls back to test cards wherever the plugin is absent (editor, tests, desktop).
Never tap real ads in your own release build: use the debug APK, which serves Google's test ads.

## Tests
- `tests/SelfTest.tscn`: rules, levels, economy, board replay.
- `tests/IntegrationTest.tscn`: real Main scene with taps, drags and a booster.
- `tests/FeatureTest.tscn`: catalogue, difficulty, daily and login, Live Ops resolver, ad guards, purchases, rating rules.
- `tests/Shots.tscn`: renders the real screens to /tmp/shots under `xvfb-run` for visual checks.
