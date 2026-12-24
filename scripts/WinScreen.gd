extends CanvasLayer
## Level complete overlay: stars, score, rewards, Claim 2X (rewarded video), Next level,
## Replay and Menu. Uses containers, so every button is centred and evenly spaced.

const UI = preload("res://scripts/UI.gd")

var _title: Label
var _stars: Label
var _details: Label
var _rewards: Label
var _double_btn: Button
var _next_btn: Button
var _replay_btn: Button
var _root: Control
var _rated_this_win := false


func _ready() -> void:
	layer = 20
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)
	UI.fill_screen(_root)
	_root.add_child(UI.full_rect_dim(0.55))

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	box.alignment = BoxContainer.ALIGNMENT_CENTER

	_title = UI.label("LEVEL COMPLETE!", 46, Color("#b8861f"))
	box.add_child(_title)
	_stars = UI.label("", 72, UI.GOLD)
	box.add_child(_stars)
	_details = UI.label("", 28, UI.INK)
	box.add_child(_details)
	_rewards = UI.label("", 30, UI.INK)
	box.add_child(_rewards)

	_double_btn = UI.button("CLAIM 2X (watch video)", UI.GOLD, 28)
	_double_btn.pressed.connect(_on_double)
	box.add_child(_double_btn)
	_next_btn = UI.button("NEXT LEVEL", UI.GREEN, 28)
	_next_btn.pressed.connect(_on_next)
	box.add_child(_next_btn)
	_replay_btn = UI.button("REPLAY", UI.BLUE, 28)
	_replay_btn.pressed.connect(_on_replay)
	box.add_child(_replay_btn)
	var menu_btn := UI.button("MENU", UI.BROWN, 28)
	menu_btn.pressed.connect(GameManager.go_menu)
	box.add_child(menu_btn)

	var card := UI.panel(UI.CREAM, 30)
	card.custom_minimum_size = Vector2(600, 0)
	card.add_child(box)
	_root.add_child(UI.centred(card))


func show_result() -> void:
	var r: Dictionary = GameManager.last_result
	var daily := str(r.get("mode", "level")) == "daily"
	_title.text = "DAILY COMPLETE!" if daily else "LEVEL %d COMPLETE!" % int(r.get("level", 0))
	var stars := int(r.get("stars", 0))
	_stars.text = "" if daily else "★".repeat(stars) + "☆".repeat(3 - stars)
	_stars.visible = not daily
	_details.text = "Score: %s    Moves: %d (par %d)" % [
		str(r.get("score", 0)), int(r.get("moves", 0)), int(r.get("par", 0))]
	_rewards.text = "+%d coins   +%d gems" % [int(r.get("coins", 0)), int(r.get("gems", 0))]
	_double_btn.disabled = false
	_double_btn.text = "CLAIM 2X (watch video)"
	_next_btn.visible = not daily
	_replay_btn.visible = true
	_rated_this_win = false
	_root.visible = true


## Called by Main when the rating prompt was shown for this win. Skips the full-screen ad.
func set_rated(value: bool) -> void:
	_rated_this_win = value


func hide_panel() -> void:
	_root.visible = false


func _on_double() -> void:
	Ads.show_rewarded("double the reward", func():
		if GameManager.claim_double():
			_double_btn.disabled = true
			_double_btn.text = "DOUBLED!"
			_rewards.text = "+%d coins   +%d gems (doubled)" % [
				int(GameManager.last_result.get("coins", 0)) * 2,
				int(GameManager.last_result.get("gems", 0)) * 2])


func _on_next() -> void:
	var level := int(GameManager.last_result.get("level", 1))
	_after_ad(level, func(): GameManager.start_level(level + 1))


func _on_replay() -> void:
	var r: Dictionary = GameManager.last_result
	var level := int(r.get("level", 1))
	if str(r.get("mode", "level")) == "daily":
		_after_ad(level, GameManager.start_daily)
	else:
		_after_ad(level, func(): GameManager.start_level(level))


## Runs `next` after a full-screen ad, unless the rating prompt already took this break.
func _after_ad(level: int, next: Callable) -> void:
	if _rated_this_win:
		next.call()
		return
	Ads.show_interstitial_then(level, next)
