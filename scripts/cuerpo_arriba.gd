class_name CuerpoArriba
extends Cuerpo
## El mismo ser visto desde arriba: simétrico, con patitas a los lados. Sirve para aldeanos, clanes y fieras.

var marcha := 0.0
var andando := 0.0
var herramienta := ""                 ## lanza, hacha, pico, canasta, tambor
var trabajo := 0.0                    ## Fase del golpe al trabajar
var carga := ""                       ## comida, madera o piedra que lleva encima
var baile := 0.0


static func simple(g: Dictionary) -> Dictionary:
	# Cuerpos cortos: a este tamaño una cola larga solo estorba
	var h := g.duplicate()
	h["seg"] = clampi(int(h.get("seg", 5)), 3, 6)
	h["pares"] = clampi(int(h.get("pares", 2)), 1, 3)
	return h


func andar(pos: Vector2, d: Vector2, delta: float, rapidez: float) -> void:
	if d.length_squared() > 0.01:
		dir = dir.slerp(d.normalized(), 1.0 - exp(-delta * 11.0)).normalized() if dir.dot(d) > -0.98 else d.normalized()
	puntos[0] = pos + dir * radio * 0.9
	var p := maxf(radio * 0.72, 1.8)
	for i in range(1, puntos.size()):
		var v := puntos[i] - puntos[i - 1]
		var antes := -dir if i == 1 else (puntos[i - 1] - puntos[i - 2]).normalized()
		var u := ((v.normalized() if v.length_squared() > 0.001 else antes) + antes * 0.5).normalized()
		puntos[i] = puntos[i - 1] + u * p
	andando = lerpf(andando, clampf(rapidez / 14.0, 0.0, 1.0), 1.0 - exp(-delta * 10.0))
	marcha += rapidez * delta * 0.16
	fase = fposmod(fase + delta * 4.0, TAU * 100.0)
	golpe = maxf(golpe - delta * 4.0, 0.0)


func poner(pos: Vector2, d := Vector2.DOWN) -> void:
	dir = d
	for i in puntos.size():
		puntos[i] = pos - d * (radio * 0.72 * i - radio * 0.9)


