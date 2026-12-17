class_name Horizonte
extends Control
## La vista al bajar a un mundo: cielo, montañas, mar, plantas, tu colonia o un pueblo, y quienes caminan por ahí.
## Todo sale de los números del mundo, así que los cuidados se ven al momento.

const D := preload("res://scripts/datos_espacio.gd")

var p := {}
var e := {}                           ## La estrella
var brote := 0.0                      ## 0 a 1: la planta que se siembra en el Jardín
var muro := false                     ## El muro de los nombres
var _t := 0.0
var _seres: Array = []                ## {c: CuerpoTierra, a: Andante, v, rumbo}
var _calor := 50.0                    ## Copias que se mueven despacio hacia las reales
var _agua := 50.0
var _aire := 50.0
var _verde := 0.0
var _copos: Array = []
var _ruido := FastNoiseLite.new()


static func crear(planeta: Dictionary, estrella: Dictionary) -> Horizonte:
	var h := Horizonte.new()
	h.p = planeta
	h.e = estrella
	h._calor = planeta["calor"]
	h._agua = planeta["agua"]
	h._aire = planeta["aire"]
	h._verde = h._cuanto_verde()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.clip_contents = true
	h._ruido.seed = int(planeta["semilla"])
	h._ruido.frequency = 0.012
	h.poblar()
	return h


func poblar() -> void:
	_seres.clear()
	var genes := []
	if p["pueblo"] >= 0:
		var s: Array = D.PUEBLOS[p["pueblo"]]["ser"]
		for k in 3:
			genes.append(Datos.FAUNA_TIERRA[s[0]][s[1]]["genes"])
	elif not p["colonia"].is_empty() or p.get("visita", true):
		var g: Dictionary = Especie.genes.duplicate()
		if not g.has("pares"):
			g["pares"] = 2
		for k in (1 if p["colonia"].is_empty() else 3):
			genes.append(g)
	for k in genes.size():
		var c := CuerpoTierra.new(genes[k], [5.0, 4.0, 3.4][k])
		var a := Andante.new()
		a.en_suelo = true
		a.pie = Vector2(60 + k * 46, 150)
		a.cara = 1.0 if k % 2 == 0 else -1.0
		c.parar(a, null)
		_seres.append({"c": c, "a": a, "rumbo": randf_range(1.0, 4.0), "v": 0.0})


func _cuanto_verde() -> float:
	if p["tipo"] in ["gas", "muerto"] and not p["vida"]:
		return 0.0
	return clampf((1.0 if p["vida"] else 0.15) * (p["agua"] / 60.0) * clampf(1.4 - absf(p["calor"] - 52.0) / 42.0, 0.0, 1.0), 0.0, 1.0)


func suelo(x: float) -> float:
	return size.y - 30.0 + _ruido.get_noise_1d(x * 0.8) * 7.0


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_t += delta
	_calor = move_toward(_calor, p["calor"], delta * 14.0)
	_agua = move_toward(_agua, p["agua"], delta * 14.0)
	_aire = move_toward(_aire, p["aire"], delta * 14.0)
	_verde = move_toward(_verde, _cuanto_verde(), delta * 0.5)
	for s in _seres:
		var a: Andante = s["a"]
		s["rumbo"] -= delta
		if s["rumbo"] <= 0.0:
			s["rumbo"] = randf_range(1.5, 5.0)
			s["v"] = [0.0, 0.0, 16.0, -16.0].pick_random()
		if a.pie.x < 24.0:
			s["v"] = 16.0
		elif a.pie.x > size.x * 0.52:
			s["v"] = -16.0
		a.v.x = lerpf(a.v.x, s["v"], 1.0 - exp(-delta * 5.0))
		if absf(s["v"]) > 1.0:
			a.cara = signf(s["v"])
		a.pie.x += a.v.x * delta
		a.pie.y = suelo(a.pie.x)
		s["c"].andar_quieto(a, delta)
	# Nieve, lluvia o ceniza
	var cae := ""
	if p["tipo"] == "volcan":
		cae = "ceniza"
	elif _agua > 40.0 and _calor < 28.0:
		cae = "nieve"
	elif _agua > 78.0 and _aire > 40.0:
		cae = "lluvia"
	if cae != "" and _copos.size() < (60 if cae == "lluvia" else 34):
		_copos.append([Vector2(randf() * size.x, -4), cae])
	var i := _copos.size() - 1
	while i >= 0:
		var c: Array = _copos[i]
		c[0] += {"nieve": Vector2(sin(_t + i) * 8.0, 22), "lluvia": Vector2(-30, 190), "ceniza": Vector2(sin(_t * 0.6 + i) * 10.0, 14)}[c[1]] * delta
		if c[0].y > size.y or c[1] != cae:
			_copos.remove_at(i)
		i -= 1
	queue_redraw()


