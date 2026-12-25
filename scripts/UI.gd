extends RefCounted
## Shared look for buttons, panels and labels, so every screen uses the same style.

const INK := Color("#5a3d1e")
const CREAM := Color("#fff8ec")
const GREEN := Color("#4fbf6a")
const GOLD := Color("#f5b82e")
const BLUE := Color("#4d96ff")
const BROWN := Color("#8a5a2b")
const RED := Color("#e05a4f")
const PURPLE := Color("#8e5be0")
const GREY := Color("#b9b2a6")


## Rounded box with a darker bottom edge, which gives buttons a pressable look.
static func box(fill: Color, radius: int = 22) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.set_corner_radius_all(radius)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	s.border_width_bottom = 5
	s.border_color = fill.darkened(0.25)
	return s


## A solid button with rounded corners. `fill` is the normal colour; the states darken or fade it.
## Glossy face from the shared texture, tinted to `fill`. Gradient, top shine, bottom
## bevel and outline all come from art/ui_button.png, so every button matches.
static func glossy(fill: Color, pressed: bool = false) -> StyleBox:
	if not ResourceLoader.exists("res://art/ui_button.png"):
		return box(fill)
	var s := StyleBoxTexture.new()
	s.texture = load("res://art/ui_button.png")
	s.texture_margin_left = 30
	s.texture_margin_right = 30
	s.texture_margin_top = 30
	s.texture_margin_bottom = 34
	s.modulate_color = fill.darkened(0.12) if pressed else fill
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 12 if pressed else 8
	s.content_margin_bottom = 14 if pressed else 18
	return s


## Soft framed card, tinted to `fill`.
static func glossy_panel(fill: Color, margin: int = 24) -> StyleBox:
	if not ResourceLoader.exists("res://art/ui_panel.png"):
		var f := box(fill, 28)
		f.set_content_margin_all(margin)
		return f
	var s := StyleBoxTexture.new()
	s.texture = load("res://art/ui_panel.png")
	s.set_texture_margin_all(32)
	s.modulate_color = fill
	s.set_content_margin_all(margin)
	return s


## Big chunky text, as in the mockups: light letters with a dark outline and a drop shadow.
static func style_text(c: Control, size: int, colour: Color, outline: Color, outline_size: int = 7) -> void:
	c.add_theme_font_size_override("font_size", size)
	c.add_theme_color_override("font_color", colour)
	c.add_theme_color_override("font_outline_color", outline)
	c.add_theme_constant_override("outline_size", outline_size)
	c.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.3))
	c.add_theme_constant_override("shadow_offset_y", 3)
	c.add_theme_constant_override("shadow_offset_x", 0)


## A glossy button. `fill` is the normal colour; pressed sinks it a little.
static func button(text: String, fill: Color, font_size: int = 28, min_size: Vector2 = Vector2(360, 84)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	style_text(b, font_size, Color.WHITE, fill.darkened(0.55), maxi(4, font_size / 5))
	for state in ["font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.75))
	b.add_theme_stylebox_override("normal", glossy(fill))
	b.add_theme_stylebox_override("hover", glossy(fill.lightened(0.06)))
	b.add_theme_stylebox_override("pressed", glossy(fill, true))
	b.add_theme_stylebox_override("focus", glossy(fill))
	b.add_theme_stylebox_override("disabled", glossy(GREY))
	add_shine(b)
	return b


## White highlight across the top of a button. A separate layer, so it stays white
## whatever colour the button is tinted.
static func add_shine(b: Control) -> void:
	if not ResourceLoader.exists("res://art/ui_shine.png"):
		return
	var shine := NinePatchRect.new()
	shine.texture = load("res://art/ui_shine.png")
	shine.patch_margin_left = 18
	shine.patch_margin_right = 18
	shine.patch_margin_top = 14
	shine.patch_margin_bottom = 4
	shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shine.anchor_right = 1.0
	shine.anchor_bottom = 0.42
	shine.offset_left = 9
	shine.offset_right = -9
	shine.offset_top = 6
	b.add_child(shine)
	b.move_child(shine, 0)


static func _pressed_box(fill: Color) -> StyleBoxFlat:
	var s := box(fill.darkened(0.1))
	s.border_width_bottom = 2
	return s


## Round 3D level button, like the gold buttons on the mockup's level path.
## `current` adds a bright ring so the next level stands out.
static func circle(text: String, fill: Color, diameter: float, current: bool) -> Button:
	var b := Button.new()
	b.text = text
	var height := diameter * 1.094          # the texture includes the rim below the face
	b.custom_minimum_size = Vector2(diameter, height)
	b.size = Vector2(diameter, height)
	style_text(b, int(diameter * 0.34), Color.WHITE, fill.darkened(0.55), 6)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.85))
	var face: StyleBox
	if ResourceLoader.exists("res://art/ui_coin.png"):
		var t := StyleBoxTexture.new()
		t.texture = load("res://art/ui_coin.png")
		t.modulate_color = fill.lightened(0.22)
		t.content_margin_bottom = height - diameter + 4
		face = t
	else:
		face = box(fill, int(diameter / 2.0))
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, face)
	if current:
		var ring := Control.new()
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ring.draw.connect(func():
			ring.draw_arc(Vector2(diameter / 2.0, diameter / 2.0), diameter / 2.0 + 6.0, 0, TAU, 48, Color("#fff3b0"), 5.0, true))
		b.add_child(ring)
	return b


static func panel(fill: Color = CREAM, radius: int = 30, margin: int = 28) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", glossy_panel(fill, margin))
	return p


static func label(text: String, font_size: int, colour: Color = INK, align: int = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", colour)
	return l


static func full_rect_dim(alpha: float = 0.55) -> ColorRect:
	var d := ColorRect.new()
	d.color = Color(0, 0, 0, alpha)
	d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	d.mouse_filter = Control.MOUSE_FILTER_STOP
	return d


## Makes `c` cover the whole screen, now and after every viewport resize.
##
## Needed because a Control whose parent is not a Control (a plain Node or a CanvasLayer)
## measures itself against the viewport, and on Android the viewport is still empty while
## the screens are being built. Without this the control stays at zero size and everything
## anchored inside it collapses into the top-left corner.
static func fill_screen(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var viewport := c.get_viewport()
	if viewport == null:
		return
	var apply := func():
		if is_instance_valid(c):
			c.position = Vector2.ZERO
			c.size = viewport.get_visible_rect().size
	apply.call()
	viewport.size_changed.connect(apply)


## A full-screen Control added to `parent` (usually a CanvasLayer), safe against resizes.
## Put overlay contents inside this instead of straight onto the layer.
static func screen_root(parent: Node) -> Control:
	var root := Control.new()
	# Passes clicks through: a full-screen holder must never swallow taps meant for the
	# board below it. Overlays that should block input use full_rect_dim() inside.
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(root)
	fill_screen(root)
	return root


static func centred(child: Control) -> CenterContainer:
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.add_child(child)
	return c
