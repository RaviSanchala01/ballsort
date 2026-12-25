extends CanvasLayer
## Level complete screen, built to the design: crown and ribbon banner, level plate,
## three big stars, score panel, treasure chest with the rewards, then Claim 2X and
## Next Level side by side, with Replay and Menu as quieter text buttons.
##
## Artwork (crown, ribbon, star, chest) is cut from the win mockup. Everything sits on
## a fixed 720 x 1260 stage that is centred on any screen height.

const UI = preload("res://scripts/UI.gd")

const STAGE := Vector2(720, 1260)
const INK := Color("#5a3714")
const SOFT_INK := Color("#8a5a2b")
const CREAM := Color("#fdf3e1")
const CREAM_DEEP := Color("#f3e3c4")
const STAR_OFF := Color(0.42, 0.33, 0.25, 0.9)

var _root: Control
var _plate_label: Label
var _stars: Array = []
var _score_label: Label
var _moves_label: Label
var _coins_label: Label
var _gems_label: Label
var _double_btn: Button
var _next_btn: Button
var _replay_btn: Button
var _rated_this_win := false


func _ready() -> void:
	layer = 20
	_root = Control.new()
	_root.visible = false
	add_child(_root)
	UI.fill_screen(_root)

	_root.add_child(UI.full_rect_dim(0.72))
	var confetti := Control.new()
	confetti.mouse_filter = Control.MOUSE_FILTER_IGNORE
	confetti.draw.connect(func(): _draw_confetti(confetti))
	_root.add_child(confetti)
	UI.fill_screen(confetti)

	var centre := CenterContainer.new()
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(centre)
	UI.fill_screen(centre)
	var stage := Control.new()
	stage.custom_minimum_size = STAGE
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centre.add_child(stage)
	_build(stage)


