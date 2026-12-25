extends Node
## Plays a short scripted session for the store promo video.
## Run with --write-movie to record it.

const MainScript = preload("res://scripts/Main.gd")
var _main


func _ready() -> void:
	_run.call_deferred()


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _run() -> void:
	LiveOps.reset_for_tests()
	GameManager.save_enabled = false
	GameManager.rate_done = true
	GameManager.removes_ads = true
	GameManager.coins = 1250
	GameManager.gems = 40
	GameManager.highest_unlocked = 8
	GameManager.best_stars = {1: 3, 2: 3, 3: 2, 4: 3, 5: 3, 6: 2, 7: 3}
	_main = MainScript.new()
	add_child(_main)
	await _wait(0.4)
	_main._menu._scroll_to_current.call()
	await _wait(1.8)
	GameManager.start_level(8)
	await _wait(1.2)
	var board = _main._board
	var moves: Array = board.solution.duplicate()
	for m in moves:
		var from := int(m[0])
		var to := int(m[1])
		board.columns[from].set_highlight(true)
		await _wait(0.22)
		board.columns[from].set_highlight(false)
		board._move(from, to)
		await _wait(0.32)
		if GameManager.state != GameManager.State.PLAYING:
			break
	await _wait(3.5)
	get_tree().quit()
