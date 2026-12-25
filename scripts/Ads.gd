extends Node
## Ads (autoload "Ads"). Decides when a full-screen ad may show and runs the rewarded flow.
##
## On a phone the real AdMob ads come from the "SnugAds" Android plugin (admob_plugin/).
## Anywhere that plugin is missing (the editor, the tests, a desktop build) the same flow runs
## against a simple test card, so the game is always playable and testable.
##
## The rules live here, never in the plugin: when an ad may show, the minimum gap and the
## daily cap are enforced in game code, as the studio guide requires.

const UI = preload("res://scripts/UI.gd")

const MIN_GAP_SECONDS := 60.0        # never closer than this, whatever the dashboard says
const MAX_PER_DAY_CAP := 40          # never more than this many full-screen ads a day
const TEST_AD_SECONDS := 3
const SIGNAL_TIMEOUT := 30.0         # if the SDK never answers, let the player carry on
const SDK_START_DELAY := 1.5         # seconds after launch before the ads SDK is started
const BANNER_DP := 62.0              # tallest anchored banner on a phone, in Android dp
const BANNER_RESERVE := 124.0        # fallback space (design units) when the screen density is unknown
const COVER_SECONDS := 2.5           # longest the "ad is opening" cover stays up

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

var _last_shown_unix := -1.0e9
var _day := ""
var _shown_today := 0
var _native: Object = null
var _ads_ready := false
var _pending: Callable = Callable()
var _pending_id := 0
var _away_since := -1.0              # -1 until the player has left the app once
var _banner_screen := ""


## Nothing touches the ads SDK while the game is starting. Showing the menu comes first;
## the SDK is started a moment later, so a slow or failing SDK can never freeze startup.
func _ready() -> void:
	_start_sdk.call_deferred()


func _start_sdk() -> void:
	await get_tree().create_timer(SDK_START_DELAY).timeout
	if not Engine.has_singleton("SnugAds"):
		return                      # editor, tests or a desktop build: test cards are used
	_native = Engine.get_singleton("SnugAds")
	_native.connect("ads_ready", _on_ads_ready)
	_native.connect("interstitial_closed", _on_interstitial_done)
	_native.connect("interstitial_failed", func(_msg): _on_interstitial_done())
	_native.connect("reward_closed", _on_reward_closed)
	_native.connect("reward_failed", func(_msg): _on_reward_closed(false))
	_native.initializeAds()


## The SDK is up. Only now may ads be fetched: asking earlier can hang the app.
func _on_ads_ready() -> void:
	_ads_ready = true
	_preload_all()
	update_banner(_banner_screen)


## Remembers when the player left, and offers an app-open ad when they come back.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_away_since = Time.get_unix_time_from_system()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_maybe_app_open()


## The unit ID to use for `kind` ("banner", "interstitial", "rewarded", "app_open", "app").
static func unit_id(kind: String, debug_build: bool) -> String:
	var table := SAMPLE_IDS if debug_build else RELEASE_IDS
	return table.get(kind, "")


func _unit(kind: String) -> String:
	return unit_id(kind, OS.is_debug_build())


func _preload_all() -> void:
	if _native == null or not _ads_ready:
		return
	_native.loadInterstitial(_unit("interstitial"))
	_native.loadRewarded(_unit("rewarded"))
	_native.loadAppOpen(_unit("app_open"))


# --- Banner -------------------------------------------------------------------

## True when a banner belongs on `screen` ("menu", "shop", "game").
## The dashboard keeps banners off the board unless it says menus_and_game.
func banner_allowed(screen: String) -> bool:
	if GameManager.removes_ads or not LiveOps.bool_value("ads.banner.enabled", true):
		return false
	if GameManager.highest_unlocked < LiveOps.int_value("ads.banner.startLevel", 2):
		return false
	if screen == "game":
		return LiveOps.string_value("ads.banner.screens", "menus_and_game") == "menus_and_game"
	return screen != ""