func dibujar(ci: CanvasItem) -> void:
	var n := puntos.size()
	var lat := dir.orthogonal()
	var brinco := Vector2(0, -absf(sin(fase * 1.6)) * 2.5 * baile)
	var contorno := c_contorno.lerp(Color.WHITE, golpe)
	var base := c_base.lerp(Color.WHITE, golpe)
	var luz := c_luz.lerp(Color.WHITE, golpe)
	var sombra := c_sombra.lerp(Color.WHITE, golpe)
	var q := PackedVector2Array()
	q.resize(n)
	for i in n:
		q[i] = puntos[i] + brinco + lat * sin(fase * 0.9 - i * 0.9) * radio * 0.12 * float(i) / n * (1.0 + andando)
	# Sombra en el suelo
	ci.draw_rect(Rect2((puntos[mini(1, n - 1)] + Vector2(-radio, radio * 0.45)).round(), Vector2(radio * 2.0, maxf(radio * 0.5, 2.0)).round()), Color(0.02, 0.03, 0.08, 0.30))
	# Patas
	var pares := int(genes.get("pares", 2))
	for k in pares:
		var i := mini(1 + roundi(float(k) * (n - 3) / maxf(pares - 1, 1)) if pares > 1 else 1, n - 1)
		for s in [-1.0, 1.0]:
			var paso_f := sin((marcha + 0.25 * k + (0.5 if s > 0.0 else 0.0)) * TAU) * radio * 0.55 * andando
			var pie: Vector2 = q[i] + lat * s * (radios[i] + radio * 0.62) + dir * paso_f
			ci.draw_line(q[i].round(), pie.round(), contorno, maxf(roundf(radio * 0.5), 1.0))
			Cuerpo.px(ci, pie - Vector2(1, 1), contorno, 3.0)
			Cuerpo.px(ci, pie - Vector2(0.5, 0.5), base, 2.0 if radio > 3.0 else 1.0)
	if gen("aletas") > 0:
		for s in [-1.0, 1.0]:
			var o: Vector2 = q[1] + lat * s * radios[1] * 0.7
			Cuerpo.tri(ci, o + dir * radio * 0.4, o - dir * radio * 0.5, o + lat * s * radio * (0.5 + 0.15 * gen("aletas")) - dir * radio * 0.6, luz)
	if gen("alas") > 0:
		for s in [-1.0, 1.0]:
			Cuerpo.tri(ci, q[1] + dir * radio * 0.4, q[1] - dir * radio, q[1] + lat * s * radio * (2.2 + 0.5 * sin(fase * 3.0)) - dir * radio * 0.6, sombra)
	var cola := q[n - 1]
	Cuerpo.tri(ci, cola + dir, cola - dir * radio * 0.9 + lat * radio * 0.55, cola - dir * radio * 0.9 - lat * radio * 0.55, sombra)
	for i in range(n - 1, -1, -1):
		Cuerpo.disco(ci, q[i], radios[i] + 1.0, contorno)
	if gen("mandibula") > 0:
		for s in [-1.0, 1.0]:
			Cuerpo.px(ci, q[0] + dir * (radio + 0.8) + lat * s * radio * 0.5 - Vector2(0.5, 0.5), Color("f4ead2"), 2.0 if radio > 4.5 else 1.0)
	for i in range(n - 1, -1, -1):
		Cuerpo.disco(ci, q[i], radios[i], base)
	for i in range(n - 1, 0, -1):
		if radios[i] >= 1.4:
			Cuerpo.disco(ci, q[i] + Vector2(0, -0.5), radios[i] * 0.5, luz)
	if gen("coraza") > 0:
		for i in range(mini(2, n - 1), 0, -1):
			Cuerpo.disco(ci, q[i], radios[i] * 0.95, Color("8d8a86"))
			Cuerpo.disco(ci, q[i] + Vector2(-0.5, -0.5), radios[i] * 0.55, Color("c9bfa6"))
	if gen("joroba") > 0:
		Cuerpo.disco(ci, q[mini(2, n - 1)], radio * 0.7, contorno)
		Cuerpo.disco(ci, q[mini(2, n - 1)], radio * 0.5, luz)
	if gen("espinas") > 0:
		for i in range(1, n):
			Cuerpo.px(ci, q[i], c_brillo)
	if gen("simbiontes") > 0:
		Cuerpo.px(ci, q[1] + lat * radio * 0.4, Color("9dff72"))
		Cuerpo.px(ci, q[mini(2, n - 1)] - lat * radio * 0.4, Color("9dff72"))
	if gen("lazo") > 0:
		Cuerpo.disco(ci, q[0] - dir * radio * 0.4, radio * 1.15, c_brillo.darkened(0.15))
		Cuerpo.disco(ci, q[0], radio * 0.9, base)
	if gen("cresta") > 0:
		for k in 3:
			Cuerpo.px(ci, q[0] - dir * (radio * 0.5 + 1.0) + lat * (k - 1) * 1.6 - dir * (1.0 if k == 1 else 0.0), c_brillo if k != 1 else luz, 1.0 if radio < 4.0 else 2.0)
	if gen("cuernos") > 0:
		for s in [-1.0, 1.0]:
			var o: Vector2 = q[0] + lat * s * radio * 0.65
			ci.draw_line(o.round(), (o + dir * radio * 0.8 + lat * s * 1.2).round(), Color("f7efd9"), 1.0)
	if gen("filtros") > 0:
		for s in [-1.0, 1.0]:
			Cuerpo.px(ci, q[0] - dir * radio * 0.5 + lat * s * (radio + 0.8), c_brillo)
	if gen("sin_ojos") == 0:
		var ojo := Color("ff4a4a") if gen("alfa") > 0 else Color("f6fff2")
		for s in [-1.0, 1.0]:
			var o: Vector2 = q[0] + dir * radio * 0.38 + lat * s * radio * 0.55
			Cuerpo.px(ci, o - Vector2(0.5, 0.5), ojo, 2.0 if radio > 3.8 else 1.0)
	if gen("linterna") > 0:
		Cuerpo.px(ci, q[0] + dir * (radio + 2.4), c_brillo, 2.0)
	_dibujar_herramienta(ci, q[0], lat)
	if carga != "":
		var o := q[mini(1, n - 1)] + Vector2(-2, -radio - 2.0)
		var c: Color = {"comida": Color("ff7fa8"), "madera": Color("c98a5a"), "piedra": Color("b4c2e0")}[carga]
		ci.draw_rect(Rect2((o - Vector2.ONE).round(), Vector2(6, 5)), Color("0a0c18"))
		ci.draw_rect(Rect2(o.round(), Vector2(4, 3)), c)
		ci.draw_rect(Rect2(o.round(), Vector2(4, 1)), c.lightened(0.4))


func _dibujar_herramienta(ci: CanvasItem, cab: Vector2, lat: Vector2) -> void:
	if herramienta == "" or carga != "":
		return
	var g := sin(trabajo * TAU)
	var o := cab + lat * (radio + 0.6) - dir * radio * 0.4
	var palo := Color("d9a06a")
	match herramienta:
		"lanza":
			var p := o + dir * (radio * 1.9 + maxf(g, 0.0) * 4.0)
			ci.draw_line((o - dir * radio * 1.2 + dir * maxf(g, 0.0) * 4.0).round(), p.round(), palo, 1.0)
			Cuerpo.px(ci, p - Vector2(0.5, 0.5), Color("e8f4ff"), 2.0)
		"hacha", "pico":
			var d := dir.rotated(-0.9 + g * 0.9)
			var p := o + d * (radio + 2.6)
			ci.draw_line(o.round(), p.round(), palo, 1.0)
			Cuerpo.px(ci, p - Vector2(0.5, 0.5), Color("cfe0ff") if herramienta == "pico" else Color("e8f4ff"), 2.0)
		"canasta":
			ci.draw_rect(Rect2((o - Vector2(1.5, 1.5)).round(), Vector2(3, 3)), Color("c98a5a"))
		"tambor":
			var p := cab + dir * (radio + 1.0)
			Cuerpo.disco(ci, p, 2.5, Color("0a0c18"))
			Cuerpo.disco(ci, p, 1.5, Color("ffa8e0") if g > 0.3 else Color("f2d3a0"))
