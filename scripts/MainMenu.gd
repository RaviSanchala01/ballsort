extends Control
## Main menu: top bar (level, coins, gems), a zigzag level path, and a bottom bar with
## PLAY and the tabs Map, Daily and Shop. Daily and Shop open as full-screen panels.

const UI = preload("res://scripts/UI.gd")
const ShopScript = preload("res://scripts/ShopScreen.gd")
const DailyScript = preload("res://scripts/DailyScreen.gd")

const LOGO_PATH := "res://art/logo.png"
const LOGO_WIDTH := 320.0
const NODE_SPACING := 150.0
const NODE_DIAMETER := 104.0
const PATH_X := 360.0
const PATH_SWING := 170.0

var _level_label: Label
var _coins_label: Label
var _gems_label: Label
var _map_scroll: ScrollContainer
var _map_canvas: Control
var _play_btn: Button
var _shop
var _daily
var _logo_bottom := 100.0
var _bottom_box: VBoxContainer
var _level_nodes := {}
var _star_labels := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	GameManager.wallet_changed.connect(refresh)
	GameManager.state_changed.connect(_on_state)
	refresh()
	_scroll_to_current.call_deferred()


func _build() -> void:
	_build_top_bar()
	_build_logo()
	_build_map()
	_build_bottom_bar()
	# Overlays come last so they sit above the bars.
	_shop = ShopScript.new()
	add_child(_shop)
	_daily = DailyScript.new()
	add_child(_daily)
	_shop.closed.connect(_show_map)
	_daily.closed.connect(_show_map)


func _build_top_bar() -> void:
	var bar := HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.offset_top = 20.0
	bar.offset_bottom = 84.0
	bar.offset_left = 20.0
	bar.offset_right = -20.0
	add_child(bar)
	_level_label = UI.label("", 34, UI.INK, HORIZONTAL_ALIGNMENT_LEFT)
	_level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(_level_label)
	_coins_label = _pill(bar, UI.GOLD)
	_gems_label = _pill(bar, UI.PURPLE)


func _pill(parent: Control, colour: Color) -> Label:
	var p := UI.panel(colour, 26)
	p.add_theme_stylebox_override("panel", UI.box(colour, 26))
	var l := UI.label("", 28, Color.WHITE)
	l.custom_minimum_size = Vector2(170, 0)
	p.add_child(l)
	parent.add_child(p)
	return l


## The title plaque sits above the level path.
func _build_logo() -> void:
	if not ResourceLoader.exists(LOGO_PATH):
		return
	var tex: Texture2D = load(LOGO_PATH)
	var logo := TextureRect.new()
	logo.texture = tex
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var height := LOGO_WIDTH * tex.get_height() / float(tex.get_width())
	logo.position = Vector2((720.0 - LOGO_WIDTH) / 2.0, 92.0)
	logo.size = Vector2(LOGO_WIDTH, height)
	_logo_bottom = logo.position.y + height
	add_child(logo)


func _build_map() -> void:
	_map_scroll = ScrollContainer.new()
	_map_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map_scroll.offset_top = _logo_bottom + 12.0
	_map_scroll.offset_bottom = -250.0
	_map_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_map_scroll)

	var height := GameManager.MAP_LEVELS * NODE_SPACING + 240.0
	_map_canvas = Control.new()
	_map_canvas.custom_minimum_size = Vector2(720, height)
	_map_scroll.add_child(_map_canvas)
	_map_canvas.draw.connect(_draw_path)

	for n in range(1, GameManager.MAP_LEVELS + 1):
		var c := _node_centre(n)
		var btn := UI.circle(str(n), UI.BLUE, NODE_DIAMETER, false)
		btn.position = c - Vector2(NODE_DIAMETER, NODE_DIAMETER) / 2.0
		btn.pressed.connect(func(): GameManager.start_level(n))
		_map_canvas.add_child(btn)
		_level_nodes[n] = btn
		var stars := UI.label("", 26, UI.GOLD.darkened(0.2))
		stars.position = c + Vector2(-80, NODE_DIAMETER / 2.0 + 2)
		stars.size = Vector2(160, 34)
		_map_canvas.add_child(stars)
		_star_labels[n] = stars


## Level n sits higher on the path than level n-1, swinging left and right.
func _node_centre(n: int) -> Vector2:
	var i := n - 1
	var x := PATH_X + PATH_SWING * sin(float(i) * PI / 2.0)
	var y := _map_canvas.custom_minimum_size.y - 130.0 - float(i) * NODE_SPACING
	return Vector2(x, y)