## Shows or hides the banner for the screen the player is on.
func update_banner(screen: String) -> void:
	_banner_screen = screen
	if _native == null or not _ads_ready:
		return
	if banner_allowed(screen):
		_native.showBanner(_unit("banner"))
	else:
		_native.hideBanner()


## Space a screen should keep free at the bottom, so a banner covers nothing.
func banner_space(screen: String) -> float:
	return banner_reserve() if banner_allowed(screen) else 0.0


## Banner height in design units (720 wide). A banner is up to 62 dp tall, and how many
## design units a dp covers depends on the phone's width, so this is worked out per phone.
static func banner_reserve() -> float:
	var dpi := DisplayServer.screen_get_dpi()
	var width_px := float(DisplayServer.window_get_size().x)
	if dpi <= 0 or width_px <= 0.0 or OS.get_name() != "Android":
		return BANNER_RESERVE
	var width_dp := width_px / (float(dpi) / 160.0)
	return clampf(BANNER_DP * 720.0 / width_dp, 90.0, 140.0) + 6.0


# --- App open -----------------------------------------------------------------

## Whether an app-open ad may show. `away_seconds` below zero means the player has not
## left the app yet, so this is a first launch and no ad shows.
static func app_open_allowed(away_seconds: float, hours_needed: float, level: int,
		start_level: int, enabled: bool, no_ads: bool) -> bool:
	if no_ads or not enabled or away_seconds < 0.0 or level < start_level:
		return false
	return away_seconds >= hours_needed * 3600.0


func _maybe_app_open() -> void:
	if _native == null or not _ads_ready:
		return
	var away := -1.0 if _away_since < 0.0 else Time.get_unix_time_from_system() - _away_since
	var ok := app_open_allowed(away, float(LiveOps.int_value("ads.appOpen.hoursAway", 4)),
		GameManager.highest_unlocked, LiveOps.int_value("ads.appOpen.startLevel", 3),
		LiveOps.bool_value("ads.appOpen.enabled", true), GameManager.removes_ads)
	if ok and _native.isAppOpenReady():
		_count_shown()
		_native.showAppOpen()
	_native.loadAppOpen(_unit("app_open"))


## True when real AdMob ads are loaded and usable on this build.
func has_real_ads() -> bool:
	return _native != null and _ads_ready


# --- Rules --------------------------------------------------------------------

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
	if level < LiveOps.int_value("ads.interstitial.startLevel", 3):
		return false
	if now_unix - _last_shown_unix < gap_for(GameManager.install_days()):
		return false
	var today := Time.get_date_string_from_system(true)
	var cap := clamp_daily_cap(LiveOps.int_value("ads.interstitial.maxPerDay", 40))
	if today == _day and _shown_today >= cap:
		return false
	return true


func _count_shown() -> void:
	_last_shown_unix = Time.get_unix_time_from_system()
	var today := Time.get_date_string_from_system(true)
	if today != _day:
		_day = today
		_shown_today = 0
	_shown_today += 1


# --- Full-screen ads ----------------------------------------------------------

## Shows a full-screen ad if one is due, then runs `done`. Otherwise runs `done` at once.
func show_interstitial_then(level: int, done: Callable) -> void:
	if not interstitial_due(level, Time.get_unix_time_from_system()):
		done.call()
		return
	if _native != null:
		if not _ads_ready:
			done.call()
			return
		if not _native.isInterstitialReady():
			# Nothing loaded yet: never make the player wait, just fetch one for next time.
			_native.loadInterstitial(_unit("interstitial"))
			done.call()
			return
		_count_shown()
		_arm(done)
		_show_cover("Advertisement")
		if not _native.showInterstitial():
			_fire()
		return
	_count_shown()
	_run_card("ADVERTISEMENT", false, done)


## Rewarded video. `on_reward` runs only when the video completes and the reward is earned.
func show_rewarded(reason: String, on_reward: Callable) -> void:
	if _native != null:
		if not _ads_ready:
			_notice("Videos are still loading. Please try again in a moment.")
			return
		if not _native.isRewardedReady():
			_native.loadRewarded(_unit("rewarded"))
			_notice("No video is ready just now. Please try again in a moment.")
			return
		_arm(on_reward)
		_show_cover("Loading video...")
		if not _native.showRewarded():
			_disarm()
			_notice("The video could not be shown.")
		return
	_run_card("Reward video: %s" % reason, true, on_reward)


