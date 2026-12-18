class_name Minijuego
extends Control
## Minijuegos cortos para quien quiera trabajar en vez de esperar:
## "excavar" (tocar las vetas), "atrapar" (mover la red), "ritmo" (tocar a tiempo) y "regatear" (a tiempo, en el mercado).
## Al acabar avisa con `terminado(aciertos, raros)`; la ventana que lo abre reparte el premio.

signal terminado(aciertos: int, raros: int)

const D := preload("res://scripts/datos_espacio.gd")
const TAM := Vector2(250, 112)
const RONDAS := 5

var modo := "excavar"
var a := Color("9a8478")              ## Colores del mundo
var b := Color("62525a")
var c := Color("c8b098")
var bien := "metal"
var veta := "cristal"
var tema := "colonia"                 ## En "ritmo": "colonia" o "cuidar"
var estado := "listo"                 ## "listo", "juego" o "fin"
var queda := 0.0
var aciertos := 0
var raros := 0
var fallos := 0
var marcas: Array = []                ## En "ritmo" y "regatear": true o false por ronda
var rondas := RONDAS

var _t := 0.0
var _cosas: Array = []                ## {p, v, vida, max, que ("bien", "raro" o "malo"), f}
var _sale := 0.0
var _chispas: Array = []              ## {p, v, c, t}
var _letreros: Array = []             ## {p, t, texto, c}
var _red := 0.5
var _aguja := 0.0
var _sentido := 1.0
var _zona := Vector2(0.4, 0.62)
var _pausa := 0.0
var _ronda_t := 0.0
var _temblor := 0.0
var _fin_t := 0.0
var _rng := RandomNumberGenerator.new()
var _piedras: Array = []              ## Manchas del fondo: {p, r, c}


static func crear(m: String, mundo: Dictionary, b0: String, v0: String) -> Minijuego:
	var x := Minijuego.new()
	x.modo = m
	x.bien = b0
	x.veta = v0
	var t: Dictionary = D.PLANETAS[mundo.get("tipo", "rocoso")]
	x.a = t["a"]
	x.b = t["b"]
	x.c = t["c"]
	x._rng.seed = int(mundo.get("semilla", 1)) * 13 + Time.get_ticks_msec()
	if m == "regatear":
		x.rondas = 3
	return x


func a_tiempo() -> bool:
	return modo in ["ritmo", "regatear"]


func _ready() -> void:
	custom_minimum_size = TAM
	mouse_filter = Control.MOUSE_FILTER_STOP
	var r := RandomNumberGenerator.new()
	r.seed = int(a.r8 * 7 + b.g8 * 3)
	for i in 70:
		_piedras.append({"p": Vector2(r.randf() * TAM.x, r.randf() * TAM.y).round(), "r": r.randf_range(1.5, 4.5), "c": [a, b, c][r.randi() % 3].darkened(r.randf_range(0.35, 0.7))})
	_nueva_zona()


func empezar() -> void:
	if estado != "listo":
		return
	estado = "juego"
	queda = D.MINI_DURA
	Sonido.tocar("lista")


## Para las pruebas y el bot: termina con ese resultado.
func resolver(n: int, r := 0) -> void:
	aciertos = n
	raros = r
	estado = "fin"
	_fin_t = 0.0
	terminado.emit(aciertos, raros)


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_t += delta
	_temblor = maxf(_temblor - delta * 10.0, 0.0)
	for i in range(_chispas.size() - 1, -1, -1):
		var x: Dictionary = _chispas[i]
		x["t"] -= delta
		x["p"] += x["v"] * delta
		x["v"] *= 0.9
		if x["t"] <= 0.0:
			_chispas.remove_at(i)
	for i in range(_letreros.size() - 1, -1, -1):
		_letreros[i]["t"] -= delta
		_letreros[i]["p"].y -= delta * 14.0
		if _letreros[i]["t"] <= 0.0:
			_letreros.remove_at(i)
	if estado == "juego":
		match modo:
			"excavar": _excavar(delta)
			"atrapar": _atrapar(delta)
			"ritmo", "regatear": _ritmo(delta)
		if not a_tiempo():
			queda -= delta
			if queda <= 0.0:
				_acabar()
	elif estado == "fin" and _fin_t > 0.0:
		_fin_t -= delta
		if _fin_t <= 0.0:
			terminado.emit(aciertos, raros)
	queue_redraw()


