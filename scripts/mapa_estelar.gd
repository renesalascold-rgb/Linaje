class_name MapaEstelar
extends Control
## El mapa de estrellas: se arrastra con el dedo y se toca una estrella para elegirla.

signal elegida(s: int)

const D := preload("res://scripts/datos_espacio.gd")
const ESCALA := 0.66

var o: Espacio
var sel := -1
var libre := 0.0                      ## Ancho que tapa el panel de la derecha
var _centro := Vector2.ZERO           ## Punto del mapa al centro de lo que se ve
var _va := Vector2.INF
var _dedo := Vector2.ZERO
var _movio := false
var _apretado := false
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	_centro = o.g.estrellas[o.g.aqui]["pos"]
	_limitar()


func centrar(s: int) -> void:
	_va = o.g.estrellas[s]["pos"]


func _limitar() -> void:
	var m := Vector2(size.x - libre, size.y) * 0.5 / ESCALA
	var borde := Vector2(26, 34)
	for k in 2:
		var lo: float = m[k] - borde[k]
		var hi: float = o.g.tam[k] - m[k] + borde[k]
		_centro[k] = (lo + hi) * 0.5 if lo > hi else clampf(_centro[k], lo, hi)


func a_pantalla(p: Vector2) -> Vector2:
	return ((p - _centro) * ESCALA + Vector2(size.x - libre, size.y) * 0.5).round()


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_apretado = true
			_movio = false
			_dedo = ev.position
		else:
			if _apretado and not _movio:
				_tocar(ev.position)
			_apretado = false
	elif ev is InputEventMouseMotion and _apretado:
		if not _movio and ev.position.distance_to(_dedo) > 5.0:
			_movio = true
			_dedo = ev.position
		if _movio:
			_va = Vector2.INF
			_centro -= (ev.position - _dedo) / ESCALA
			_dedo = ev.position
			_limitar()


func _tocar(p: Vector2) -> void:
	var mejor := -1
	var d := 18.0
	for s in o.g.estrellas.size():
		var e: Dictionary = o.g.estrellas[s]
		if e["oculta"] or not e["vista"]:
			continue
		var l := a_pantalla(e["pos"]).distance_to(p)
		if l < d:
			d = l
			mejor = s
	sel = mejor
	Sonido.tocar("toque")
	elegida.emit(mejor)


func _process(delta: float) -> void:
	_t += delta
	if _va != Vector2.INF:
		_centro = _centro.lerp(_va, 1.0 - exp(-delta * 8.0))
		if _centro.distance_to(_va) < 1.0:
			_va = Vector2.INF
	_limitar()
	queue_redraw()


func _draw() -> void:
	var g := o.g
	# Fondo: polvo de estrellas y nubes tenues
	draw_rect(Rect2(Vector2.ZERO, size), Color("060918"))
	for k in 90:
		var q := a_pantalla(Vector2(fposmod(k * 97.3, o.g.tam.x + 60.0) - 30.0, fposmod(k * 53.9, o.g.tam.y + 60.0) - 30.0))
		Cuerpo.px(self, q, Color(0.5, 0.6, 0.9, 0.25 + 0.2 * sin(_t + k)))
	for k in 7:
		Cuerpo.halo(self, a_pantalla(Vector2(60 + k * 78, 90 + 130 * absf(sin(k * 1.9)))), 76.0, Color.from_hsv(fposmod(0.6 + k * 0.05, 1.0), 0.6, 0.5, 0.16))
	var yo := a_pantalla(g.estrellas[g.aqui]["pos"])
	# Hasta dónde llega un salto
	var alc := g.alcance() * ESCALA
	var n := int(alc * 1.1)
	for i in n:
		Cuerpo.px(self, yo + Vector2.from_angle(TAU * i / n + _t * 0.05) * alc, Color(Interfaz.ACENTO, 0.5))
	# Ruta a la elegida
	if sel >= 0 and sel != g.aqui:
		var l := g.camino(g.aqui, sel)
		for i in l.size() - 1:
			var a := a_pantalla(g.estrellas[l[i]]["pos"])
			var b := a_pantalla(g.estrellas[l[i + 1]]["pos"])
			var t := a.distance_to(b)
			for k in int(t / 5.0):
				if fposmod(k * 5.0 - _t * 16.0, 10.0) < 6.0:
					Cuerpo.px(self, a.lerp(b, k * 5.0 / t), Color("ffe08a") if i == 0 else Color("a8925a"), 2.0)
	for s in g.estrellas.size():
		_estrella(s)
	# Tú
	Cuerpo.tri(self, yo + Vector2(0, -17 + sin(_t * 4.0)), yo + Vector2(-4, -23 + sin(_t * 4.0)), yo + Vector2(4, -23 + sin(_t * 4.0)), Interfaz.ACENTO)


