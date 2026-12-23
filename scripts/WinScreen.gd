extends CanvasLayer
## Level complete overlay: stars, score, rewards, Claim 2X (simulated video), Next level, Replay.

var _root: Control
var _title: Label
var _stars: Label
var _details: Label
var _rewards: Label
var _double_btn: Button


func _ready() -> void:
	layer = 20
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var panel := Panel.new()
	panel.position = Vector2(60, 220)
	panel.size = Vector2(600, 820)
	_root.add_child(panel)

	_title = _label("LEVEL COMPLETE!", Vector2(0, 40), 46, Color("#c9a24a"))
	_stars = _label("", Vector2(0, 120), 70, Color("#ffd93d"))
	_details = _label("", Vector2(0, 230), 30, Color("#5a3d1e"))
	_rewards = _label("", Vector2(0, 330), 32, Color("#5a3d1e"))

	_double_btn = _button("CLAIM 2X (watch video)", Vector2(60, 560), _on_double)
	_button("NEXT LEVEL", Vector2(60, 660), _on_next)
	_button("REPLAY", Vector2(60, 760), _on_replay)
	_button("MENU", Vector2(60, 860), GameManager.go_menu)


func _label(text: String, pos: Vector2, font_size: int, colour: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size.x = 720.0
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", colour)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(l)
	return l


func _button(text: String, pos: Vector2, handler: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = Vector2(480, 80)
	b.add_theme_font_size_override("font_size", 28)
	b.pressed.connect(handler)
	_root.add_child(b)
	return b


func show_result() -> void:
	var r: Dictionary = GameManager.last_result
	_title.text = "LEVEL %d COMPLETE!" % int(r.get("level", 0))
	_stars.text = "★".repeat(int(r.get("stars", 0))) + "☆".repeat(3 - int(r.get("stars", 0)))
	_details.text = "Score: %s\nMoves: %d (par %d)" % [
		str(r.get("score", 0)), int(r.get("moves", 0)), int(r.get("par", 0))]
	_rewards.text = "+%d coins   +%d gems" % [int(r.get("coins", 0)), int(r.get("gems", 0))]
	_double_btn.disabled = false
	_root.visible = true


func hide_panel() -> void:
	_root.visible = false


func _on_double() -> void:
	GameManager.claim_double()
	_double_btn.disabled = true
	_rewards.text = "Doubled! Coins and gems added again."


func _on_next() -> void:
	GameManager.start_level(int(GameManager.last_result.get("level", 1)) + 1)


func _on_replay() -> void:
	GameManager.start_level(int(GameManager.last_result.get("level", 1)))
