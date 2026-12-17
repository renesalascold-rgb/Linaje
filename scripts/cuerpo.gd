class_name Cuerpo
extends RefCounted
## Cuerpo de un ser: una columna de segmentos que siguen a la cabeza, dibujada con discos de pixeles.
## Todo el aspecto sale de los genes, así que cualquier mutación se ve sin dibujar nada nuevo.

const DISCO_MAX := 40
static var _discos: ImageTexture
static var _zonas: Array[Rect2] = []
static var _halos: ImageTexture
static var _zonas_halo: Array[Rect2] = []
const HALOS := [6, 10, 16, 24, 36, 52, 76]

var genes := {}
var radio := 5.0
var puntos := PackedVector2Array()
var radios := PackedFloat32Array()
var dir := Vector2.RIGHT
var lado := 1.0               ## 1 si el lomo queda a la izquierda de la marcha
var fase := 0.0
var boca := 0.0               ## 0 cerrada, 1 abierta
var brillo := 1.0
var golpe := 0.0              ## Destello al recibir daño
var medusa := false

var c_contorno: Color
var c_sombra: Color
var c_base: Color
var c_luz: Color
var c_brillo: Color


# --- Texturas que comparten todos ---
static func preparar() -> void:
	if _discos:
		return
	var img := Image.create(512, 512, false, Image.FORMAT_RGBA8)
	var x := 0
	var y := 0
	var alto := 0
	for d in range(0, DISCO_MAX * 2 + 1):       # d = diámetro; así también hay tamaños pares
		var lado_px := maxi(d, 1)
		if x + lado_px + 1 > 512:
			x = 0
			y += alto + 1
			alto = 0
		var c := (lado_px - 1) / 2.0
		for j in lado_px:
			for i in lado_px:
				if Vector2(i - c, j - c).length() <= lado_px / 2.0 - (0.12 if lado_px > 3 else 0.0):
					img.set_pixel(x + i, y + j, Color.WHITE)
		_zonas.append(Rect2(x, y, lado_px, lado_px))
		x += lado_px + 1
		alto = maxi(alto, lado_px)
	_discos = ImageTexture.create_from_image(img)

	const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	var h := Image.create(512, 256, false, Image.FORMAT_RGBA8)
	x = 0
	y = 0
	for r in HALOS:
		if x + r * 2 > 512:
			x = 0
			y = 104
		for j in r * 2:
			for i in r * 2:
				var v: float = 1.0 - Vector2(i - r + 0.5, j - r + 0.5).length() / r
				if v <= 0.0:
					continue
				v = v * v * 4.0 + (BAYER[(j % 4) * 4 + i % 4] + 0.5) / 16.0 - 0.5
				var a := clampf(roundf(v) / 4.0, 0.0, 1.0)
				h.set_pixel(x + i, y + j, Color(1, 1, 1, a))
		_zonas_halo.append(Rect2(x, y, r * 2, r * 2))
		x += r * 2
	_halos = ImageTexture.create_from_image(h)


static func disco(ci: CanvasItem, p: Vector2, r: float, c: Color) -> void:
	var d := clampi(roundi(r * 2.0), 1, DISCO_MAX * 2)
	ci.draw_texture_rect_region(_discos, Rect2((p - Vector2(d, d) * 0.5).round(), Vector2(d, d)), _zonas[d], c)


static func halo(ci: CanvasItem, p: Vector2, r: float, c: Color) -> void:
	var i := 0
	while i < HALOS.size() - 1 and HALOS[i] < r:
		i += 1
	var t: float = HALOS[i]
	ci.draw_texture_rect_region(_halos, Rect2(p.round() - Vector2(t, t), Vector2(t, t) * 2.0), _zonas_halo[i], c)


