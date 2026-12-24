extends Node
## Global game state (autoload "GameManager"): menu / playing / win / fail, the mode
## (normal level or daily challenge), wallet, skins, themes, boosters, progress,
## daily login calendar, rating state and saving.
##
## Ads and purchases are simulated until the Android plugins are added (see Ads.gd and
## the shop products in Catalog.gd).

signal state_changed(new_state: int)
signal level_started(level: int)
signal revive_granted(seconds: float)
signal wallet_changed

enum State { MENU, PLAYING, WIN, FAIL }

const Catalog = preload("res://scripts/Catalog.gd")

const SAVE_PATH := "user://save.cfg"
const MAP_LEVELS := 60
const REVIVES_PER_LEVEL := 1
const REVIVE_SECONDS := 15.0
const BOOSTER_START := {"undo": 3, "extra_rope": 1, "freeze": 2, "shuffle": 1}
const MAX_COLOURS := 7
const EMPTY_CORDS := 2        # free cords to work with; fewer would be much harder

## Set false in tests so they never write the save file.
var save_enabled := true

var state: int = State.MENU
var mode := "level"                 # "level" or "daily"
var current_level := 1
var highest_unlocked := 1
var best_stars := {}                # level (int) -> stars (int)
var coins := 500
var gems := 20
var unlocked_skins := ["classic"]
var equipped_skin := "classic"
var owned_themes := ["wood"]
var equipped_theme := "wood"
var inventory := BOOSTER_START.duplicate()
var last_result := {}
var revives_used := 0
var levels_played := 0
var install_unix := 0.0
var payer := false
var removes_ads := false
var daily_last_claim := ""
var daily_streak := 0
var free_coins_date := ""
var free_coins_used := 0
var rate_done := false              # true once the player rated or said no thanks
var rate_next_level := -1           # the next level after which the rating prompt may show
var _claimed_double := false


func _ready() -> void:
	_load()
	if install_unix <= 0.0:
		install_unix = Time.get_unix_time_from_system()
		_save()


## Level recipe. Colours rise from 3 to MAX_COLOURS; every fifth level is on a tighter clock.
func level_config(n: int) -> Dictionary:
	var colours := clampi(2 + (n + 2) / 3, 3, MAX_COLOURS)
	var hard := n % 5 == 0
	return {"colours": colours, "empty_tubes": EMPTY_CORDS, "seed": n * 7919,
		"time_factor": 0.8 if hard else 1.0, "hard": hard}


## Recipe for the daily challenge of `date` ("YYYY-MM-DD"). Fixed per date, the same for everyone.
static func daily_config(date: String) -> Dictionary:
	var seed_value := int(date.replace("-", ""))
	var colours := 6 + seed_value % 3
	return {"colours": colours, "empty_tubes": EMPTY_CORDS, "seed": seed_value,
		"time_factor": 1.0, "hard": false}


## The recipe for whatever is being played right now.
func config_for_current(level: int) -> Dictionary:
	if mode == "daily":
		return daily_config(Time.get_date_string_from_system(true))
	return level_config(level)


## Stars from moves compared with the best known move count (par).
static func stars_for(moves: int, par: int) -> int:
	if float(moves) <= par * 1.2:
		return 3
	if float(moves) <= par * 1.8:
		return 2
	return 1


func is_payer() -> bool:
	return payer


func install_days() -> int:
	if install_unix <= 0.0:
		return 0
	return int((Time.get_unix_time_from_system() - install_unix) / 86400.0)


func go_menu() -> void:
	_set_state(State.MENU)


func start_level(n: int) -> void:
	mode = "level"
	_begin(n)


func start_daily() -> void:
	mode = "daily"
	_begin(0)


func _begin(n: int) -> void:
	current_level = n
	revives_used = 0
	_claimed_double = false
	state = State.PLAYING
	level_started.emit(n)
	state_changed.emit(state)


## Called by the board when a level ends. Pays out rewards on a win.
func finish_level(won: bool, moves: int, par: int, time_left: float, score: int) -> void:
	var stars := 0
	var coin_reward := 0
	var gem_reward := 0
	if won:
		levels_played += 1
		if mode == "daily":
			coin_reward = LiveOps.int_value("daily.reward", 150)
			gem_reward = 5
			add_coins(coin_reward)
			add_gems(gem_reward)
		else:
			stars = stars_for(moves, par)
			coin_reward = LiveOps.int_value("economy.coinsPerWin", 100) + stars * LiveOps.int_value("economy.coinsPerStar", 50)
			gem_reward = stars * 5
			add_coins(coin_reward)
			add_gems(gem_reward)
			best_stars[current_level] = maxi(int(best_stars.get(current_level, 0)), stars)
			highest_unlocked = maxi(highest_unlocked, current_level + 1)
	elif mode != "daily":
		levels_played += 1
	last_result = {
		"won": won, "level": current_level, "stars": stars, "moves": moves, "par": par,
		"time_left": time_left, "score": score, "coins": coin_reward, "gems": gem_reward,
		"mode": mode,
	}
	_claimed_double = false
	_save()
	_set_state(State.WIN if won else State.FAIL)


