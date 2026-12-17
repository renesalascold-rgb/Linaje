class_name CuerpoNave
extends RefCounted
## La nave viva: una semilla con los colores y los rasgos de tu especie. Crece según sus partes.

var b: Cuerpo                         ## De aquí salen los colores
var genes := {}
var fase := 0.0
var empuje := 0.0
var golpe := 0.0
var dir := Vector2.RIGHT
var _cola := Vector2.ZERO             ## La cola va con retraso
var r := 6.0


func _init(g: Dictionary, radio := 6.0) -> void:
	Cuerpo.preparar()
	genes = g
	r = radio
	b = Cuerpo.new({"seg": 3, "tono": g.get("tono", 0.5), "tono2": g.get("tono2", 0.15), "sombra": g.get("sombra", 0)}, radio)


func mover(d: Vector2, delta: float, rapidez: float) -> void:
	dir = d
	fase = fposmod(fase + delta * (3.0 + rapidez * 0.08), TAU * 50.0)
	empuje = lerpf(empuje, clampf(rapidez / 90.0, 0.0, 1.6), 1.0 - exp(-delta * 6.0))
	golpe = maxf(golpe - delta * 4.0, 0.0)
	_cola = _cola.lerp(-d, 1.0 - exp(-delta * 7.0))


static func _medio(a: Vector2, c: Vector2, k: float) -> Vector2:
	return a.lerp(c, k)


