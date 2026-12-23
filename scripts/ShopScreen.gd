extends Control
## Bead collection and shop: buy and equip bead skins. Cords, boosters and themes come later.

var _coins_label: Label
var _gems_label: Label
var _rows := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build()
	GameManager.wallet_changed.connect(refresh)


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#f3e3c9")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var title := _label("BEAD COLLECTION & SHOP", Vector2(0, 60), 40, Color("#5a3d1e"))
	title.size.x = 720.0
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_coins_label = _label("", Vector2(60, 140), 30, Color("#5a3d1e"))
	_gems_label = _label("", Vector2(400, 140), 30, Color("#7a3dbf"))

	var back := Button.new()
	back.text = "BACK"
	back.position = Vector2(60, 1100)
	back.size = Vector2(600, 90)
	back.add_theme_font_size_override("font_size", 30)
	back.pressed.connect(close)
	add_child(back)

	var y := 230.0
	for id in GameManager.SKINS:
		var btn := Button.new()
		btn.position = Vector2(60, y)
		btn.size = Vector2(600, 110)
		btn.add_theme_font_size_override("font_size", 28)
		btn.pressed.connect(func(): _on_skin_pressed(id))
		add_child(btn)
		_rows[id] = btn
		y += 130.0


func _label(text: String, pos: Vector2, font_size: int, colour: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", colour)
	add_child(l)
	return l


func open() -> void:
	refresh()
	visible = true


func close() -> void:
	visible = false


func refresh() -> void:
	if _coins_label == null:
		return
	_coins_label.text = "%s coins" % GameManager.coins
	_gems_label.text = "%s gems" % GameManager.gems
	for id in _rows:
		var item: Dictionary = GameManager.SKINS[id]
		var status := ""
		if id == GameManager.equipped_skin:
			status = "EQUIPPED"
		elif GameManager.owns_skin(id):
			status = "TAP TO EQUIP"
		elif int(item.price) == 0:
			status = "FREE"
		else:
			status = "%d %s" % [int(item.price), item.currency]
		_rows[id].text = "%s\n%s" % [item.name, status]


func _on_skin_pressed(id: String) -> void:
	if GameManager.owns_skin(id):
		GameManager.equip_skin(id)
	else:
		GameManager.buy_skin(id)
	refresh()