## Pays the level reward a second time. Call only after the rewarded video finished.
func claim_double() -> bool:
	if state != State.WIN or _claimed_double:
		return false
	_claimed_double = true
	add_coins(int(last_result.get("coins", 0)))
	add_gems(int(last_result.get("gems", 0)))
	_save()
	return true


## Revive after time runs out. Call only after the rewarded video finished. Once per level.
func request_revive() -> bool:
	if state != State.FAIL or revives_used >= REVIVES_PER_LEVEL:
		return false
	revives_used += 1
	state = State.PLAYING
	revive_granted.emit(REVIVE_SECONDS)
	state_changed.emit(state)
	return true


# --- Daily challenge and login calendar ---------------------------------------

## Today's reward for the login calendar, from the streak. Does not change anything.
func daily_login_preview() -> Dictionary:
	var today := _today()
	var claimed := daily_last_claim == today
	var streak := daily_streak
	if not claimed:
		streak = daily_streak + 1 if daily_last_claim == shift_date(today, -1) else 1
	var rewards: Array = LiveOps.values.get("login.rewards", Catalog.LOGIN_REWARDS)
	return {"claimed": claimed, "streak": streak, "day": ((streak - 1) % 7) + 1,
		"coins": int(rewards[(streak - 1) % rewards.size()])}


## Claims today's login reward once per day. Returns the coins given, or 0.
func claim_daily_login() -> int:
	var preview := daily_login_preview()
	if preview.claimed:
		return 0
	daily_last_claim = _today()
	daily_streak = int(preview.streak)
	add_coins(int(preview.coins))
	_save()
	return int(preview.coins)


static func shift_date(date: String, days: int) -> String:
	var p := date.split("-")
	var unix := Time.get_unix_time_from_datetime_dict({"year": int(p[0]), "month": int(p[1]),
		"day": int(p[2]), "hour": 0, "minute": 0, "second": 0})
	var d := Time.get_datetime_dict_from_unix_time(unix + days * 86400)
	return "%04d-%02d-%02d" % [d.year, d.month, d.day]


static func _today() -> String:
	return Time.get_date_string_from_system(true)


## How many free-coin videos are left today.
func free_coins_left() -> int:
	var cap := LiveOps.int_value("ads.rewarded.freeCoinsPerDay", 5)
	if free_coins_date != _today():
		return cap
	return maxi(cap - free_coins_used, 0)


## Pays out a free-coins video. Call only after the video finished. Returns the coins given.
func claim_free_coins() -> int:
	if free_coins_left() <= 0:
		return 0
	if free_coins_date != _today():
		free_coins_date = _today()
		free_coins_used = 0
	free_coins_used += 1
	var amount := LiveOps.int_value("economy.videoCoins", 50)
	add_coins(amount)
	return amount


# --- Wallet, boosters, skins, themes, shop ------------------------------------

func add_coins(n: int) -> void:
	coins += n
	wallet_changed.emit()
	_save()


func spend_coins(n: int) -> bool:
	if coins < n:
		return false
	coins -= n
	wallet_changed.emit()
	_save()
	return true


func add_gems(n: int) -> void:
	gems += n
	wallet_changed.emit()
	_save()


func spend_gems(n: int) -> bool:
	if gems < n:
		return false
	gems -= n
	wallet_changed.emit()
	_save()
	return true


func use_booster(booster: String) -> bool:
	if int(inventory.get(booster, 0)) <= 0:
		return false
	inventory[booster] = int(inventory[booster]) - 1
	_save()
	return true


## Buys one booster pack with coins.
func buy_booster(booster: String) -> bool:
	if not Catalog.BOOSTERS.has(booster):
		return false
	var item: Dictionary = Catalog.BOOSTERS[booster]
	if not spend_coins(int(item.price)):
		return false
	inventory[booster] = int(inventory.get(booster, 0)) + int(item.pack)
	wallet_changed.emit()
	_save()
	return true


func owns_skin(id: String) -> bool:
	return id in unlocked_skins


