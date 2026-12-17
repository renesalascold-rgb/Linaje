class_name DemoNaciones
extends Control
## Animación corta que enseña lo que hace un invento, un edificio o un vehículo.

const D := preload("res://scripts/datos_naciones.gd")
const YO := Color("7df3e1")
const OTRO := Color("ff7a6b")

var cual := ""
var _t := 0.0
static var _tex := {}


static func crear(que: String, tam := Vector2(112, 42)) -> DemoNaciones:
	var d := DemoNaciones.new()
	d.cual = que
	d.custom_minimum_size = tam
	d.clip_contents = true
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return d


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _s(n: String, p: Vector2, col := YO, volteado := false) -> void:
	for x in [n, n + "_c"]:
		if not _tex.has(x):
			var r: String = "res://arte/naciones/%s.png" % x
			_tex[x] = load(r) if ResourceLoader.exists(r) else null
	var t: Texture2D = _tex[n]
	var z := t.get_size()
	var rect := Rect2((p - Vector2(z.x * 0.5, z.y)).round(), Vector2(-z.x if volteado else z.x, z.y))
	draw_texture_rect(t, rect, false)
	if _tex[n + "_c"]:
		draw_texture_rect(_tex[n + "_c"], rect, false, col)


func _draw() -> void:
	var w := size.x
	var piso := size.y - 7.0
	var noche := cual in ["luz", "estrella", "optica", "cohetes"]
	draw_rect(Rect2(Vector2.ZERO, size), Color("0a1330") if noche else Color("2b5a7a"))
	if noche:
		for i in 16:
			if int(_t * 2.0 + i) % 7 != 0:
				Cuerpo.px(self, Vector2(fposmod(i * 37.0, w), fposmod(i * 11.0, piso - 6)), Color("c8d2f0"))
	else:
		for i in 3:
			var p := Vector2(fposmod(i * 47.0 + _t * 3.0, w + 20) - 10, 6 + i * 4)
			draw_rect(Rect2(p.round(), Vector2(13, 2)), Color("7fb4d8"))
			draw_rect(Rect2((p + Vector2(3, -2)).round(), Vector2(7, 2)), Color("7fb4d8"))
	draw_rect(Rect2(0, piso, w, 7), Color("2f6a4a") if not noche else Color("1a3a3a"))
	draw_rect(Rect2(0, piso, w, 1), Color("6fcf7f") if not noche else Color("3d8a86"))
	var y := piso + 3.0
	var m := w * 0.5
	var u := fposmod(_t, 3.0) / 3.0                # De 0 a 1 cada tres segundos
	match cual:
		"riego":
			for k in 3:
				_s("granja", Vector2(22 + k * 32, y))
			for k in 14:
				var q := fposmod(_t * 1.4 + k * 0.37, 1.0)
				Cuerpo.px(self, Vector2(fposmod(k * 23.0, w), lerpf(2, piso - 4, q)), Color("7df3ff"))
			_sube("comida", 3)
		"engranes":
			_s("aserradero", Vector2(24, y))
			_s("mina", Vector2(m + 4, y))
			_s("pozo", Vector2(w - 18, y))
			_engrane(Vector2(40, 12), 5.0, _t * 2.0)
			_engrane(Vector2(50, 12), 5.0, -_t * 2.0 + 0.4)
			_sube("madera", 1, 24)
			_sube("hierro", 1, m + 4)
			_sube("cristal", 1, w - 18)
		"banca":
			_s("ciudad_2", Vector2(26, y))
			_s("mercado", Vector2(w - 24, y))
			for k in 4:
				var q := fposmod(u * 1.5 + k * 0.25, 1.0)
				Interfaz.icono(self, Vector2(lerpf(40, w - 32, q), piso - 14 - sin(q * PI) * 14), "dinero")
		"vapor":
			_s("fabrica", Vector2(26, y))
			for k in 8:
				var q := fposmod(_t * 0.7 + k * 0.125, 1.0)
				Cuerpo.disco(self, Vector2(20 + (k % 2) * 12 + q * 12, piso - 18 - q * 18), 1.5 + q * 2.5, Color(0.85, 0.88, 0.95, 1.0 - q))
			for k in 4:
				var q := fposmod(_t * 0.8 + k * 0.25, 1.0)
				Interfaz.icono(self, Vector2(lerpf(38, w, q), piso - 6), "bienes")
		"riel":
			for k in int(w / 5.0) + 1:
				draw_rect(Rect2(k * 5, piso + 2, 2, 2), Color("8a5a40"))
			draw_rect(Rect2(0, piso + 1, w, 1), Color("b4c2e0"))
			var x := fposmod(_t * 60.0, w + 80) - 10
			for k in 5:
				_s("camion", Vector2(x - k * 12, piso + 3))
		"acero":
			var x := lerpf(20, w * 0.55, clampf(u * 1.6, 0, 1))
			_s("blindado", Vector2(x, y))
			_s("rodador", Vector2(w - 14, y), OTRO, true)
			var q := fposmod(_t * 1.6, 1.0)
			if q < 0.6:
				Cuerpo.px(self, Vector2(lerpf(w - 24, x + 10, q / 0.6), piso - 5), Color("ffd98a"), 2.0)
			else:
				Cuerpo.px(self, Vector2(x + 10 + (q - 0.6) * 30, piso - 5 - (q - 0.6) * 40), Color("ffd98a"), 2.0)
		"polvora", "canon":
			_canonazo(y, piso, w)
		"fuertes", "muralla":
			_s("muralla_atras", Vector2(34, y + 2))
			_s("ciudad_2", Vector2(34, y - 5))
			_s("muralla_frente", Vector2(34, y + 2))
			_s("canon", Vector2(w - 14, y), OTRO, true)
			var q := fposmod(_t * 0.9, 1.0)
			if q < 0.6:
				Cuerpo.px(self, Vector2(lerpf(w - 26, 72, q / 0.6), piso - 8 - sin(q / 0.6 * PI) * 10), Color("ffd98a"), 2.0)
			elif q < 0.8:
				Cuerpo.disco(self, Vector2(72, piso - 8), (q - 0.6) * 18.0, Color("c8d2f0"))
		"vuelo", "dirigible":
			_s("blindado", Vector2(w - 18, y), OTRO, true)
			_s("muralla_frente", Vector2(w * 0.60, y + 2), OTRO)
			var x := lerpf(0, w + 10, u)
			_s("dirigible", Vector2(x, 21 + sin(_t * 2.0)))
			if u > 0.55 and u < 0.8:
				Cuerpo.px(self, Vector2(w * 0.74, lerpf(22, piso, (u - 0.55) * 4.0)), Color("ffd98a"), 2.0)
			elif u >= 0.8 and u < 0.92:
				Cuerpo.disco(self, Vector2(w * 0.8, piso - 4), (u - 0.8) * 70.0, Color("ff9a4a"))
		"radio":
			_s("rodador", Vector2(18, y))
			_s("blindado", Vector2(46, y))
			for k in 3:
				var q := fposmod(_t * 0.8 + k * 0.33, 1.0)
				draw_arc(Vector2(46, piso - 12), 3 + q * 16, -2.4, -0.7, 10, Color(YO, 1.0 - q), 1.0)
			_s("rodador", Vector2(w - 14, y), OTRO, true)
			var q := fposmod(_t * 1.2, 1.0)
			for k in 2:
				Cuerpo.px(self, Vector2(lerpf(58, w - 22, q), piso - 4 - k * 4), Color("fff3b0"), 2.0)
			if q > 0.85:
				Cuerpo.disco(self, Vector2(w - 16, piso - 4), 5.0, Color("ff9a4a"))
		"imprenta":
			_s("academia", Vector2(24, y))
			for k in 4:
				var q := fposmod(_t * 0.4 + k * 0.25, 1.0)
				Interfaz.icono(self, Vector2(lerpf(34, w, q), piso - 14 - sin(q * 9.0) * 5), "libro")
		"medicina":
			_s("ciudad_3", Vector2(m, y))
			for k in 4:
				var q := fposmod(_t * 0.5 + k * 0.25, 1.0)
				Interfaz.icono(self, Vector2([14, 30, 80, 94][k] * w / 112.0 - 4, lerpf(piso - 8, 2, q)), "corazon" if k % 2 else "gente")
		"optica":
			_s("academia", Vector2(26, y))
			var a := Vector2(34, piso - 16)
			var b := Vector2(w - 24 + sin(_t) * 8, 8)
			Cuerpo.tri(self, a, b + Vector2(0, -5), b + Vector2(0, 5), Color(1, 0.95, 0.7, 0.25))
			for k in 4:
				Cuerpo.px(self, b + Vector2.from_angle(k * PI * 0.5) * (3 + sin(_t * 5.0)), Color("fff3b0"))
			Cuerpo.px(self, b - Vector2(1, 1), Color("ffffff"), 3.0)
		"luz":
			_s("ciudad_4", Vector2(m, y))
			if u < 0.4:
				draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.10, 0.72))
			else:
				for k in 12:
					if u > 0.4 + k * 0.02:
						Cuerpo.px(self, Vector2(m - 26 + fposmod(k * 17.0, 52), piso - 4 - fposmod(k * 7.0, 20)), Color("fff3b0"), 2.0)
		"cohetes":
			_cohete(Vector2(m, lerpf(piso - 2, -20, pow(u, 2.2))), 1.0, u > 0.05)
		"estrella":
			_s("ciudad_5", Vector2(24, y + 14))
			_cohete(Vector2(w - 34, lerpf(piso - 2, 6, pow(u, 2.0))), 1.6, u > 0.08)
			Cuerpo.px(self, Vector2(w - 16, 6), Color("ffffff") if int(_t * 4.0) % 2 else Color("ffd98a"), 3.0)
		"rodador":
			_pelea("rodador", "canon", y, piso, w)
		"blindado":
			_pelea("blindado", "rodador", y, piso, w)
		"ampliar":
			_s("ciudad_%d" % (1 + int(u * 3.99)), Vector2(m, y))
		_:
			var da: Dictionary = D.EDIFICIOS[cual]["da"]
			_s(cual, Vector2(m - 16, y))
			if cual == "fabrica":
				Interfaz.icono(self, Vector2(lerpf(0, m - 34, fposmod(_t * 0.6, 1.0)), piso - 8), "hierro" if int(_t * 0.6) % 2 else "madera")
			if not da.is_empty():
				for k in 3:
					var q := fposmod(_t * 0.5 + k * 0.33, 1.0)
					Interfaz.icono(self, Vector2(lerpf(m, w - 10, q), piso - 9 - sin(q * PI) * 10), da.keys()[0])
			elif cual == "mercado" or cual == "academia":
				for k in 3:
					var q := fposmod(_t * 0.5 + k * 0.33, 1.0)
					Interfaz.icono(self, Vector2(m + 4 + k * 12, lerpf(piso - 8, 2, q)), "dinero" if cual == "mercado" else "ciencia")
			elif cual == "cuartel":
				_s("rodador", Vector2(m + lerpf(-8, 60, u), y))


