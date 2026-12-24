extends CanvasLayer
## Rating prompt. Asks after a good win at the first rating level, then every `every` levels
## (dashboard: rating.firstLevel / every / minStars). Never after a loss. Shown instead of the
## full-screen ad on that break. "Rate" opens the store; "Later" and "No thanks" are remembered.

const UI = preload("res://scripts/UI.gd")
const STORE_URL := "market://details?id=com.snugpuzzle.ballsort"

signal finished

var _level := 0
var _every := 5


func _ready() -> void:
	layer = 40
	visible = false
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	root.add_child(UI.full_rect_dim(0.6))

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	box.add_child(UI.label("Enjoying Bead Sort?", 40, UI.INK))
	box.add_child(UI.label("A quick rating helps other players find the game.", 24, UI.BROWN))
	var rate := UI.button("RATE 5 STARS", UI.GOLD, 28)
	rate.pressed.connect(_on_rate)
	box.add_child(rate)
	var later := UI.button("LATER", UI.BLUE, 26)
	later.pressed.connect(_on_later)
	box.add_child(later)
	var never := UI.button("NO THANKS", UI.GREY, 26)
	never.pressed.connect(_on_never)
	box.add_child(never)

	var card := UI.panel(UI.CREAM, 30)
	card.custom_minimum_size = Vector2(560, 0)
	card.add_child(box)
	root.add_child(UI.centred(card))


## True when the prompt should show after finishing `level` with `stars` stars.
static func should_ask(level: int, stars: int) -> bool:
	if not LiveOps.bool_value("rating.enabled", true) or GameManager.rate_done:
		return false
	if stars < LiveOps.int_value("rating.minStars", 2):
		return false
	if GameManager.rate_next_level < 0:
		return level >= LiveOps.int_value("rating.firstLevel", 5)
	return level >= GameManager.rate_next_level


## Opens the prompt for `level`. Emits `finished` when the player picks an answer.
func show_for(level: int) -> void:
	_level = level
	_every = maxi(1, LiveOps.int_value("rating.every", 5))
	visible = true


func _on_rate() -> void:
	OS.shell_open(STORE_URL)
	_close("rated")


func _on_later() -> void:
	_close("later")


func _on_never() -> void:
	_close("never")


func _close(choice: String) -> void:
	GameManager.record_rating(choice, _level, _every)
	visible = false
	finished.emit()
