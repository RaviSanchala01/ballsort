extends CanvasLayer
## The in-game HUD, built to match the design: a level pill with stars, a stopwatch and
## timer bar, the coin purse, a combo banner, and the booster tray along the bottom.
##
## Icons are sprites cut from the design mockup; the pills and frames are drawn with
## rounded styleboxes so they scale to any screen. Everything sits inside one full-screen
## Control that passes taps through, so the board below stays playable.

signal time_up
signal booster_pressed(booster: String)

const UI = preload("res://scripts/UI.gd")

const BOOSTERS := [
	["undo", "UNDO", "res://art/icon_undo.png"],
	["extra_rope", "EXTRA ROPE", "res://art/icon_extra_rope.png"],
	["freeze", "FREEZE", "res://art/icon_freeze.png"],
	["shuffle", "SHUFFLE", "res://art/icon_shuffle.png"],
]

const CREAM := Color("#fdf4e3")
const CREAM_DEEP := Color("#f3e4c6")
const INK := Color("#7a4f22")
const EDGE := Color("#e0c79c")
const GOLD := Color("#d8a33a")
const BADGE := Color("#b5762f")
const GREEN := Color("#5ec46a")
const AMBER := Color("#ffb13b")
const RED := Color("#ef5b5b")

var time_limit := 30.0
var time_left := 30.0
var frozen_for := 0.0
var running := false
var level := 1
var progress_done := 0
var progress_total := 1

var _root: Control
var _level_label: Label
var _stars: Array = []
var _timer_label: Label
var _timer_fill: Panel
var _timer_clip: Control
var _coins_label: Label
var _banner: Control
var _banner_label: Label
var _freeze_tint: ColorRect
var _booster_buttons := {}
var _booster_badges := {}
var _banner_tween: Tween
var _flash_t := 0.0


func setup(p_time_limit: float, colours: int, p_level: int) -> void:
	time_limit = p_time_limit
	time_left = p_time_limit
	level = p_level
	progress_total = maxi(colours, 1)
	progress_done = 0
	running = true
	_build()
	refresh_wallet()
	refresh_boosters()
	set_progress(0, progress_total)
	_update_timer_visuals()


# --- building -----------------------------------------------------------------

func _build() -> void:
	_root = UI.screen_root(self)

	_freeze_tint = ColorRect.new()
	_freeze_tint.color = Color(0.45, 0.8, 1.0, 0.16)
	_freeze_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_freeze_tint.visible = false
	_root.add_child(_freeze_tint)
	UI.fill_screen(_freeze_tint)

	_build_top_row()
	_build_banner()
	_build_booster_tray()


