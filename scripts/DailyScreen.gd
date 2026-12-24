extends Control
## Daily challenge: one puzzle per day (the same for everyone), a seven-day login calendar
## and a streak counter. Claim the login reward once a day, then play today's puzzle.

signal closed

var _root_box: VBoxContainer

const UI = preload("res://scripts/UI.gd")
const Catalog = preload("res://scripts/Catalog.gd")

var _streak_label: Label
var _calendar: GridContainer
var _claim_btn: Button
var _play_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var bg := ColorRect.new()
	bg.color = Color("#f3e3c9")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 40.0
	root.offset_right = -40.0
	root.offset_top = 60.0
	root.offset_bottom = -60.0
	_root_box = root
	root.add_theme_constant_override("separation", 22)
	add_child(root)

	root.add_child(UI.label("DAILY CHALLENGE", 44, UI.INK))
	root.add_child(UI.label("Today's puzzle is the same for every player.", 24, UI.BROWN))
	_streak_label = UI.label("", 30, UI.PURPLE)
	root.add_child(_streak_label)

	_calendar = GridContainer.new()
	_calendar.columns = 4
	_calendar.add_theme_constant_override("h_separation", 10)
	_calendar.add_theme_constant_override("v_separation", 14)
	root.add_child(_calendar)

	_claim_btn = UI.button("CLAIM TODAY'S REWARD", UI.GOLD, 28, Vector2(600, 96))
	_claim_btn.pressed.connect(_on_claim)
	root.add_child(_claim_btn)
	_play_btn = UI.button("PLAY TODAY'S PUZZLE", UI.GREEN, 28, Vector2(600, 96))
	_play_btn.pressed.connect(func(): GameManager.start_daily())
	root.add_child(_play_btn)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(spacer)

	var back := UI.button("BACK", UI.BROWN, 30, Vector2(600, 90))
	back.pressed.connect(func():
		close()
		closed.emit())
	root.add_child(back)

	GameManager.wallet_changed.connect(refresh)


func open() -> void:
	visible = true
	if _root_box:
		_root_box.offset_bottom = -60.0 - Ads.banner_space("menu")   # clear of the banner
	refresh()


func close() -> void:
	visible = false


func refresh() -> void:
	if _calendar == null:
		return
	var preview := GameManager.daily_login_preview()
	_streak_label.text = "Streak: %d day%s" % [GameManager.daily_streak, "" if GameManager.daily_streak == 1 else "s"]
	for child in _calendar.get_children():
		child.queue_free()
	var rewards: Array = LiveOps.values.get("login.rewards", Catalog.LOGIN_REWARDS)
	for day in rewards.size():
		_calendar.add_child(_day_card(day + 1, int(rewards[day]), preview))
	_claim_btn.disabled = bool(preview.claimed)
	_claim_btn.text = "COLLECTED TODAY" if preview.claimed else "CLAIM TODAY'S REWARD"


func _day_card(day: int, coins: int, preview: Dictionary) -> PanelContainer:
	var today_index := int(preview.day)
	var done := day < today_index or (day == today_index and bool(preview.claimed))
	var is_today := day == today_index and not bool(preview.claimed)
	var fill := UI.CREAM
	if done:
		fill = Color("#cdeccf")
	elif is_today:
		fill = Color("#ffe59a")
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UI.box(fill, 22))
	card.custom_minimum_size = Vector2(150, 130)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(box)
	box.add_child(UI.label("Day %d" % day, 22, UI.BROWN))
	box.add_child(UI.label("+%d" % coins, 30, UI.INK))
	box.add_child(UI.label("done" if done else ("today" if is_today else ""), 20, UI.BROWN))
	return card


func _on_claim() -> void:
	GameManager.claim_daily_login()
	refresh()
