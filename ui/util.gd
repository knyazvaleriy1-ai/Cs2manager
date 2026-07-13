class_name U
extends RefCounted
## UI-хелперы: палитра TARHUN STUDIO (фиолетовый, тёмные оттенки) и фабрики контролов.

const BG := Color("#120d1d")
const BG2 := Color("#1a1229")
const PANEL := Color("#221737")
const PANEL2 := Color("#2c1e47")
const ACCENT := Color("#8b5cf6")
const ACCENT2 := Color("#a78bfa")
const GOLD := Color("#f5c542")
const TEXT := Color("#ece6f8")
const MUTED := Color("#9a8fb8")
const GREEN := Color("#4ade80")
const RED := Color("#f87171")
const CT_BLUE := Color("#60a5fa")
const T_YELLOW := Color("#facc15")


static func label(text: String, size: int = 16, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func title(text: String, size: int = 34) -> Label:
	var l := label(text, size, ACCENT2)
	l.add_theme_constant_override("outline_size", 0)
	return l


static func flat_style(color: Color, radius: int = 8, border: Color = Color.TRANSPARENT, border_w: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	if border_w > 0:
		sb.border_color = border
		sb.set_border_width_all(border_w)
	return sb


static func btn(text: String, cb: Callable, font_size: int = 17) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", ACCENT2)
	b.add_theme_stylebox_override("normal", flat_style(PANEL2, 8, ACCENT, 1))
	b.add_theme_stylebox_override("hover", flat_style(Color("#3a2a5c"), 8, ACCENT2, 1))
	b.add_theme_stylebox_override("pressed", flat_style(Color("#1c1330"), 8, ACCENT, 1))
	b.add_theme_stylebox_override("disabled", flat_style(Color("#1b1526"), 8, Color("#3a3350"), 1))
	b.add_theme_color_override("font_disabled_color", Color("#5d5478"))
	b.pressed.connect(cb)
	return b


static func menu_btn(text: String, cb: Callable) -> Button:
	var b := btn(text, cb, 20)
	b.custom_minimum_size = Vector2(420, 56)
	return b


static func panel(color: Color = PANEL, radius: int = 10) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", flat_style(color, radius))
	return p


static func vbox(sep: int = 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func hbox(sep: int = 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func spacer(vertical: bool = true) -> Control:
	var c := Control.new()
	if vertical:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


## Красивый тематический фон: градиент + декоративные "лучи" и сетка.
static func add_background(root: Control) -> void:
	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color("#1e1433"), BG])
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.15)
	gt.fill_to = Vector2(0.5, 1.2)
	bg.texture = gt
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	root.add_child(bg)
	# Декоративные диагональные полосы
	for i in range(5):
		var stripe := ColorRect.new()
		stripe.color = Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.035 + 0.012 * i)
		stripe.rotation_degrees = -18.0
		stripe.position = Vector2(-200 + i * 420, -150)
		stripe.size = Vector2(90 + i * 22, 2200)
		stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(stripe)


static func line_edit(placeholder: String, value: String = "") -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = placeholder
	e.text = value
	e.add_theme_color_override("font_color", TEXT)
	e.add_theme_stylebox_override("normal", flat_style(BG2, 6, Color("#463763"), 1))
	e.add_theme_stylebox_override("focus", flat_style(BG2, 6, ACCENT, 2))
	e.custom_minimum_size = Vector2(0, 40)
	return e


static func scroll(inner: Control) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(inner)
	return sc


static func center(inner: Control) -> CenterContainer:
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(inner)
	return c


static func country_flag(cc: String) -> String:
	# Юникод-флаг из кода страны (FR -> 🇫🇷)
	var out := ""
	for ch in cc.to_upper():
		var code := ch.unicode_at(0)
		if code >= 65 and code <= 90:
			out += String.chr(0x1F1E6 + code - 65)
	return out