## A rounded cream pill with a soft border, used for the level, purse and tray.
func _pill(fill: Color, radius: int, pad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	s.set_border_width_all(3)
	s.border_color = EDGE
	s.shadow_color = Color(0.45, 0.32, 0.15, 0.18)
	s.shadow_size = 6
	s.shadow_offset = Vector2(0, 3)
	return s


func _icon(path: String, height: float) -> TextureRect:
	var r := TextureRect.new()
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path)
		r.texture = tex
		r.custom_minimum_size = Vector2(height * tex.get_width() / float(tex.get_height()), height)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _build_top_row() -> void:
	# Level pill, top left, with the three stars under it.
	var left := VBoxContainer.new()
	left.position = Vector2(20, 18)
	left.add_theme_constant_override("separation", 6)
	_root.add_child(left)

	var level_pill := PanelContainer.new()
	level_pill.add_theme_stylebox_override("panel", _pill(CREAM, 24, 10))
	level_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_level_label = UI.label("LEVEL 1", 26, INK)
	_level_label.custom_minimum_size = Vector2(132, 0)
	level_pill.add_child(_level_label)
	left.add_child(level_pill)

	var star_row := HBoxContainer.new()
	star_row.add_theme_constant_override("separation", 2)
	left.add_child(star_row)
	_stars.clear()
	for i in 3:
		var st := _icon("res://art/star_full.png", 34.0)
		star_row.add_child(st)
		_stars.append(st)

	# Stopwatch and timer bar, centred at the top.
	var timer_row := HBoxContainer.new()
	timer_row.add_theme_constant_override("separation", 6)
	timer_row.position = Vector2(236, 20)
	_root.add_child(timer_row)
	timer_row.add_child(_icon("res://art/icon_timer.png", 56.0))

	var timer_box := Control.new()
	timer_box.custom_minimum_size = Vector2(190, 52)
	timer_row.add_child(timer_box)

	var track := Panel.new()
	var track_style := _pill(Color("#ece0c4"), 26, 0)
	track_style.border_color = GOLD
	track_style.set_border_width_all(4)
	track.add_theme_stylebox_override("panel", track_style)
	track.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	timer_box.add_child(track)

	_timer_clip = Control.new()
	_timer_clip.clip_contents = true
	_timer_clip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_timer_clip.offset_left = 4
	_timer_clip.offset_top = 4
	_timer_clip.offset_right = -4
	_timer_clip.offset_bottom = -4
	_timer_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timer_box.add_child(_timer_clip)

	_timer_fill = Panel.new()
	var fill_style := StyleBoxFlat.new()
	fill_style.bg_color = GREEN
	fill_style.set_corner_radius_all(22)
	_timer_fill.add_theme_stylebox_override("panel", fill_style)
	_timer_fill.size = Vector2(182, 44)
	_timer_clip.add_child(_timer_fill)

	_timer_label = UI.label("0:30", 28, Color.WHITE)
	_timer_label.add_theme_color_override("font_outline_color", Color(0.3, 0.2, 0.05, 0.85))
	_timer_label.add_theme_constant_override("outline_size", 5)
	_timer_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_timer_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_timer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timer_box.add_child(_timer_label)

	# Settings and the coin purse, top right.
	var right := VBoxContainer.new()
	right.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	right.offset_left = -170
	right.offset_right = -16
	right.offset_top = 16
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_theme_constant_override("separation", 8)
	_root.add_child(right)

	var gear := Button.new()
	gear.custom_minimum_size = Vector2(52, 52)
	gear.size_flags_horizontal = Control.SIZE_SHRINK_END
	gear.tooltip_text = "Back to the menu"
	var clear := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "focus"]:
		gear.add_theme_stylebox_override(state, clear)
	gear.pressed.connect(GameManager.go_menu)
	var cog := Control.new()
	cog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cog.draw.connect(func(): _draw_cog(cog))
	gear.add_child(cog)
	right.add_child(gear)

	var purse := PanelContainer.new()
	purse.add_theme_stylebox_override("panel", _pill(CREAM, 22, 8))
	purse.size_flags_horizontal = Control.SIZE_SHRINK_END
	var purse_row := HBoxContainer.new()
	purse_row.add_theme_constant_override("separation", 6)
	purse.add_child(purse_row)
	_coins_label = UI.label("0", 24, INK, HORIZONTAL_ALIGNMENT_RIGHT)
	_coins_label.custom_minimum_size = Vector2(76, 0)
	purse_row.add_child(_coins_label)
	purse_row.add_child(_coin_dot())
	right.add_child(purse)


## Settings cog, drawn rather than cut from the mockup so it stays crisp at any size.
func _draw_cog(c: Control) -> void:
	var mid := c.size / 2.0
	var r := minf(mid.x, mid.y) - 3.0
	var body := Color("#c9a86f")
	var edge := Color("#9a7638")
	for i in 8:
		var a := TAU * float(i) / 8.0
		var dir := Vector2(cos(a), sin(a))
		var side := Vector2(-dir.y, dir.x) * (r * 0.22)
		c.draw_colored_polygon(PackedVector2Array([
			mid + dir * r + side, mid + dir * r - side,
			mid + dir * (r * 0.62) - side * 1.5, mid + dir * (r * 0.62) + side * 1.5]), edge)
	c.draw_circle(mid, r * 0.74, edge)
	c.draw_circle(mid, r * 0.64, body)
	c.draw_circle(mid, r * 0.26, edge)


## Small gold coin drawn in code, to sit beside the purse total.
func _coin_dot() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(28, 28)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		c.draw_circle(Vector2(14, 14), 13.0, Color("#b8821f"))
		c.draw_circle(Vector2(14, 14), 11.0, Color("#f2c243"))
		c.draw_circle(Vector2(10, 10), 3.5, Color(1, 1, 1, 0.65)))
	return c


func _build_banner() -> void:
	_banner = PanelContainer.new()
	_banner.add_theme_stylebox_override("panel", _pill(CREAM, 26, 12))
	_banner.visible = false
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.pivot_offset = Vector2(170, 26)
	_banner.position = Vector2(140, 150)
	_banner_label = UI.label("", 26, INK)
	_banner_label.custom_minimum_size = Vector2(320, 0)
	_banner.add_child(_banner_label)
	_root.add_child(_banner)


