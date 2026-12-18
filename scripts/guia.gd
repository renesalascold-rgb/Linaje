class_name Guia
extends Control
## Una guía corta: páginas con un dibujo que se mueve, un título y un texto. Sale la primera vez que algo
## pasa, y desde la pausa se puede volver a ver. Pausa el juego mientras está abierta.

signal cerrada

var paginas: Array = []               ## {t (título), x (texto), d (dibujo)}
var k := 0
var _t := 0.0
var _dibujo: Control
var _titulo: Label
var _texto: Label
var _puntos: Control
var _boton: Button
var _pausaba := false


static func crear(l: Array) -> Guia:
	var g := Guia.new()
	g.paginas = l
	return g


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_pausaba = get_tree().paused
	get_tree().paused = true
	var velo := ColorRect.new()
	velo.color = Color(Interfaz.NOCHE, 0.6)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(velo)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cc)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Interfaz.caja(Color(Interfaz.FONDO, 0.97), Color("ffd166"), 5))
	cc.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	h.add_child(Interfaz.con_icono("idea"))
	_titulo = Interfaz.rotulo("", Color("ffd166"), 8, false)
	_titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_titulo)
	v.add_child(h)
	_dibujo = Control.new()
	_dibujo.custom_minimum_size = Vector2(236, 62)
	_dibujo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dibujo.draw.connect(_dibujar)
	v.add_child(_dibujo)
	_texto = Interfaz.rotulo("", Interfaz.TINTA, 8, false, 236)
	v.add_child(_texto)
	var f := HBoxContainer.new()
	f.add_theme_constant_override("separation", 4)
	_puntos = Control.new()
	_puntos.custom_minimum_size = Vector2(60, 18)
	_puntos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_puntos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_puntos.draw.connect(_dibujar_puntos)
	f.add_child(_puntos)
	_boton = Interfaz.boton("", _siguiente, true, 84)
	_boton.custom_minimum_size.y = 18
	f.add_child(_boton)
	v.add_child(f)
	_ver()


func _ver() -> void:
	var p: Dictionary = paginas[k]
	_titulo.text = p["t"]
	_texto.text = p["x"]
	_boton.text = "Siguiente" if k < paginas.size() - 1 else "Entendido"
	_t = 0.0
	_puntos.queue_redraw()


func _siguiente() -> void:
	if k + 1 >= paginas.size():
		cerrar()
	else:
		k += 1
		_ver()


func cerrar() -> void:
	if is_queued_for_deletion():
		return
	get_tree().paused = _pausaba
	cerrada.emit()
	queue_free()


func _process(d: float) -> void:
	_t += d
	_dibujo.queue_redraw()


func _notification(que: int) -> void:
	if que == NOTIFICATION_WM_GO_BACK_REQUEST:
		cerrar()


func _dibujar_puntos() -> void:
	if paginas.size() < 2:
		return
	for i in paginas.size():
		Cuerpo.disco(_puntos, Vector2(6 + i * 10, 9), 3.0, Color("ffd166") if i == k else Interfaz.LINEA)


# ==================== Dibujos ====================
func _dibujar() -> void:
	var c := _dibujo
	var w := c.size
	c.draw_rect(Rect2(Vector2.ZERO, w), Color("0e1630"))
	for i in 18:                                # Estrellitas de fondo
		var q := Vector2(fposmod(i * 53.0 + _t * (2.0 + i % 3), w.x), fposmod(i * 29.0, w.y))
		Cuerpo.px(c, q, Color(1, 1, 1, 0.25 + 0.2 * sin(_t * 2.0 + i)))
	match paginas[k]["d"]:
		"controles": _controles(c, w)
		"recursos": _recursos(c, w)
		"flecha": _flecha(c, w)
		"mapa": _mapa(c, w)
		"mercado": _mercado(c, w)
		"nave": _nave(c, w)
		"cuidar": _cuidar(c, w)
		"colonia": _colonia(c, w)
		"mini": _mini(c, w)
		"pelea": _pelea(c, w)
		"tropas": _tropas(c, w)
		"zoom": _zoom(c, w)
	c.draw_rect(Rect2(Vector2.ZERO, w), Interfaz.LINEA, false, 1.0)