func dibujar(ci: CanvasItem, p: Vector2, partes: Dictionary, escudo := 0.0, transparente := 1.0) -> void:
	p = p.round()
	var l := dir.orthogonal()
	var k := r / 6.0
	var blanco := func(c: Color) -> Color: return Color(c.lerp(Color.WHITE, golpe), transparente)
	var borde: Color = blanco.call(b.c_contorno)
	var base: Color = blanco.call(b.c_base)
	var luz: Color = blanco.call(b.c_luz)
	var sombra: Color = blanco.call(b.c_sombra)
	var brillo: Color = blanco.call(b.c_brillo)
	var motor: int = partes.get("motor", 0)
	var vela: int = partes.get("vela", 0)
	# Cola: ondea y se enciende al empujar
	var q := p - dir * 5.0 * k
	var n := 3 + motor
	for i in n:
		var t := float(i + 1) / n
		var o: Vector2 = q + _cola.normalized() * (3.2 * (i + 1)) * k + _cola.orthogonal() * sin(fase * 1.6 - i * 0.9) * (0.8 + 1.5 * t) * k
		Cuerpo.disco(ci, o, (2.7 - 1.8 * t) * k + 1.0, borde)
		Cuerpo.disco(ci, o, (2.7 - 1.8 * t) * k, sombra.lerp(brillo, t * clampf(empuje, 0.25, 1.0)))
	# Vela: membranas a los lados, más grandes con cada nivel
	var an := (6.0 + vela * 2.3) * k
	var bate := sin(fase * 0.9) * 0.9 * k
	for s in [-1.0, 1.0]:
		var a: Vector2 = p + dir * 2.0 * k + l * s * 3.0 * k
		var c: Vector2 = p - dir * 4.5 * k + l * s * 2.6 * k
		var e: Vector2 = p - dir * (4.0 + vela + empuje * 2.0) * k + l * s * (an + bate)
		Cuerpo.tri(ci, a + dir, c - dir, e + l * s * 1.4, borde)
		Cuerpo.tri(ci, a, c, e, sombra)
		Cuerpo.tri(ci, a, _medio(a, c, 0.55), _medio(a, e, 0.82), base)
		ci.draw_line(a.round(), e.round(), luz, 1.0)
		if vela > 1:
			Cuerpo.px(ci, e, brillo, 2.0)
	# Buche: bolsas que se inflan
	var bo: int = partes.get("bodega", 0)
	if bo > 0:
		for s in [-1.0, 1.0]:
			var o: Vector2 = p - dir * 1.5 * k + l * s * 3.6 * k
			Cuerpo.disco(ci, o, (1.6 + bo * 0.5) * k + 1.0, borde)
			Cuerpo.disco(ci, o, (1.6 + bo * 0.5) * k, luz)
	# Cuerpo de semilla
	for x in [[-3.6, 3.0], [0.0, 4.1], [3.4, 3.2], [6.0, 1.9]]:
		Cuerpo.disco(ci, p + dir * x[0] * k, x[1] * k + 1.0, borde)
	for x in [[-3.6, 3.0], [0.0, 4.1], [3.4, 3.2], [6.0, 1.9]]:
		Cuerpo.disco(ci, p + dir * x[0] * k, x[1] * k, base)
	Cuerpo.disco(ci, p + dir * 1.0 * k - l * 1.0 * k, 2.2 * k, luz)
	# Caparazón: placas encima
	var ca: int = partes.get("casco", 0)
	for i in ca:
		var o := p + dir * (-4.2 + i * 3.2) * k
		Cuerpo.disco(ci, o, (3.1 - 0.3 * absf(i - 1)) * k, blanco.call(Color("5c6284")))
		Cuerpo.disco(ci, o + dir * 0.8 * k, (2.4 - 0.3 * absf(i - 1)) * k, blanco.call(Color("a9b4d4")))
	# Cabina: una burbuja donde va tu gente
	var oj := p + dir * 3.2 * k
	Cuerpo.disco(ci, oj, 2.5 * k, borde)
	Cuerpo.disco(ci, oj, 1.9 * k, Color(brillo.lerp(Color("eafff8"), 0.35), transparente))
	if k > 0.9:
		for s in [-1.0, 1.0]:
			Cuerpo.px(ci, oj + dir * 0.4 * k + l * s * 0.9 * k - Vector2(0.5, 0.5), Color(Interfaz.NOCHE, transparente), maxf(roundf(k), 1.0))
	# Aguijón
	var g: int = partes.get("canon", 0)
	var pu := p + dir * 7.6 * k
	ci.draw_line(pu.round(), (pu + dir * (2.0 + g) * k).round(), blanco.call(Color("f7efd9")), maxf(roundf(k), 1.0) + (1.0 if g > 1 else 0.0))
	if g > 0:
		for s in [-1.0, 1.0]:
			var o: Vector2 = p + dir * 5.4 * k + l * s * (2.6 + g * 0.4) * k
			ci.draw_line(o.round(), (o + dir * (1.5 + g) * k).round(), blanco.call(Color("f7efd9")), maxf(roundf(k), 1.0))
	# Antenas
	for s in [-1.0, 1.0]:
		var o: Vector2 = p + dir * 5.5 * k + l * s * 1.4 * k
		var m: Vector2 = o + dir * (3.0 + partes.get("antena", 0) * 1.6) * k + l * s * (2.0 + sin(fase * 0.7 + s)) * k
		if partes.get("antena", 0) > 0:
			ci.draw_line(o.round(), m.round(), sombra, 1.0)
			Cuerpo.px(ci, m, brillo, 2.0 if partes["antena"] > 1 else 1.0)
	# Lo que tu especie trae en los genes
	if genes.get("espinas", 0) > 0:
		for i in 3:
			for s in [-1.0, 1.0]:
				Cuerpo.px(ci, p + dir * (i * 2.4 - 3.0) * k + l * s * 4.6 * k, brillo)
	if escudo > 0.0:
		var rr := 12.0 * k
		for i in 40:
			var h := TAU * i / 40.0
			if sin(h * 3.0 + fase * 0.5) > 0.6 - escudo * 1.5:
				Cuerpo.px(ci, p + Vector2.from_angle(h) * rr, Color(Color("8fd8ff"), 0.75 * transparente))


# ==================== Los demás ====================
## Una polilla de la Penumbra. `kt`: 0 polilla, 1 escupidora.
static func polilla(ci: CanvasItem, p: Vector2, d: Vector2, fase_: float, rr: float, golpe_: float, escupe: bool, aturdida: bool) -> void:
	p = p.round()
	var l := d.orthogonal()
	var ala := absf(sin(fase_ * 9.0)) if not aturdida else 0.3
	var osc := Color("1a0f2c").lerp(Color.WHITE, golpe_)
	var c1 := (Color("5a3f86") if not escupe else Color("7a3a6a")).lerp(Color.WHITE, golpe_)
	var c2 := (Color("a07fd0") if not escupe else Color("e07aa0")).lerp(Color.WHITE, golpe_)
	for s in [-1.0, 1.0]:
		var punta: Vector2 = p + l * s * rr * (0.9 + 0.9 * ala) + d * rr * 0.5
		var baja: Vector2 = p + l * s * rr * (0.5 + 0.7 * ala) - d * rr * 1.0
		Cuerpo.tri(ci, p + d * rr * 0.5, punta + l * s + d, p - d * rr * 0.4, osc)
		Cuerpo.tri(ci, p, baja + l * s - d, p - d * rr * 0.7, osc)
		Cuerpo.tri(ci, p + d * rr * 0.4, punta, p - d * rr * 0.2, c1)
		Cuerpo.tri(ci, p, baja, p - d * rr * 0.5, c1.darkened(0.2))
		Cuerpo.px(ci, p + (punta - p) * 0.62, c2, 2.0 if rr > 5.5 else 1.0)
	Cuerpo.disco(ci, p, rr * 0.36, osc)
	if escupe:
		Cuerpo.disco(ci, p - d * rr * 0.5, rr * 0.36, Color("b6ff7a").lerp(Color.WHITE, golpe_))
	Cuerpo.px(ci, p + d * rr * 0.5, Color("fff3b0"))


