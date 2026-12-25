extends Node2D

const UI = preload("res://scripts/UI.gd")
## Gameplay controller. Builds the ropes for a level, handles tap-to-move and drag-and-drop
## (with a ghost preview), validates moves, keeps the undo history, runs combos and boosters,
## and reports win / fail to GameManager.

const BeadScript = preload("res://scripts/Bead.gd")
const ColumnScript = preload("res://scripts/BeadColumn.gd")
const GameplayUIScript = preload("res://scripts/GameplayUI.gd")
const SortLogic = preload("res://scripts/SortLogic.gd")

const ROD_FRACTION := 0.205        # where the rod hangs, as a share of screen height
const FLOOR_FRACTION := 0.80       # where the lowest bead sits
const DRAG_THRESHOLD := 14.0       # px before a press counts as a drag
const COMBO_WINDOW := 2.5          # seconds between good placements that keep a combo alive
const MAX_EXTRA_ROPES := 2
const POINTS_PER_GOOD := 50
const POINTS_PER_COMBO_STEP := 25
const POINTS_PER_STRING := 150
const FREEZE_SECONDS := 8.0
const SECONDS_PER_PAR_MOVE := 2.5
const BASE_SECONDS := 12.0

var level := 1
var skin := "classic"
var colours := 3
var par := 0
var time_limit := 30.0
var moves := 0
var score := 0
var combo := 0
var last_good_time := -100.0
var columns: Array = []
var history: Array = []           # {"from": int, "to": int}, newest last
var solution: Array = []          # [from, to] pairs that solve the level (used by tests)
var extra_ropes := 0
var spacing := 80.0
var rod_y := 326.0                 # set from the screen height in setup()
var top_y := 340.0
var cord_bottom := 660.0
var bead_radius := 30.0
var ended := false
var selected := -1

var ui

var _pending_press := false
var _press_pos := Vector2.ZERO
var _press_col := -1
var _dragging := false
var _drag_from := -1
var _drag_bead = null
var _ghost_target := -1


func _ready() -> void:
	GameManager.revive_granted.connect(_on_revive)


func _exit_tree() -> void:
	if GameManager.revive_granted.is_connected(_on_revive):
		GameManager.revive_granted.disconnect(_on_revive)


## Hangs the rod and sizes the cords to the screen, so the board fills the space
## between the HUD and the booster tray on any phone shape.
func _measure_screen() -> void:
	var height := get_viewport_rect().size.y
	if height < 100.0:
		height = 1280.0
	var banner := Ads.banner_space("game")
	rod_y = height * ROD_FRACTION
	top_y = rod_y + 16.0
	cord_bottom = (height - banner) * FLOOR_FRACTION - top_y


## Builds the level. Call after the board is in the scene tree.
func setup(p_level: int) -> void:
	level = p_level
	_measure_screen()
	var cfg: Dictionary = GameManager.config_for_current(level)
	colours = int(cfg.colours)
	skin = GameManager.equipped_skin
	# Beads grow to fill the space between cords, so boards with fewer cords read
	# as chunky as the design rather than leaving gaps.
	bead_radius = clampf(672.0 / float(colours + int(cfg.empty_tubes)) * 0.46, 28.0, 38.0)
	var built: Dictionary = SortLogic.generate(colours, int(cfg.empty_tubes), int(cfg.seed))
	par = int(built.moves)
	solution = built.solution
	time_limit = (par * SECONDS_PER_PAR_MOVE + BASE_SECONDS) * float(cfg.get("time_factor", 1.0))

	var state: Array = built.state
	for i in state.size():
		# Every cord accepts every colour, as in classic ball sort.
		var col = ColumnScript.new()
		add_child(col)
		col.setup(i, -1, skin, SortLogic.CAPACITY, cord_bottom)
		col.bead_gap = bead_radius * 2.2
		for c in state[i]:
			var bead = BeadScript.new()
			bead.set_radius(bead_radius)
			bead.setup(int(c), skin, i)
			col.push_bead(bead, false)
		columns.append(col)
	_layout(false)

	ui = GameplayUIScript.new()
	add_child(ui)
	ui.setup(time_limit, colours, level)
	ui.time_up.connect(_on_time_up)
	ui.booster_pressed.connect(_on_booster)
	_refresh_progress()
	queue_redraw()