func _acabar() -> void:
	estado = "fin"
	_cosas.clear()
	_fin_t = 1.0
	Sonido.tocar("evolucion" if aciertos >= 8 or a_tiempo() and aciertos >= 3 else "lista")


# ==================== Excavar ====================
func _excavar(d: float) -> void:
	_sale -= d
	if _sale <= 0.0:
		var avance := 1.0 - queda / D.MINI_DURA
		_sale = _rng.randf_range(0.42, 0.66) - avance * 0.14
		var tira := _rng.randf()
		var que := "bien" if tira < 0.72 else ("raro" if tira < 0.8 else "malo")
		var p := Vector2.ZERO
		for intento in 12:
			p = Vector2(_rng.randf_range(16, TAM.x - 16), _rng.randf_range(22, TAM.y - 12))
			if _cosas.all(func(x): return x["p"].distance_to(p) > 24.0):
				break
		var vida: float = {"bien": 1.35, "raro": 1.0, "malo": 1.7}[que] - avance * 0.25
		_cosas.append({"p": p, "v": Vector2.ZERO, "vida": vida, "max": vida, "que": que, "f": _rng.randf() * TAU})
	for i in range(_cosas.size() - 1, -1, -1):
		_cosas[i]["vida"] -= d
		if _cosas[i]["vida"] <= 0.0:
			_cosas.remove_at(i)


# ==================== Atrapar ====================
func _atrapar(d: float) -> void:
	var k := float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
	_red = clampf(_red + k * d * 1.1, 0.06, 0.94)
	_sale -= d
	if _sale <= 0.0:
		var avance := 1.0 - queda / D.MINI_DURA
		_sale = _rng.randf_range(0.34, 0.56) - avance * 0.1
		var tira := _rng.randf()
		var que := "bien" if tira < 0.7 else ("raro" if tira < 0.79 else "malo")
		var v := _rng.randf_range(38, 62) * (1.0 + avance * 0.6) * (1.25 if que == "malo" else 1.0)
		_cosas.append({"p": Vector2(_rng.randf_range(12, TAM.x - 12), -6), "v": Vector2(0, v), "vida": 1.0, "max": 1.0, "que": que, "f": _rng.randf() * TAU})
	var rx := _red * TAM.x
	var ry := TAM.y - 12.0
	for i in range(_cosas.size() - 1, -1, -1):
		var x: Dictionary = _cosas[i]
		x["p"] += x["v"] * d
		x["p"].x += sin(_t * 3.0 + x["f"]) * d * 10.0
		if x["p"].y >= ry - 5.0 and x["p"].y <= ry + 4.0 and absf(x["p"].x - rx) < 19.0:
			_cosas.remove_at(i)
			_atinar(x)
		elif x["p"].y > TAM.y + 8.0:
			_cosas.remove_at(i)


# ==================== A tiempo ====================
func _nueva_zona() -> void:
	var ancho := lerpf(0.26, 0.13, float(marcas.size()) / rondas) * (0.85 if modo == "regatear" else 1.0)
	var x := _rng.randf_range(0.08, 0.92 - ancho)
	_zona = Vector2(x, x + ancho)
	_ronda_t = 0.0


func _ritmo(d: float) -> void:
	if _pausa > 0.0:
		_pausa -= d
		return
	var vel := lerpf(0.85, 1.55, float(marcas.size()) / rondas) * (1.15 if modo == "regatear" else 1.0)
	_aguja += _sentido * vel * d
	if _aguja >= 1.0 or _aguja <= 0.0:
		_aguja = clampf(_aguja, 0.0, 1.0)
		_sentido *= -1.0
	_ronda_t += d
	if _ronda_t > 4.5:                          # Si no toca, cuenta como fallo
		_marcar(false)