func _build(stage: Control) -> void:
	# Card first, so the banner overlaps its top edge as in the design.
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", UI.glossy_panel(CREAM, 0))
	card.position = Vector2(40, 170)
	card.size = Vector2(640, 1060)
	stage.add_child(card)

	_sprite(stage, "res://art/crown.png", Vector2(210, 0), 300.0)
	_sprite(stage, "res://art/win_banner.png", Vector2(50, 70), 620.0)

	var plate := PanelContainer.new()
	var plate_style := StyleBoxFlat.new()
	plate_style.bg_color = CREAM
	plate_style.set_corner_radius_all(22)
	plate_style.set_border_width_all(3)
	plate_style.border_color = Color("#c9a25a")
	plate_style.content_margin_left = 26
	plate_style.content_margin_right = 26
	plate_style.content_margin_top = 4
	plate_style.content_margin_bottom = 4
	plate.add_theme_stylebox_override("panel", plate_style)
	plate.position = Vector2(250, 222)
	plate.custom_minimum_size = Vector2(220, 0)
	_plate_label = UI.label("LEVEL 1", 32, INK)
	plate.add_child(_plate_label)
	stage.add_child(plate)

	# Three big stars, the middle one raised.
	_stars.clear()
	for spot in [Vector2(120, 312), Vector2(290, 282), Vector2(460, 312)]:
		_stars.append(_sprite(stage, "res://art/star_big.png", spot, 140.0))

	# Score panel.
	var score_panel := Panel.new()
	score_panel.add_theme_stylebox_override("panel", UI.glossy_panel(CREAM_DEEP, 0))
	score_panel.position = Vector2(80, 456)
	score_panel.size = Vector2(560, 140)
	stage.add_child(score_panel)
	_score_label = UI.label("SCORE: 0", 48, INK)
	_score_label.position = Vector2(80, 474)
	_score_label.size = Vector2(560, 60)
	stage.add_child(_score_label)
	_moves_label = UI.label("", 26, SOFT_INK)
	_moves_label.position = Vector2(80, 536)
	_moves_label.size = Vector2(560, 36)
	stage.add_child(_moves_label)

	# Rewards panel with the treasure chest.
	var reward_panel := Panel.new()
	reward_panel.add_theme_stylebox_override("panel", UI.glossy_panel(CREAM_DEEP, 0))
	reward_panel.position = Vector2(80, 620)
	reward_panel.size = Vector2(560, 250)
	stage.add_child(reward_panel)
	_sprite(stage, "res://art/chest.png", Vector2(92, 636), 230.0)
	var head := UI.label("REWARDS:", 32, INK, HORIZONTAL_ALIGNMENT_LEFT)
	head.position = Vector2(345, 650)
	stage.add_child(head)
	stage.add_child(_reward_icon(Vector2(347, 716), true))
	_coins_label = UI.label("+0 Coins", 32, INK, HORIZONTAL_ALIGNMENT_LEFT)
	_coins_label.position = Vector2(395, 708)
	stage.add_child(_coins_label)
	stage.add_child(_reward_icon(Vector2(347, 780), false))
	_gems_label = UI.label("+0 Gems", 32, INK, HORIZONTAL_ALIGNMENT_LEFT)
	_gems_label.position = Vector2(395, 772)
	stage.add_child(_gems_label)

	# Claim 2X and Next Level side by side.
	_double_btn = UI.button("CLAIM 2X", UI.GOLD, 30, Vector2(270, 100))
	_double_btn.position = Vector2(80, 900)
	_double_btn.size = Vector2(270, 100)
	_double_btn.pressed.connect(_on_double)
	stage.add_child(_double_btn)
	_next_btn = UI.button("NEXT LEVEL", UI.GREEN, 32, Vector2(270, 100))
	_next_btn.position = Vector2(370, 900)
	_next_btn.size = Vector2(270, 100)
	_next_btn.pressed.connect(_on_next)
	stage.add_child(_next_btn)

	_replay_btn = _text_button("REPLAY", Vector2(260, 1030))
	_replay_btn.pressed.connect(_on_replay)
	stage.add_child(_replay_btn)
	var menu := _text_button("MENU", Vector2(260, 1110))
	menu.pressed.connect(GameManager.go_menu)
	stage.add_child(menu)


func _sprite(parent: Control, path: String, pos: Vector2, width: float) -> TextureRect:
	var r := TextureRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path)
		r.texture = tex
		r.size = Vector2(width, width * tex.get_height() / float(tex.get_width()))
	r.position = pos
	parent.add_child(r)
	return r


## Quiet button: brown text, no face, for Replay and Menu.
func _text_button(text: String, pos: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = Vector2(200, 64)
	UI.style_text(b, 32, SOFT_INK, Color(1, 1, 1, 0.6), 4)
	b.add_theme_color_override("font_hover_color", INK)
	b.add_theme_color_override("font_pressed_color", INK)
	var clear := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(state, clear)
	return b


## Coin (gold) or gem (purple diamond), drawn so they stay crisp.
func _reward_icon(pos: Vector2, coin: bool) -> Control:
	var c := Control.new()
	c.position = pos
	c.size = Vector2(40, 40)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		if coin:
			c.draw_circle(Vector2(20, 20), 19.0, Color("#b8821f"))
			c.draw_circle(Vector2(20, 20), 16.0, Color("#f2c243"))
			c.draw_circle(Vector2(20, 20), 10.0, Color("#e0a82c"))
			c.draw_circle(Vector2(14, 13), 4.0, Color(1, 1, 1, 0.6))
		else:
			c.draw_colored_polygon(PackedVector2Array([Vector2(20, 3), Vector2(37, 15), Vector2(20, 38), Vector2(3, 15)]), Color("#8e3fd6"))
			c.draw_colored_polygon(PackedVector2Array([Vector2(20, 7), Vector2(31, 15), Vector2(20, 30), Vector2(9, 15)]), Color("#c27bff"))
			c.draw_colored_polygon(PackedVector2Array([Vector2(14, 10), Vector2(20, 8), Vector2(17, 16)]), Color(1, 1, 1, 0.6)))
	return c


