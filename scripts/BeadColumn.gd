extends Node2D
## One hanging braided cord with a brass cap. Holds up to `capacity` beads (index 0 = bottom).
## The cord's colour is its target colour; target -1 is a wildcard extra rope.
## Local origin = the cap; beads sit below it.

const BeadScript = preload("res://scripts/Bead.gd")

const BOTTOM_Y := 660.0      # default local y of the bottom bead slot
const BEAD_GAP := 66.0
const ROPE_WIDTH := 8.0
const BRASS := Color("#c9a24a")
const WILDCARD_ROPE := Color("#8c7a66")
const GLOW_SECONDS := 1.2

var bottom_y := BOTTOM_Y     # the board stretches this to fit the screen
var bead_gap := BEAD_GAP     # matched to the bead size the board chose
var index := 0
var capacity := 4
var target_colour := -1
var skin := "classic"
var beads: Array = []         # Bead nodes, bottom first
var highlighted := false
var celebrated := false
var glow := 0.0

const ART_ROPE := "res://art/rope.png"
const ART_COLLAR := "res://art/collar.png"
const ART_KNOT := "res://art/knot.png"
const ART_CORD_WIDTH := 15.0
const WRAP_Y := -16.0          # local y of the rod line (the rod hangs 16 above the cords)

var _rope: Sprite2D
var _collar: Sprite2D
var _knot: Sprite2D
var _has_art := false
var _badge: Node2D
var _particles: CPUParticles2D
var _sway_tween: Tween
var _glow_tween: Tween


func setup(p_index: int, p_target: int, p_skin: String, p_capacity: int, p_bottom_y: float = BOTTOM_Y) -> void:
	bottom_y = p_bottom_y
	index = p_index
	target_colour = p_target
	skin = p_skin
	capacity = p_capacity
	_build_art()                 # needs bottom_y, so it is built here and not in _ready
	if _particles:
		_particles.position = slot_position(capacity - 1)
	queue_redraw()


func _ready() -> void:
	# Particle burst when a string completes. One-shot, so it only fires on celebrate().
	_particles = CPUParticles2D.new()
	_particles.one_shot = true
	_particles.emitting = false
	_particles.amount = 28
	_particles.lifetime = 0.7
	_particles.explosiveness = 0.95
	_particles.spread = 180.0
	_particles.initial_velocity_min = 120.0
	_particles.initial_velocity_max = 220.0
	_particles.gravity = Vector2(0, 420)
	_particles.scale_amount_min = 3.0
	_particles.scale_amount_max = 6.0
	add_child(_particles)


## Hangs the cord artwork cut from the design: a repeating braided rope, a brass collar
## at the rod, and the knotted tassel at the bottom. Skipped if the art is missing, in
## which case _draw() falls back to drawing the cord itself.
func _build_art() -> void:
	if _has_art or not ResourceLoader.exists(ART_ROPE):
		return
	_has_art = true
	var length := bottom_y + 34.0
	var rope_tex: Texture2D = load(ART_ROPE)
	var sx := ART_CORD_WIDTH / float(rope_tex.get_width())
	_rope = Sprite2D.new()
	_rope.texture = rope_tex
	_rope.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_rope.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_rope.centered = false
	_rope.region_enabled = true          # a tall region tiles the rope down the cord
	_rope.region_rect = Rect2(0, 0, rope_tex.get_width(), length / sx)
	_rope.scale = Vector2(sx, sx)
	_rope.position = Vector2(-ART_CORD_WIDTH / 2.0, 0)
	add_child(_rope)

	_knot = _art_sprite(ART_KNOT, 38.0, Vector2(0, length + 2.0))
	_collar = _art_sprite(ART_COLLAR, 30.0, Vector2(0, 4.0))
	# Green tick on the rod once the cord is finished, above everything on the cord.
	_badge = Node2D.new()
	_badge.z_index = 3
	_badge.position = Vector2(0, WRAP_Y)
	_badge.draw.connect(_draw_badge)
	add_child(_badge)
	_tint_art()


func _art_sprite(path: String, width: float, pos: Vector2) -> Sprite2D:
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path)
	var s := Sprite2D.new()
	s.texture = tex
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	s.scale = Vector2.ONE * (width / float(tex.get_width()))
	s.position = pos
	s.centered = true
	s.offset = Vector2(0, tex.get_height() / 2.0)
	add_child(s)
	return s


func _draw_badge() -> void:
	if not is_complete():
		return
	_badge.draw_circle(Vector2.ZERO, 21.0, Color(0.55, 1.0, 0.6, 0.35))   # soft glow
	_badge.draw_circle(Vector2.ZERO, 18.0, Color.WHITE)
	_badge.draw_circle(Vector2.ZERO, 15.5, Color("#2f9d4a"))
	_badge.draw_circle(Vector2(0, -2), 13.0, Color("#55c96c"))
	_badge.draw_circle(Vector2(-4, -7), 4.5, Color(1, 1, 1, 0.45))
	_badge.draw_polyline(PackedVector2Array([Vector2(-7, 0), Vector2(-2, 6), Vector2(8, -6)]), Color.WHITE, 4.0, true)


## The rope and tassel are colourless art, so they take the cord's current tint.
func _tint_art() -> void:
	if _badge:
		_badge.queue_redraw()
	if not _has_art:
		return
	# The art is colourless, so tint it a little brighter than the flat cord colour.
	var c := rope_colour().lightened(0.16)
	if _rope:
		_rope.modulate = c
	if _knot:
		_knot.modulate = c


## Colour of the rope itself: the target colour, or grey for a wildcard rope.
## Any colour may be collected on any cord, so the cord takes its tint from the beads
## hanging on it and stays neutral while empty.
func rope_colour() -> Color:
	if beads.is_empty():
		return WILDCARD_ROPE
	return BeadScript.colour_for(skin, beads[0].color_id).lerp(WILDCARD_ROPE, 0.15)