static func capullo(ci: CanvasItem, p: Vector2, fase_: float, vida: float, golpe_: float) -> void:
	p = p.round()
	var k := 1.0 + 0.06 * sin(fase_ * 2.0)
	for i in 5:
		var u := Vector2.from_angle(i * TAU / 5.0 + 0.3)
		ci.draw_line(p, (p + u * 15.0).round(), Color("5a4a78", 0.7), 1.0)
	for q in [[Vector2(0, -3), 7.0], [Vector2(0, 3), 8.0]]:
		Cuerpo.disco(ci, p + q[0], q[1] * k + 1.0, Color("150c24").lerp(Color.WHITE, golpe_))
	for q in [[Vector2(0, -3), 7.0], [Vector2(0, 3), 8.0]]:
		Cuerpo.disco(ci, p + q[0], q[1] * k, Color("6a5690").lerp(Color.WHITE, golpe_))
	for y in [-6, -2, 2, 6]:
		ci.draw_line(p + Vector2(-5, y + 1), p + Vector2(5, y - 1), Color("8f7ab8").lerp(Color.WHITE, golpe_), 1.0)
	Cuerpo.disco(ci, p + Vector2(0, 1), 2.0 + sin(fase_ * 3.0), Color("ff9ad8") if vida > 0.5 else Color("ff6a6a"))


static func madre(ci: CanvasItem, p: Vector2, d: Vector2, fase_: float, golpe_: float, furia: float) -> void:
	p = p.round()
	var l := d.orthogonal()
	var ala := 0.65 + 0.35 * sin(fase_ * (2.2 + furia * 2.0))
	var osc := Color("12081f").lerp(Color.WHITE, golpe_)
	var c1 := Color("45306e").lerp(Color("7a2848"), furia).lerp(Color.WHITE, golpe_)
	var c2 := Color("8a66c0").lerp(Color("e0607a"), furia).lerp(Color.WHITE, golpe_)
	for s in [-1.0, 1.0]:
		var a: Vector2 = p + l * s * 44.0 * ala + d * 18.0
		var b2: Vector2 = p + l * s * 46.0 * ala - d * 6.0
		var c: Vector2 = p + l * s * 28.0 * ala - d * 30.0
		for x in [[osc, 2.0], [c1, 0.0]]:
			var g: float = x[1]
			Cuerpo.tri(ci, p + d * (9.0 + g), a + (a - p).normalized() * g, b2 + (b2 - p).normalized() * g, x[0])
			Cuerpo.tri(ci, p + d * (9.0 + g), b2 + (b2 - p).normalized() * g, p - d * (8.0 + g), x[0])
			Cuerpo.tri(ci, p - d * 2.0, p + l * s * 30.0 * ala - d * 6.0, c + (c - p).normalized() * g, x[0])
			Cuerpo.tri(ci, p - d * 2.0, c + (c - p).normalized() * g, p - d * (14.0 + g), x[0])
		# El mapa en las alas: puntos que parecen estrellas
		var m: Vector2 = p.lerp((a + b2) * 0.5, 0.66)
		Cuerpo.disco(ci, m, 6.5, c2)
		Cuerpo.disco(ci, m, 4.5, osc)
		Cuerpo.disco(ci, m, 2.5, Color("fff3b0"))
		for i in 5:
			Cuerpo.px(ci, p.lerp(a, 0.3 + i * 0.12) - d * (i % 3) * 4.0, Color("ffe9a8"), 1.0 + float(i % 2))
			Cuerpo.px(ci, p.lerp(c, 0.4 + i * 0.1) + d * (i % 2) * 5.0, Color("c9a8ff"))
	for i in 5:
		Cuerpo.disco(ci, p - d * (i * 5.0 - 6.0), 6.0 - i * 0.7, osc)
	for i in 5:
		Cuerpo.disco(ci, p - d * (i * 5.0 - 6.0), 5.0 - i * 0.7, c1.lightened(0.12 if i % 2 else 0.0))
	for s in [-1.0, 1.0]:
		Cuerpo.disco(ci, p + d * 9.0 + l * s * 3.5, 2.5, Color("ff5a6a"))
		Cuerpo.px(ci, p + d * 9.0 + l * s * 3.5 - Vector2(1, 1), Color("ffe0e0"))
		ci.draw_line((p + d * 11.0 + l * s * 2.0).round(), (p + d * 21.0 + l * s * (9.0 + sin(fase_) * 2.0)).round(), c2, 1.0)


