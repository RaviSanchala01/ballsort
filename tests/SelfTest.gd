extends Node
## Headless self-test, run as a scene so autoloads (GameManager, Feedback) exist. Run:
##   godot --headless --path . res://tests/SelfTest.tscn
## Exit code 0 = all checks passed, otherwise the number of failures.

const SortLogic = preload("res://scripts/SortLogic.gd")
const GameManagerScript = preload("res://scripts/GameManager.gd")
const BeadScript = preload("res://scripts/Bead.gd")
const ColumnScript = preload("res://scripts/BeadColumn.gd")
const BoardScript = preload("res://scripts/BoardManager.gd")

var failures := 0


func check(label: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + label)
	if not ok:
		failures += 1


func _ready() -> void:
	# Defer so the tree is idle when the tests add and remove nodes.
	_run.call_deferred()


func _run() -> void:
	_test_rules()
	_test_levels()
	_test_columns()
	_test_economy()
	_test_board()
	print("SELFTEST: %s (%d failure(s))" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(failures)


func _test_rules() -> void:
	var solved := SortLogic.make_solved(3)
	check("solved board is solved", SortLogic.is_solved(solved))
	check("board has one empty string", solved[3].is_empty())
	check("top bead moves onto empty string", SortLogic.move(solved, 0, 3))
	check("move shifts exactly one bead", solved[0].size() == 3 and solved[3].size() == 1)
	check("cannot drop onto a different colour", not SortLogic.can_move(solved, 1, 0))
	check("cannot move from an empty string", not SortLogic.can_move(SortLogic.make_solved(2), 2, 0))
	check("cannot move onto itself", not SortLogic.can_move(solved, 1, 1))
	check("board with a moved bead is not solved", not SortLogic.is_solved(solved))


func _test_levels() -> void:
	var gm = GameManagerScript.new()
	for level in range(1, 11):
		var cfg: Dictionary = gm.level_config(level)
		var a: Dictionary = SortLogic.generate(cfg.colours, cfg.empty_tubes, cfg.seed)
		var b: Dictionary = SortLogic.generate(cfg.colours, cfg.empty_tubes, cfg.seed)
		check("level %d is the same every time" % level, str(a.state) == str(b.state))
		check("level %d starts unsolved" % level, not SortLogic.is_solved(a.state))
		check("level %d is properly mixed, not nearly finished" % level,
			not SortLogic.too_easy(a.state, int(cfg.colours)))
		check("level %d deals every bead" % level, _bead_count(a.state) == int(cfg.colours) * SortLogic.CAPACITY)
		check("level %d has a cord per colour plus the free ones" % level,
			a.state.size() == int(cfg.colours) + int(cfg.empty_tubes))
		# The stored solution must solve the board, move by move.
		var replay: Array = SortLogic.copy(a.state)
		var legal := true
		for m in a.solution:
			if not SortLogic.move(replay, int(m[0]), int(m[1])):
				legal = false
				break
		check("level %d solution is legal move by move" % level, legal)
		check("level %d solution solves the board" % level, legal and SortLogic.is_solved(replay))
		check("level %d solution length equals par" % level, a.solution.size() == a.moves)
		check("level %d takes real work to solve" % level, a.moves >= int(cfg.colours) * 3)
	gm.free()

	# A level must never be generated already solved, nor solvable in a move or two.
	var gm2 = GameManagerScript.new()
	var cfg2: Dictionary = gm2.level_config(1)
	var lvl1: Dictionary = SortLogic.generate(cfg2.colours, cfg2.empty_tubes, cfg2.seed)
	var best: int = SortLogic.solve_min_moves(lvl1.state, 200000)
	check("the solver confirms level 1 is solvable", best > 0)
	check("level 1 needs more than a couple of moves", best > 2)
	check("par is never shorter than the best known solution", best < 0 or best <= lvl1.moves)
	gm2.free()


## Total beads on the board.
func _bead_count(state: Array) -> int:
	var n := 0
	for cord in state:
		n += cord.size()
	return n


func _make_bead(colour: int):
	var bead = BeadScript.new()
	bead.setup(colour, "classic", 0)
	return bead


func _test_columns() -> void:
	var col = ColumnScript.new()
	col.setup(0, 1, "classic", 4)
	check("empty column accepts any colour", col.can_accept(0) and col.can_accept(1))
	check("empty column is not complete", not col.is_complete())
	for i in 3:
		col.push_bead(_make_bead(1), false)
	check("column accepts its own colour on top", col.can_accept(1))
	check("column refuses another colour on top", not col.can_accept(0))
	col.push_bead(_make_bead(1), false)
	check("full column refuses even matching bead", not col.can_accept(1))
	check("full single-colour column matching target is complete", col.is_complete())
	var top = col.pop_top()
	check("pop returns the top bead", top != null and top.color_id == 1)
	check("column is not complete after pop", not col.is_complete())

	# Classic rules: any colour may be collected on any cord.
	var any_cord = ColumnScript.new()
	any_cord.setup(0, -1, "classic", 4)
	for i in 4:
		any_cord.push_bead(_make_bead(1), false)
	check("a full single-colour cord is complete whichever cord it is", any_cord.is_complete())

	var mixed_cord = ColumnScript.new()
	mixed_cord.setup(1, -1, "classic", 4)
	for colour in [1, 1, 2, 1]:
		mixed_cord.push_bead(_make_bead(colour), false)
	check("a full cord of mixed colours is not complete", not mixed_cord.is_complete())

	var wild = ColumnScript.new()
	wild.setup(7, -1, "classic", 4)
	for i in 4:
		wild.push_bead(_make_bead(3), false)
	check("wildcard column completes with any single colour", wild.is_complete())


## Board-level checks: real move code, undo, extra rope, and replaying the stored solution.
func _test_board() -> void:
	GameManager.save_enabled = false
	GameManager.inventory = {"undo": 3, "extra_rope": 1, "freeze": 2, "shuffle": 1}
	GameManager.state = GameManager.State.PLAYING
	var board = BoardScript.new()
	get_tree().root.add_child(board)
	board.setup(1)
	check("level 1 has a cord per colour plus two free ones", board.columns.size() == 5)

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
	check("a legal move exists at the start", from >= 0)
	var before_top: int = board.columns[from].top_colour()
	check("board accepts a legal move", board._move(from, to))
	check("the move is counted", board.moves == 1)
	check("undo puts the bead back", board.undo() and board.columns[from].top_colour() == before_top)
	check("undo spends one undo charge", GameManager.inventory["undo"] == 2)
	check("undo with no history does nothing", not board.undo())

	check("extra rope adds a column", board.add_extra_rope() and board.columns.size() == 6)
	check("extra rope spends its charge", GameManager.inventory["extra_rope"] == 0)
	check("no second extra rope without a charge", not board.add_extra_rope())

	var accepted := true
	for m in board.solution:
		if not board._move(int(m[0]), int(m[1])):
			accepted = false
			break
	check("board accepts the whole stored solution", accepted)
	check("solving the board wins the level", GameManager.state == GameManager.State.WIN)

	get_tree().root.remove_child(board)
	board.free()


func _test_economy() -> void:
	var gm = GameManagerScript.new()
	gm.save_enabled = false
	check("three stars at or under 120% of par", GameManagerScript.stars_for(12, 10) == 3)
	check("two stars at 150% of par", GameManagerScript.stars_for(15, 10) == 2)
	check("one star well over par", GameManagerScript.stars_for(30, 10) == 1)

	var coins_before: int = gm.coins
	gm.current_level = 3
	gm.state = GameManagerScript.State.PLAYING
	gm.finish_level(true, 10, 10, 5.0, 900)
	check("winning pays coins", gm.coins > coins_before)
	check("winning unlocks the next level", gm.highest_unlocked == 4)
	check("winning records stars", gm.best_stars.get(3, 0) == 3)
	check("state is WIN after a win", gm.state == GameManagerScript.State.WIN)

	var coins_after_win: int = gm.coins
	check("claim 2x doubles the reward once", gm.claim_double() and gm.coins > coins_after_win)
	check("claim 2x cannot be used twice", not gm.claim_double())

	gm.state = GameManagerScript.State.PLAYING
	gm.finish_level(false, 5, 10, 0.0, 0)
	check("state is FAIL after time up", gm.state == GameManagerScript.State.FAIL)
	check("first revive is allowed", gm.request_revive())
	check("revive restores playing", gm.state == GameManagerScript.State.PLAYING)
	gm.state = GameManagerScript.State.FAIL
	check("second revive on the same level is refused", not gm.request_revive())

	gm.coins = 100
	check("cannot buy a skin without coins", not gm.buy_skin("sweet_candy") and not gm.owns_skin("sweet_candy"))
	gm.coins = 2000
	check("buy a skin with enough coins", gm.buy_skin("sweet_candy") and gm.owns_skin("sweet_candy"))
	check("equip an owned skin", gm.equip_skin("sweet_candy") and gm.equipped_skin == "sweet_candy")
	check("cannot equip a skin you do not own", not gm.equip_skin("neon_cyber"))

	gm.inventory["undo"] = 1
	check("booster use consumes one charge", gm.use_booster("undo") and gm.inventory["undo"] == 0)
	check("booster with no charges is refused", not gm.use_booster("undo"))
	gm.free()