const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

func _draw() -> void:
	var w := size.x
	var h := size.y
	var d: Dictionary = D.PLANETAS[p["tipo"]]
	var estrella: Color = D.ESTRELLAS[e["tipo"]]["color"]
	var viva: float = e["luz"] / 100.0
	var a := _aire / 100.0
	# Cielo: entre más aire, más color
	var azul := Color("3a6fb0").lerp(Color("d08a5a"), clampf((_calor - 55.0) / 45.0, 0.0, 1.0)).lerp(Color("8ab8d8"), clampf((35.0 - _calor) / 35.0, 0.0, 1.0)).lerp(d["a"], 0.28)
	var alto := Color("070a1c").lerp(azul.darkened(0.45), a * viva)
	var bajo := Color("141a34").lerp(azul.lerp(estrella, 0.35), clampf(a * 1.2, 0.0, 1.0) * viva)
	var franjas := 9
	for k in franjas:
		var y0 := roundf((h - 24.0) * k / franjas)
		var y1 := roundf((h - 24.0) * (k + 1) / franjas)
		var c := alto.lerp(bajo, float(k) / (franjas - 1))
		draw_rect(Rect2(0, y0, w, y1 - y0), c)
		if k > 0:                                  # Trama entre una franja y otra
			var c0 := alto.lerp(bajo, float(k - 1) / (franjas - 1))
			for x in range(0, int(w), 2):
				draw_rect(Rect2(x, y0, 1, 1), c0)
				draw_rect(Rect2(x + 1, y0 + 1, 1, 1), c0)
	for k in 46:
		var q := Vector2(fposmod(k * 73.7 + p["semilla"] * 3.0, w), fposmod(k * 41.3, h * 0.62))
		var br := (1.0 - a * viva * 1.1) * (0.5 + 0.5 * sin(_t * 1.4 + k))
		if br > 0.1:
			Cuerpo.px(self, q, Color(0.85, 0.92, 1.0, br))
	# La estrella
	if viva > 0.0:
		var s := Vector2(w * 0.24, h * 0.23)
		Cuerpo.halo(self, s, 52.0, Color(estrella, 0.45 * viva))
		Cuerpo.disco(self, s, 13.0, estrella)
		Cuerpo.disco(self, s + Vector2(-2, -2), 9.0, estrella.lerp(Color.WHITE, 0.6))
	if p["tipo"] == "gas":
		_nubes(w, h, d)
		return
	# Montañas lejanas
	var frio := clampf((36.0 - _calor) / 36.0, 0.0, 1.0) * clampf(_agua / 40.0, 0.0, 1.0)
	for capa in 3:
		var tono: Color = d["b"].lerp(bajo, 0.62 - capa * 0.22)
		var base := h - 44.0 + capa * 7.0
		var sube := 34.0 - capa * 9.0
		for x in range(0, int(w), 2):
			var n := _ruido.get_noise_2d(x * (0.9 + capa * 0.5) + capa * 300.0, 40.0)
			if p["tipo"] in ["desierto"]:
				n = absf(n) * 1.4 - 0.2
			var y := roundf(base - maxf(n + 0.25, 0.0) * sube)
			draw_rect(Rect2(x, y, 2, h - y), tono)
			if capa < 2 and n > 0.12 and frio > 0.0:
				draw_rect(Rect2(x, y, 2, roundf(2.0 + 5.0 * frio * n * 3.0)), Color("e8f6ff").lerp(tono, 0.25))
			if p["tipo"] == "volcan" and capa == 1 and n > 0.34:
				draw_rect(Rect2(x, y, 2, 2), Color("ff9a4d"))
	# Mar
	var nivel := h - 38.0 + (1.0 - clampf((_agua - 34.0) / 50.0, 0.0, 1.0)) * 26.0
	if _agua > 34.0:
		var mar := Color("2f7fa8").lerp(Color("bfe4f4"), frio)
		draw_rect(Rect2(0, nivel, w, h - nivel), mar.darkened(0.25 + 0.4 * (1.0 - viva)))
		for k in 22:
			var x := fposmod(k * 47.0 + _t * (3.0 + k % 4) * (1.0 - frio), w)
			draw_rect(Rect2(roundf(x), roundf(nivel + 1 + (k * 5) % 14), 6 + k % 5, 1), mar.lightened(0.3))
	# Suelo cercano
	var tierra: Color = d["a"].lerp(Color("4f9a58"), _verde * 0.75).lerp(Color("e4f2fa"), frio * 0.8).darkened(0.55 * (1.0 - viva))
	var fondo: Color = d["b"].lerp(Color("2a5a40"), _verde * 0.6).lerp(Color("9ab8d0"), frio * 0.6).darkened(0.55 * (1.0 - viva))
	for x in range(0, int(w), 2):
		var y := roundf(suelo(x))
		draw_rect(Rect2(x, y, 2, h - y), fondo)
		draw_rect(Rect2(x, y, 2, 3), tierra)
		if int(x / 2.0) % 2 == 0:
			draw_rect(Rect2(x, y + 3, 2, 1), tierra)
	_plantas(w, frio)
	if p["ruina"] or muro:
		_ruinas(w)
	if p["pueblo"] >= 0:
		_pueblo(w)
	elif not p["colonia"].is_empty():
		_colonia(w)
	if brote > 0.0:
		_planta(Vector2(w * 0.30, suelo(w * 0.30)))
	for s in _seres:
		s["c"].dibujar(self)
	for c in _copos:
		match c[1]:
			"nieve": Cuerpo.px(self, c[0], Color("f4ffff"), 1.0)
			"lluvia": draw_line(c[0].round(), (c[0] + Vector2(-1, 5)).round(), Color(0.7, 0.88, 1.0, 0.5), 1.0)
			"ceniza": Cuerpo.px(self, c[0], Color("8a7a84"), 1.0)


