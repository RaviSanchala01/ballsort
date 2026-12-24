extends Node
## Runs the real Main scene, starts level 1 and sends tap and drag events through the viewport.
## Run: godot --headless --path . res://tests/IntegrationTest.tscn
## Exit code = number of failed checks.

const MainScript = preload("res://scripts/Main.gd")

var failures := 0
var _board: Node = null


func check(label: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + label)
	if not ok:
		failures += 1


func _ready() -> void:
	# Defer so the tree is idle when the scene is added.
	_run.call_deferred()


func _run() -> void:
	LiveOps.reset_for_tests()
	GameManager.save_enabled = false
	GameManager.inventory = {"undo": 3, "extra_rope": 1, "freeze": 2, "shuffle": 1}
	var main = MainScript.new()
	add_child(main)
	await _frames(2)

	GameManager.start_level(1)
	# Cords slide into place over 0.3 s; wait for the layout tween before tapping.
	await get_tree().create_timer(0.6).timeout
	var board = main._board
	_board = board
	check("starting a level builds the board", board != null and board.columns.size() == 4)
	check("the board is in the tree", board != null and board.is_inside_tree())

	# Tap-to-move: tap a source cord, then a legal destination cord.
	var from := -1
	var to := -1
	for i in board.columns.size():
		var colour: int = board.columns[i].top_colour()
		if colour < 0:
			continue
		for j in board.columns.size():
			if j != i and board.columns[j].can_accept(colour):
				from = i
				to = j
				break
		if from >= 0:
			break
	check("a legal pair of cords exists", from >= 0)
	var before := int(board.moves)
	await _tap(board.columns[from].position + Vector2(0, 500))
	check("first tap selects the source cord", board.selected == from)
	await _tap(board.columns[to].position + Vector2(0, 500))
	check("second tap moves the bead", board.moves == before + 1)
	await _frames(30)

	# Drag-and-drop: drag the top bead of a cord onto a legal destination.
	var drag_from := -1
	var drag_to := -1
	for i in board.columns.size():
		var colour2: int = board.columns[i].top_colour()
		if colour2 < 0:
			continue
		for j in board.columns.size():
			if j != i and board.columns[j].can_accept(colour2):
				drag_from = i
				drag_to = j
				break
		if drag_from >= 0:
			break
	check("a legal drag exists", drag_from >= 0)
	var before_drag := int(board.moves)
	var start: Vector2 = board.columns[drag_from].position + Vector2(0, 500)
	await _press(start)
	await _motion(start + Vector2(0, -60))
	await _motion(board.columns[drag_to].position + Vector2(0, 300))
	check("ghost target is found while dragging", board._ghost_target == drag_to)
	await _release(board.columns[drag_to].position + Vector2(0, 300))
	check("releasing on a valid cord moves the bead", board.moves == before_drag + 1)
	await _frames(30)

	# Booster: undo through the board's booster entry point.
	var undo_before := int(GameManager.inventory["undo"])
	board._on_booster("undo")
	check("undo booster spends a charge", int(GameManager.inventory["undo"]) == undo_before - 1)

	# Let the HUD run for a while so the timer and visuals update without errors.
	await _frames(120)
	check("timer runs down during play", board.ui.time_left < board.ui.time_limit)

	print("INTEGRATION: %s (%d failure(s))" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(failures)


func _mouse(pressed: bool, pos: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = pos
	# Headless viewports rescale pushed positions, so deliver the event to the board directly.
	if _board != null:
		_board._unhandled_input(ev)


func _motion(pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.relative = Vector2.ZERO
	# Headless viewports rescale pushed positions, so deliver the event to the board directly.
	if _board != null:
		_board._unhandled_input(ev)
	await _frames(2)


func _tap(pos: Vector2) -> void:
	_mouse(true, pos)
	await _frames(1)
	_mouse(false, pos)
	await _frames(3)


func _press(pos: Vector2) -> void:
	_mouse(true, pos)
	await _frames(1)


func _release(pos: Vector2) -> void:
	_mouse(false, pos)
	await _frames(3)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