## Naves de otros: rémoras (piratas) y guardias de un pueblo.
static func nave(ci: CanvasItem, p: Vector2, d: Vector2, fase_: float, c: Color, golpe_: float, forma: int, rr := 7.0) -> void:
	p = p.round()
	var l := d.orthogonal()
	var osc := Interfaz.NOCHE.lerp(Color.WHITE, golpe_)
	var base := c.lerp(Color.WHITE, golpe_)
	var som := c.darkened(0.45).lerp(Color.WHITE, golpe_)
	var fuego := 2.0 + sin(fase_ * 20.0)
	Cuerpo.tri(ci, p - d * rr * 0.7 + l * 1.5, p - d * rr * 0.7 - l * 1.5, p - d * (rr * 0.9 + fuego), Color("ffd98a"))
	match forma:
		0:                                         # Rémora: una pinza de chatarra
			for s in [-1.0, 1.0]:
				for x in [[osc, 1.2], [som, 0.0]]:
					Cuerpo.tri(ci, p - d * (rr * 0.8 + x[1]) + l * s * 1.0, p + l * s * (rr * 0.8 + x[1]), p + d * (rr + x[1]) + l * s * rr * 0.35, x[0])
			Cuerpo.disco(ci, p - d, rr * 0.5 + 1.0, osc)
			Cuerpo.disco(ci, p - d, rr * 0.5, base)
			Cuerpo.px(ci, p, Color("ffec8a"), 2.0)
		1:                                         # Disco
			Cuerpo.disco(ci, p, rr * 0.9 + 1.0, osc)
			Cuerpo.disco(ci, p, rr * 0.9, som)
			Cuerpo.disco(ci, p, rr * 0.6, base)
			for i in 5:
				Cuerpo.px(ci, p + Vector2.from_angle(fase_ * 1.5 + i * TAU / 5.0) * rr * 0.75, Color("fff3b0"))
			Cuerpo.disco(ci, p + d * 1.5, 1.5, Color("eafff8"))
		_:                                         # Flecha
			for x in [[osc, 1.3], [base, 0.0]]:
				var g: float = x[1]
				Cuerpo.tri(ci, p + d * (rr + g), p - d * (rr * 0.7 + g) + l * (rr * 0.8 + g), p - d * rr * 0.2, x[0])
				Cuerpo.tri(ci, p + d * (rr + g), p - d * (rr * 0.7 + g) - l * (rr * 0.8 + g), p - d * rr * 0.2, x[0])
			Cuerpo.disco(ci, p, 2.0, som)
			Cuerpo.px(ci, p + d * 2.0, Color("eafff8"))


static func roca(ci: CanvasItem, p: Vector2, semilla: float, giro: float, golpe_: float) -> void:
	p = p.round()
	var c := Color("7a7484").lerp(Color.WHITE, golpe_)
	for x in [[Color("16131f"), 1.0], [c.darkened(0.35), 0.0]]:
		for i in 4:
			var u := Vector2.from_angle(i * TAU / 4.0 + semilla + giro)
			Cuerpo.disco(ci, p + u * 2.6, 3.4 + fposmod(semilla * (i + 1) * 1.7, 1.6) + x[1], x[0])
	Cuerpo.disco(ci, p + Vector2(-1, -1), 3.4, c)
	Cuerpo.px(ci, p + Vector2.from_angle(semilla + giro) * 2.0, c.lightened(0.3), 2.0)
	Cuerpo.px(ci, p + Vector2.from_angle(semilla * 2.0 + giro) * 3.0, c.darkened(0.5), 2.0)