func _nubes(w: float, h: float, d: Dictionary) -> void:
	for capa in 4:
		var c: Color = d["b"].lerp(d["c"], capa / 3.0)
		for x in range(0, int(w) + 16, 12):
			var y := h - 62.0 + capa * 18.0 + sin(x * 0.05 + capa * 2.0 + _t * (0.25 + capa * 0.1)) * 6.0
			Cuerpo.disco(self, Vector2(x, y + 10), 14.0, c.darkened(0.12))
			draw_rect(Rect2(x - 8, y + 12, 18, h), c.darkened(0.12))


func _plantas(w: float, frio: float) -> void:
	var n := int(_verde * 26.0)
	for k in n:
		var x := fposmod(k * 61.8 + p["semilla"] * 7.0, w)
		var y := suelo(x)
		var alto := 5.0 + fposmod(k * 7.3, 13.0) * _verde
		var c := Color.from_hsv(fposmod(0.32 + 0.12 * sin(k * 1.7 + p["semilla"]), 1.0), 0.5, 0.62).lerp(Color("cfe6ee"), frio * 0.6)
		match k % 3:
			0:                                      # Helecho
				for i in int(alto):
					Cuerpo.px(self, Vector2(x + sin(i * 0.3 + _t) * 1.0, y - i), c.darkened(0.2))
				for s in [-1.0, 1.0]:
					draw_line(Vector2(x, y - alto).round(), Vector2(x + s * 5.0, y - alto + 3.0).round(), c, 1.0)
					draw_line(Vector2(x, y - alto * 0.6).round(), Vector2(x + s * 4.0, y - alto * 0.6 + 2.0).round(), c, 1.0)
			1:                                      # Bola con luz
				draw_line(Vector2(x, y).round(), Vector2(x + sin(_t + k) * 1.0, y - alto).round(), c.darkened(0.3), 1.0)
				Cuerpo.disco(self, Vector2(x + sin(_t + k) * 1.0, y - alto), 3.0, c)
				Cuerpo.px(self, Vector2(x + sin(_t + k) * 1.0 - 1.0, y - alto - 1.0), Color("fff3b0"))
			2:                                      # Hongo plano
				draw_rect(Rect2(roundf(x), roundf(y - alto * 0.7), 2, roundf(alto * 0.7)), Color("e8d8c0"))
				draw_rect(Rect2(roundf(x - 4), roundf(y - alto * 0.7 - 2), 10, 3), Color("d87aa0").lerp(Color("cfe6ee"), frio * 0.6))


