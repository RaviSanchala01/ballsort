extends Node2D
## One glass bead: its colour and pattern, tween movement, landing squash,
## and the selected / hovered look.
##
## The artwork comes from the design mockup, cut into one sprite per colour. The classic
## skin uses those sprites as they are; other skins use a tintable copy that keeps the
## gloss and the icon but takes the skin's colour. If a sprite is ever missing the bead
## falls back to drawing itself, so the game still runs.

const RADIUS := 30.0
const SPRITE_NAMES := ["white", "gold", "green", "orange", "red", "blue", "purple"]

## Pattern per colour id, matching the reference art (0 silver check, 1 gold star, ...).
const Catalog = preload("res://scripts/Catalog.gd")
const PATTERNS := ["check", "star", "leaf", "swirl", "gem", "drop", "moon", "heart", "bolt", "clover"]

var radius := RADIUS          # the board enlarges this when the cords are far apart
var color_id := 0
var pattern_type := "check"
var current_column := -1
var target_pos := Vector2.ZERO
var skin := "classic"
var selected := false
var hovered := false

var _sprite: Sprite2D
var _move_tween: Tween
var _squash_tween: Tween


## Sets how big this bead is drawn, before setup().
func set_radius(r: float) -> void:
	radius = r


func setup(p_colour: int, p_skin: String, p_column: int) -> void:
	# Smooth the sprite down to bead size instead of letting it shimmer.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	color_id = p_colour
	skin = p_skin
	pattern_type = PATTERNS[p_colour % PATTERNS.size()]
	current_column = p_column
	_apply_sprite()
	queue_redraw()


## Colour for a bead of `colour_id` in skin `skin_id`. Falls back to the classic palette.
static func colour_for(skin_id: String, colour_id: int) -> Color:
	var palette: Array = Catalog.palette(skin_id)
	return palette[colour_id % palette.size()]


## Glides to `pos` (local to the column). Returns the tween so callers can chain on it.
func move_to(pos: Vector2, duration: float = 0.28) -> Tween:
	target_pos = pos
	if _move_tween and _move_tween.is_valid():
		_move_tween.kill()
	_move_tween = create_tween()
	# EASE_OUT + TRANS_SINE: fast start, soft landing, like a bead settling on a cord.
	_move_tween.tween_property(self, "position", pos, duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	return _move_tween


## Squash on landing: Vector2(1.15, 0.85) springs back to Vector2(1, 1).
func land() -> void:
	scale = Vector2(1.15, 0.85)
	if _squash_tween and _squash_tween.is_valid():
		_squash_tween.kill()
	_squash_tween = create_tween()
	# TRANS_BACK overshoots a little, which reads as a tactile "tock".
	_squash_tween.tween_property(self, "scale", Vector2.ONE, 0.32) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func set_selected(value: bool) -> void:
	selected = value
	queue_redraw()


func set_hovered(value: bool) -> void:
	hovered = value
	queue_redraw()


## Sprite for `colour_id`, or null when there is none for it.
## `tintable` picks the colourless copy, which is tinted by the skin.
static func sprite_for(colour_id: int, tintable: bool) -> Texture2D:
	if colour_id < 0 or colour_id >= SPRITE_NAMES.size():
		return null
	var prefix := "beadgrey_" if tintable else "bead_"
	var path := "res://art/%s%s.png" % [prefix, SPRITE_NAMES[colour_id]]
	if not ResourceLoader.exists(path):
		return null
	return load(path)


## Puts the bead's artwork in place, or hides it when there is none for this colour.
func _apply_sprite() -> void:
	if _sprite == null:
		_sprite = Sprite2D.new()
		# The ring this node draws sits outside the sprite, so it stays visible underneath.
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(_sprite)
	var classic := skin == "classic"
	var tex := sprite_for(color_id, not classic)
	_sprite.texture = tex
	_sprite.visible = tex != null
	if tex != null:
		_sprite.scale = Vector2.ONE * ((radius + 2.0) * 2.0 / float(tex.get_width()))
		_sprite.modulate = Color.WHITE if classic else colour_for(skin, color_id).lightened(0.1)


func _draw() -> void:
	var base := colour_for(skin, color_id)
	if _sprite == null or not _sprite.visible:
		draw_circle(Vector2.ZERO, radius + 1.5, base.darkened(0.45))   # rim
		draw_circle(Vector2.ZERO, radius, base)                        # body
		draw_circle(Vector2(-radius * 0.32, -radius * 0.32), radius * 0.28, Color(1, 1, 1, 0.5))
		_draw_pattern(base.darkened(0.55))
	if selected:
		draw_arc(Vector2.ZERO, radius + 5.0, 0.0, TAU, 40, Color(1.0, 0.95, 0.5, 0.95), 3.0)
	elif hovered:
		draw_arc(Vector2.ZERO, radius + 4.0, 0.0, TAU, 40, Color(1, 1, 1, 0.6), 2.0)


func _draw_pattern(ink: Color) -> void:
	match pattern_type:
		"check":
			draw_polyline(PackedVector2Array([Vector2(-10, 0), Vector2(-3, 7), Vector2(10, -7)]), ink, 4.0)
		"star":
			draw_colored_polygon(_star(11.0, 5.0, 5), ink)
		"leaf":
			draw_colored_polygon(_ellipse(12.0, 7.0, 24, PI / 4.0), ink)
		"swirl":
			draw_arc(Vector2.ZERO, 8.0, 0.0, PI * 1.8, 24, ink, 3.0)
		"gem":
			draw_colored_polygon(PackedVector2Array([Vector2(0, -12), Vector2(9, 0), Vector2(0, 12), Vector2(-9, 0)]), ink)
		"drop":
			draw_colored_polygon(PackedVector2Array([Vector2(0, -13), Vector2(-7, 3), Vector2(7, 3)]), ink)
			draw_circle(Vector2(0, 4), 7.0, ink)
		"moon":
			draw_arc(Vector2.ZERO, 10.0, PI * 0.5, PI * 1.5, 16, ink, 4.0)
		"heart":
			draw_circle(Vector2(-5, -3), 5.5, ink)
			draw_circle(Vector2(5, -3), 5.5, ink)
			draw_colored_polygon(PackedVector2Array([Vector2(-10, -1), Vector2(10, -1), Vector2(0, 11)]), ink)
		"bolt":
			draw_colored_polygon(PackedVector2Array([Vector2(3, -13), Vector2(-7, 2), Vector2(0, 2),
				Vector2(-3, 13), Vector2(7, -2), Vector2(0, -2)]), ink)
		"clover":
			for a in [0.0, PI * 0.5, PI, PI * 1.5]:
				draw_circle(Vector2(cos(a), sin(a)) * 6.0, 5.0, ink)


static func _star(outer: float, inner: float, points: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in points * 2:
		var r := outer if i % 2 == 0 else inner
		var a := -PI / 2.0 + float(i) * PI / float(points)
		out.append(Vector2(cos(a), sin(a)) * r)
	return out


static func _ellipse(rx: float, ry: float, steps: int, rot: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in steps:
		var t := TAU * float(i) / float(steps)
		var x := cos(t) * rx
		var y := sin(t) * ry
		out.append(Vector2(x * cos(rot) - y * sin(rot), x * sin(rot) + y * cos(rot)))
	return out
