extends Node
## Root and ScreenManager. Shows the menu, the board or the win / fail overlays
## according to GameManager.state. Game rules live in GameManager and BoardManager.

const MainMenuScript = preload("res://scripts/MainMenu.gd")
const BoardScript = preload("res://scripts/BoardManager.gd")
const WinScript = preload("res://scripts/WinScreen.gd")
const FailScript = preload("res://scripts/FailScreen.gd")

var _menu
var _board
var _win
var _fail


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#f3e3c9")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_menu = MainMenuScript.new()
	add_child(_menu)

	_win = WinScript.new()
	add_child(_win)
	_fail = FailScript.new()
	add_child(_fail)

	GameManager.level_started.connect(_on_level_started)
	GameManager.state_changed.connect(_on_state_changed)
	_on_state_changed(GameManager.state)


func _on_level_started(level: int) -> void:
	# A new level (or a retry) always gets a fresh board. Revive keeps the old one.
	if _board:
		remove_child(_board)
		_board.queue_free()
	_board = BoardScript.new()
	add_child(_board)
	_board.setup(level)


func _on_state_changed(s: int) -> void:
	match s:
		GameManager.State.MENU:
			if _board:
				remove_child(_board)
				_board.queue_free()
				_board = null
			_win.hide_panel()
			_fail.hide_panel()
			_menu.visible = true
			_menu.refresh()
		GameManager.State.PLAYING:
			_menu.visible = false
			_win.hide_panel()
			_fail.hide_panel()
			if _board:
				_board.visible = true
		GameManager.State.WIN:
			_win.show_result()
		GameManager.State.FAIL:
			_fail.show_result()