func _ruinas(w: float) -> void:
	var x := w * 0.44
	var y := suelo(x)
	var c := Color("6a6488")
	if muro:
		draw_rect(Rect2(x - 50, y - 44, 100, 50), Color("3a3458"))
		draw_rect(Rect2(x - 50, y - 44, 100, 2), c)
		for k in 40:
			var q := Vector2(x - 45 + (k % 10) * 9.4, y - 38 + int(k / 10.0) * 10)
			var prende := sin(_t * 1.2 - k * 0.4) > 0.55 or k == 23
			Cuerpo.disco(self, q + Vector2(2, 3), 2.0 + k % 2, Color("c9a8ff") if prende else Color("565078"))
			Cuerpo.px(self, q + Vector2(5 + k % 3, 3), Color("c9a8ff") if prende else Color("565078"), 2.0)
		return
	for k in 3:
		var alto: float = [26.0, 34.0, 17.0][k]
		var q := Vector2(x - 24 + k * 22, y)
		draw_rect(Rect2((q + Vector2(-4, -alto)).round(), Vector2(8, alto + 4)), c.darkened(0.35))
		draw_rect(Rect2((q + Vector2(-4, -alto)).round(), Vector2(3, alto + 4)), c)
		draw_rect(Rect2((q + Vector2(-6, -alto - 3)).round(), Vector2(12, 4)), c.lightened(0.1))
		Cuerpo.px(self, q + Vector2(-1, -alto * 0.5), Color(0.79, 0.66, 1.0, 0.5 + 0.5 * sin(_t * 2.0 + k)), 2.0)


func _pueblo(w: float) -> void:
	var c: Color = D.PUEBLOS[p["pueblo"]]["color"]
	for k in 5:
		var x := w * 0.10 + k * 27.0
		var y := suelo(x) + 2.0
		var alto: float = [20.0, 31.0, 16.0, 26.0, 13.0][(k + p["pueblo"]) % 5]
		var osc := c.darkened(0.62)
		match p["pueblo"] % 3:
			0:                                      # Torres de panal
				for j in int(alto / 7.0) + 1:
					Cuerpo.disco(self, Vector2(x, y - 4 - j * 7.0), 7.0, osc)
					Cuerpo.disco(self, Vector2(x, y - 4 - j * 7.0), 5.5, c.darkened(0.28))
					Cuerpo.px(self, Vector2(x - 1, y - 5 - j * 7.0), Color("fff3b0"), 2.0)
			1:                                      # Cúpulas bajas
				Cuerpo.disco(self, Vector2(x, y - 3), alto * 0.5 + 1, osc)
				Cuerpo.disco(self, Vector2(x, y - 3), alto * 0.5, c.darkened(0.25))
				Cuerpo.disco(self, Vector2(x - 1, y - 5), alto * 0.28, c)
				draw_rect(Rect2(roundf(x - 12), y, 24, 10), D.PLANETAS[p["tipo"]]["b"].lerp(Color("2a5a40"), _verde * 0.6))
				Cuerpo.px(self, Vector2(x - 1, y - 2), Color("fff3b0"), 2.0)
			2:                                      # Agujas
				Cuerpo.tri(self, Vector2(x - 6, y), Vector2(x + 6, y), Vector2(x, y - alto - 8), osc)
				Cuerpo.tri(self, Vector2(x - 4, y), Vector2(x + 4, y), Vector2(x, y - alto - 5), c.darkened(0.2))
				for j in 3:
					Cuerpo.px(self, Vector2(x - 1, y - 5 - j * 6.0), Color("fff3b0"))