func _build_booster_tray() -> void:
	var tray := PanelContainer.new()
	tray.add_theme_stylebox_override("panel", _pill(CREAM_DEEP, 28, 10))
	tray.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	tray.offset_left = 16
	tray.offset_right = -16
	var banner := Ads.banner_space("game")      # banner sits under the tray
	tray.offset_top = -150 - banner
	tray.offset_bottom = -22 - banner
	_root.add_child(tray)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	tray.add_child(row)

	for entry in BOOSTERS:
		var id: String = entry[0]
		var button := Button.new()
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(0, 108)
		var face := _pill(CREAM, 20, 4)
		button.add_theme_stylebox_override("normal", face)
		button.add_theme_stylebox_override("hover", _pill(CREAM.lightened(0.04), 20, 4))
		button.add_theme_stylebox_override("pressed", _pill(CREAM_DEEP, 20, 4))
		button.add_theme_stylebox_override("focus", face)
		var off := _pill(Color("#e7ddcb"), 20, 4)
		button.add_theme_stylebox_override("disabled", off)
		button.pressed.connect(func(): booster_pressed.emit(id))
		row.add_child(button)

		var stack := VBoxContainer.new()
		stack.alignment = BoxContainer.ALIGNMENT_CENTER
		stack.add_theme_constant_override("separation", 2)
		stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(stack)

		var icon := _icon(entry[2], 46.0)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		stack.add_child(icon)
		var caption := UI.label(entry[1], 17, INK)
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stack.add_child(caption)

		# Count badge, top right of the button.
		var badge := Label.new()
		badge.text = "0"
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.add_theme_font_size_override("font_size", 19)
		badge.add_theme_color_override("font_color", Color.WHITE)
		var badge_style := StyleBoxFlat.new()
		badge_style.bg_color = BADGE
		badge_style.set_corner_radius_all(16)
		badge_style.set_border_width_all(2)
		badge_style.border_color = Color("#8d5a20")
		badge.add_theme_stylebox_override("normal", badge_style)
		badge.custom_minimum_size = Vector2(32, 32)
		badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		badge.offset_left = -34
		badge.offset_top = -10
		badge.offset_right = -2
		badge.offset_bottom = 22
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(badge)

		_booster_buttons[id] = button
		_booster_badges[id] = badge


# --- running ------------------------------------------------------------------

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
	if _timer_label == null:
		return
	var frac := clampf(time_left / time_limit, 0.0, 1.0) if time_limit > 0.0 else 0.0
	var colour := GREEN
	if frac < 0.5:
		colour = AMBER
	if frac < 0.2:
		colour = RED                              # flashes below a fifth left
	var style: StyleBoxFlat = _timer_fill.get_theme_stylebox("panel")
	style.bg_color = colour
	_timer_fill.size = Vector2(maxf(_timer_clip.size.x, 1.0) * frac, maxf(_timer_clip.size.y, 1.0))
	_timer_fill.modulate.a = 0.55 + 0.45 * sin(_flash_t * 10.0) if (frac < 0.2 and frozen_for <= 0.0) else 1.0
	var seconds := ceili(time_left)
	_timer_label.text = "%d:%02d" % [seconds / 60, seconds % 60]
	_freeze_tint.visible = frozen_for > 0.0
	_level_label.text = "LEVEL %d" % level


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
	# One star per third of the cords finished.
	var filled := mini(3, ceili(3.0 * float(progress_done) / float(progress_total)))
	for i in _stars.size():
		_stars[i].modulate = Color.WHITE if i < filled else Color("#a08457")


func show_combo(combo: int, points: int) -> void:
	show_banner("%dx COMBO!   +%d pts" % [combo, points])


func show_banner(text: String) -> void:
	_banner_label.text = text
	_banner.visible = true
	_banner.modulate.a = 1.0
	_banner.scale = Vector2(0.6, 0.6)
	if _banner_tween and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_tween = create_tween()
	# Bouncy pop-in (TRANS_BACK), then a short hold and a fade.
	_banner_tween.tween_property(_banner, "scale", Vector2(1.08, 1.08), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_property(_banner, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_SINE)
	_banner_tween.tween_interval(0.9)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.35)


func refresh_wallet() -> void:
	_coins_label.text = _format_int(GameManager.coins)


func refresh_boosters() -> void:
	for entry in BOOSTERS:
		var id: String = entry[0]
		var count := int(GameManager.inventory.get(id, 0))
		_booster_buttons[id].disabled = count <= 0
		_booster_badges[id].text = str(count)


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