## Remembers the callback for the next ad signal, with a timeout so play never stalls.
func _arm(done: Callable) -> void:
	_pending = done
	_pending_id += 1
	var id := _pending_id
	get_tree().create_timer(SIGNAL_TIMEOUT).timeout.connect(func():
		if _pending_id == id:
			_fire())


## Forgets the armed callback without running it (no ad shown, so no reward).
func _disarm() -> void:
	_pending = Callable()
	_pending_id += 1
	_hide_cover()


var _cover: CanvasLayer = null

## Covers the game the moment an ad is tapped, so the tap answers at once while Android
## opens the ad (that takes about a second on most phones). Removed when the ad closes,
## or after COVER_SECONDS, whichever is first.
func _show_cover(text: String) -> void:
	_hide_cover()
	_cover = CanvasLayer.new()
	_cover.layer = 70
	get_tree().root.add_child(_cover)
	var root := UI.screen_root(_cover)
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.04, 0.06, 0.9)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(bg)
	root.add_child(UI.centred(UI.label(text, 34, Color.WHITE)))
	var mine := _cover
	get_tree().create_timer(COVER_SECONDS).timeout.connect(func():
		if _cover == mine:
			_hide_cover())


func _hide_cover() -> void:
	if _cover and is_instance_valid(_cover):
		_cover.queue_free()
	_cover = null


## Runs the armed callback once, if it is still armed.
func _fire() -> void:
	var callback := _pending
	_disarm()
	_hide_cover()
	if callback.is_valid():
		callback.call()


func _on_interstitial_done() -> void:
	_fire()
	if _native:
		_native.loadInterstitial(_unit("interstitial"))


func _on_reward_closed(earned: bool) -> void:
	if earned:
		_fire()
	else:
		_disarm()
	if _native:
		_native.loadRewarded(_unit("rewarded"))


# --- Test card (used when the Android ad plugin is not present) ----------------

## Small message panel, for when a real video is not ready.
func _notice(message: String) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 60
	get_tree().root.add_child(layer)
	var root := UI.screen_root(layer)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 22)
	box.add_child(UI.label(message, 26, UI.INK))
	var ok := UI.button("OK", UI.BLUE, 28, Vector2(360, 80))
	ok.pressed.connect(func(): layer.queue_free())
	box.add_child(ok)
	var card := UI.panel(UI.CREAM, 28)
	card.custom_minimum_size = Vector2(540, 0)
	card.add_child(box)
	root.add_child(UI.centred(card))


func _run_card(title: String, rewarded: bool, done: Callable) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 60
	get_tree().root.add_child(layer)
	var root := UI.screen_root(layer)

	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.05, 0.08, 0.96)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(bg)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 26)
	var card := UI.panel(UI.CREAM, 28)
	card.custom_minimum_size = Vector2(560, 0)
	card.add_child(box)
	root.add_child(UI.centred(card))

	box.add_child(UI.label(title, 34, UI.INK))
	box.add_child(UI.label("Test build: real ads come with AdMob", 22, UI.BROWN))
	var button := UI.button("Please wait %d" % TEST_AD_SECONDS, UI.GREY, 28, Vector2(480, 84))
	button.disabled = true
	box.add_child(button)

	for i in TEST_AD_SECONDS:
		await get_tree().create_timer(1.0).timeout
		button.text = "Please wait %d" % (TEST_AD_SECONDS - i - 1) if i < TEST_AD_SECONDS - 1 else ("CLAIM REWARD" if rewarded else "CLOSE")
	button.disabled = false
	button.add_theme_stylebox_override("disabled", UI.box(UI.GREEN))
	button.add_theme_stylebox_override("normal", UI.box(UI.GREEN))
	button.pressed.connect(func():
		layer.queue_free()
		done.call())