func slot_position(i: int) -> Vector2:
	return Vector2(0.0, bottom_y - float(i) * bead_gap)


func top_bead() -> Node:
	return null if beads.is_empty() else beads.back()


func top_colour() -> int:
	return -1 if beads.is_empty() else beads.back().color_id


func can_accept(colour: int) -> bool:
	if beads.size() >= capacity:
		return false
	return beads.is_empty() or top_colour() == colour


## Adds a bead to the top. Reparents it from its old column, keeping its place on screen,
## then either glides it into its slot or places it instantly.
func push_bead(bead: Node, animate: bool) -> void:
	var old_parent := bead.get_parent()
	var global_at: Vector2 = bead.global_position if bead.is_inside_tree() else Vector2.ZERO
	if old_parent != self:
		if old_parent != null:
			old_parent.remove_child(bead)
		add_child(bead)
		if bead.is_inside_tree():
			bead.global_position = global_at
	beads.append(bead)
	bead.current_column = index
	bead.z_index = 0
	_tint_art()
	var slot := slot_position(beads.size() - 1)
	if animate and bead.is_inside_tree():
		var tween: Tween = bead.move_to(slot)
		tween.finished.connect(func():
			bead.land()
			sway(0.035))
	else:
		bead.position = slot


## Removes and returns the top bead (null if empty). The caller decides where it goes.
func pop_top() -> Node:
	if beads.is_empty():
		return null
	var bead = beads.pop_back()
	_tint_art()
	return bead


## Full stack, all one colour. Any colour may be collected on any cord.
func is_complete() -> bool:
	if beads.size() != capacity:
		return false
	var colour: int = beads[0].color_id
	for b in beads:
		if b.color_id != colour:
			return false
	return true


## Rope sways when a bead is lifted or lands. Pivot is the cap, so the swing is natural.
func sway(amount: float = 0.04) -> void:
	if _sway_tween and _sway_tween.is_valid():
		_sway_tween.kill()
	_sway_tween = create_tween()
	_sway_tween.tween_property(self, "rotation", amount, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_sway_tween.tween_property(self, "rotation", 0.0, 0.55).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func set_highlight(value: bool) -> void:
	highlighted = value
	queue_redraw()


## Completion celebration: particle burst, a golden glow that fades, and a bigger sway.
func celebrate() -> void:
	celebrated = true
	if _particles:
		var top := top_colour()
		_particles.color = BeadScript.colour_for(skin, top) if top >= 0 else rope_colour()
		_particles.emitting = false
		_particles.emitting = true
	sway(0.07)
	if _glow_tween and _glow_tween.is_valid():
		_glow_tween.kill()
	_glow_tween = create_tween()
	_glow_tween.tween_method(_set_glow, 1.0, 0.0, GLOW_SECONDS)


func _set_glow(value: float) -> void:
	glow = value
	queue_redraw()


func _draw() -> void:
	var rope := rope_colour()
	# Soft coloured column behind the beads: gold when picked, the cord's colour when done.
	if highlighted or is_complete():
		var top := slot_position(capacity - 1).y - bead_gap * 0.62
		var pill := StyleBoxFlat.new()
		pill.set_corner_radius_all(40)
		pill.bg_color = Color(1.0, 0.86, 0.45, 0.30) if highlighted else rope.lightened(0.35)
		if not highlighted:
			pill.bg_color.a = 0.30
		var half := bead_gap * 0.62
		draw_style_box(pill, Rect2(-half, top, half * 2.0, bottom_y - top + bead_gap * 0.62))
	if glow > 0.0:
		draw_circle(slot_position(capacity - 1), 62.0, Color(1.0, 0.92, 0.45, 0.4 * glow))
	if _has_art:
		_draw_wrap(rope)
	else:
		# Braided cord: main colour with a lighter strand down the middle.
		draw_line(Vector2.ZERO, Vector2(0, bottom_y + 30), rope.darkened(0.2), ROPE_WIDTH)
		draw_line(Vector2(-2, 0), Vector2(-2, bottom_y + 30), rope.lightened(0.25), 2.0)
		draw_colored_polygon(PackedVector2Array([
			Vector2(-8, bottom_y + 30), Vector2(8, bottom_y + 30), Vector2(12, bottom_y + 58), Vector2(-12, bottom_y + 58),
		]), rope)
		draw_circle(Vector2.ZERO, 13.0, BRASS)
		draw_circle(Vector2.ZERO, 7.0, BRASS.darkened(0.25))


## The cord loops over the brass rod, as in the design, instead of starting under it.
func _draw_wrap(rope: Color) -> void:
	var c := Vector2(0, WRAP_Y)
	var pts := PackedVector2Array()
	for i in 21:
		var a := PI + PI * float(i) / 20.0          # left side, over the top, right side
		pts.append(c + Vector2(cos(a) * 13.0, sin(a) * 15.0))
	pts.append(Vector2(9, 2))
	pts.insert(0, Vector2(-9, 2))
	draw_polyline(pts, rope.darkened(0.45), 11.0, true)
	draw_polyline(pts, rope.lightened(0.12), 7.0, true)
	# a few short dark strokes suggest the twist of the rope
	for i in range(2, 20, 3):
		var a := PI + PI * float(i) / 20.0
		var p := c + Vector2(cos(a) * 13.0, sin(a) * 15.0)
		var t := Vector2(-sin(a), cos(a)) * 3.0
		draw_line(p - t + Vector2(0, -2), p + t + Vector2(0, 2), rope.darkened(0.35), 2.0, true)
