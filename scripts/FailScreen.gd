extends CanvasLayer
## Time's up overlay: revive once per level (simulated video), try again, or go to the menu.

var _root: Control
var _revive_btn: Button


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
	panel.position = Vector2(60, 340)
	panel.size = Vector2(600, 600)
	_root.add_child(panel)

	var title := Label.new()
	title.text = "TIME'S UP!"
	title.position = Vector2(0, 380)
	title.size.x = 720.0
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", Color("#c0392b"))
	_root.add_child(title)

	_revive_btn = _button("+15 SECONDS (watch video)", Vector2(60, 520), _on_revive)
	_button("TRY AGAIN", Vector2(60, 630), func(): GameManager.start_level(GameManager.current_level))
	_button("MENU", Vector2(60, 740), GameManager.go_menu)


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
	_revive_btn.disabled = GameManager.revives_used >= GameManager.REVIVES_PER_LEVEL
	_root.visible = true


func hide_panel() -> void:
	_root.visible = false


func _on_revive() -> void:
	GameManager.request_revive()
