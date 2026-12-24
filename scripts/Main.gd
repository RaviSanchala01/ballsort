extends Control
## Root and ScreenManager. Shows the menu, the board or the win / fail overlays according to
## GameManager.state. Also paints the equipped theme and offers the rating prompt after a win.

const UI = preload("res://scripts/UI.gd")
const Catalog = preload("res://scripts/Catalog.gd")
const MainMenuScript = preload("res://scripts/MainMenu.gd")
const BoardScript = preload("res://scripts/BoardManager.gd")
const WinScript = preload("res://scripts/WinScreen.gd")
const FailScript = preload("res://scripts/FailScreen.gd")
const RateScript = preload("res://scripts/RatePrompt.gd")

var _bg: TextureRect
var _menu
var _board
var _win
var _fail
var _rate


func _ready() -> void:
	UI.fill_screen(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE   # taps belong to the screens inside
	_bg = TextureRect.new()
	_bg.stretch_mode = TextureRect.STRETCH_SCALE
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)
	_paint_theme()
	GameManager.wallet_changed.connect(_paint_theme)

	_menu = MainMenuScript.new()
	add_child(_menu)
	_win = WinScript.new()
	add_child(_win)
	_fail = FailScript.new()
	add_child(_fail)
	_rate = RateScript.new()
	add_child(_rate)

	LiveOps.refresh()
	GameManager.level_started.connect(_on_level_started)
	GameManager.state_changed.connect(_on_state_changed)
	_on_state_changed(GameManager.state)


## Soft vertical wash rather than a flat fill, as in the design.
func _paint_theme() -> void:
	var base := Catalog.theme_colour(GameManager.equipped_theme)
	var grad := Gradient.new()
	grad.set_color(0, base.lightened(0.12))
	grad.set_color(1, base.darkened(0.07))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 8
	tex.height = 256
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	_bg.texture = tex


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
			_rate.visible = false
			_menu.visible = true
			_menu.refresh()
			Ads.update_banner("menu")
		GameManager.State.PLAYING:
			_menu.visible = false
			_win.hide_panel()
			_fail.hide_panel()
			_rate.visible = false
			if _board:
				_board.visible = true
			Ads.update_banner("game")
		GameManager.State.WIN:
			_win.show_result()
			var r: Dictionary = GameManager.last_result
			var asked := str(r.get("mode", "level")) == "level" \
				and RateScript.should_ask(int(r.get("level", 0)), int(r.get("stars", 0)))
			_win.set_rated(asked)
			if asked:
				_rate.show_for(int(r.get("level", 0)))
		GameManager.State.FAIL:
			_fail.show_result()
