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
static func button(text: String, fill: Color, font_size: int = 28, min_size: Vector2 = Vector2(360, 84)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.6))
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.25))
	b.add_theme_constant_override("outline_size", 3)
	b.add_theme_stylebox_override("normal", box(fill))
	b.add_theme_stylebox_override("hover", box(fill.lightened(0.08)))
	b.add_theme_stylebox_override("pressed", _pressed_box(fill))
	b.add_theme_stylebox_override("disabled", box(GREY))
	b.add_theme_stylebox_override("focus", box(fill))
	return b


static func _pressed_box(fill: Color) -> StyleBoxFlat:
	var s := box(fill.darkened(0.1))
	s.border_width_bottom = 2
	return s


## Circular level node. `current` adds a bright ring.
static func circle(text: String, fill: Color, diameter: float, current: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(diameter, diameter)
	b.size = Vector2(diameter, diameter)
	b.add_theme_font_size_override("font_size", 30)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.7))
	var r := int(diameter / 2.0)
	var normal := box(fill, r)
	normal.border_width_bottom = 6
	normal.border_color = fill.darkened(0.3)
	if current:
		normal.border_width_top = 4
		normal.border_width_left = 4
		normal.border_width_right = 4
		normal.border_color = Color("#fff3b0")
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", normal)
	b.add_theme_stylebox_override("pressed", normal)
	b.add_theme_stylebox_override("focus", normal)
	b.add_theme_stylebox_override("disabled", box(GREY, r))
	return b


static func panel(fill: Color = CREAM, radius: int = 30, margin: int = 28) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	s.shadow_color = Color(0, 0, 0, 0.25)
	s.shadow_size = 10
	p.add_theme_stylebox_override("panel", s)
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


static func centred(child: Control) -> CenterContainer:
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.add_child(child)
	return c