func _colonia(w: float) -> void:
	var ed: Dictionary = p["colonia"]["edif"]
	var c := Color("7df3e1")
	var base := w * 0.13
	for k in 1 + int(ed.get("domo", 0)):
		var x := base + k * 25.0
		var y := suelo(x) + 1.0
		Cuerpo.disco(self, Vector2(x, y), 12.0, Interfaz.NOCHE)
		Cuerpo.disco(self, Vector2(x, y), 11.0, Color("2b6a80"))
		Cuerpo.disco(self, Vector2(x - 2, y - 2), 7.5, Color("4fa8b4"))
		Cuerpo.px(self, Vector2(x - 6, y - 7), Color("eafff8"), 2.0)
		draw_rect(Rect2(roundf(x - 13), roundf(y), 27, 12), D.PLANETAS[p["tipo"]]["b"].lerp(Color("2a5a40"), _verde * 0.6))
		for j in 3:
			Cuerpo.px(self, Vector2(x - 5 + j * 4, y - 3), Color("ffd98a"), 2.0)
	if ed.has("extractor"):
		var x := w * 0.42
		var y := suelo(x)
		var g := sin(_t * 2.4) * 4.0
		draw_rect(Rect2(roundf(x - 1), roundf(y - 18), 3, 18), Color("8a94b8"))
		draw_line(Vector2(x - 9, y - 16 + g).round(), Vector2(x + 10, y - 18 - g).round(), Color("c8d4f0"), 2.0)
		Cuerpo.disco(self, Vector2(x - 9, y - 14 + g), 3.0, Color("ffb45e"))
	if ed.has("puerto"):
		var x := w * 0.36
		var y := suelo(x)
		draw_rect(Rect2(roundf(x - 14), roundf(y - 2), 28, 3), Color("b4c2e0"))
		for j in 4:
			Cuerpo.px(self, Vector2(x - 12 + j * 8, y - 2), Color("ff7a6b") if int(_t * 3.0 + j) % 4 == 0 else Color("5a3040"), 2.0)
	if ed.has("faro"):
		var x := w * 0.06
		var y := suelo(x)
		draw_rect(Rect2(roundf(x - 2), roundf(y - 34), 5, 34), Color("d8e4f4"))
		for j in 3:
			draw_rect(Rect2(roundf(x - 2), roundf(y - 28 + j * 10), 5, 4), Color("ff8f9c"))
		Cuerpo.halo(self, Vector2(x, y - 37), 16.0, Color(1.0, 0.95, 0.6, 0.6))
		Cuerpo.disco(self, Vector2(x, y - 37), 3.0, Color("fff3b0"))
		var s := sin(_t * 1.2)
		Cuerpo.tri(self, Vector2(x, y - 37), Vector2(x + 120.0 * s, y - 62), Vector2(x + 120.0 * s, y - 44), Color(1.0, 0.96, 0.7, 0.14))
	if ed.has("astillero"):
		var x := w * 0.50
		var y := suelo(x)
		for s in [-1.0, 1.0]:
			draw_line(Vector2(x + s * 12, y).round(), Vector2(x + s * 12, y - 22).round(), Color("8a94b8"), 2.0)
		draw_line(Vector2(x - 12, y - 22).round(), Vector2(x + 12, y - 22).round(), Color("8a94b8"), 2.0)
		Cuerpo.disco(self, Vector2(x, y - 8), 5.0, c.darkened(0.35))
		Cuerpo.disco(self, Vector2(x - 1, y - 9), 3.0, c)
		if int(_t * 6.0) % 5 == 0:
			Cuerpo.px(self, Vector2(x + 4, y - 5), Color("fff3b0"), 2.0)


func _planta(q: Vector2) -> void:
	var alto := 6.0 + 46.0 * brote
	Cuerpo.halo(self, q - Vector2(0, alto), 24.0 + 40.0 * brote, Color(0.7, 1.0, 0.75, 0.45))
	for i in int(alto):
		Cuerpo.px(self, q + Vector2(sin(i * 0.16 + _t * 0.8) * (1.0 + i * 0.05), -i), Color("8fe09a"), 2.0 if i < alto * 0.6 else 1.0)
	for k in int(2 + brote * 6.0):
		var i := alto * (0.3 + 0.7 * k / 8.0)
		var s := -1.0 if k % 2 == 0 else 1.0
		var b := q + Vector2(sin(i * 0.16 + _t * 0.8) * (1.0 + i * 0.05), -i)
		Cuerpo.tri(self, b, b + Vector2(s * (5.0 + 9.0 * brote), -4.0 - 3.0 * brote), b + Vector2(s * 4.0, 3.0), Color("c8ffb0"))
	Cuerpo.disco(self, q + Vector2(sin(alto * 0.16 + _t * 0.8) * (1.0 + alto * 0.05), -alto), 2.0 + 4.0 * brote, Color("fff3b0"))