# --- Layout -----------------------------------------------------------------

func _layout(animated: bool) -> void:
	var n := columns.size()
	spacing = 672.0 / float(n)
	for i in n:
		var col = columns[i]
		col.index = i
		var x := 24.0 + spacing * (float(i) + 0.5)
		var target_pos := Vector2(x, top_y)
		if animated:
			var tween := create_tween()
			tween.tween_property(col, "position", target_pos, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		else:
			col.position = target_pos
		for b in col.beads:
			b.current_column = i


## Which column is under a screen point (board local = screen), or -1.
func _column_at(pos: Vector2) -> int:
	if pos.y < rod_y - 10.0 or pos.y > top_y + cord_bottom + 60.0:
		return -1
	for i in columns.size():
		if absf(pos.x - columns[i].position.x) <= spacing * 0.5:
			return i
	return -1


# --- Input --------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if ended:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_on_press(event.position)
		else:
			_on_release(event.position)
	elif event is InputEventMouseMotion and _pending_press:
		_on_drag(event.position)


func _on_press(pos: Vector2) -> void:
	_pending_press = true
	_press_pos = pos
	_press_col = _column_at(pos)
	_dragging = false


func _on_drag(pos: Vector2) -> void:
	if not _dragging:
		if _press_col < 0 or pos.distance_to(_press_pos) < DRAG_THRESHOLD:
			return
		var top = columns[_press_col].top_bead()
		if top == null:
			return
		_dragging = true
		_drag_from = _press_col
		_drag_bead = top
		_deselect()
		_drag_bead.z_index = 10
		_drag_bead.set_hovered(true)
		columns[_drag_from].sway(0.05)
	# Lift the bead above the finger so it stays visible.
	_drag_bead.global_position = pos + Vector2(0, -44)
	_ghost_target = _best_target(_drag_from, _drag_bead.color_id, pos.x)
	for i in columns.size():
		columns[i].set_highlight(i == _ghost_target)
	queue_redraw()


func _on_release(pos: Vector2) -> void:
	if not _pending_press:
		return
	_pending_press = false
	if _dragging:
		_finish_drag()
	else:
		_tap(pos)


func _finish_drag() -> void:
	_dragging = false
	var from := _drag_from
	var bead = _drag_bead
	var target := _ghost_target
	_drag_bead = null
	_ghost_target = -1
	for col in columns:
		col.set_highlight(false)
	bead.z_index = 0
	bead.set_hovered(false)
	if target < 0 or not _move(from, target):
		# Snap back to the top slot of the original cord.
		var src = columns[from]
		var tween: Tween = bead.move_to(src.slot_position(src.beads.size() - 1))
		tween.finished.connect(func(): src.sway(0.03))
		Feedback.vibrate(8)
	queue_redraw()


func _tap(pos: Vector2) -> void:
	var c := _column_at(pos)
	if selected < 0:
		if c >= 0 and columns[c].top_bead() != null:
			_select(c)
		return
	if c == selected:
		_deselect()
		return
	if c >= 0 and _move(selected, c):
		return
	if c >= 0 and columns[c].top_bead() != null:
		_select(c)          # switch to another non-empty cord
		return
	# Tapped empty space: auto-move to the best matching cord.
	var colour: int = columns[selected].top_colour()
	var auto := _best_target(selected, colour, -1.0)
	if auto >= 0 and _move(selected, auto):
		return
	_deselect()
	Feedback.vibrate(8)     # nothing valid there


func _select(c: int) -> void:
	_deselect()
	selected = c
	var top = columns[c].top_bead()
	if top:
		top.set_selected(true)
	columns[c].sway(0.04)


func _deselect() -> void:
	if selected >= 0 and selected < columns.size():
		var top = columns[selected].top_bead()
		if top:
			top.set_selected(false)
	selected = -1


## Best column for a bead of `colour`, not `from`. With x >= 0 (dragging) picks the nearest;
## with x < 0 (tap-to-auto-move) prefers a matching cord over an empty one.
func _best_target(from: int, colour: int, x: float) -> int:
	var best := -1
	var best_score := INF
	for i in columns.size():
		if i == from or not columns[i].can_accept(colour):
			continue
		var s: float
		if x >= 0.0:
			s = absf(columns[i].position.x - x)
			if s > spacing * 0.7:
				continue
		else:
			s = 0.0 if columns[i].top_colour() == colour else 1.0
			s += float(i) * 0.001
		if s < best_score:
			best_score = s
			best = i
	return best


# --- Moves, undo and scoring ----------------------------------------------------

func _move(from: int, to: int) -> bool:
	if ended or from == to or from < 0 or to < 0:
		return false
	var src = columns[from]
	var dst = columns[to]
	var colour: int = src.top_colour()
	if colour < 0 or not dst.can_accept(colour):
		return false
	_deselect()
	var good: bool = dst.top_colour() == colour     # landed on the same colour
	var bead = src.pop_top()
	dst.push_bead(bead, true)
	history.append({"from": from, "to": to})
	moves += 1
	Feedback.vibrate(12)
	if good:
		_register_good_placement(dst.position + dst.slot_position(dst.beads.size() - 1))
	else:
		combo = 0
	src.sway(0.03)
	if dst.is_complete() and not dst.celebrated:
		_on_string_complete(dst)
	_refresh_progress()
	if _all_done():
		_win()
	return true


func _register_good_placement(at: Vector2) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	combo = combo + 1 if now - last_good_time <= COMBO_WINDOW else 1
	last_good_time = now
	var points := POINTS_PER_GOOD
	if combo >= 2:
		points += POINTS_PER_COMBO_STEP * combo
		ui.show_combo(combo, points)
	score += points
	Feedback.chime(combo)
	_float_score(points, at)


## "+50" that rises from the bead and fades, as in the design.
func _float_score(points: int, at: Vector2) -> void:
	var tag := Label.new()
	tag.text = "+%d" % points
	UI.style_text(tag, 34, Color("#ffe27a"), Color("#8a5a14"), 7)
	tag.position = at + Vector2(-34, -bead_radius - 30)
	tag.size = Vector2(68, 40)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.z_index = 10
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tag)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(tag, "position:y", tag.position.y - 70.0, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(tag, "modulate:a", 0.0, 0.8).set_delay(0.25)
	tw.chain().tween_callback(tag.queue_free)


func _on_string_complete(col) -> void:
	col.celebrate()
	score += POINTS_PER_STRING
	Feedback.vibrate(35)
	ui.show_banner("String complete!  +%d pts" % POINTS_PER_STRING)


## Undo the last move. Costs one undo booster. Does not take back score.
func undo() -> bool:
	if ended or history.is_empty():
		return false
	if not GameManager.use_booster("undo"):
		return false
	var h: Dictionary = history.pop_back()
	var dst = columns[int(h.to)]
	var src = columns[int(h.from)]
	var bead = dst.pop_top()
	src.push_bead(bead, true)
	dst.celebrated = false
	src.celebrated = false
	moves = maxi(moves - 1, 0)
	combo = 0
	_refresh_progress()
	return true


func add_extra_rope() -> bool:
	if ended or extra_ropes >= MAX_EXTRA_ROPES or not GameManager.use_booster("extra_rope"):
		return false
	extra_ropes += 1
	var col = ColumnScript.new()
	add_child(col)
	col.setup(columns.size(), -1, skin, SortLogic.CAPACITY, cord_bottom)
	col.bead_gap = bead_radius * 2.2
	columns.append(col)
	_layout(true)
	return true


## Shuffle reorders the unfinished cords on the rod. It moves ropes, not beads, so the
## puzzle stays solvable. Undo history is cleared because column positions change.
func shuffle_strings() -> bool:
	if ended:
		return false
	var slots := []
	for i in columns.size():
		if not columns[i].is_complete():
			slots.append(i)
	if slots.size() < 2:
		return false
	if not GameManager.use_booster("shuffle"):
		return false
	var objs := []
	for s in slots:
		objs.append(columns[s])
	objs.shuffle()
	for k in slots.size():
		columns[slots[k]] = objs[k]
	history.clear()
	_deselect()
	_layout(true)
	return true


func _on_booster(booster: String) -> void:
	match booster:
		"undo": undo()
		"extra_rope": add_extra_rope()
		"freeze":
			if not ended and GameManager.use_booster("freeze"):
				ui.freeze(FREEZE_SECONDS)
		"shuffle": shuffle_strings()
	ui.refresh_boosters()


# --- Level end -------------------------------------------------------------------

## Finished when every cord is either empty or holds four beads of one colour.
func _all_done() -> bool:
	for col in columns:
		if not col.beads.is_empty() and not col.is_complete():
			return false
	return true


func _refresh_progress() -> void:
	var done := 0
	for col in columns:
		if col.is_complete():
			done += 1
	ui.set_progress(done, colours)


func _win() -> void:
	ended = true
	ui.stop()
	GameManager.finish_level(true, moves, par, ui.time_left, score)


func _on_time_up() -> void:
	if ended:
		return
	ended = true
	GameManager.finish_level(false, moves, par, 0.0, score)


func _on_revive(seconds: float) -> void:
	ended = false
	ui.add_time(seconds)
	ui.refresh_wallet()


# --- Drawing ----------------------------------------------------------------------

## Soft light rays fanning out behind the board, plus a few glowing specks, like the
## warm lit backdrop in the design. Drawn once per redraw; very cheap.
func _draw_atmosphere() -> void:
	var h := get_viewport_rect().size.y
	var centre := Vector2(360, h * 0.42)
	var rays := 14
	for i in rays:
		if i % 2 == 1:
			continue
		var a0 := TAU * float(i) / float(rays)
		var a1 := TAU * float(i + 1) / float(rays)
		draw_colored_polygon(PackedVector2Array([centre,
			centre + Vector2(cos(a0), sin(a0)) * 1400.0,
			centre + Vector2(cos(a1), sin(a1)) * 1400.0]), Color(1, 1, 1, 0.11))
	draw_circle(centre, 260.0, Color(1, 0.97, 0.88, 0.10))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242                     # same specks every time
	for i in 16:
		var p := Vector2(rng.randf_range(20, 700), rng.randf_range(h * 0.12, h * 0.85))
		draw_circle(p, rng.randf_range(3.0, 9.0), Color(1, 1, 1, rng.randf_range(0.18, 0.38)))

func _draw() -> void:
	_draw_atmosphere()
	# Brass rod with turned ends, as in the design.
	var brass := Color("#c08f33")
	draw_line(Vector2(30, rod_y), Vector2(690, rod_y), brass.darkened(0.22), 22.0)
	draw_line(Vector2(30, rod_y), Vector2(690, rod_y), brass, 17.0)
	draw_line(Vector2(30, rod_y - 5), Vector2(690, rod_y - 5), Color("#f6dd92"), 4.0)
	for end_x in [26.0, 694.0]:
		draw_circle(Vector2(end_x, rod_y), 19.0, brass.darkened(0.25))
		draw_circle(Vector2(end_x, rod_y), 15.0, brass)
		draw_circle(Vector2(end_x - 4.0, rod_y - 5.0), 5.0, Color(1, 1, 1, 0.45))
	# Ghost preview: where the dragged bead would land.
	if _dragging and _ghost_target >= 0 and _drag_bead != null:
		var col = columns[_ghost_target]
		var slot: Vector2 = col.position + col.slot_position(col.beads.size())
		var c: Color = BeadScript.colour_for(skin, _drag_bead.color_id)
		draw_circle(slot, BeadScript.RADIUS, Color(c.r, c.g, c.b, 0.3))