## Scattered confetti over the dim backdrop, the same every time.
func _draw_confetti(c: Control) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2207
	var colours := [Color("#f5c542"), Color("#ef5b5b"), Color("#4d96ff"), Color("#4fbf6a"), Color("#c27bff"), Color("#ff9f43")]
	var size := c.size
	for i in 46:
		var p := Vector2(rng.randf() * size.x, rng.randf() * size.y)
		var a := rng.randf() * TAU
		var d := Vector2(cos(a), sin(a))
		var n := Vector2(-d.y, d.x)
		var w := rng.randf_range(6.0, 11.0)
		var col: Color = colours[i % colours.size()]
		col.a = 0.85
		c.draw_colored_polygon(PackedVector2Array([p - d * w - n * 3.0, p + d * w - n * 3.0, p + d * w + n * 3.0, p - d * w + n * 3.0]), col)


func show_result() -> void:
	var r: Dictionary = GameManager.last_result
	var daily := str(r.get("mode", "level")) == "daily"
	_plate_label.text = "DAILY" if daily else "LEVEL %d" % int(r.get("level", 0))
	var stars := int(r.get("stars", 0))
	for i in _stars.size():
		_stars[i].visible = not daily
		_stars[i].modulate = Color.WHITE if i < stars else STAR_OFF
	_score_label.text = "SCORE: %s" % _format(int(r.get("score", 0)))
	_moves_label.text = "Moves: %d   (par %d)" % [int(r.get("moves", 0)), int(r.get("par", 0))]
	_coins_label.text = "+%d Coins" % int(r.get("coins", 0))
	_gems_label.text = "+%d Gems" % int(r.get("gems", 0))
	_double_btn.disabled = false
	_double_btn.text = "CLAIM 2X"
	_next_btn.visible = not daily
	_replay_btn.visible = true
	_rated_this_win = false
	_root.visible = true
	_pop_stars(stars if not daily else 0)


## The earned stars pop in one after another.
func _pop_stars(count: int) -> void:
	for i in _stars.size():
		var s: TextureRect = _stars[i]
		s.pivot_offset = s.size / 2.0
		if i >= count:
			s.scale = Vector2.ONE
			continue
		s.scale = Vector2(0.2, 0.2)
		var tw := create_tween()
		tw.tween_interval(0.15 + 0.18 * float(i))
		tw.tween_property(s, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Called by Main when the rating prompt was shown for this win. Skips the full-screen ad.
func set_rated(value: bool) -> void:
	_rated_this_win = value


func hide_panel() -> void:
	_root.visible = false


func _on_double() -> void:
	Ads.show_rewarded("double the reward", func():
		if GameManager.claim_double():
			_double_btn.disabled = true
			_double_btn.text = "DOUBLED!"
			_coins_label.text = "+%d Coins" % (int(GameManager.last_result.get("coins", 0)) * 2)
			_gems_label.text = "+%d Gems" % (int(GameManager.last_result.get("gems", 0)) * 2))


func _on_next() -> void:
	var level := int(GameManager.last_result.get("level", 1))
	_after_ad(level, func(): GameManager.start_level(level + 1))


func _on_replay() -> void:
	var r: Dictionary = GameManager.last_result
	var level := int(r.get("level", 1))
	if str(r.get("mode", "level")) == "daily":
		_after_ad(level, GameManager.start_daily)
	else:
		_after_ad(level, func(): GameManager.start_level(level))


## Runs `next` after a full-screen ad, unless the rating prompt already took this break.
func _after_ad(level: int, next: Callable) -> void:
	if _rated_this_win:
		next.call()
		return
	Ads.show_interstitial_then(level, next)


static func _format(n: int) -> String:
	var s := str(n)
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return out
