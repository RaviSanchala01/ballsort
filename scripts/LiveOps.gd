extends Node
## Snug Live Ops client (autoload "LiveOps"). Follows claude/liveops-connect-a-game.md:
## the game never depends on the server. Built-in defaults always work, the last
## downloaded settings are cached on the phone, and the download has a 5-second timeout.
##
## Resolution order (section 3 of the guide): start from `values`, add matching segments in
## list order, then schedules active today (UTC dates). Firebase A/B overrides are not wired
## yet (no Firebase plugin in Godot yet), so that step is skipped.

signal updated

const GAME := "ballsort"
const BASE_URL := "https://snug-liveops.vercel.app/api/v1/config/%s"
const CACHE_PATH := "user://liveops_cache.json"
const TIMEOUT_SECONDS := 5.0

## Local defaults. Must match the game's own defaults on the dashboard.
const DEFAULTS := {
	"liveops.enabled": true,
	"ads.interstitial.enabled": true,
	"ads.interstitial.startLevel": 3,
	"ads.interstitial.gapNew": 120,
	"ads.interstitial.gapWeek": 90,
	"ads.interstitial.gapLoyal": 60,
	"ads.interstitial.maxPerDay": 40,
	"ads.payersNoInterstitials": true,
	"ads.banner.enabled": true,
	"ads.banner.startLevel": 2,
	"ads.banner.screens": "menus_and_game",
	"ads.appOpen.enabled": true,
	"ads.appOpen.hoursAway": 4,
	"ads.appOpen.startLevel": 3,
	"ads.rewarded.freeCoinsPerDay": 5,
	"economy.videoCoins": 50,
	"economy.coinsPerWin": 100,
	"economy.coinsPerStar": 50,
	"daily.reward": 150,
	"rating.enabled": true,
	"rating.firstLevel": 5,
	"rating.every": 5,
	"rating.minStars": 2,
	"maintenance.enabled": false,
	"maintenance.message": "Back soon. We are updating the puzzles.",
}

var values: Dictionary = DEFAULTS.duplicate()   # resolved values the game reads
var _base: Dictionary = DEFAULTS.duplicate()    # server values before segments and schedules
var version := 0
var _segments: Array = []
var _schedules: Array = []
var _country_tiers: Dictionary = {}
var _http: HTTPRequest
var _busy := false
## Tests switch this off so they never touch the network or the cache.
var network_enabled := true


func _ready() -> void:
	_load_cache()
	_recompute()
	_http = HTTPRequest.new()
	_http.timeout = TIMEOUT_SECONDS
	_http.request_completed.connect(_on_request_completed)
	add_child(_http)


## Asks the server for the newest settings. Silent on failure: the cache or defaults stay in use.
func refresh(channel: String = "live") -> void:
	if _busy or not network_enabled:
		return
	_busy = true
	var url := BASE_URL % GAME
	if channel == "test":
		url += "?channel=test"
	if _http.request(url) != OK:
		_busy = false


## Checks again when the app comes back to the front (the guide's "refresh on resume").
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED:
		refresh()


func _on_request_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_busy = false
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if not (parsed is Dictionary) or int(parsed.get("schema", 0)) != 1:
		return
	_apply_payload(parsed)
	_save_cache(parsed)


func _apply_payload(payload: Dictionary) -> void:
	version = int(payload.get("version", 0))
	_segments = payload.get("segments", [])
	_schedules = payload.get("schedules", [])
	_country_tiers = payload.get("countryTiers", {})
	var merged := DEFAULTS.duplicate()
	var server_values: Dictionary = payload.get("values", {})
	for key in server_values:
		merged[key] = server_values[key]
	_base = merged
	_recompute()


func _recompute() -> void:
	values = resolve(_base, _player_context(), _segments, _schedules, Time.get_date_string_from_system(true))
	updated.emit()


## Pure resolver (no Node access), so tests can check it. `today` is a UTC date "YYYY-MM-DD".
static func resolve(base: Dictionary, ctx: Dictionary, segments: Array, schedules: Array, today: String) -> Dictionary:
	var out := base.duplicate()
	if not bool(out.get("liveops.enabled", true)):
		return DEFAULTS.duplicate()
	for seg in segments:
		if seg is Dictionary and bool(seg.get("enabled", true)) and matches(seg.get("when", {}), ctx):
			var seg_values: Dictionary = seg.get("values", {})
			for key in seg_values:
				out[key] = seg_values[key]
	for sched in schedules:
		if sched is Dictionary and bool(sched.get("enabled", true)):
			var from := str(sched.get("from", ""))
			var to := str(sched.get("to", ""))
			if from <= today and today <= to:
				var sched_values: Dictionary = sched.get("values", {})
				for key in sched_values:
					out[key] = sched_values[key]
	return out


## True when every condition in `when` matches. A missing condition means "any".
static func matches(when: Dictionary, ctx: Dictionary) -> bool:
	if when.has("countryTiers") and not (ctx.get("countryTier", "T3") in when.countryTiers):
		return false
	var days := int(ctx.get("installDays", 0))
	if when.has("installDaysMin") and days < int(when.installDaysMin):
		return false
	if when.has("installDaysMax") and days > int(when.installDaysMax):
		return false
	if when.has("payer"):
		var want_payer: bool = str(when.payer) == "payer"
		if want_payer != bool(ctx.get("payer", false)):
			return false
	if when.has("engagement") and not (ctx.get("engagement", "normal") in when.engagement):
		return false
	var version_code := int(ctx.get("appVersion", 1))
	if when.has("appVersionMin") and version_code < int(when.appVersionMin):
		return false
	if when.has("appVersionMax") and version_code > int(when.appVersionMax):
		return false
	return true


## Country tier for this phone: T1 / T2 from the lists, otherwise T3.
static func tier_for(country: String, tiers: Dictionary) -> String:
	for tier in tiers:
		if country.to_upper() in tiers[tier]:
			return tier
	return "T3"


func _player_context() -> Dictionary:
	var locale := OS.get_locale()
	var country := locale.get_slice("_", 1) if "_" in locale else ""
	var days := GameManager.install_days()
	var engagement := "normal"
	var per_day := float(GameManager.levels_played) / float(days + 1)
	if per_day < 3.0:
		engagement = "light"
	elif per_day >= 15.0:
		engagement = "heavy"
	return {
		"countryTier": tier_for(country, _country_tiers),
		"installDays": days,
		"payer": GameManager.is_payer(),
		"engagement": engagement,
		"appVersion": 1,
	}


func _load_cache() -> void:
	if not FileAccess.file_exists(CACHE_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(CACHE_PATH))
	if parsed is Dictionary and int(parsed.get("schema", 0)) == 1:
		_apply_payload(parsed)


func _save_cache(payload: Dictionary) -> void:
	if not network_enabled:
		return
	var f := FileAccess.open(CACHE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(payload))


## Typed getters. A missing or wrong-type value falls back to `default`.
func int_value(key: String, default: int) -> int:
	var v = values.get(key, default)
	return int(v) if (v is int or v is float) else default


func bool_value(key: String, default: bool) -> bool:
	var v = values.get(key, default)
	return bool(v) if v is bool else default


func string_value(key: String, default: String) -> String:
	var v = values.get(key, default)
	return str(v) if v is String else default


## Test helper: forgets the cache and any server values, so the defaults apply.
func reset_for_tests() -> void:
	network_enabled = false
	if FileAccess.file_exists(CACHE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CACHE_PATH))
	_base = DEFAULTS.duplicate()
	_segments = []
	_schedules = []
	_country_tiers = {}
	version = 0
	_recompute()
