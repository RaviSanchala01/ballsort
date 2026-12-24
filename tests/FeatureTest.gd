extends Node
## Checks for the new features: catalogue, difficulty curve, daily and login calendar,
## Live Ops resolver, ad guards, rating rules and simulated purchases.
## Run: godot --headless --path . res://tests/FeatureTest.tscn   (exit code = failures)

const Catalog = preload("res://scripts/Catalog.gd")
const SortLogic = preload("res://scripts/SortLogic.gd")
const Bead = preload("res://scripts/Bead.gd")
const GameManagerScript = preload("res://scripts/GameManager.gd")
const RatePromptScript = preload("res://scripts/RatePrompt.gd")
const AdsScript = preload("res://scripts/Ads.gd")

var failures := 0


func check(label: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + label)
	if not ok:
		failures += 1


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	LiveOps.reset_for_tests()
	GameManager.rate_done = false
	GameManager.rate_next_level = -1
	_test_catalog()
	_test_difficulty()
	_test_daily()
	_test_liveops()
	_test_ads()
	_test_purchases_and_rating()
	print("FEATURES: %s (%d failure(s))" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(failures)


## Replays a generated level's stored solution and reports whether it really solves.
func _solvable(colours: int, empty_tubes: int, seed_value: int) -> bool:
	var built: Dictionary = SortLogic.generate(colours, empty_tubes, seed_value)
	var state: Array = SortLogic.copy(built.state)
	for m in built.solution:
		if not SortLogic.move(state, int(m[0]), int(m[1])):
			return false
	return SortLogic.is_solved(state)


func _test_catalog() -> void:
	var all_long := true
	for id in Catalog.SKINS:
		if Catalog.SKINS[id].palette.size() < 10:
			all_long = false
	check("every skin has at least 10 bead colours", all_long)
	check("there are seven skins", Catalog.SKINS.size() == 7)
	check("every colour has its own bead artwork", Bead.SPRITE_NAMES.size() >= GameManagerScript.MAX_COLOURS)
	check("there is a distinct bead pattern per colour", Bead.PATTERNS.size() >= GameManagerScript.MAX_COLOURS)
	check("palette returns Colour values", Catalog.palette("classic")[0] is Color)
	check("unknown skin falls back to classic", Catalog.palette("nope").size() == 10)
	check("three themes including the free one", Catalog.THEMES.size() == 3 and Catalog.THEMES.wood.price == 0)
	check("every booster has a price", Catalog.BOOSTERS.undo.price > 0 and Catalog.BOOSTERS.shuffle.price > 0)


func _test_difficulty() -> void:
	var gm = GameManagerScript.new()
	gm.save_enabled = false
	var ok := true
	var previous := 0
	for n in range(1, GameManagerScript.MAP_LEVELS + 1):
		var cfg: Dictionary = gm.level_config(n)
		if cfg.colours < previous or cfg.colours < 3 or cfg.colours > GameManagerScript.MAX_COLOURS:
			ok = false
		previous = cfg.colours
		if cfg.colours + int(cfg.empty_tubes) > 10:
			ok = false
	check("colours rise from 3 to 7 and never leave the range", ok)
	check("level 1 starts with 3 colours", gm.level_config(1).colours == 3)
	check("level 16 reaches the full 7 colours", gm.level_config(16).colours == 7)
	check("every fifth level has the harder time factor", gm.level_config(10).time_factor < 1.0 and gm.level_config(11).time_factor == 1.0)
	var all_solvable := true
	for n in [1, 2, 5, 9, 15, 20, 33, 47, 60]:
		var cfg: Dictionary = gm.level_config(n)
		if not _solvable(cfg.colours, cfg.empty_tubes, cfg.seed):
			all_solvable = false
	check("sample levels replay to a solved board", all_solvable)
	var all_mixed := true
	var all_worth_playing := true
	for n in [1, 2, 5, 9, 15, 20, 33, 47, 60]:
		var cfg2: Dictionary = gm.level_config(n)
		var built: Dictionary = SortLogic.generate(cfg2.colours, cfg2.empty_tubes, cfg2.seed)
		if SortLogic.too_easy(built.state, int(cfg2.colours)):
			all_mixed = false
		if built.moves < int(cfg2.colours) * 3:
			all_worth_playing = false
	check("no level starts nearly finished", all_mixed)
	check("every level takes a real number of moves", all_worth_playing)
	gm.free()


func _test_daily() -> void:
	var gm = GameManagerScript.new()
	gm.save_enabled = false
	check("daily date shifts forward across a year end", GameManagerScript.shift_date("2026-12-31", 1) == "2027-01-01")
	check("daily date shifts back across a year end", GameManagerScript.shift_date("2027-01-01", -1) == "2026-12-31")
	var a: Dictionary = GameManagerScript.daily_config("2026-12-24")
	var b: Dictionary = GameManagerScript.daily_config("2026-12-24")
	check("the same date gives the same daily puzzle", a.seed == b.seed and a.colours == b.colours)
	check("daily puzzle uses 6 to 7 colours", a.colours >= 6 and a.colours <= 7)
	check("daily puzzles are solvable", _solvable(a.colours, a.empty_tubes, a.seed))

	var today := Time.get_date_string_from_system(true)
	gm.daily_last_claim = ""
	gm.daily_streak = 0
	var coins_before: int = gm.coins
	var given: int = gm.claim_daily_login()
	check("first login claim pays day one", given == Catalog.LOGIN_REWARDS[0] and gm.coins == coins_before + given)
	check("a second claim the same day pays nothing", gm.claim_daily_login() == 0)
	gm.daily_last_claim = GameManagerScript.shift_date(today, -1)
	gm.daily_streak = 2
	var preview: Dictionary = gm.daily_login_preview()
	check("a claim on the next day extends the streak", preview.streak == 3 and preview.day == 3)
	check("day three pays the third reward", preview.coins == Catalog.LOGIN_REWARDS[2])
	gm.daily_last_claim = GameManagerScript.shift_date(today, -3)
	gm.daily_streak = 5
	check("a missed day resets the streak to one", gm.daily_login_preview().streak == 1)
	gm.free()


func _test_liveops() -> void:
	var base := {"ads.interstitial.startLevel": 5, "theme.active": "default"}
	var segments := [
		{"id": "payers", "enabled": true, "when": {"payer": "payer"}, "values": {"ads.interstitial.startLevel": 9}},
		{"id": "new", "enabled": true, "when": {"installDaysMin": 0, "installDaysMax": 1}, "values": {"theme.active": "ocean"}},
		{"id": "off", "enabled": false, "when": {}, "values": {"theme.active": "forest"}},
	]
	var ctx := {"countryTier": "T3", "installDays": 0, "payer": false, "engagement": "normal", "appVersion": 1}
	var out: Dictionary = LiveOps.resolve(base, ctx, segments, [], "2026-12-24")
	check("a matching segment overrides the base value", out["theme.active"] == "ocean")
	check("a non-paying player skips the payer segment", out["ads.interstitial.startLevel"] == 5)
	check("a disabled segment is ignored", out["theme.active"] != "forest")
	var paying: Dictionary = ctx.duplicate()
	paying.payer = true
	paying.installDays = 30
	check("a paying loyal player gets the payer value", LiveOps.resolve(base, paying, segments, [], "2026-12-24")["ads.interstitial.startLevel"] == 9)

	var schedules := [{"id": "xmas", "enabled": true, "from": "2026-12-20", "to": "2026-12-26", "values": {"theme.active": "christmas"}}]
	check("a schedule applies on its dates", LiveOps.resolve(base, ctx, [], schedules, "2026-12-24")["theme.active"] == "christmas")
	check("a schedule does not apply after its last day", LiveOps.resolve(base, ctx, [], schedules, "2026-12-27")["theme.active"] == "default")
	var switched_off := {"liveops.enabled": false, "ads.interstitial.startLevel": 99}
	check("live ops switched off returns the built-in defaults", LiveOps.resolve(switched_off, ctx, segments, schedules, "2026-12-24")["ads.interstitial.startLevel"] == LiveOps.DEFAULTS["ads.interstitial.startLevel"])

	var tiers := {"T1": ["US", "GB"], "T2": ["IT"]}
	check("US is tier T1", LiveOps.tier_for("us", tiers) == "T1")
	check("India falls to tier T3", LiveOps.tier_for("IN", tiers) == "T3")
	check("the segment country check uses the tier", LiveOps.matches({"countryTiers": ["T1"]}, {"countryTier": "T1"}))

	check("a missing condition means any value", LiveOps.matches({}, ctx))
	check("an app version below the minimum is skipped", not LiveOps.matches({"appVersionMin": 5}, ctx))


func _test_ads() -> void:
	check("gap never drops under 60 seconds", AdsScript.clamp_gap(30.0) == 60.0)
	check("a longer gap is kept", AdsScript.clamp_gap(120.0) == 120.0)
	check("daily ad cap is clamped to 40", AdsScript.clamp_daily_cap(200) == 40)
	check("daily ad cap cannot go below zero", AdsScript.clamp_daily_cap(-3) == 0)
	check("release builds use the Ball Sort interstitial unit", AdsScript.unit_id("interstitial", false) == "ca-app-pub-9516969566846714/3105771259")
	check("debug builds use Google's sample units", AdsScript.unit_id("rewarded", true).begins_with("ca-app-pub-3940256099942544/"))
	check("every ad kind has a release unit", AdsScript.unit_id("banner", false) != "" and AdsScript.unit_id("app_open", false) != "")

	# App-open: never on a first launch, never too soon, never for a buyer.
	check("no app-open ad on the first launch", not AdsScript.app_open_allowed(-1.0, 4.0, 9, 3, true, false))
	check("no app-open ad after a short absence", not AdsScript.app_open_allowed(600.0, 4.0, 9, 3, true, false))
	check("app-open ad after a long absence", AdsScript.app_open_allowed(5.0 * 3600.0, 4.0, 9, 3, true, false))
	check("no app-open ad before its start level", not AdsScript.app_open_allowed(5.0 * 3600.0, 4.0, 2, 3, true, false))
	check("no app-open ad once ads are removed", not AdsScript.app_open_allowed(5.0 * 3600.0, 4.0, 9, 3, true, true))
	check("no app-open ad when the dashboard turns it off", not AdsScript.app_open_allowed(5.0 * 3600.0, 4.0, 9, 3, false, false))

	# Banner: menus only by default, and never over the board.
	var saved_level: int = GameManager.highest_unlocked
	var saved_no_ads: bool = GameManager.removes_ads
	GameManager.highest_unlocked = 9
	GameManager.removes_ads = false
	check("banner shows on the menu", Ads.banner_allowed("menu"))
	check("banner stays off the board by default", not Ads.banner_allowed("game"))
	check("menu keeps space clear for the banner", Ads.banner_space("menu") > 0.0)
	check("the board keeps no space for a banner", Ads.banner_space("game") == 0.0)
	GameManager.removes_ads = true
	check("no banner once ads are removed", not Ads.banner_allowed("menu"))
	GameManager.removes_ads = false
	GameManager.highest_unlocked = 1
	check("no banner before its start level", not Ads.banner_allowed("menu"))
	GameManager.highest_unlocked = saved_level
	GameManager.removes_ads = saved_no_ads


func _test_purchases_and_rating() -> void:
	var gm = GameManagerScript.new()
	gm.save_enabled = false
	gm.coins = 500
	gm.inventory = {"undo": 0, "extra_rope": 0, "freeze": 0, "shuffle": 0}
	check("a booster costs its coin price", gm.buy_booster("undo") and gm.coins == 500 - Catalog.BOOSTERS.undo.price)
	check("the booster is added to the stock", gm.inventory.undo == 1)
	gm.coins = 10
	check("a booster is refused without enough coins", not gm.buy_booster("freeze"))
	check("remove ads turns the flag on and marks a payer", gm.purchase("remove_ads") and gm.removes_ads and gm.is_payer())
	check("remove ads cannot be bought twice", not gm.purchase("remove_ads"))
	check("the starter pack adds coins", gm.purchase("starter_pack") and gm.coins >= 510)

	# Free coins: a few videos a day, then it waits for tomorrow.
	gm.free_coins_date = ""
	gm.free_coins_used = 0
	var cap: int = LiveOps.int_value("ads.rewarded.freeCoinsPerDay", 5)
	check("free coins start at the daily allowance", gm.free_coins_left() == cap)
	var before: int = gm.coins
	var paid: int = gm.claim_free_coins()
	check("a free-coins video pays out", paid > 0 and gm.coins == before + paid)
	check("the allowance drops by one", gm.free_coins_left() == cap - 1)
	for i in cap:
		gm.claim_free_coins()
	check("the allowance runs out", gm.free_coins_left() == 0)
	check("no payout once the allowance is gone", gm.claim_free_coins() == 0)
	gm.free_coins_date = GameManagerScript.shift_date(Time.get_date_string_from_system(true), -1)
	check("the allowance comes back the next day", gm.free_coins_left() == cap)
	gm.free()

	# should_ask reads the autoload GameManager, so restore its values afterwards.
	var saved_done: bool = GameManager.rate_done
	var saved_next: int = GameManager.rate_next_level
	GameManager.rate_done = false
	GameManager.rate_next_level = -1
	check("no rating prompt before the first rating level", not RatePromptScript.should_ask(4, 3))
	check("first rating prompt at level 5 after a good win", RatePromptScript.should_ask(5, 3))
	check("no rating prompt after a weak win", not RatePromptScript.should_ask(5, 1))
	GameManager.rate_next_level = 10
	check("the next prompt waits for the next rating level", not RatePromptScript.should_ask(9, 3) and RatePromptScript.should_ask(10, 3))
	GameManager.rate_done = true
	check("no prompt once the player rated or declined", not RatePromptScript.should_ask(10, 3))
	GameManager.rate_done = saved_done
	GameManager.rate_next_level = saved_next
