extends SceneTree
## Headless self-test. Run:
##   godot --headless --path . -s res://tests/SelfTest.gd
## Exit code 0 = all checks passed, otherwise the number of failures.

const SortLogic = preload("res://scripts/SortLogic.gd")

var failures := 0


func check(label: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + label)
	if not ok:
		failures += 1


func colours_for_level(level: int) -> int:
	return clampi(2 + (level + 1) / 2, 2, 7)


func _init() -> void:
	# Rules
	var solved := SortLogic.make_solved(3)
	check("solved board is solved", SortLogic.is_solved(solved))
	check("board has one empty string", solved[3].is_empty())
	check("top bead moves onto empty string", SortLogic.move(solved, 0, 3))
	check("move shifts exactly one bead", solved[0].size() == 3 and solved[3].size() == 1)
	check("cannot drop onto a different colour", not SortLogic.can_move(solved, 1, 0))
	check("cannot move from an empty string", not SortLogic.can_move(SortLogic.make_solved(2), 2, 0))
	check("cannot move onto itself", not SortLogic.can_move(solved, 1, 1))
	check("board with a moved bead is not solved", not SortLogic.is_solved(solved))

	# Levels: deterministic, unsolved at the start, and solvable
	for level in range(1, 11):
		var colours := colours_for_level(level)
		var a: Dictionary = SortLogic.scramble(colours, 4 * colours + 2 * level, level * 7919)
		var b: Dictionary = SortLogic.scramble(colours, 4 * colours + 2 * level, level * 7919)
		check("level %d is the same every time" % level, str(a.state) == str(b.state))
		check("level %d starts unsolved" % level, not SortLogic.is_solved(a.state))

	for level in [1, 2]:
		var colours := colours_for_level(level)
		var sc: Dictionary = SortLogic.scramble(colours, 4 * colours + 2 * level, level * 7919)
		var best: int = SortLogic.solve_min_moves(sc.state, 300000)
		check("level %d solver finds a solution" % level, best >= 0)
		check("level %d solution is no longer than the scramble" % level, best <= sc.moves)

	print("SELFTEST: %s (%d failure(s))" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(failures)
