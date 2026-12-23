extends Node
## Global game state (autoload "GameManager"): menu / playing / win / fail,
## coins, gems, skins, boosters, level progress and saving.
##
## Ads and purchases are simulated here until the Android plugins are added.

signal state_changed(new_state: int)
signal level_started(level: int)
signal revive_granted(seconds: float)
signal wallet_changed

enum State { MENU, PLAYING, WIN, FAIL }

const SAVE_PATH := "user://save.cfg"
const MAP_LEVELS := 24
const REVIVES_PER_LEVEL := 1
const REVIVE_SECONDS := 15.0

## Shop catalogue. Only these three skins have colours so far.
const SKINS := {
	"classic": {"name": "Classic Crystal", "price": 0, "currency": "coins"},
	"sweet_candy": {"name": "Sweet Candy", "price": 1500, "currency": "coins"},
	"neon_cyber": {"name": "Neon Cyber", "price": 80, "currency": "gems"},
}
const BOOSTER_START := {"undo": 3, "extra_rope": 1, "freeze": 2, "shuffle": 1}

## Set false in tests so they never write the save file.
var save_enabled := true

var state: int = State.MENU
var current_level := 1
var highest_unlocked := 1
var best_stars := {}          # level (int) -> stars (int)
var coins := 500
var gems := 20
var unlocked_skins := ["classic"]
var equipped_skin := "classic"
var inventory := BOOSTER_START.duplicate()
var last_result := {}
var revives_used := 0
var _claimed_double := false


func _ready() -> void:
	_load()


## Level recipe. Levels get more colours as the number goes up.
func level_config(n: int) -> Dictionary:
	var colours := clampi(2 + (n + 1) / 2, 2, 7)
	return {"colours": colours, "scramble_moves": 4 * colours + 2 * n, "seed": n * 7919}


## Stars from moves compared with the best known move count (par).
static func stars_for(moves: int, par: int) -> int:
	if float(moves) <= par * 1.2:
		return 3
	if float(moves) <= par * 1.8:
		return 2
	return 1


func go_menu() -> void:
	_set_state(State.MENU)


func start_level(n: int) -> void:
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
		stars = stars_for(moves, par)
		coin_reward = 100 + stars * 50
		gem_reward = stars * 5
		add_coins(coin_reward)
		add_gems(gem_reward)
		best_stars[current_level] = maxi(int(best_stars.get(current_level, 0)), stars)
		highest_unlocked = maxi(highest_unlocked, current_level + 1)
	last_result = {
		"won": won, "level": current_level, "stars": stars, "moves": moves, "par": par,
		"time_left": time_left, "score": score, "coins": coin_reward, "gems": gem_reward,
	}
	_claimed_double = false
	_set_state(State.WIN if won else State.FAIL)


## Rewarded "claim 2x": pays the level reward a second time (simulated video).
func claim_double() -> bool:
	if state != State.WIN or _claimed_double:
		return false
	_claimed_double = true
	print("[SIMULATED] rewarded video shown, reward doubled")
	add_coins(int(last_result.get("coins", 0)))
	add_gems(int(last_result.get("gems", 0)))
	_save()
	return true


## Rewarded revive after time runs out (simulated video). Once per level.
func request_revive() -> bool:
	if state != State.FAIL or revives_used >= REVIVES_PER_LEVEL:
		return false
	revives_used += 1
	print("[SIMULATED] rewarded video shown, +%d seconds" % int(REVIVE_SECONDS))
	state = State.PLAYING
	revive_granted.emit(REVIVE_SECONDS)
	state_changed.emit(state)
	return true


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


func owns_skin(id: String) -> bool:
	return id in unlocked_skins


func buy_skin(id: String) -> bool:
	if owns_skin(id) or not SKINS.has(id):
		return false
	var item: Dictionary = SKINS[id]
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


func _set_state(s: int) -> void:
	state = s
	state_changed.emit(state)


func _save() -> void:
	if not save_enabled:
		return
	var cf := ConfigFile.new()
	cf.set_value("progress", "highest_unlocked", highest_unlocked)
	cf.set_value("progress", "best_stars", best_stars)
	cf.set_value("wallet", "coins", coins)
	cf.set_value("wallet", "gems", gems)
	cf.set_value("skins", "unlocked", unlocked_skins)
	cf.set_value("skins", "equipped", equipped_skin)
	cf.set_value("boosters", "inventory", inventory)
	cf.save(SAVE_PATH)


func _load() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		return
	highest_unlocked = int(cf.get_value("progress", "highest_unlocked", highest_unlocked))
	best_stars = cf.get_value("progress", "best_stars", best_stars)
	coins = int(cf.get_value("wallet", "coins", coins))
	gems = int(cf.get_value("wallet", "gems", gems))
	unlocked_skins = cf.get_value("skins", "unlocked", unlocked_skins)
	equipped_skin = str(cf.get_value("skins", "equipped", equipped_skin))
	inventory = cf.get_value("boosters", "inventory", inventory)