func buy_skin(id: String) -> bool:
	if owns_skin(id) or not Catalog.SKINS.has(id):
		return false
	var item: Dictionary = Catalog.SKINS[id]
	var paid := spend_coins(int(item.price)) if item.currency == "coins" else spend_gems(int(item.price))
	if not paid:
		return false
	unlocked_skins.append(id)
	_save()
	return true


func equip_skin(id: String) -> bool:
	if not owns_skin(id):
		return false
	equipped_skin = id
	_save()
	return true


func owns_theme(id: String) -> bool:
	return id in owned_themes


func buy_theme(id: String) -> bool:
	if owns_theme(id) or not Catalog.THEMES.has(id):
		return false
	if not spend_coins(int(Catalog.THEMES[id].price)):
		return false
	owned_themes.append(id)
	_save()
	return true


func equip_theme(id: String) -> bool:
	if not owns_theme(id):
		return false
	equipped_theme = id
	wallet_changed.emit()
	_save()
	return true


## Simulated in-app purchase. Real Play Billing replaces this body later.
func purchase(product_id: String) -> bool:
	if not Catalog.PRODUCTS.has(product_id):
		return false
	var item: Dictionary = Catalog.PRODUCTS[product_id]
	if item.removes_ads and removes_ads:
		return false
	payer = true
	if item.removes_ads:
		removes_ads = true
	coins += int(item.coins)
	gems += int(item.gems)
	if product_id == "starter_pack":
		for id in inventory:
			inventory[id] = int(inventory[id]) + 3
	print("[TEST PURCHASE] %s" % product_id)
	wallet_changed.emit()
	_save()
	return true


## Records a rating outcome. `asked_level` is the level after which the prompt was shown.
func record_rating(choice: String, asked_level: int, every: int) -> void:
	if choice == "rated" or choice == "never":
		rate_done = true
	else:
		rate_next_level = asked_level + every
	_save()


func _set_state(s: int) -> void:
	state = s
	state_changed.emit(state)


func _save() -> void:
	if not save_enabled:
		return
	var cf := ConfigFile.new()
	cf.set_value("progress", "highest_unlocked", highest_unlocked)
	cf.set_value("progress", "best_stars", best_stars)
	cf.set_value("progress", "levels_played", levels_played)
	cf.set_value("progress", "install_unix", install_unix)
	cf.set_value("wallet", "coins", coins)
	cf.set_value("wallet", "gems", gems)
	cf.set_value("skins", "unlocked", unlocked_skins)
	cf.set_value("skins", "equipped", equipped_skin)
	cf.set_value("themes", "owned", owned_themes)
	cf.set_value("themes", "equipped", equipped_theme)
	cf.set_value("boosters", "inventory", inventory)
	cf.set_value("shop", "payer", payer)
	cf.set_value("shop", "removes_ads", removes_ads)
	cf.set_value("daily", "last_claim", daily_last_claim)
	cf.set_value("daily", "streak", daily_streak)
	cf.set_value("daily", "free_coins_date", free_coins_date)
	cf.set_value("daily", "free_coins_used", free_coins_used)
	cf.set_value("rating", "done", rate_done)
	cf.set_value("rating", "next_level", rate_next_level)
	cf.save(SAVE_PATH)


func _load() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		return
	highest_unlocked = int(cf.get_value("progress", "highest_unlocked", highest_unlocked))
	best_stars = cf.get_value("progress", "best_stars", best_stars)
	levels_played = int(cf.get_value("progress", "levels_played", 0))
	install_unix = float(cf.get_value("progress", "install_unix", 0.0))
	coins = int(cf.get_value("wallet", "coins", coins))
	gems = int(cf.get_value("wallet", "gems", gems))
	unlocked_skins = cf.get_value("skins", "unlocked", unlocked_skins)
	equipped_skin = str(cf.get_value("skins", "equipped", equipped_skin))
	owned_themes = cf.get_value("themes", "owned", owned_themes)
	equipped_theme = str(cf.get_value("themes", "equipped", equipped_theme))
	inventory = cf.get_value("boosters", "inventory", inventory)
	payer = bool(cf.get_value("shop", "payer", false))
	removes_ads = bool(cf.get_value("shop", "removes_ads", false))
	daily_last_claim = str(cf.get_value("daily", "last_claim", ""))
	daily_streak = int(cf.get_value("daily", "streak", 0))
	free_coins_date = str(cf.get_value("daily", "free_coins_date", ""))
	free_coins_used = int(cf.get_value("daily", "free_coins_used", 0))
	rate_done = bool(cf.get_value("rating", "done", false))
	rate_next_level = int(cf.get_value("rating", "next_level", -1))