func _dedo(c: Control, p: Vector2, toca := false) -> void:
	Cuerpo.disco(c, p + Vector2(3, 6), 5.0, Color("f2c9a8"))
	Cuerpo.disco(c, p + Vector2(1, 2), 3.0, Color("f2c9a8"))
	Cuerpo.disco(c, p, 2.0, Color("ffe0cc"))
	if toca:
		c.draw_arc(p, 6.0 + fmod(_t * 12.0, 6.0), 0, TAU, 16, Color(1, 1, 1, 0.6), 1.0)


func _nave_ic(c: Control, p: Vector2, d: Vector2, k := 1.0) -> void:
	CuerpoNave.nave(c, p, d, _t, Interfaz.ACENTO, 0.0, 0, 6.0 * k)


func _controles(c: Control, w: Vector2) -> void:
	var pc := Vector2(38, 27)
	c.draw_arc(pc, 16, 0, TAU, 28, Color(Interfaz.TINTA, 0.35), 1.0)
	var u := Vector2.from_angle(_t * 1.6)
	Cuerpo.disco(c, pc + u * 9.0, 6.0, Color(Interfaz.TINTA, 0.55))
	_dedo(c, pc + u * 9.0 + Vector2(4, 4))
	var nv := Vector2(118, 31) + u * 16.0
	_nave_ic(c, nv, u)
	for i in 4:
		Cuerpo.px(c, nv - u * (8.0 + i * 4.0), Color(Interfaz.ACENTO, 0.6 - i * 0.12), 2.0)
	var pt := Vector2(198, 26)
	Cuerpo.disco(c, pt, 13.0, Color(Interfaz.NOCHE, 0.7))
	c.draw_arc(pt, 13, 0, TAU, 24, Color("ff8f9c"), 1.0)
	Interfaz.icono(c, pt - Vector2(8, 8), "mira", 2.0)
	if int(_t * 3.0) % 2 == 0:
		Cuerpo.disco(c, pt, 9.0, Color("ff8f9c", 0.5))
		for i in 3:
			Cuerpo.px(c, nv + u * (10.0 + i * 8.0 + fmod(_t * 60.0, 8.0)), Color.WHITE, 2.0)
	var pi := Vector2(160, 38)
	Cuerpo.disco(c, pi, 9.0, Color(Interfaz.NOCHE, 0.7))
	c.draw_arc(pi, 9, 0, TAU, 20, Interfaz.LINEA, 1.0)
	for y in 3:
		c.draw_rect(Rect2(pi.x - 4 + y, pi.y - 3 + y, 2, 1), Interfaz.TINTA)
		c.draw_rect(Rect2(pi.x - 4 + y, pi.y + 3 - y, 2, 1), Interfaz.TINTA)
	Interfaz.texto(c, Vector2(38, 58), "volar", Interfaz.SUAVE, HORIZONTAL_ALIGNMENT_CENTER)
	Interfaz.texto(c, Vector2(204, 52), "disparar", Interfaz.SUAVE, HORIZONTAL_ALIGNMENT_CENTER)
	Interfaz.texto(c, Vector2(160, 58), "impulso", Interfaz.SUAVE, HORIZONTAL_ALIGNMENT_CENTER)


func _recursos(c: Control, w: Vector2) -> void:
	var l := [["corazon", Color("ff8fa8"), "vida"], ["energia", Color("ffe08a"), "luz"], ["lumen", Color("fff3b0"), "lumen"], ["bienes", Color("ffd98a"), "buche"]]
	for i in l.size():
		var p := Vector2(12 + i * 56, 8)
		var sube := sin(_t * 3.0 + i) * 1.5 if int(_t) % 4 == i else 0.0
		c.draw_rect(Rect2(p + Vector2(-2, -2 + sube), Vector2(50, 14)), Color(Interfaz.NOCHE, 0.8))
		Interfaz.icono(c, p + Vector2(0, 1 + sube), l[i][0])
		if i < 2:
			c.draw_rect(Rect2(p + Vector2(11, 4 + sube), Vector2(34, 4)), Color(l[i][1]).darkened(0.6))
			c.draw_rect(Rect2(p + Vector2(11, 4 + sube), Vector2(roundf(34 * (0.5 + 0.4 * sin(_t + i))), 4)), l[i][1])
		else:
			Interfaz.texto(c, p + Vector2(12, 9 + sube), ["", "", "120", "4/10"][i], Interfaz.TINTA)
		Interfaz.texto(c, p + Vector2(23, 22), l[i][2], Interfaz.SUAVE, HORIZONTAL_ALIGNMENT_CENTER)
	for i in 5:
		var g: String = ["hielo", "metal", "esporas", "gas", "cristal"][i]
		var p := Vector2(34 + i * 40, 42 + sin(_t * 2.5 + i) * 2.0)
		Interfaz.icono(c, p, g, 2.0)
	_dedo(c, Vector2(120, 12) + Vector2(sin(_t) * 60.0, 0), fmod(_t, 1.0) < 0.3)


