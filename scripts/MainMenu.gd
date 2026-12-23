extends Control
## Main menu: title, coin and gem counters, a level map (grid for now), PLAY and the shop button.

const ShopScript = preload("res://scripts/ShopScreen.gd")

const GAME_TITLE := "BEAD SORT MASTER"   # change here if the final title changes

var _coins_label: Label
var _gems_label: Label
var _level_grid: GridContainer
var _play_button: Button
var _shop
var _level_buttons := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	GameManager.wallet_changed.connect(refresh)
	GameManager.state_changed.connect(func(_s): refresh())
	refresh()


func _build() -> void:
	var title := _label(GAME_TITLE, Vector2(0, 150), 52, Color("#7a4a1f"))
	title.size.x = 720.0
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_coins_label = _label("", Vector2(340, 26), 30, Color("#5a3d1e"))
	_gems_label = _label("", Vector2(560, 26), 30, Color("#7a3dbf"))

	var scroll := ScrollContainer.new()
	scroll.position = Vector2(60, 330)
	scroll.size = Vector2(600, 520)
	add_child(scroll)
	_level_grid = GridContainer.new()
	_level_grid.columns = 4
	_level_grid.add_theme_constant_override("h_separation", 14)
	_level_grid.add_theme_constant_override("v_separation", 14)
	scroll.add_child(_level_grid)
	for n in range(1, GameManager.MAP_LEVELS + 1):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(134, 96)
		btn.add_theme_font_size_override("font_size", 26)
		btn.pressed.connect(func(): GameManager.start_level(n))
		_level_grid.add_child(btn)
		_level_buttons[n] = btn

	_play_button = Button.new()
	_play_button.position = Vector2(120, 950)
	_play_button.size = Vector2(480, 110)
	_play_button.add_theme_font_size_override("font_size", 36)
	_play_button.pressed.connect(func(): GameManager.start_level(GameManager.highest_unlocked))
	add_child(_play_button)

	var shop_button := Button.new()
	shop_button.text = "SHOP & SKINS"
	shop_button.position = Vector2(60, 1100)
	shop_button.size = Vector2(600, 90)
	shop_button.add_theme_font_size_override("font_size", 28)
	add_child(shop_button)

	_shop = ShopScript.new()
	add_child(_shop)
	shop_button.pressed.connect(_shop.open)


func _label(text: String, pos: Vector2, font_size: int, colour: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", colour)
	add_child(l)
	return l


## Updates counters, the level map (locked levels are disabled) and the PLAY label.
func refresh() -> void:
	if _coins_label == null:
		return
	_coins_label.text = "%s coins" % GameManager.coins
	_gems_label.text = "%s gems" % GameManager.gems
	for n in _level_buttons:
		var btn: Button = _level_buttons[n]
		var stars: int = int(GameManager.best_stars.get(n, 0))
		var stars_text := ""
		for i in 3:
			stars_text += "★" if i < stars else "☆"
		btn.text = "%d\n%s" % [n, stars_text]
		btn.disabled = n > GameManager.highest_unlocked
	_play_button.text = "PLAY LEVEL %d" % GameManager.highest_unlocked
