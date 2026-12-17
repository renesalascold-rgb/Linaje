class_name Coro
extends Control
## Cantarle a un clan: toca cuando el aro se cierre sobre la nota. Devuelve de 0 a 1.

signal termino(puntos: float)

const VIAJE := 0.95                   ## Lo que tarda el aro en cerrarse
const MELODIA := [0, 2, 4, 3, 5, 4, 2, 4, 5, 3, 2, 0]

var clan := 0
var notas: Array = []                 ## {t, x, ok}
var t := -1.2
var puntos := 0.0
var _fin := 0.0
var _golpe := ""
var _golpe_t := 0.0
var _compas := 0
var automatico := -1.0                ## Para pruebas: calidad fija


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	var s := 0.0
	for i in 10:
		notas.append({"t": s, "x": (i % 5) - 2, "ok": -1.0, "n": MELODIA[i % 12]})
		s += [0.56, 0.56, 0.84, 0.42, 0.56, 1.12].pick_random() * (1.0 - 0.04 * clan)
	_fin = s + 0.5


func _process(delta: float) -> void:
	t += delta
	_golpe_t -= delta
	if int((t + 2.0) / 0.56) != _compas:
		_compas = int((t + 2.0) / 0.56)
		Sonido.tocar("tambor", 1.0 if _compas % 2 == 0 else 1.25)
	for n in notas:
		if n["ok"] < 0.0:
			if automatico >= 0.0 and t >= n["t"]:
				_juzgar(n, automatico)
			elif t > n["t"] + 0.24:
				_juzgar(n, 0.0)
	if t > _fin + 0.7:
		set_process(false)
		termino.emit(puntos / notas.size())
	queue_redraw()


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		cantar()


func _unhandled_key_input(ev: InputEvent) -> void:
	if ev.pressed and not ev.echo:
		cantar()


func cantar() -> void:
	var mejor = null
	var d := 0.30
	for n in notas:
		if n["ok"] < 0.0 and absf(n["t"] - t) < d:
			d = absf(n["t"] - t)
			mejor = n
	if mejor == null:
		Sonido.tocar("toque", 0.7)
		return
	_juzgar(mejor, 1.0 if d < 0.09 else (0.65 if d < 0.17 else 0.3))


func _juzgar(n: Dictionary, q: float) -> void:
	n["ok"] = q
	puntos += q
	_golpe = "¡Perfecto!" if q >= 1.0 else ("Bien" if q >= 0.6 else ("Casi" if q > 0.0 else "Se fue"))
	_golpe_t = 0.5
	if q > 0.0:
		Sonido.tocar("canto", Tierra.ESCALA[n["n"]])
		if q >= 1.0:
			Sonido.tocar("responde", Tierra.ESCALA[n["n"]])


func _draw() -> void:
	var c := Vector2(size.x * 0.5, size.y - 50.0)
	draw_rect(Rect2(0, c.y - 38, size.x, 84), Color(Interfaz.NOCHE, 0.80))
	draw_rect(Rect2(0, c.y - 38, size.x, 1), DatosTribu.CLANES[clan]["color"])
	Interfaz.texto(self, Vector2(size.x * 0.5, c.y - 27), "Toca cuando el aro cierre sobre la nota", Interfaz.SUAVE, HORIZONTAL_ALIGNMENT_CENTER)
	for n in notas:
		var falta: float = n["t"] - t
		var p := c + Vector2(n["x"] * 52.0, 4.0)
		if n["ok"] >= 0.0:
			var paso := clampf((t - n["t"]) / 0.4, 0.0, 1.0)
			if paso < 1.0 and n["ok"] > 0.0:
				_aro(p, 12.0 + paso * 16.0, Color(1.0, 0.66, 0.88, 1.0 - paso))
			continue
		if falta > VIAJE:
			continue
		var k := clampf(falta / VIAJE, 0.0, 1.0)
		Cuerpo.disco(self, p, 12.0, Color("3a2a55"))
		Cuerpo.disco(self, p, 10.0, Color("ffa8e0") if falta < 0.10 else Color("8f62b4"))
		Interfaz.icono(self, p - Vector2(4, 4), "nota")
		_aro(p, 12.0 + k * 26.0, Color("fff3b0") if falta < 0.14 else Color(1, 1, 1, 0.8))
	if _golpe_t > 0.0:
		Interfaz.texto(self, Vector2(size.x * 0.5, c.y + 40), _golpe, Color("fff3b0") if _golpe == "¡Perfecto!" else Interfaz.TINTA, HORIZONTAL_ALIGNMENT_CENTER)


func _aro(p: Vector2, r: float, col: Color) -> void:
	var n := int(r * 4.5)
	for i in n:
		draw_rect(Rect2((p + Vector2.from_angle(TAU * i / n) * r).floor(), Vector2(2, 2)), col)