func _marcar(bien_: bool) -> void:
	marcas.append(bien_)
	var p := Vector2(25 + _aguja * 200.0, 50)
	if bien_:
		aciertos += 1
		Sonido.tocar("moneda" if modo == "regatear" else "lista", 1.0 + aciertos * 0.08)
		Especie.vibrar(20)
		_letrero(p, ("-%d%%" % (aciertos * D.REBAJA)) if modo == "regatear" else ["¡Bien!", "¡Justo!", "¡Eso!"][aciertos % 3], Color("9dff9a"))
		for i in 10:
			_chispa(p, Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(20, 60), Color("9dff9a"))
	else:
		fallos += 1
		Sonido.tocar("golpe", 1.2)
		_letrero(p, "No se dejó" if modo == "regatear" else "Casi", Color("ffb27a"))
		_temblor = 2.0
	if marcas.size() >= rondas:
		_acabar()
	else:
		_pausa = 0.35
		_nueva_zona()


# ==================== Tocar ====================
func _input(ev: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var en := false
	var p := Vector2.ZERO
	if ev is InputEventScreenTouch and ev.pressed:
		p = ev.position - get_global_rect().position
		en = Rect2(Vector2.ZERO, TAM).grow(6).has_point(p)
		if en:
			get_viewport().set_input_as_handled()
			_tocar(p)
	elif ev is InputEventScreenDrag and modo == "atrapar" and estado == "juego":
		p = ev.position - get_global_rect().position
		if Rect2(Vector2.ZERO, TAM).grow(30).has_point(p):
			_red = clampf(p.x / TAM.x, 0.06, 0.94)
			get_viewport().set_input_as_handled()
	elif ev is InputEventKey and ev.pressed and not ev.echo and ev.physical_keycode == KEY_SPACE and is_visible_in_tree():
		_tocar(Vector2(-99, -99))


func _tocar(p: Vector2) -> void:
	if estado == "listo":
		empezar()
		return
	if estado != "juego":
		return
	match modo:
		"ritmo", "regatear":
			if _pausa <= 0.0:
				_marcar(_aguja >= _zona.x - 0.015 and _aguja <= _zona.y + 0.015)
		"atrapar":
			if p.x >= 0.0:
				_red = clampf(p.x / TAM.x, 0.06, 0.94)
		"excavar":
			var mejor := -1
			var cerca := 15.0
			for i in _cosas.size():
				var dd: float = _cosas[i]["p"].distance_to(p)
				if dd < cerca:
					cerca = dd
					mejor = i
			if mejor >= 0:
				var x: Dictionary = _cosas[mejor]
				_cosas.remove_at(mejor)
				_atinar(x)
			else:
				for i in 3:
					_chispa(p, Vector2.from_angle(_rng.randf() * TAU) * 20.0, Color(c, 0.7))


func _atinar(x: Dictionary) -> void:
	var p: Vector2 = x["p"]
	match x["que"]:
		"bien":
			aciertos += 1
			Sonido.tocar("picar" if modo == "excavar" else "comer", _rng.randf_range(0.95, 1.2))
			_letrero(p, "+1", Interfaz.TINTA)
			for i in 6:
				_chispa(p, Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(20, 50), c)
		"raro":
			raros += 1
			aciertos += 1
			Sonido.tocar("moneda", 1.3)
			Especie.vibrar(25)
			_letrero(p, "+1 " + D.NOMBRE_BIEN[veta].to_lower(), Color("fff3b0"))
			for i in 12:
				_chispa(p, Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(25, 65), Color("fff3b0"))
		"malo":
			fallos += 1
			aciertos = maxi(aciertos - 2, 0)
			Sonido.tocar("golpe", 0.8)
			Especie.vibrar(50)
			_temblor = 3.0
			_letrero(p, "-2", Color("ff8f9c"))


func _chispa(p: Vector2, v: Vector2, col: Color) -> void:
	_chispas.append({"p": p, "v": v, "c": col, "t": _rng.randf_range(0.3, 0.6)})


func _letrero(p: Vector2, t: String, col: Color) -> void:
	_letreros.append({"p": p, "t": 0.8, "texto": t, "c": col})


# ==================== Dibujo ====================
func _draw() -> void:
	var o := Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * _temblor
	draw_set_transform(o.round())
	match modo:
		"excavar": _dibujar_excavar()
		"atrapar": _dibujar_atrapar()
		"ritmo": _dibujar_ritmo()
		"regatear": _dibujar_regatear()
	for x in _chispas:
		Cuerpo.px(self, x["p"], Color(x["c"], clampf(x["t"] * 3.0, 0.0, 1.0)), 2.0)
	for x in _letreros:
		Interfaz.texto(self, x["p"], x["texto"], Color(x["c"], clampf(x["t"] * 2.0, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_CENTER)
	draw_set_transform(Vector2.ZERO)
	# Tiempo y cuenta
	if not a_tiempo():
		draw_rect(Rect2(0, 0, TAM.x, 3), Color(Interfaz.NOCHE, 0.8))
		var k := clampf(queda / D.MINI_DURA, 0.0, 1.0) if estado == "juego" else (1.0 if estado == "listo" else 0.0)
		draw_rect(Rect2(0, 0, roundf(TAM.x * k), 3), Color("ffd166") if k > 0.25 else Color("ff8f9c"))
		draw_rect(Rect2(2, 5, 46, 12), Color(Interfaz.NOCHE, 0.75))
		Interfaz.icono(self, Vector2(4, 7), bien)
		Interfaz.texto(self, Vector2(14, 14), "%d" % aciertos, Interfaz.TINTA)
		if raros > 0:
			Interfaz.icono(self, Vector2(28, 7), veta)
			Interfaz.texto(self, Vector2(38, 14), "%d" % raros, Color("fff3b0"))
	draw_rect(Rect2(Vector2.ZERO, TAM), Interfaz.LINEA, false, 1.0)
	if estado == "listo":
		draw_rect(Rect2(Vector2.ZERO, TAM), Color(Interfaz.NOCHE, 0.55))
		var y := TAM.y * 0.5
		Interfaz.texto(self, Vector2(TAM.x * 0.5, y - 4), D.MINI[modo]["nombre"], Interfaz.ACENTO, HORIZONTAL_ALIGNMENT_CENTER, 16)
		if int(_t * 2.0) % 2 == 0:
			Interfaz.texto(self, Vector2(TAM.x * 0.5, y + 12), "Toca para empezar", Interfaz.TINTA, HORIZONTAL_ALIGNMENT_CENTER)
	elif estado == "fin":
		draw_rect(Rect2(Vector2.ZERO, TAM), Color(Interfaz.NOCHE, 0.5))
		Interfaz.texto(self, TAM * 0.5 + Vector2(0, 4), "¡Listo!", Color("fff3b0"), HORIZONTAL_ALIGNMENT_CENTER, 16)


func _dibujar_excavar() -> void:
	for i in 8:                                 # Capas de roca, cada una de otro tono
		var y0 := i * 14.0
		draw_rect(Rect2(0, y0, TAM.x, 14), [a, b, c][i % 3].darkened(0.55 + 0.06 * (i % 2)))
		for xx in range(0, int(TAM.x), 2):
			Cuerpo.px(self, Vector2(xx, y0 + roundf(sin(xx * 0.045 + i * 1.7) * 2.5)), Color(0, 0, 0, 0.35), 1.0)
	for x in _piedras:
		Cuerpo.disco(self, x["p"], x["r"], x["c"])
		Cuerpo.px(self, x["p"] - Vector2(1, 1), Color(1, 1, 1, 0.12))
	for x in _cosas:
		var p: Vector2 = x["p"]
		var k: float = x["vida"] / x["max"]
		var crece := clampf((x["max"] - x["vida"]) * 6.0, 0.0, 1.0)
		match x["que"]:
			"bien":
				Cuerpo.halo(self, p, 9.0 + sin(_t * 8.0 + x["f"]) * 2.0, Color(c, 0.35 * k))
				Cuerpo.disco(self, p, 8.0 * crece, Color(Interfaz.NOCHE, 0.45))
				Interfaz.icono(self, p - Vector2(8, 8), bien, 2.0)
				_aro(p, 11.0, k, Color(Interfaz.TINTA, 0.7))
			"raro":
				Cuerpo.halo(self, p, 12.0 + sin(_t * 10.0) * 2.0, Color(1.0, 0.95, 0.6, 0.5))
				Interfaz.icono(self, p - Vector2(8, 8), veta, 2.0)
				for i in 4:
					Cuerpo.px(self, p + Vector2.from_angle(_t * 4.0 + i * TAU / 4.0) * 12.0, Color("fff3b0"), 2.0)
				_aro(p, 13.0, k, Color("fff3b0"))
			"malo":
				CuerpoNave.polilla(self, p, Vector2.from_angle(sin(_t * 2.0 + x["f"])), _t + x["f"], 7.0, 0.0, false, false)


func _aro(p: Vector2, r: float, k: float, col: Color) -> void:
	var n := 22
	for i in int(n * k):
		Cuerpo.px(self, p + Vector2.from_angle(-PI * 0.5 + TAU * i / n) * r, col)


func _dibujar_atrapar() -> void:
	for y in int(TAM.y / 4):                    # Cielo del gigante, a franjas
		var k := float(y) / (TAM.y / 4)
		draw_rect(Rect2(0, y * 4, TAM.x, 4), a.lerp(b, k + sin(y * 0.7 + _t * 0.5) * 0.08).darkened(0.25))
	for i in 5:
		var y := 18.0 + i * 20.0
		for x in range(0, int(TAM.x), 3):
			Cuerpo.px(self, Vector2(fposmod(x + _t * (8.0 + i * 3.0), TAM.x), y + sin(x * 0.04 + i * 2.0) * 3.0), Color(c, 0.25))
	for x in _cosas:
		var p: Vector2 = x["p"]
		match x["que"]:
			"bien":
				Cuerpo.disco(self, p, 6.0, Color(c, 0.85))
				Cuerpo.disco(self, p + Vector2(-2, -2), 2.0, Color(1, 1, 1, 0.8))
				_aro(p, 7.0, 1.0, Color(Interfaz.TINTA, 0.5))
			"raro":
				Cuerpo.halo(self, p, 10.0, Color(1.0, 0.95, 0.6, 0.5))
				Interfaz.icono(self, p - Vector2(8, 8), veta, 2.0)
			"malo":
				CuerpoNave.roca(self, p, x["f"], _t, 0.0)
	var rx := roundf(_red * TAM.x)
	var ry := TAM.y - 12.0
	draw_rect(Rect2(rx - 18, ry, 36, 3), Interfaz.ACENTO)
	draw_rect(Rect2(rx - 18, ry - 6, 2, 7), Interfaz.ACENTO)
	draw_rect(Rect2(rx + 16, ry - 6, 2, 7), Interfaz.ACENTO)
	for i in 6:
		Cuerpo.px(self, Vector2(rx - 15 + i * 6, ry - 2), Color(Interfaz.TINTA, 0.6))
	draw_rect(Rect2(rx - 1, ry + 3, 2, 6), Interfaz.LINEA)


func _dibujar_ritmo() -> void:
	draw_rect(Rect2(Vector2.ZERO, TAM), Color("0e1630"))
	# Lo que se está haciendo, abajo
	if tema == "colonia":
		draw_rect(Rect2(0, TAM.y - 8, TAM.x, 8), Color("1c2a4a"))
		for i in 5:
			var p := Vector2(40 + i * 42, TAM.y - 8)
			var lleno := i < aciertos
			for k in 12:
				Cuerpo.px(self, p + Vector2.from_angle(PI + PI * k / 11.0) * Vector2(12, 10), Color(Interfaz.ACENTO if lleno else Interfaz.LINEA), 2.0)
			if lleno:
				Cuerpo.halo(self, p + Vector2(0, -4), 10.0, Color(0.5, 1.0, 0.9, 0.25))
				Cuerpo.px(self, p + Vector2(-2, -4), Color("fff3b0"), 2.0)
	else:
		for k in 3:
			var p := Vector2(60 + k * 65, TAM.y - 20)
			Interfaz.icono(self, p, ["sol", "gota", "aire"][k], 2.0)
	_barra_tiempo()
	Interfaz.texto(self, Vector2(TAM.x * 0.5, 74), "%d de %d" % [aciertos, rondas], Interfaz.SUAVE, HORIZONTAL_ALIGNMENT_CENTER)


## El puesto del mercado: cada acierto baja lo que te cobran y sube lo que te pagan.
func _dibujar_regatear() -> void:
	draw_rect(Rect2(Vector2.ZERO, TAM), Color("1e1630"))
	for i in int(TAM.x / 14.0) + 1:              # El toldo
		draw_rect(Rect2(i * 14, 0, 14, 9), Color("ff8fb0") if i % 2 == 0 else Color("fff3d6"))
		Cuerpo.disco(self, Vector2(i * 14 + 7, 9), 7.0, Color("ff8fb0") if i % 2 == 0 else Color("fff3d6"))
	draw_rect(Rect2(0, TAM.y - 22, TAM.x, 22), Color("5a3a44"))
	draw_rect(Rect2(0, TAM.y - 22, TAM.x, 2), Color("8a5a5a"))
	for i in 5:
		Interfaz.icono(self, Vector2(24 + i * 46, TAM.y - 18), D.BIENES[i], 1.0)
	for i in aciertos * 2:                        # Monedas que te ahorras
		Interfaz.icono(self, Vector2(TAM.x - 22 - (i % 3) * 7, TAM.y - 32 - int(i / 3.0) * 5), "lumen")
	_barra_tiempo()
	var t := "Te dejan %d%% mejor" % (aciertos * D.REBAJA) if aciertos > 0 else "Precio de siempre"
	Interfaz.texto(self, Vector2(TAM.x * 0.5, 74), t, Color("ffd166") if aciertos > 0 else Interfaz.SUAVE, HORIZONTAL_ALIGNMENT_CENTER)


func _barra_tiempo() -> void:
	var x0 := 25.0
	var w := 200.0
	var y := 44.0
	draw_rect(Rect2(x0 - 2, y - 2, w + 4, 14), Interfaz.NOCHE)
	draw_rect(Rect2(x0, y, w, 10), Color("2a2440"))
	draw_rect(Rect2(x0 + roundf(_zona.x * w), y, roundf((_zona.y - _zona.x) * w), 10), Color("3fbf6a"))
	draw_rect(Rect2(x0 + roundf(_zona.x * w), y, roundf((_zona.y - _zona.x) * w), 2), Color("9dff9a"))
	var ax := roundf(x0 + _aguja * w)
	draw_rect(Rect2(ax - 1, y - 4, 2, 18), Color.WHITE)
	Cuerpo.tri(self, Vector2(ax, y - 4), Vector2(ax - 4, y - 9), Vector2(ax + 4, y - 9), Color.WHITE)
	# Las rondas
	for i in rondas:
		var p := Vector2(TAM.x * 0.5 - (rondas - 1) * 7 + i * 14, 24)
		var col := Interfaz.LINEA
		if i < marcas.size():
			col = Color("9dff9a") if marcas[i] else Color("ff8f9c")
		Cuerpo.disco(self, p, 4.0, Interfaz.NOCHE)
		Cuerpo.disco(self, p, 3.0, col)
