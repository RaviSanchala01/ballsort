extends CanvasLayer
## Gameplay HUD: level and star progress, countdown timer (green -> amber -> flashing red),
## combo banner, coins and the four booster buttons. Holds no game rules; it reports
## time-up and booster presses to the board.

signal time_up
signal booster_pressed(booster: String)

const DESIGN_WIDTH := 720.0
const BOOSTERS := [
	["undo", "UNDO"], ["extra_rope", "EXTRA ROPE"], ["freeze", "FREEZE"], ["shuffle", "SHUFFLE"],
]
const STAR_COLOUR := Color("#ffd93d")
const UI = preload("res://scripts/UI.gd")

var time_limit := 30.0
var time_left := 30.0
var frozen_for := 0.0
var running := false
var level := 1
var progress_done := 0
var progress_total := 1

var _level_label: Label
var _progress_label: Label
var _timer_label: Label
var _bar_fill: ColorRect
var _coins_label: Label
var _banner: Label
var _freeze_tint: ColorRect
var _booster_buttons := {}
var _root: Control
var _banner_tween: Tween
var _flash_t := 0.0


## Builds the HUD and starts the clock. `colours` is the number of target strings.
func setup(p_time_limit: float, colours: int, p_level: int) -> void:
	time_limit = p_time_limit
	time_left = p_time_limit
	level = p_level
	progress_total = maxi(colours, 1)
	frozen_for = 0.0
	_build()
	running = true
	refresh_wallet()
	refresh_boosters()
	set_progress(0, progress_total)


func _build() -> void:
	# Everything lives inside a full-screen Control so the HUD is sized correctly
	# even before the viewport reports its real size (Android).
	_root = UI.screen_root(self)

	# Freeze tint sits behind the rest of the HUD.
	_freeze_tint = ColorRect.new()
	_freeze_tint.color = Color(0.6, 0.85, 1.0, 0.12)
	_freeze_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_freeze_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_freeze_tint.visible = false
	_root.add_child(_freeze_tint)

	_level_label = _label(Vector2(24, 22), 34, Color("#5a3d1e"))
	_progress_label = _label(Vector2(24, 62), 26, STAR_COLOUR.darkened(0.3))
	_timer_label = _label(Vector2(300, 18), 34, Color("#5a3d1e"))
	_timer_label.size.x = 120.0

	var bar_bg := ColorRect.new()
	bar_bg.color = Color(0, 0, 0, 0.15)
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_bg.position = Vector2(24, 96)
	bar_bg.size = Vector2(DESIGN_WIDTH - 48.0, 22)
	_root.add_child(bar_bg)
	_bar_fill = ColorRect.new()
	_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_fill.position = bar_bg.position
	_bar_fill.size = bar_bg.size
	_root.add_child(_bar_fill)

	_coins_label = _label(Vector2(520, 18), 30, Color("#5a3d1e"))
	_coins_label.size.x = 180.0
	_coins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	_banner = _label(Vector2(0, 170), 40, Color("#ffffff"))
	_banner.size.x = DESIGN_WIDTH
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.pivot_offset = Vector2(DESIGN_WIDTH / 2.0, 20)
	_banner.visible = false

	# Booster bar: four equal buttons, centred, a fixed margin from each side and the bottom.
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	margin.offset_top = -132.0
	margin.offset_bottom = -40.0
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	_root.add_child(margin)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	margin.add_child(bar)
	for pair in BOOSTERS:
		var id: String = pair[0]
		var btn := UI.button(pair[1], UI.BLUE, 22, Vector2(150, 92))
		btn.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		btn.pressed.connect(func(): booster_pressed.emit(id))
		bar.add_child(btn)
		_booster_buttons[id] = btn


func _label(pos: Vector2, font_size: int, colour: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", colour)
	_root.add_child(l)
	return l


func _process(delta: float) -> void:
	if running:
		if frozen_for > 0.0:
			frozen_for = maxf(frozen_for - delta, 0.0)
		else:
			time_left -= delta
		if time_left <= 0.0:
			time_left = 0.0
			stop()
			time_up.emit()
	_flash_t += delta
	_update_timer_visuals()


func _update_timer_visuals() -> void:
	if _level_label == null:
		return
	var frac := clampf(time_left / time_limit, 0.0, 1.0) if time_limit > 0.0 else 0.0
	_bar_fill.size.x = (DESIGN_WIDTH - 48.0) * frac
	var colour := Color("#4fbf6a")               # green
	if frac < 0.5:
		colour = Color("#ffb13b")                # amber
	if frac < 0.2:
		colour = Color("#ff5b5b")                # red, flashing below
	_bar_fill.color = colour
	_bar_fill.modulate.a = 0.55 + 0.45 * sin(_flash_t * 10.0) if (frac < 0.2 and frozen_for <= 0.0) else 1.0
	_timer_label.text = "%d s" % ceili(time_left)
	_timer_label.add_theme_color_override("font_color", colour.darkened(0.2))
	_freeze_tint.visible = frozen_for > 0.0
	_level_label.text = "Level %d" % level


func stop() -> void:
	running = false


## Adds time (revive). Extends the bar's full length if needed and restarts the clock.
func add_time(seconds: float) -> void:
	time_left += seconds
	time_limit = maxf(time_limit, time_left)
	running = true


## Freezes the countdown for `seconds`. Freezes stack.
func freeze(seconds: float) -> void:
	frozen_for += seconds


func set_progress(done: int, total: int) -> void:
	progress_done = done
	progress_total = maxi(total, 1)
	# Three stars fill one per third of the strings completed.
	var filled := mini(3, ceili(3.0 * float(progress_done) / float(progress_total)))
	var stars := ""
	for i in 3:
		stars += "★" if i < filled else "☆"
	_progress_label.text = stars


func show_combo(combo: int, points: int) -> void:
	show_banner("%dx COMBO!  +%d pts" % [combo, points])


func show_banner(text: String) -> void:
	_banner.text = text
	_banner.visible = true
	_banner.modulate.a = 1.0
	_banner.scale = Vector2(0.6, 0.6)
	if _banner_tween and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_tween = create_tween()
	# Bouncy pop-in (TRANS_BACK), then a short hold and a fade.
	_banner_tween.tween_property(_banner, "scale", Vector2(1.1, 1.1), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_property(_banner, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_SINE)
	_banner_tween.tween_interval(0.9)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.35)


func refresh_wallet() -> void:
	_coins_label.text = "%s coins" % _format_int(GameManager.coins)


func refresh_boosters() -> void:
	for pair in BOOSTERS:
		var id: String = pair[0]
		var btn: Button = _booster_buttons[id]
		var count := int(GameManager.inventory.get(id, 0))
		btn.text = "%s\n%d left" % [pair[1], count]
		btn.disabled = count <= 0


static func _format_int(n: int) -> String:
	var s := str(n)
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return out