func _flecha(c: Control, w: Vector2) -> void:
	var pl := Vector2(178, 30)
	Cuerpo.disco(c, pl, 17.0, Color("2f7fb8"))
	Cuerpo.disco(c, pl + Vector2(-5, -4), 7.0, Color("3f9a5a"))
	Cuerpo.disco(c, pl + Vector2(6, 6), 4.0, Color("3f9a5a"))
	for i in 12:
		Cuerpo.px(c, pl + Vector2.from_angle(TAU * i / 12.0 + _t) * 22.0, Color("c9a8ff"), 2.0)
	var k := fmod(_t * 0.4, 1.0)
	var nv := Vector2(30, 34).lerp(Vector2(150, 34), smoothstep(0.0, 0.8, k))
	_nave_ic(c, nv, Vector2.RIGHT)
	var pf := Vector2(84 + sin(_t * 5.0) * 3.0, 14)
	Cuerpo.tri(c, pf + Vector2(8, 0), pf + Vector2(-2, -5), pf + Vector2(-2, 5), Color("c9a8ff"))
	if k > 0.75:
		var r := Rect2(148, 50, 60, 11)
		c.draw_rect(r, Interfaz.ACENTO)
		Interfaz.texto(c, r.get_center() + Vector2(0, 3), "BAJAR", Interfaz.NOCHE, HORIZONTAL_ALIGNMENT_CENTER)
		_dedo(c, r.get_center() + Vector2(6, 2), true)


func _mapa(c: Control, w: Vector2) -> void:
	var l := [Vector2(40, 34), Vector2(92, 18), Vector2(110, 46), Vector2(160, 28), Vector2(206, 44), Vector2(196, 14)]
	var de: Vector2 = l[0]
	c.draw_arc(de, 78, 0, TAU, 60, Color("8fe0a8", 0.4), 1.0)
	for i in l.size():
		Cuerpo.halo(c, l[i], 5.0, Color(1.0, 0.9, 0.6, 0.3))
		Cuerpo.disco(c, l[i], 2.0, Color("ffe08a") if i != 0 else Interfaz.ACENTO)
	var k := fmod(_t * 0.5, 1.0)
	var a: Vector2 = l[2]
	for i in 10:
		var q := de.lerp(a, i / 10.0)
		if i / 10.0 < k:
			Cuerpo.px(c, q, Color("c9a8ff"), 2.0)
	_dedo(c, a + Vector2(3, 3), k > 0.85)
	c.draw_rect(Rect2(176, 52, 52, 9), Interfaz.ACENTO)
	Interfaz.texto(c, Vector2(202, 59), "Saltar", Interfaz.NOCHE, HORIZONTAL_ALIGNMENT_CENTER)
	Interfaz.icono(c, Vector2(4, 52), "energia")
	c.draw_rect(Rect2(14, 55, 40, 3), Color("ffe08a").darkened(0.6))
	c.draw_rect(Rect2(14, 55, roundf(40 * (1.0 - k * 0.4)), 3), Color("ffe08a"))


func _mercado(c: Control, w: Vector2) -> void:
	var k := fmod(_t * 0.35, 1.0)
	Cuerpo.disco(c, Vector2(36, 34), 16.0, Color("d8a860"))
	Cuerpo.disco(c, Vector2(200, 34), 16.0, Color("b8d8f0"))
	Interfaz.texto(c, Vector2(36, 60), "compras", Color("8fe0a8"), HORIZONTAL_ALIGNMENT_CENTER)
	Interfaz.texto(c, Vector2(200, 60), "vendes", Color("ffd98a"), HORIZONTAL_ALIGNMENT_CENTER)
	var p := Vector2(56, 30).lerp(Vector2(172, 30), k)
	_nave_ic(c, p, Vector2.RIGHT)
	Interfaz.icono(c, p + Vector2(-6, -16), "cristal", 1.0)
	Interfaz.texto(c, Vector2(36, 12), "-20", Color("8fe0a8"), HORIZONTAL_ALIGNMENT_CENTER)
	if k > 0.8:
		for i in 4:
			Interfaz.icono(c, Vector2(186 + i * 6, 8 - (k - 0.8) * 60.0 + i * 2), "lumen")
		Interfaz.texto(c, Vector2(200, 12), "+45", Color("ffd98a"), HORIZONTAL_ALIGNMENT_CENTER)