func _draw_path() -> void:
	var points := PackedVector2Array()
	for n in range(1, GameManager.MAP_LEVELS + 1):
		points.append(_node_centre(n))
	_draw_clouds()
	# Rope path: dark edge, warm body, then short twist marks along it.
	_map_canvas.draw_polyline(points, Color("#7a4d1e"), 20.0, true)
	_map_canvas.draw_polyline(points, Color("#c99a55"), 14.0, true)
	for k in range(points.size() - 1):
		var a: Vector2 = points[k]
		var b: Vector2 = points[k + 1]
		var d := (b - a).normalized()
		var nrm := Vector2(-d.y, d.x)
		var length := a.distance_to(b)
		var t := 10.0
		while t < length:
			var p := a + d * t
			_map_canvas.draw_line(p - nrm * 6.0 - d * 4.0, p + nrm * 6.0 + d * 4.0, Color("#8d5f2c"), 3.0, true)
			t += 16.0
	_map_canvas.draw_polyline(points, Color(1, 0.95, 0.8, 0.35), 3.0, true)


## Soft clouds drifting beside the path, placed the same way every time.
func _draw_clouds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var h := _map_canvas.custom_minimum_size.y
	var y := 120.0
	while y < h:
		var left := rng.randf() < 0.5
		var x := rng.randf_range(40, 170) if left else rng.randf_range(550, 680)
		var sc := rng.randf_range(0.7, 1.2)
		var col := Color(1, 1, 1, 0.55)
		for blob in [Vector3(0, 0, 34), Vector3(-34, 10, 24), Vector3(34, 10, 26), Vector3(14, -16, 26), Vector3(-14, -10, 22)]:
			_map_canvas.draw_circle(Vector2(x + blob.x * sc, y + blob.y * sc), blob.z * sc, col)
		y += rng.randf_range(260, 380)


func _build_bottom_bar() -> void:
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	box.offset_top = -230.0
	box.offset_bottom = -24.0
	_bottom_box = box
	box.offset_left = 40.0
	box.offset_right = -40.0
	box.add_theme_constant_override("separation", 16)
	add_child(box)

	_play_btn = UI.button("PLAY", UI.GREEN, 36, Vector2(600, 100))
	_play_btn.pressed.connect(func(): GameManager.start_level(GameManager.highest_unlocked))
	box.add_child(_play_btn)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 12)
	box.add_child(tabs)
	var map_tab := UI.button("MAP", UI.BROWN, 26, Vector2(190, 80))
	map_tab.pressed.connect(_show_map)
	tabs.add_child(map_tab)
	var daily_tab := UI.button("DAILY", UI.PURPLE, 26, Vector2(190, 80))
	daily_tab.pressed.connect(_show_daily)
	tabs.add_child(daily_tab)
	var shop_tab := UI.button("SHOP", UI.GOLD, 26, Vector2(190, 80))
	shop_tab.pressed.connect(_show_shop)
	tabs.add_child(shop_tab)


func _on_state(s: int) -> void:
	if s == GameManager.State.MENU:
		_shop.close()
		_daily.close()
	refresh()


func _show_map() -> void:
	_shop.close()
	_daily.close()
	refresh()


func _show_shop() -> void:
	_shop.open()


func _show_daily() -> void:
	_daily.open()


func _scroll_to_current() -> void:
	if _map_scroll == null:
		return
	var y := _node_centre(GameManager.highest_unlocked).y
	_map_scroll.scroll_vertical = int(maxf(0.0, y - 420.0))


## Updates counters, the level path (locked levels are disabled) and the PLAY label.
func refresh() -> void:
	if _coins_label == null:
		return
	_level_label.text = "Level %d" % GameManager.highest_unlocked
	_coins_label.text = "%s coins" % _format(GameManager.coins)
	_gems_label.text = "%s gems" % _format(GameManager.gems)
	for n in _level_nodes:
		var unlocked: bool = n <= GameManager.highest_unlocked
		var stars: int = int(GameManager.best_stars.get(n, 0))
		var hard: bool = n % 5 == 0
		var fill := UI.GREY
		if unlocked:
			fill = UI.GOLD if stars > 0 else (UI.RED if hard else UI.BLUE)
		var old: Button = _level_nodes[n]
		var current: bool = n == GameManager.highest_unlocked
		var btn := UI.circle(str(n), fill, NODE_DIAMETER, current)
		btn.position = old.position
		btn.disabled = not unlocked
		btn.pressed.connect(func(): GameManager.start_level(n))
		_map_canvas.add_child(btn)
		old.queue_free()
		_level_nodes[n] = btn
		var text := ""
		for i in 3:
			text += "★" if i < stars else "☆"
		_star_labels[n].text = text if unlocked else ""
	_play_btn.text = "PLAY LEVEL %d" % GameManager.highest_unlocked
	if _bottom_box:
		# Lift the buttons when a banner is on screen.
		var reserve := Ads.banner_space("menu")
		_bottom_box.offset_top = -230.0 - reserve
		_bottom_box.offset_bottom = -24.0 - reserve
	if _map_scroll:
		_map_scroll.offset_bottom = -250.0 - Ads.banner_space("menu")


static func _format(n: int) -> String:
	var s := str(n)
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return out