func _estrella(s: int) -> void:
	var g := o.g
	var e: Dictionary = g.estrellas[s]
	if e["oculta"]:
		return
	var p := a_pantalla(e["pos"])
	if not Rect2(Vector2(-20, -20), size + Vector2(40, 40)).has_point(p):
		return
	if not e["vista"]:
		Cuerpo.px(self, p, Color(0.45, 0.5, 0.75, 0.6), 2.0)
		return
	var c: Color = D.ESTRELLAS[e["tipo"]]["color"]
	var viva: float = e["luz"] / 100.0
	# Aro del dueño
	var d: int = e["dueno"]
	if d != Galaxia.NADIE:
		var col: Color = Interfaz.ACENTO if d == Galaxia.TU else D.PUEBLOS[d]["color"]
		for i in 20:
			if d == Galaxia.TU or not g.pueblos[d]["guerra"] or int(_t * 4.0) % 2 == 0:
				Cuerpo.px(self, p + Vector2.from_angle(TAU * i / 20.0) * 9.0, col)
	if viva <= 0.0:
		Cuerpo.disco(self, p, 3.5, Color("2a2440"))
		Cuerpo.disco(self, p, 2.0, Color("120c20"))
	else:
		Cuerpo.halo(self, p, 10.0, Color(c, 0.5 * viva))
		Cuerpo.disco(self, p, 2.5 + 1.5 * viva, c.darkened(0.5 * (1.0 - viva)))
		Cuerpo.px(self, p - Vector2.ONE, Color(1, 1, 1, viva), 2.0)
	var ve: bool = g.distancia(g.aqui, s) <= g.vision() or d == Galaxia.TU or (d >= 0 and g.pueblos[d]["alianza"])
	if e["nido"] or (e["plaga"] > 0.0 and ve):
		for k in (4 if e["nido"] else 1 + int(e["plaga"] / 3.5)):
			var u := Vector2.from_angle(_t * 1.4 + k * 1.9) * Vector2(9, 6)
			Interfaz.icono(self, p + u - Vector2(4, 4), "polilla")
	if e["piratas"] > 0.0 and ve:
		Cuerpo.tri(self, p + Vector2(6, 8), p + Vector2(12, 8), p + Vector2(9, 3), Color("ff9a5a"))
	for r in g.rastros:
		if r["visto"] and not r["hallado"] and r["estrella"] == s:
			var k := 11.0 + sin(_t * 3.0) * 1.5
			for i in 4:
				var u := Vector2.from_angle(PI * 0.25 + i * PI * 0.5)
				draw_line((p + u * k).round(), (p + u * (k + 4.0)).round(), Color("c9a8ff"), 2.0)
	for q in g.encargos:
		if q["estrella"] == s:
			Interfaz.icono(self, p + Vector2(5, -13), "bandera")
	if s == o.marcada:
		Interfaz.icono(self, p + Vector2(-13, -13), "huella")
	if not e["visitada"]:
		Cuerpo.px(self, p + Vector2(7, -6), Color("fff3b0"), 2.0)
	if s == sel:
		for k in 4:
			var u := Vector2.from_angle(k * PI * 0.5 + _t * 1.2)
			Cuerpo.px(self, p + u * 13.0 - Vector2.ONE, Color.WHITE, 2.0)
		Interfaz.texto(self, p + Vector2(0, 20), e["nombre"], Interfaz.TINTA, HORIZONTAL_ALIGNMENT_CENTER)
	elif s == g.aqui or d == Galaxia.TU or (d >= 0 and g.pueblos[d]["casa"] == s):
		Interfaz.texto(self, p + Vector2(0, 19), e["nombre"] if d < 0 else D.PUEBLOS[d]["corto"], Color(Interfaz.SUAVE, 0.9), HORIZONTAL_ALIGNMENT_CENTER)
