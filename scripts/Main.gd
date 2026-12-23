extends Node2D
## Ball Sort: Classic Timed. Prototype screen: strings, tap-to-move, countdown, win and fail panels.
## Design size is 720 x 1280 (portrait). Ads and purchases are simulated until plugins are added.

const SortLogic = preload("res://scripts/SortLogic.gd")

const BEAD_RADIUS := 26.0
const BEAD_GAP := 58.0
const BASE_Y := 1040.0
const TIME_BONUS := 15.0
const COLOURS := [
	Color("#ff6b6b"), Color("#ffd93d"), Color("#6bcb77"), Color("#4d96ff"),
	Color("#b983ff"), Color("#ff9f43"), Color("#5fd3c8"),
]

var level := 1
var state: Array = []
var par := 0
var moves := 0
var selected := -1
var time_left := 0.0
var time_total := 0.0
var running := false
var won := false
var revived := false
var string_x: Array = []

var label_level: Label
var label_time: Label
var label_moves: Label
var panel: Panel
var panel_text: Label
var btn_primary: Button
var btn_secondary: Button


func _ready() -> void:
	_build_ui()
	start_level(1)


func _build_ui() -> void:
	var hud := CanvasLayer.new()
	add_child(hud)

	label_level = _make_label(hud, Vector2(24, 24), 34)
	label_time = _make_label(hud, Vector2(480, 24), 34)
	label_moves = _make_label(hud, Vector2(24, 1200), 30)

	panel = Panel.new()
	panel.position = Vector2(100, 380)
	panel.size = Vector2(520, 400)
	panel.visible = false
	hud.add_child(panel)

	panel_text = Label.new()
	panel_text.position = Vector2(30, 30)
	panel_text.size = Vector2(460, 150)
	panel_text.add_theme_font_size_override("font_size", 36)
	panel_text.autowrap_mode = TextServer.AUTOWRAP_WORD
	panel.add_child(panel_text)

	btn_primary = Button.new()
	btn_primary.position = Vector2(60, 200)
	btn_primary.size = Vector2(400, 70)
	btn_primary.add_theme_font_size_override("font_size", 30)
	btn_primary.pressed.connect(_on_primary)
	panel.add_child(btn_primary)

	btn_secondary = Button.new()
	btn_secondary.position = Vector2(60, 290)
	btn_secondary.size = Vector2(400, 70)
	btn_secondary.add_theme_font_size_override("font_size", 30)
	btn_secondary.pressed.connect(_on_secondary)
	panel.add_child(btn_secondary)


func _make_label(parent: Node, pos: Vector2, size: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	parent.add_child(l)
	return l


func start_level(n: int) -> void:
	level = n
	var colours := clampi(2 + (n + 1) / 2, 2, 7)
	var built: Dictionary = SortLogic.scramble(colours, 4 * colours + 2 * n, n * 7919)
	state = built.state
	par = built.moves
	moves = 0
	selected = -1
	time_total = par * 2.5 + 12.0
	time_left = time_total
	running = true
	won = false
	revived = false
	panel.visible = false
	_layout_strings()
	_refresh_labels()
	queue_redraw()


func _layout_strings() -> void:
	string_x.clear()
	var spacing := 640.0 / state.size()
	for i in state.size():
		string_x.append(40.0 + spacing * (i + 0.5))


func _process(delta: float) -> void:
	if running:
		time_left -= delta
		if time_left <= 0.0:
			time_left = 0.0
			running = false
			_show_fail()
	_refresh_labels()
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not running:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_tap(_string_at(event.position))
		queue_redraw()


func _string_at(pos: Vector2) -> int:
	for i in string_x.size():
		if absf(pos.x - string_x[i]) < 44.0 and pos.y > BASE_Y - 330.0 and pos.y < BASE_Y + 50.0:
			return i
	return -1


func _tap(idx: int) -> void:
	if idx < 0:
		selected = -1
		return
	if selected < 0:
		if not state[idx].is_empty():
			selected = idx
		return
	if idx == selected:
		selected = -1
		return
	if SortLogic.move(state, selected, idx):
		moves += 1
		selected = -1
		if SortLogic.is_solved(state):
			_show_win()
	else:
		selected = idx if not state[idx].is_empty() else -1


func _stars() -> int:
	if moves <= par:
		return 3
	if moves <= int(par * 1.5):
		return 2
	return 1


func _show_win() -> void:
	running = false
	won = true
	var stars := ""
	for i in _stars():
		stars += "★"
	panel_text.text = "Level clear!  %s\nMoves: %d" % [stars, moves]
	btn_primary.text = "Next level"
	btn_secondary.visible = false
	panel.visible = true


func _show_fail() -> void:
	won = false
	panel_text.text = "Time's up!"
	btn_primary.text = "Try again"
	btn_secondary.visible = not revived
	btn_secondary.text = "+15 seconds (watch video)"
	panel.visible = true


func _on_primary() -> void:
	if won:
		start_level(level + 1)
	else:
		start_level(level)


func _on_secondary() -> void:
	# Simulated rewarded video until the AdMob plugin is added.
	print("[SIMULATED] rewarded video shown, +%d seconds" % int(TIME_BONUS))
	revived = true
	time_left += TIME_BONUS
	running = true
	panel.visible = false


func _refresh_labels() -> void:
	label_level.text = "Level %d" % level
	label_time.text = "%d s" % ceili(time_left)
	label_moves.text = "Moves: %d" % moves


func _draw() -> void:
	# Timer bar
	var frac := time_left / time_total if time_total > 0.0 else 0.0
	var bar_colour := Color("#6bcb77")
	if frac < 0.2:
		bar_colour = Color("#ff6b6b")
	elif frac < 0.4:
		bar_colour = Color("#ffd93d")
	draw_rect(Rect2(24, 90, 672, 22), Color(0, 0, 0, 0.15))
	draw_rect(Rect2(24, 90, 672 * frac, 22), bar_colour)

	var top := BASE_Y - 4.0 * BEAD_GAP - 30.0
	for i in state.size():
		var x: float = string_x[i]
		if i == selected:
			draw_rect(Rect2(x - 44, top - 24, 88, BASE_Y - top + 70), Color(1, 1, 1, 0.25))
		draw_line(Vector2(x, top), Vector2(x, BASE_Y + 30), Color(0.35, 0.25, 0.2, 0.8), 4.0)
		var s: Array = state[i]
		for j in s.size():
			var y := BASE_Y - j * BEAD_GAP
			draw_circle(Vector2(x, y), BEAD_RADIUS, COLOURS[s[j]])
			draw_circle(Vector2(x - 8, y - 8), 6.0, Color(1, 1, 1, 0.5))
		if s.size() == SortLogic.CAPACITY and _is_uniform(s):
			draw_polyline(
				PackedVector2Array([Vector2(x - 14, top - 34), Vector2(x - 4, top - 24), Vector2(x + 14, top - 44)]),
				Color("#6bcb77"), 5.0)


func _is_uniform(s: Array) -> bool:
	for bead in s:
		if bead != s[0]:
			return false
	return true
