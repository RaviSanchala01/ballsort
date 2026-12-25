extends Node
## Renders the real screens under a virtual display and saves PNGs for review.
## Run: xvfb-run -a godot --path . res://tests/Shots.tscn   (writes to /tmp/shots)

const MainScript = preload("res://scripts/Main.gd")

var _main


func _ready() -> void:
	_run.call_deferred()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/shots/%s.png" % name)
	print("SHOT ", name)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _run() -> void:
	LiveOps.reset_for_tests()
	GameManager.save_enabled = false
	GameManager.rate_done = true
	GameManager.coins = 4500
	GameManager.gems = 162
	GameManager.highest_unlocked = 16
	if OS.get_environment("STORE_SHOTS") == "1":
		GameManager.removes_ads = true      # store screenshots: no banner gap
	GameManager.best_stars = {1: 3, 2: 3, 3: 2, 4: 3, 5: 1, 6: 3, 7: 3, 8: 2, 9: 3, 10: 3, 11: 3, 12: 2, 13: 3, 14: 3, 15: 1}
	_main = MainScript.new()
	add_child(_main)
	await _wait(0.5)
	await _shot("1_menu_map")

	var menu = _main._menu
	menu._scroll_to_current.call()
	await _wait(0.2)
	await _shot("2_menu_map_scrolled")

	GameManager.start_level(16)
	await _wait(0.8)
	await _shot("3_board_level16")

	var board = _main._board
	# Play most of the stored solution so some cords finish, then pick one up.
	var steps: int = int(board.solution.size() * 0.75)
	for i in steps:
		var m = board.solution[i]
		board._move(int(m[0]), int(m[1]))
	await _wait(0.9)
	for c in board.columns:
		if not c.is_complete() and not c.beads.is_empty():
			c.set_highlight(true)
			break
	var last = board.solution[steps]
	board._move(int(last[0]), int(last[1]))
	await _wait(0.25)
	await _shot("3b_board_midgame")
	GameManager.finish_level(true, board.par, board.par, 5.0, 900)
	await _wait(0.5)
	await _shot("4_win")

	GameManager.go_menu()
	await _wait(0.3)
	GameManager.start_level(17)
	await _wait(0.8)
	await _shot("5_board_level17")
	GameManager.finish_level(false, 3, 10, 0.0, 0)
	await _wait(0.5)
	await _shot("6_fail")

	GameManager.go_menu()
	await _wait(0.3)
	menu._show_shop()
	await _wait(0.3)
	await _shot("7_shop_cords")
	menu._shop._select_tab("boosters")
	await _wait(0.2)
	await _shot("8_shop_boosters")
	menu._shop._select_tab("themes")
	await _wait(0.2)
	await _shot("9_shop_themes")
	menu._shop.close()
	menu._show_daily()
	await _wait(0.3)
	await _shot("10_daily")

	get_tree().quit(0)
