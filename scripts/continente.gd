class_name Continente
extends RefCounted
## El mapa de las naciones: costa, regiones con su terreno, vecinos, ciudades y caminos.

const CELDA := 6
const COLS := 168
const FILAS := 108
const ANCHO := COLS * CELDA
const ALTO := FILAS * CELDA
const MAR := 255

var region := PackedByteArray()      ## De quién es cada celda (MAR si es agua)
var lugares: Array[Vector2] = []     ## La ciudad de cada región
var vecinos: Array = []
var terreno: PackedStringArray = []
var costa: Array = []
var nombres: PackedStringArray = []
var caminos := {}                    ## "a-b" -> PackedVector2Array
var indice: ImageTexture              ## Región de cada celda, un poco extendida hacia el mar
var suave: ImageTexture               ## Tierra, bosque, montaña y desierto difuminados
var _rng := RandomNumberGenerator.new()


func _init(semilla: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 23 + 11
	for intento in 30:
		if _formar(rng):
			break
	_nombrar(rng)
	_caminos(rng)
	_rng.seed = semilla + 7


## Las texturas para dibujarlo. Aparte, porque el simulador no las necesita.
func pintar() -> void:
	var d := region.duplicate()
	for pasada in 3:
		var antes := d.duplicate()
		for k in range(COLS, d.size() - COLS):
			if antes[k] == MAR:
				for v in [k - 1, k + 1, k - COLS, k + COLS]:
					if antes[v] != MAR:
						d[k] = antes[v]
						break
	indice = ImageTexture.create_from_image(Image.create_from_data(COLS, FILAS, false, Image.FORMAT_R8, d))
	var b := PackedByteArray()
	b.resize(COLS * FILAS * 4)
	for k in region.size():
		b[k * 4] = 255 if region[k] != MAR else 0
		var t := terreno[d[k]] if d[k] != MAR else ""
		b[k * 4 + 1] = 255 if t == "bosque" else 0
		b[k * 4 + 2] = 255 if t == "montana" else 0
		b[k * 4 + 3] = 255 if t == "desierto" else 0
	var i := Image.create_from_data(COLS, FILAS, false, Image.FORMAT_RGBA8, b)
	i.resize(int(COLS / 2.0), int(FILAS / 2.0), Image.INTERPOLATE_BILINEAR)
	i.resize(COLS, FILAS, Image.INTERPOLATE_CUBIC)
	suave = ImageTexture.create_from_image(i)


## Árboles, montañas, dunas y caminos en una sola imagen. `esc` 1 es de cerca y 3 es el mapa completo.
func adornos(esc: int) -> ImageTexture:
	var im := Image.create(int(ANCHO / float(esc)), int(ALTO / float(esc)), false, Image.FORMAT_RGBA8)
	var libre := PackedByteArray()          # Celdas donde no va nada: caminos y ciudades
	libre.resize(COLS * FILAS)
	for l in caminos.values():
		for k in l.size() - 1:
			var a: Vector2 = l[k]
			var u: Vector2 = l[k + 1] - a
			for q in int(u.length()) + 1:
				var p := a + u.normalized() * q
				libre[int(p.y / CELDA) * COLS + int(p.x / CELDA)] = 1
				if esc == 1:
					for y in 3:
						im.set_pixelv(Vector2i(p) + Vector2i(q % 2, y - 1), Color("8a7458") if y == 2 else Color("b89c74"))
				elif int(q / 3.0) % 2 == 0:
					im.set_pixelv(Vector2i(p / esc), Color("c9b088"))
	var s := {}
	for n in ["arbol_0", "arbol_1", "arbol_2", "arbol_3", "monte_0", "monte_1", "monte_2", "duna", "cactus", "loma"] if esc == 1 else ["lejos_monte", "lejos_arbol", "lejos_duna", "lejos_pasto"]:
		var t: Image = (load("res://arte/naciones/%s.png" % n) as Texture2D).get_image()
		t.convert(Image.FORMAT_RGBA8)
		s[n] = t
	var paso := Vector2(13, 9) if esc == 1 else Vector2(24, 18)
	var y0 := 12.0
	while y0 < ALTO - 8:
		var x0 := 8.0 + (6.0 if int(y0 / paso.y) % 2 else 0.0)
		while x0 < ANCHO - 8:
			var p := Vector2(x0 + _rng.randf_range(-5, 5), y0 + _rng.randf_range(-3, 3))
			x0 += paso.x
			var r := region_en(p)
			if r == MAR or region_en(p + Vector2(0, 8)) == MAR or region_en(p + Vector2(9, 0)) == MAR or region_en(p - Vector2(9, 4)) == MAR:
				continue
			var d := (p - lugares[r] - Vector2(0, 4)) * Vector2(0.72, 1.0)
			if d.length() < (36.0 if esc == 1 else 20.0):
				continue
			var cerca := false
			for q in [Vector2.ZERO, Vector2(6, 0), Vector2(-6, 0), Vector2(0, -6), Vector2(0, 5)]:
				var k := int((p.y + q.y) / CELDA) * COLS + int((p.x + q.x) / CELDA)
				cerca = cerca or libre[k] == 1
			if cerca:
				continue
			var n := ""
			var z := _rng.randf()
			if esc == 1:
				match terreno[r]:
					"bosque": n = "arbol_%d" % [_rng.randi() % 4] if z < 0.86 else ""
					"montana": n = ("monte_%d" % [_rng.randi() % 3] if z < 0.46 else ("arbol_3" if z < 0.62 else ""))
					"desierto": n = ("duna" if z < 0.26 else ("cactus" if z < 0.40 else ""))
					_: n = ("arbol_%d" % [(_rng.randi() % 2) * 2] if z < 0.13 else ("loma" if z < 0.24 else ""))
			else:
				n = {"bosque": "lejos_arbol", "montana": "lejos_monte", "desierto": "lejos_duna", "llanura": "lejos_pasto"}[terreno[r]] if z < (0.85 if terreno[r] != "llanura" else 0.45) else ""
			if n != "":
				var t: Image = s[n]
				im.blend_rect(t, Rect2i(Vector2i.ZERO, t.get_size()), Vector2i(p / esc) - Vector2i(int(t.get_width() / 2.0), t.get_height()))
		y0 += paso.y
	return ImageTexture.create_from_image(im)


func _formar(rng: RandomNumberGenerator) -> bool:
	var r := FastNoiseLite.new()
	r.seed = rng.randi() & 0x7fffffff
	r.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	r.frequency = 0.022
	r.fractal_octaves = 4
	region.resize(COLS * FILAS)
	var tierra := PackedByteArray()
	tierra.resize(COLS * FILAS)
	for j in FILAS:
		for i in COLS:
			var x := (i - COLS * 0.5) / (COLS * 0.5)
			var y := (j - FILAS * 0.5) / (FILAS * 0.5)
			var d := pow(pow(absf(x), 2.6) + pow(absf(y), 2.6), 1.0 / 2.6)
			tierra[j * COLS + i] = int(r.get_noise_2d(i, j) * 0.75 + 0.52 - d * 0.78 > -0.02 and i > 2 and j > 2 and i < COLS - 3 and j < FILAS - 3)
	_solo_mayor(tierra)
	# Semillas bien repartidas
	lugares.clear()
	var lejos := 17.0
	while lugares.size() < DatosNaciones.N_REGIONES and lejos > 9.0:
		for k in 260:
			if lugares.size() >= DatosNaciones.N_REGIONES:
				break
			var p := Vector2(rng.randf_range(6, COLS - 6), rng.randf_range(6, FILAS - 6))
			var bien := _tierra_firme(tierra, p, 3)
			for q in lugares:
				bien = bien and q.distance_to(p) > lejos
			if bien:
				lugares.append(p)
		lejos -= 1.0
	if lugares.size() < DatosNaciones.N_REGIONES:
		return false
	# Cada celda es de la semilla más cercana que se alcanza por tierra
	region.fill(MAR)
	var cola := PackedInt32Array()
	var costo := PackedFloat32Array()
	costo.resize(COLS * FILAS)
	for n in lugares.size():
		var k := int(lugares[n].y) * COLS + int(lugares[n].x)
		region[k] = n
		cola.append(k)
	var i := 0
	while i < cola.size():
		var k := cola[i]
		i += 1
		for v in [k - 1, k + 1, k - COLS, k + COLS]:
			if v >= 0 and v < tierra.size() and tierra[v] == 1 and region[v] == MAR:
				region[v] = region[k]
				cola.append(v)
	# Un par de pasadas para que las fronteras sigan la distancia real
	for pasada in 2:
		for k in cola:
			var p := Vector2(k % COLS, int(k / float(COLS)))
			var mejor: int = region[k]
			var d := p.distance_to(lugares[mejor])
			for v in [k - 1, k + 1, k - COLS, k + COLS]:
				if v >= 0 and v < region.size() and region[v] != MAR:
					var t := p.distance_to(lugares[region[v]])
					if t < d:
						d = t
						mejor = region[v]
			region[k] = mejor
	# Vecinos y costa
	vecinos.clear()
	costa.clear()
	terreno.clear()
	var cuenta := {}
	for n in lugares.size():
		vecinos.append([])
		costa.append(false)
	for k in region.size():
		var a := region[k]
		if a == MAR:
			continue
		for v in [k + 1, k + COLS]:
			if v < region.size():
				var b := region[v]
				if b == MAR:
					if Vector2(k % COLS, int(k / float(COLS))).distance_to(lugares[a]) < 9.0:
						costa[a] = true
				elif b != a:
					var c := mini(a, b) * 100 + maxi(a, b)
					cuenta[c] = cuenta.get(c, 0) + 1
	for c in cuenta:
		if cuenta[c] >= 3:
			vecinos[int(c / 100.0)].append(c % 100)
			vecinos[c % 100].append(int(c / 100.0))
	# ¿Todas conectadas?
	var vistas := {0: true}
	var f := [0]
	while not f.is_empty():
		for v in vecinos[f.pop_back()]:
			if not vistas.has(v):
				vistas[v] = true
				f.append(v)
	if vistas.size() < lugares.size():
		return false
	# Terreno por humedad y altura, con un mínimo de cada tipo
	var h := FastNoiseLite.new()
	h.seed = (rng.randi() & 0x7fffffff)
	h.frequency = 0.02
	var orden := range(lugares.size())
	orden.sort_custom(func(a, b): return h.get_noise_2d(lugares[a].x, lugares[a].y) < h.get_noise_2d(lugares[b].x, lugares[b].y))
	terreno.resize(lugares.size())
	for n in orden.size():
		var t := float(n) / orden.size()
		terreno[orden[n]] = "desierto" if t < 0.19 else ("llanura" if t < 0.50 else ("bosque" if t < 0.76 else "montana"))
	for n in lugares.size():
		lugares[n] = (lugares[n] + Vector2(0.5, 0.5)) * CELDA
	return true


## Deja solo la masa de tierra más grande, para que todo quede unido.
func _solo_mayor(t: PackedByteArray) -> void:
	var grupo := PackedInt32Array()
	grupo.resize(t.size())
	var mejor := 0
	var tam := 0
	var g := 0
	for k0 in t.size():
		if t[k0] == 0 or grupo[k0] != 0:
			continue
		g += 1
		var cola := PackedInt32Array([k0])
		grupo[k0] = g
		var i := 0
		while i < cola.size():
			for v in [cola[i] - 1, cola[i] + 1, cola[i] - COLS, cola[i] + COLS]:
				if t[v] == 1 and grupo[v] == 0:
					grupo[v] = g
					cola.append(v)
			i += 1
		if cola.size() > tam:
			tam = cola.size()
			mejor = g
	for k in t.size():
		if grupo[k] != mejor:
			t[k] = 0


func _tierra_firme(t: PackedByteArray, p: Vector2, r: int) -> bool:
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			if t[(int(p.y) + y) * COLS + int(p.x) + x] == 0:
				return false
	return true


func _nombrar(rng: RandomNumberGenerator) -> void:
	var usados := {}
	while nombres.size() < lugares.size():
		var s := DatosNaciones.SILABAS
		var n: String = s[0][rng.randi() % s[0].size()] + (s[1][rng.randi() % s[1].size()] if rng.randf() < 0.45 else "") + s[2][rng.randi() % s[2].size()]
		if not usados.has(n) and n.length() < 11:
			usados[n] = true
			nombres.append(n)


func _caminos(rng: RandomNumberGenerator) -> void:
	for a in lugares.size():
		for b in vecinos[a]:
			if b > a:
				var l := PackedVector2Array()
				var u := lugares[b] - lugares[a]
				var lado := u.normalized().orthogonal() * rng.randf_range(-8, 8)
				var n := maxi(int(u.length() / 6.0), 4)
				for k in n + 1:
					var t := float(k) / n
					l.append((lugares[a] + u * t + lado * sin(t * PI) + Vector2(rng.randf_range(-1.1, 1.1), rng.randf_range(-1.1, 1.1)) * sin(t * PI)).round())
				caminos["%d-%d" % [a, b]] = l


## El camino de a hacia b, en ese orden.
func camino(a: int, b: int) -> PackedVector2Array:
	var l: PackedVector2Array = caminos.get("%d-%d" % [mini(a, b), maxi(a, b)], PackedVector2Array([lugares[a], lugares[b]]))
	if a > b:
		l = l.duplicate()
		l.reverse()
	return l


func region_en(p: Vector2) -> int:
	var i := int(p.x / CELDA)
	var j := int(p.y / CELDA)
	if i < 0 or j < 0 or i >= COLS or j >= FILAS:
		return MAR
	return region[j * COLS + i]
