class_name Interfaz
extends RefCounted
## Piezas de interfaz con el mismo aspecto en todas las ventanas.

const TINTA := Color("eafff8")
const SUAVE := Color("8fb6c4")
const FONDO := Color("0b1226")
const PANEL := Color("131d3a")
const LINEA := Color("35527a")
const ACENTO := Color("7df3e1")
const NOCHE := Color("070a18")

static var fuente: Font = load("res://fuentes/Tiny5.ttf")


static func texto(ci: CanvasItem, p: Vector2, t: String, c := TINTA, al := HORIZONTAL_ALIGNMENT_LEFT, tam := 8) -> void:
	var w := fuente.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	if al == HORIZONTAL_ALIGNMENT_CENTER:
		p.x -= w * 0.5
	elif al == HORIZONTAL_ALIGNMENT_RIGHT:
		p.x -= w
	p = p.round()
	for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(1, 1), Vector2(-1, 1)]:
		ci.draw_string(fuente, p + d, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(NOCHE, c.a))
	ci.draw_string(fuente, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, c)


static func caja(fondo: Color, linea: Color, relleno := 4) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fondo
	s.border_color = linea
	s.set_border_width_all(1)
	s.anti_aliasing = false
	s.set_corner_radius_all(2)
	s.corner_detail = 1
	s.set_content_margin_all(relleno)
	return s


static func boton(t: String, al_tocar: Callable, principal := false, ancho := 0) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(ancho, 22)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 8)
	var f := ACENTO if principal else PANEL
	var l := Color("d9fff6") if principal else LINEA
	b.add_theme_stylebox_override("normal", caja(f, l))
	b.add_theme_stylebox_override("hover", caja(f, l))
	b.add_theme_stylebox_override("pressed", caja(f.darkened(0.25), l))
	b.add_theme_stylebox_override("disabled", caja(Color(PANEL, 0.5), Color(LINEA, 0.4)))
	var c := NOCHE if principal else TINTA
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, c)
	b.add_theme_color_override("font_disabled_color", Color(SUAVE, 0.5))
	b.pressed.connect(func():
		Sonido.tocar("toque")
		al_tocar.call())
	return b


static func rotulo(t: String, c := TINTA, tam := 8, centrado := true, ancho := 0) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", c)
	l.add_theme_constant_override("line_spacing", 0)
	if centrado:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if ancho > 0:
		l.custom_minimum_size.x = ancho
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## Margen izquierdo y derecho que ocupan la cámara frontal o las esquinas curvas.
static func margenes(v: Vector2) -> Vector2:
	var w := Vector2(DisplayServer.window_get_size())
	var s := DisplayServer.get_display_safe_area()
	if w.x <= 0.0 or not OS.has_feature("mobile") or s.size.x <= 0:
		return Vector2.ZERO
	var k := v.x / w.x
	return Vector2(clampf(s.position.x * k, 0.0, 40.0), clampf((w.x - s.end.x) * k, 0.0, 40.0))
