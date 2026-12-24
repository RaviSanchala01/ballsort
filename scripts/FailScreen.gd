extends CanvasLayer
## Time's up overlay: one revive per level (rewarded video), try again, or go to the menu.

const UI = preload("res://scripts/UI.gd")

var _root: Control
var _revive_btn: Button


func _ready() -> void:
	layer = 20
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)
	UI.fill_screen(_root)
	_root.add_child(UI.full_rect_dim(0.55))

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	box.add_child(UI.label("TIME'S UP!", 52, UI.RED))
	box.add_child(UI.label("Watch a short video for 15 more seconds?", 26, UI.INK))

	_revive_btn = UI.button("+15 SECONDS (watch video)", UI.GREEN, 28)
	_revive_btn.pressed.connect(_on_revive)
	box.add_child(_revive_btn)
	var retry := UI.button("TRY AGAIN", UI.BLUE, 28)
	retry.pressed.connect(_retry)
	box.add_child(retry)
	var menu := UI.button("MENU", UI.BROWN, 28)
	menu.pressed.connect(GameManager.go_menu)
	box.add_child(menu)

	var card := UI.panel(UI.CREAM, 30)
	card.custom_minimum_size = Vector2(600, 0)
	card.add_child(box)
	_root.add_child(UI.centred(card))


func show_result() -> void:
	_revive_btn.disabled = GameManager.revives_used >= GameManager.REVIVES_PER_LEVEL
	_root.visible = true


func hide_panel() -> void:
	_root.visible = false


func _on_revive() -> void:
	Ads.show_rewarded("15 more seconds", GameManager.request_revive)


func _retry() -> void:
	if str(GameManager.last_result.get("mode", "level")) == "daily":
		GameManager.start_daily()
	else:
		GameManager.start_level(GameManager.current_level)