func _nave(c: Control, w: Vector2) -> void:
	var n := int(fmod(_t * 0.8, 4.0))
	_nave_ic(c, Vector2(58, 32), Vector2.RIGHT, 1.5 + n * 0.25)
	var l := [["Caparazón", "corazon"], ["Aguijón", "mira"], ["Vela", "energia"]]
	for i in l.size():
		var y := 12 + i * 16
		Interfaz.icono(c, Vector2(116, y), l[i][1])
		Interfaz.texto(c, Vector2(128, y + 7), l[i][0], Interfaz.TINTA)
		for j in 3:
			c.draw_rect(Rect2(186 + j * 9, y + 2, 7, 4), Color("7df3e1") if j < (n + i) % 4 else Color("35527a"))
	Interfaz.icono(c, Vector2(116, 56), "lumen")
	Interfaz.icono(c, Vector2(130, 56), "metal")
	Interfaz.icono(c, Vector2(144, 56), "cristal")


func _cuidar(c: Control, w: Vector2) -> void:
	var l := [["sol", "Calor", 0.25], ["gota", "Agua", 0.85], ["aire", "Aire", 0.4]]
	var k := clampf(fmod(_t * 0.4, 1.2), 0.0, 1.0)
	for i in l.size():
		var y := 12 + i * 15
		var meta: float = [0.5, 0.7, 0.55][i]
		var v: float = lerpf(l[i][2], meta, smoothstep(0.0, 1.0, k))
		Interfaz.icono(c, Vector2(12, y), l[i][0])
		Interfaz.texto(c, Vector2(24, y + 7), l[i][1], Interfaz.TINTA)
		c.draw_rect(Rect2(60, y + 2, 110, 4), Color("2a2440"))
		c.draw_rect(Rect2(60, y + 2, roundf(110 * v), 4), Color("8fe0a8") if absf(v - meta) < 0.08 else Color("ffb27a"))
		c.draw_rect(Rect2(60 + roundf(110 * meta), y, 1, 8), Color.WHITE)
	var pl := Vector2(206, 30)
	Cuerpo.disco(c, pl, 15.0, Color("9a8478").lerp(Color("3f9a5a"), k))
	Cuerpo.disco(c, pl + Vector2(-4, -3), 6.0, Color("2f7fb8").lerp(Color("7fd0d8"), k))
	Interfaz.icono(c, pl + Vector2(-4, 18), "cara" if k > 0.7 else "triste")


func _colonia(c: Control, w: Vector2) -> void:
	c.draw_rect(Rect2(0, 46, w.x, 16), Color("24604a"))
	var n := 1 + int(fmod(_t * 0.7, 3.0))
	for i in n:
		var p := Vector2(70 + i * 46, 46)
		for k in 14:
			Cuerpo.px(c, p + Vector2.from_angle(PI + PI * k / 13.0) * Vector2(16, 13), Interfaz.ACENTO, 2.0)
		Cuerpo.px(c, p + Vector2(-3, -5), Color("fff3b0"), 2.0)
	for i in 3:
		var q := Vector2(30 + i * 18, 40 - fmod(_t * 18.0 + i * 9.0, 30.0))
		Interfaz.icono(c, q, "lumen")
	Interfaz.icono(c, Vector2(196, 30), "metal", 2.0)
	Interfaz.texto(c, Vector2(212, 26), "+%d" % (int(_t * 2.0) % 9), Interfaz.TINTA, HORIZONTAL_ALIGNMENT_CENTER)


func _mini(c: Control, w: Vector2) -> void:
	c.draw_rect(Rect2(0, 0, w.x, w.y), Color("3a2e34"))
	var l := [Vector2(40, 20), Vector2(96, 40), Vector2(150, 18), Vector2(196, 42)]
	var k := int(fmod(_t * 1.5, 4.0))
	for i in l.size():
		if i >= k:
			Cuerpo.halo(c, l[i], 9.0, Color(0.9, 0.8, 0.6, 0.35))
			Interfaz.icono(c, l[i] - Vector2(8, 8), "metal", 2.0)
		else:
			Interfaz.texto(c, l[i] + Vector2(0, -6 - fmod(_t * 10.0, 6.0)), "+1", Interfaz.TINTA, HORIZONTAL_ALIGNMENT_CENTER)
	_dedo(c, l[mini(k, 3)] + Vector2(4, 4), true)