func _sube(ic: String, n: int, x := -1.0) -> void:
	for k in n:
		var q := fposmod(_t * 0.6 + k * 0.33, 1.0)
		Interfaz.icono(self, Vector2((x if x >= 0.0 else 22.0 + k * 32.0) - 4, lerpf(size.y - 24, 1, q)), ic)


func _engrane(p: Vector2, r: float, a: float) -> void:
	for k in 8:
		Cuerpo.px(self, p + Vector2.from_angle(a + k * TAU / 8.0) * r - Vector2(1, 1), Color("ffd166"), 2.0)
	Cuerpo.disco(self, p, r - 1.0, Color("ffd166"))
	Cuerpo.disco(self, p, 1.5, Color("2b5a7a"))


func _canonazo(y: float, piso: float, w: float) -> void:
	var q := fposmod(_t * 0.8, 1.0)
	_s("canon", Vector2(18 - (2.0 if q < 0.08 else 0.0), y))
	if q < 0.82:
		_s("blindado", Vector2(w - 18, y), OTRO, true)
	if q < 0.1:
		Cuerpo.disco(self, Vector2(32, piso - 10), 3.5, Color("fff3b0"))
	elif q < 0.7:
		var t := (q - 0.1) / 0.6
		Cuerpo.px(self, Vector2(lerpf(32, w - 20, t), piso - 10 - sin(t * PI) * 16 + t * 5), Color("ffd98a"), 3.0)
	elif q < 0.9:
		Cuerpo.disco(self, Vector2(w - 18, piso - 5), 3.0 + (q - 0.7) * 45.0, Color("ff9a4a") if q < 0.82 else Color("5a4a5c"))


