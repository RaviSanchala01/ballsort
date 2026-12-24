extends Node
## Ads (autoload "Ads"). Decides when a full-screen ad may show and runs the rewarded flow.
##
## TEST BUILD: the ads are simulated with a full-screen test card, so the rules and
## rewards can be tried on a phone. Real AdMob ads need the AdMob plugin and the
## game's ad unit IDs (see the Project notes). The guard rules are already final.

const UI = preload("res://scripts/UI.gd")
const MIN_GAP_SECONDS := 60.0        # never closer than this, whatever the dashboard says
const MAX_PER_DAY_CAP := 40          # never more than this many full-screen ads a day
const TEST_AD_SECONDS := 3

## AdMob IDs. Release builds use Ball Sort's real units; debug builds use Google's public
## sample units, so testing never earns money and can't break the live units.
const RELEASE_IDS := {
	"app": "ca-app-pub-9516969566846714~9649485534",
	"banner": "ca-app-pub-9516969566846714/6678184757",
	"interstitial": "ca-app-pub-9516969566846714/3105771259",
	"rewarded": "ca-app-pub-9516969566846714/4808222390",
	"app_open": "ca-app-pub-9516969566846714/7608123042",
}
const SAMPLE_IDS := {
	"app": "ca-app-pub-3940256099942544~3347511713",
	"banner": "ca-app-pub-3940256099942544/6300978111",
	"interstitial": "ca-app-pub-3940256099942544/1033173712",
	"rewarded": "ca-app-pub-3940256099942544/5224354917",
	"app_open": "ca-app-pub-3940256099942544/9257395921",
}


## The unit ID to use for `kind` ("banner", "interstitial", "rewarded", "app_open", "app").
static func unit_id(kind: String, debug_build: bool) -> String:
	var table := SAMPLE_IDS if debug_build else RELEASE_IDS
	return table.get(kind, "")

var _last_shown_unix := -1.0e9
var _day := ""
var _shown_today := 0


## Clamps a gap to the studio minimum (the dashboard enforces it too).
static func clamp_gap(seconds: float) -> float:
	return maxf(MIN_GAP_SECONDS, seconds)


static func clamp_daily_cap(n: int) -> int:
	return clampi(n, 0, MAX_PER_DAY_CAP)


## Gap before the next full-screen ad: by install age (new, this week, loyal).
func gap_for(days_installed: int) -> float:
	if days_installed <= 1:
		return clamp_gap(float(LiveOps.int_value("ads.interstitial.gapNew", 120)))
	if days_installed <= 6:
		return clamp_gap(float(LiveOps.int_value("ads.interstitial.gapWeek", 90)))
	return clamp_gap(float(LiveOps.int_value("ads.interstitial.gapLoyal", 60)))


## True when a full-screen ad may show now, after the level number `level` was finished.
func interstitial_due(level: int, now_unix: float) -> bool:
	if not LiveOps.bool_value("ads.interstitial.enabled", true):
		return false
	if GameManager.removes_ads:
		return false
	if GameManager.is_payer() and LiveOps.bool_value("ads.payersNoInterstitials", true):
		return false
	if level < LiveOps.int_value("ads.interstitial.startLevel", 5):
		return false
	if now_unix - _last_shown_unix < gap_for(GameManager.install_days()):
		return false
	var today := Time.get_date_string_from_system(true)
	var cap := clamp_daily_cap(LiveOps.int_value("ads.interstitial.maxPerDay", 40))
	if today == _day and _shown_today >= cap:
		return false
	return true


## Shows a full-screen ad if one is due, then runs `done`. Otherwise runs `done` at once.
func show_interstitial_then(level: int, done: Callable) -> void:
	var now := Time.get_unix_time_from_system()
	if not interstitial_due(level, now):
		done.call()
		return
	_last_shown_unix = now
	var today := Time.get_date_string_from_system(true)
	if today != _day:
		_day = today
		_shown_today = 0
	_shown_today += 1
	print("[TEST AD] full-screen ad shown after level %d" % level)
	_run_card("ADVERTISEMENT", false, done)


## Rewarded video. `on_reward` runs only when the card completes and the player claims.
func show_rewarded(reason: String, on_reward: Callable) -> void:
	print("[TEST AD] rewarded video for: %s" % reason)
	_run_card("Reward video: %s" % reason, true, on_reward)


func _run_card(title: String, rewarded: bool, done: Callable) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 60
	get_tree().root.add_child(layer)

	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.05, 0.08, 0.96)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(bg)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 26)
	var card := UI.panel(UI.CREAM, 28)
	card.custom_minimum_size = Vector2(560, 0)
	card.add_child(box)
	layer.add_child(UI.centred(card))

	box.add_child(UI.label(title, 34, UI.INK))
	box.add_child(UI.label("Test build: real ads come with AdMob", 22, UI.BROWN))
	var button := UI.button("Please wait %d" % TEST_AD_SECONDS, UI.GREY, 28, Vector2(480, 84))
	button.disabled = true
	box.add_child(button)

	for i in TEST_AD_SECONDS:
		await get_tree().create_timer(1.0).timeout
		button.text = "Please wait %d" % (TEST_AD_SECONDS - i - 1) if i < TEST_AD_SECONDS - 1 else ("CLAIM REWARD" if rewarded else "CLOSE")
	button.disabled = false
	button.modulate = Color.WHITE
	button.add_theme_stylebox_override("disabled", UI.box(UI.GREEN))
	button.add_theme_stylebox_override("normal", UI.box(UI.GREEN))
	button.pressed.connect(func():
		layer.queue_free()
		done.call())