func _pelea(c: Control, w: Vector2) -> void:
	Cuerpo.halo(c, Vector2(190, 30), 22.0, Color(1.0, 0.9, 0.6, 0.35))
	Cuerpo.disco(c, Vector2(190, 30), 9.0, Color("ffe08a"))
	for i in 4:
		var p := Vector2(190, 30) + Vector2.from_angle(_t * 1.5 + i * TAU / 4.0) * 20.0
		CuerpoNave.polilla(c, p, Vector2.from_angle(_t * 1.5 + i * TAU / 4.0 + PI * 0.5), _t + i, 5.0, 0.0, false, false)
	var nv := Vector2(60, 32)
	_nave_ic(c, nv, Vector2.RIGHT)
	for i in 4:
		var x := fmod(_t * 120.0 + i * 30.0, 110.0)
		Cuerpo.px(c, nv + Vector2(10 + x, sin(i) * 3.0), Color.WHITE, 2.0)
	for i in 3:
		Interfaz.icono(c, Vector2(120 + i * 10, 46 + sin(_t * 4.0 + i) * 2.0), "lumen")


func _tropas(c: Control, w: Vector2) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, w), Color("24402e"))
	var a := Vector2(50, 34)
	var b := Vector2(186, 30)
	c.draw_arc(a, 16, 0, TAU, 24, Color("7df3e1", 0.6), 1.0)
	c.draw_arc(b, 16, 0, TAU, 24, Color("ff8f9c", 0.6), 1.0)
	var k := fmod(_t * 0.5, 1.0)
	_bandera(c, a + Vector2(0, -6), Interfaz.ACENTO, "12")
	if k < 0.35:
		_dedo(c, a + Vector2(2, 0), true)
	else:
		var q := a.lerp(b, smoothstep(0.35, 0.8, k))
		for i in 12:
			var r := a.lerp(q, i / 12.0)
			Cuerpo.px(c, r, Color(Interfaz.ACENTO, 0.7), 1.0)
		_bandera(c, q + Vector2(0, -6), Interfaz.ACENTO, "12")
		_dedo(c, b + Vector2(2, 0), k > 0.8)
	Interfaz.texto(c, Vector2(50, 58), "toca tu tropa", Interfaz.SUAVE, HORIZONTAL_ALIGNMENT_CENTER)
	Interfaz.texto(c, Vector2(186, 58), "y luego a dónde", Interfaz.SUAVE, HORIZONTAL_ALIGNMENT_CENTER)


func _bandera(c: Control, p: Vector2, col: Color, n: String) -> void:
	c.draw_rect(Rect2(p + Vector2(0, -8), Vector2(1, 10)), Interfaz.TINTA)
	c.draw_rect(Rect2(p + Vector2(1, -8), Vector2(12, 7)), col)
	Interfaz.texto(c, p + Vector2(3, -2), n, Interfaz.NOCHE)


func _zoom(c: Control, w: Vector2) -> void:
	var k := 0.5 + 0.5 * sin(_t * 1.5)
	var m := Vector2(118, 31)
	var r := lerpf(14.0, 26.0, k)
	c.draw_rect(Rect2(m - Vector2(r * 2.0, r), Vector2(r * 4.0, r * 2.0)), Color("3f7a4a"))
	c.draw_rect(Rect2(m - Vector2(r * 2.0, r), Vector2(r * 4.0, r * 2.0)), Interfaz.LINEA, false, 1.0)
	Cuerpo.disco(c, m + Vector2(-r * 0.6, 0), r * 0.25, Color("ffd166"))
	Cuerpo.disco(c, m + Vector2(r * 0.8, r * 0.2), r * 0.2, Color("ff8f9c"))
	var u := Vector2(1, -0.5).normalized()
	_dedo(c, m + u * (10.0 + 22.0 * k))
	_dedo(c, m - u * (10.0 + 22.0 * k))
	Interfaz.texto(c, Vector2(40, 58), "junta: lejos", Interfaz.SUAVE, HORIZONTAL_ALIGNMENT_CENTER)
	Interfaz.texto(c, Vector2(200, 58), "abre: cerca", Interfaz.SUAVE, HORIZONTAL_ALIGNMENT_CENTER)