func _pelea(a: String, b: String, y: float, piso: float, w: float) -> void:
	var q := fposmod(_t * 0.45, 1.0)
	var x := lerpf(16, w * 0.5, clampf(q * 2.0, 0, 1))
	_s(a, Vector2(x, y))
	if q < 0.8:
		_s(b, Vector2(w - 18, y), OTRO, true)
	var t := fposmod(_t * 2.5, 1.0)
	if q < 0.75 and q > 0.2:
		Cuerpo.px(self, Vector2(lerpf(x + 8, w - 26, t), piso - 4), Color("fff3b0"), 2.0)
	elif q >= 0.75 and q < 0.88:
		Cuerpo.disco(self, Vector2(w - 18, piso - 4), 3.0 + (q - 0.75) * 60.0, Color("ff9a4a"))


func _cohete(p: Vector2, k: float, prendido: bool) -> void:
	var h := roundf(14.0 * k)
	var a := roundf(3.0 * k)
	p = p.round()
	if prendido:
		for i in 5:
			Cuerpo.disco(self, p + Vector2(sin(_t * 30.0 + i) * 1.5, 2 + i * 3.0 * k), (4.0 - i * 0.6) * k * 0.7, [Color("fffbe0"), Color("ffd166"), Color("ff9a4a"), Color("ff7a3d"), Color(0.8, 0.8, 0.9, 0.6)][i])
	Cuerpo.tri(self, p + Vector2(-a * 2, 0), p + Vector2(0, -h * 0.5), p + Vector2(a * 2, 0), OTRO)
	draw_rect(Rect2(p + Vector2(-a - 1, -h), Vector2(a * 2 + 2, h)), Interfaz.NOCHE)
	draw_rect(Rect2(p + Vector2(-a, -h), Vector2(a * 2, h)), Color("eafff8"))
	draw_rect(Rect2(p + Vector2(a - a * 0.7, -h), Vector2(a * 0.7, h)), Color("b4c2e0"))
	Cuerpo.tri(self, p + Vector2(-a, -h), p + Vector2(0, -h - a * 2), p + Vector2(a, -h), YO)
	Cuerpo.disco(self, p + Vector2(0, -h * 0.62), maxf(a * 0.5, 1.0), Color("4a6a94"))