static func tri(ci: CanvasItem, a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	ci.draw_primitive(PackedVector2Array([a, b, c]), PackedColorArray([col, col, col]), PackedVector2Array())


static func px(ci: CanvasItem, p: Vector2, c: Color, t := 1.0) -> void:
	ci.draw_rect(Rect2(p.round(), Vector2(t, t)), c)


# --- Forma ---
func _init(g: Dictionary, r: float, pos := Vector2.ZERO, d := Vector2.RIGHT) -> void:
	preparar()
	fase = randf() * TAU
	cambiar(g, r)
	colocar(pos, d)


func gen(n: String) -> int:
	return int(genes.get(n, 0))


func cambiar(g: Dictionary, r: float) -> void:
	genes = g
	medusa = not g.has("seg")
	var t: float = g.get("tono", 0.5)
	var osc := 0.10 * gen("sombra")
	c_contorno = Color.from_hsv(fposmod(t + 0.07, 1.0), 0.75, 0.15 - osc * 0.2)
	c_sombra = Color.from_hsv(fposmod(t + 0.05, 1.0), 0.70, 0.36 - osc * 0.7)
	c_base = Color.from_hsv(t, 0.62, 0.62 - osc)
	c_luz = Color.from_hsv(fposmod(t - 0.04, 1.0), 0.42, 0.88 - osc)
	c_brillo = Color.from_hsv(g.get("tono2", 0.15), 0.42, 1.0)
	crecer(r)


func crecer(r: float) -> void:
	radio = r
	var n := 1 if medusa else int(genes["seg"])
	if radios.size() != n:
		radios.resize(n)
		var viejo := puntos.size()
		puntos.resize(n)
		for i in range(viejo, n):
			puntos[i] = puntos[i - 1] if i > 0 else Vector2.ZERO
	for i in n:
		radios[i] = r * _perfil(float(i) / maxf(n - 1, 1))


func _perfil(t: float) -> float:
	match int(genes.get("perfil", 0)):
		1:
			return 1.0 if t < 0.2 else lerpf(0.85, 0.16, (t - 0.2) / 0.8)
		2:
			return 0.9 if t < 0.08 else lerpf(0.82, 0.22, t * t)
		3:
			return 0.82 + 0.3 * sin(t * PI) - 0.35 * t * t
	return (0.86 + 0.22 * sin(minf(t * 2.2 + 0.2, 1.0) * PI)) * (1.0 - 0.80 * pow(t, 1.5))


func paso() -> float:
	return maxf(radio * 0.62, 1.4)


func largo() -> float:
	return paso() * (puntos.size() - 1) + radio


func colocar(pos: Vector2, d := dir) -> void:
	dir = d
	for i in puntos.size():
		puntos[i] = pos - d * paso() * i


## La cabeza va a `pos`; el resto la sigue como cadena.
func mover(pos: Vector2, d: Vector2, delta: float, rapidez: float) -> void:
	dir = d
	puntos[0] = pos
	var p := paso()
	for i in range(1, puntos.size()):
		var v := puntos[i] - puntos[i - 1]
		# Un poco de rigidez: evita que el cuerpo se doble sobre sí mismo.
		var antes := -dir if i == 1 else (puntos[i - 1] - puntos[i - 2]).normalized()
		var u := v.normalized() if v.length_squared() > 0.001 else antes
		u = (u + antes * 0.28).normalized()
		puntos[i] = puntos[i - 1] + u * p
	fase = fposmod(fase + delta * (3.0 + rapidez * 0.11), TAU * 100.0)
	golpe = maxf(golpe - delta * 4.0, 0.0)
	if absf(dir.x) > 0.25:
		lado = lerpf(lado, signf(dir.x), minf(delta * 9.0, 1.0))


func _lomo(i: int) -> Vector2:
	var d := dir if i == 0 else (puntos[i - 1] - puntos[i]).normalized()
	return Vector2(d.y, -d.x) * (1.0 if lado >= 0.0 else -1.0)


func _onda(i: int) -> Vector2:
	if i == 0:
		return Vector2.ZERO
	var t := float(i) / puntos.size()
	return _lomo(i) * sin(fase - i * 0.75) * radio * 0.42 * t


func boca_en() -> Vector2:
	return puntos[0] + dir * radio * 0.8


# --- Dibujo ---
func dibujar_halo(ci: CanvasItem) -> void:
	var c := c_brillo.lerp(c_luz, 0.4)
	var late := 0.85 + 0.15 * sin(fase * 0.5)
	if gen("alfa") > 0:
		c = Color("ff3b3b")
	Cuerpo.halo(ci, puntos[puntos.size() / 3], radio * 2.6 + 4.0, Color(c, 0.26 * brillo * late))
	if gen("linterna") > 0:
		Cuerpo.halo(ci, _punta_linterna(), 8.0 + radio * 0.7 * gen("linterna"), Color(c_brillo, 0.5 * brillo * late))


func dibujar(ci: CanvasItem) -> void:
	if medusa:
		_dibujar_medusa(ci)
		return
	var n := puntos.size()
	var q := PackedVector2Array()
	q.resize(n)
	for i in n:
		q[i] = puntos[i] + _onda(i)
	var contorno := c_contorno.lerp(Color.WHITE, golpe)
	var base := c_base.lerp(Color.WHITE, golpe)
	var luz := c_luz.lerp(Color.WHITE, golpe)
	var sombra := c_sombra.lerp(Color.WHITE, golpe)

	_cola(ci, q, sombra, base)
	if gen("tentaculos") > 0:
		_tentaculos(ci, q[0], sombra, base)
	if gen("filtros") > 0:
		_filtros(ci, q)
	if gen("espinas") > 0:
		_espinas(ci, q, contorno)
	if gen("aletas") > 1:
		_aleta_lomo(ci, q, sombra, base)
	if gen("mandibula") > 0:
		_mandibulas(ci, q[0], contorno)

	for i in range(n - 1, -1, -1):
		Cuerpo.disco(ci, q[i], radios[i] + 1.0, contorno)
	for i in range(n - 1, -1, -1):
		Cuerpo.disco(ci, q[i], radios[i], sombra)
	for i in range(n - 1, -1, -1):
		var r := radios[i]
		if r >= 1.5:
			Cuerpo.disco(ci, q[i] + _lomo(i) * r * 0.2, r * 0.82, base)
	for i in range(n - 1, -1, -1):
		var r := radios[i]
		if r >= 2.2:
			Cuerpo.disco(ci, q[i] + _lomo(i) * r * 0.45, r * 0.45, luz)

	if gen("sombra") > 0:
		for i in range(1, n, 2):
			var l := _lomo(i) * radios[i]
			ci.draw_line((q[i] + l * 0.9).round(), (q[i] - l * 0.5).round(), Color(contorno, 0.75), 1.0)
	if gen("coraza") > 0:
		_coraza(ci, q, contorno, luz)
	_luces(ci, q)
	if gen("aletas") > 0:
		_aleta_lado(ci, q, contorno, luz)
	if gen("linterna") > 0:
		_linterna(ci, contorno)
	_ojos(ci, q[0], contorno)


func _cola(ci: CanvasItem, q: PackedVector2Array, sombra: Color, base: Color) -> void:
	var n := q.size()
	if n < 3:
		return
	var f := q[n - 1]
	var d := (q[n - 2] - f).normalized()
	var l := Vector2(d.y, -d.x)
	var t := radio * (0.75 + 0.18 * gen("aletas") + 0.12 * gen("cola"))
	var s := sin(fase - n * 0.75) * 0.35
	var a := f - d * t + l * t * (0.8 + s)
	var b := f - d * t - l * t * (0.8 - s)
	Cuerpo.tri(ci, f + d, a, f - d * t * 0.35, base)
	Cuerpo.tri(ci, f + d, b, f - d * t * 0.35, sombra)


func _aleta_lado(ci: CanvasItem, q: PackedVector2Array, contorno: Color, luz: Color) -> void:
	var i := mini(1, q.size() - 1)
	var l := _lomo(i)
	var t := radio * (0.55 + 0.28 * gen("aletas"))
	var b := sin(fase * 0.8) * 0.35
	var o := q[i] - l * radios[i] * 0.25
	var punta := o - dir * t * 1.1 - l * t * (0.75 + b)
	Cuerpo.tri(ci, o + dir * radio * 0.3, o - dir * radio * 0.55, punta - dir, contorno)
	Cuerpo.tri(ci, o + dir * radio * 0.2, o - dir * radio * 0.35, punta, luz)


func _aleta_lomo(ci: CanvasItem, q: PackedVector2Array, sombra: Color, base: Color) -> void:
	var n := q.size()
	var a := mini(1, n - 1)
	var b := mini(int(n * 0.6), n - 1)
	var l := _lomo(a)
	var punta := q[b] + _lomo(b) * (radios[b] + radio * 0.38 * gen("aletas"))
	Cuerpo.tri(ci, q[a] + l * radios[a] * 0.7, punta, q[b], base)
	Cuerpo.tri(ci, q[mini(a + 1, n - 1)], punta, q[b], sombra)


func _espinas(ci: CanvasItem, q: PackedVector2Array, contorno: Color) -> void:
	var t := radio * (0.35 + 0.22 * gen("espinas")) + 1.0
	var punta := c_brillo.lerp(c_luz, 0.3)
	for i in range(1, q.size() - 1):
		var l := _lomo(i)
		var d := Vector2(-l.y, l.x) if lado >= 0.0 else Vector2(l.y, -l.x)
		var r := radios[i]
		var p := q[i] + l * (r + t * (1.0 - 0.5 * float(i) / q.size())) - d * t * 0.5
		Cuerpo.tri(ci, q[i] + l * r * 0.6 + d * r * 0.5, q[i] + l * r * 0.6 - d * r * 0.5, p + l, contorno)
		Cuerpo.tri(ci, q[i] + l * r * 0.6 + d * r * 0.35, q[i] + l * r * 0.6 - d * r * 0.35, p, punta)


func _coraza(ci: CanvasItem, q: PackedVector2Array, contorno: Color, luz: Color) -> void:
	var k := mini(1 + gen("coraza"), q.size() - 1)
	var placa := luz.lerp(Color("d9c9a3"), 0.55)
	for i in range(k, -1, -1):
		var r := radios[i]
		var p := q[i] + _lomo(i) * r * 0.5 - (dir * r * 0.3 if i == 0 else Vector2.ZERO)
		Cuerpo.disco(ci, p, r * 0.72 + 1.0, contorno)
		Cuerpo.disco(ci, p, r * 0.72, placa.darkened(0.28))
		if r >= 3.0:
			Cuerpo.disco(ci, p + _lomo(i) * r * 0.2, r * 0.42, placa)


func _luces(ci: CanvasItem, q: PackedVector2Array) -> void:
	var t := 1.0 if radio < 7.0 else 2.0
	for i in range(1, q.size()):
		var on := 0.55 + 0.45 * sin(fase * 0.7 - i * 0.9)
		Cuerpo.px(ci, q[i] - _lomo(i) * radios[i] * 0.45 - Vector2(t, t) * 0.5, Color(c_brillo, on * brillo), t)
	if gen("simbiontes") > 0:
		for i in q.size() * gen("simbiontes"):
			var s := i % q.size()
			var a := i * 2.4 + 0.7
			var p := q[s] + Vector2(cos(a), sin(a)) * radios[s] * 0.55
			Cuerpo.px(ci, p, Color(0.62, 1.0, 0.45, 0.6 + 0.4 * sin(fase * 0.4 + i)), t)
	if gen("corazon") > 0:
		var k := mini(1, q.size() - 1)
		var late := 0.5 + 0.5 * absf(sin(fase * 0.35))
		Cuerpo.disco(ci, q[k] - _lomo(k) * radio * 0.1, radio * (0.16 + 0.06 * gen("corazon")) + late, Color(1.0, 0.36, 0.42))


func _tentaculos(ci: CanvasItem, cab: Vector2, sombra: Color, base: Color) -> void:
	var k := 1 + gen("tentaculos")
	var l := _lomo(0)
	var largo_t := radio * (0.9 + 0.35 * gen("tentaculos"))
	for j in k:
		var o := cab + dir * radio * 0.5 - l * radio * (0.35 + 0.3 * j / k)
		var ant := o
		for s in range(1, 5):
			var u := s / 4.0
			var p := o + (dir * (0.55 - 0.35 * j) - l * 0.9) * largo_t * u + dir.orthogonal() * sin(fase * 0.8 + s + j * 1.7) * radio * 0.28 * u
			ci.draw_line(ant.round(), p.round(), base if j % 2 == 0 else sombra, 2.0 if radio > 7.0 and s < 3 else 1.0)
			ant = p
		Cuerpo.px(ci, ant, c_brillo)


func _filtros(ci: CanvasItem, q: PackedVector2Array) -> void:
	var k := 1 + gen("filtros")
	var l := _lomo(0)
	var t := radio * (0.75 + 0.22 * gen("filtros")) + 1.0
	for j in k:
		var o := q[0] + l * radio * 0.6 - dir * radio * (0.15 + 0.3 * j)
		var a := (l * (1.0 - 0.18 * j) - dir * (0.35 + 0.35 * j)).normalized()
		a = a.rotated(sin(fase * 0.5 + j) * 0.12)
		var p := o + a * t
		ci.draw_line(o.round(), p.round(), c_luz, 1.0)
		var w := a.orthogonal() * maxf(radio * 0.17, 1.0)
		Cuerpo.tri(ci, o.lerp(p, 0.35), p, p + w - a, c_brillo)
		Cuerpo.tri(ci, o.lerp(p, 0.35), p, p - w - a, c_luz)


func _mandibulas(ci: CanvasItem, cab: Vector2, contorno: Color) -> void:
	var t := radio * (0.5 + 0.2 * gen("mandibula")) + 1.0
	var l := _lomo(0)
	var abre := 0.22 + boca * 0.5
	var diente := Color("f4ead2")
	for s in [1.0, -1.0]:
		var o: Vector2 = cab + dir * radio * 0.7 + l * s * radio * 0.45
		var p: Vector2 = cab + dir * (radio + t) + l * s * t * abre
		var b: Vector2 = o + dir * t * 0.4 + l * s * t * 0.45
		Cuerpo.tri(ci, o - dir * radio * 0.3, b + l * s, p + dir, contorno)
		Cuerpo.tri(ci, o, b, p, diente)


func _punta_linterna() -> Vector2:
	var l := _lomo(0)
	var t := radio * (0.8 + 0.2 * gen("linterna")) + 2.0
	return puntos[0] + l * (radio * 0.6 + t * 0.7) + dir * (radio * 0.5 + t * 0.6 + sin(fase * 0.4) * 1.5)


func _linterna(ci: CanvasItem, contorno: Color) -> void:
	var l := _lomo(0)
	var o := puntos[0] + l * radio * 0.8
	var p := _punta_linterna()
	var m := o + l * (p - o).dot(l) * 1.0 + dir * (p - o).dot(dir) * 0.35
	ci.draw_line(o.round(), m.round(), c_luz, 1.0)
	ci.draw_line(m.round(), p.round(), c_luz, 1.0)
	var r := 1.5 + 0.12 * radio * gen("linterna")
	Cuerpo.disco(ci, p, r + 1.0, contorno)
	Cuerpo.disco(ci, p, r, c_brillo)


func _ojos(ci: CanvasItem, cab: Vector2, contorno: Color) -> void:
	if gen("sin_ojos") > 0:
		return
	var k := 1 + gen("ojos")
	var l := _lomo(0)
	var r := maxf(radio * 0.30, 1.0)
	for j in range(k - 1, -1, -1):
		var f := 1.0 - 0.18 * j
		var p := cab + dir * radio * (0.38 - 0.45 * j) + l * radio * (0.22 + 0.16 * j)
		if radio >= 3.0:
			Cuerpo.disco(ci, p, r * f + 1.0, contorno)
		Cuerpo.disco(ci, p, r * f, Color("ff4a4a") if gen("alfa") > 0 else Color("f6fff2"))
		if radio >= 3.0:
			Cuerpo.disco(ci, p + dir * r * 0.35, r * f * 0.5, Color("0b0d1a"))
	if boca > 0.15 and radio >= 4.0:
		var b := cab + dir * radio * 0.78 - l * radio * 0.28
		Cuerpo.disco(ci, b, radio * 0.34 * boca + 0.5, contorno)


func _dibujar_medusa(ci: CanvasItem) -> void:
	var p := puntos[0]
	var a := 0.5 + 0.5 * sin(fase)                # Contracción de la campana
	var w := radio * (0.85 + 0.2 * a)
	var h := radio * (0.95 - 0.2 * a)
	var borde := c_luz.lerp(Color.WHITE, golpe)
	var hilos := maxi(4, int(radio * 0.8))
	for j in hilos:
		var x := lerpf(-w * 0.8, w * 0.8, float(j) / (hilos - 1))
		var ant := p + Vector2(x, 1)
		var largo_h := radio * (1.5 + 0.5 * sin(j * 2.1))
		for s in range(1, 5):
			var q := p + Vector2(x * (1.0 - 0.08 * s) + sin(fase * 0.7 - s * 0.9 + j) * radio * 0.16, 1 + largo_h * s / 4.0)
			ci.draw_line(ant.round(), q.round(), Color(c_base if j % 2 == 0 else c_luz, 0.85 - 0.15 * s), 1.0)
			ant = q
	var y := int(-h)
	while y <= 1:
		var m := w * sqrt(maxf(0.0, 1.0 - pow(y / h, 2.0))) if y < 0 else w
		var x0 := roundf(p.x - m)
		var ancho := maxf(roundf(m * 2.0), 1.0)
		var yy := roundf(p.y + y)
		ci.draw_rect(Rect2(x0 - 1, yy, ancho + 2, 1), c_contorno)
		ci.draw_rect(Rect2(x0, yy, ancho, 1), Color(c_sombra.lerp(c_base, clampf(-y / h, 0.0, 1.0)), 0.92))
		if y < -h * 0.35:
			ci.draw_rect(Rect2(x0 + ancho * 0.2, yy, maxf(ancho * 0.28, 1.0), 1), c_luz)
		y += 1
	for j in int(w) + 1:
		var x := -w + j * 2.0
		Cuerpo.px(ci, p + Vector2(x, 1 + (j % 2)), borde)
	Cuerpo.disco(ci, p + Vector2(0, -h * 0.3), radio * 0.26, Color(c_brillo, 0.75 + 0.25 * a))


## Distancia de un punto al cuerpo (para mordidas a lo largo).
func distancia(p: Vector2) -> float:
	var mejor := INF
	for i in range(0, puntos.size(), 2):
		mejor = minf(mejor, p.distance_to(puntos[i]) - radios[i])
	return mejor
