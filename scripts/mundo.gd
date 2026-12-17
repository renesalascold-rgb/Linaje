class_name Mundo
extends RefCounted
## El mar: roca y agua generadas con la semilla de la especie, zonas, fuentes y plantas.
## `roca_en(p)` vale 0 en agua abierta y 1 dentro de la roca; la orilla está en 0.5.

const ANCHO := 3200
const ALTO_ZONA := 1120
const CELDA := 16
const COLS := ANCHO / CELDA
const N_ZONAS := 4
const ALTO := ALTO_ZONA * N_ZONAS
const FILAS := ALTO / CELDA
const ABIERTO := 0.40                 ## Celda por la que cabe hasta el más grande
const TROZO := 160                    ## Tamaño de los trozos para buscar plantas cerca

var semilla := 0
var intentos := 0
var d := PackedFloat32Array()
var inicio := Vector2(1600, 250)
var fuentes: Array[Vector2] = []
var plantas := {}                     ## Vector2i(trozo) -> Array de plantas
var total_plantas := 0
var textura: ImageTexture
var alcanzable := PackedByteArray()


func _init(s: int) -> void:
	semilla = s
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	for intento in 12:
		intentos += 1
		_generar(rng.randi(), rng)
		if _poner_fuentes(rng):
			break
	_plantar(rng)
	var img := Image.create(COLS, FILAS, false, Image.FORMAT_R8)
	var datos := PackedByteArray()
	datos.resize(d.size())
	for i in d.size():
		datos[i] = int(d[i] * 255.0)
	img.set_data(COLS, FILAS, false, Image.FORMAT_R8, datos)
	textura = ImageTexture.create_from_image(img)


static func zona_de(y: float) -> int:
	return clampi(int(y / ALTO_ZONA), 0, N_ZONAS - 1)


func _generar(s: int, rng: RandomNumberGenerator) -> void:
	var ruido := FastNoiseLite.new()
	ruido.seed = s & 0x7fffffff
	ruido.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ruido.frequency = 0.0034
	ruido.fractal_octaves = 3
	ruido.fractal_gain = 0.45
	var pasos := []                    # Aberturas entre zonas
	for z in N_ZONAS:
		pasos.append([rng.randf_range(300, 1000), rng.randf_range(1250, 1950), rng.randf_range(2200, 2900)])
	d.resize(COLS * FILAS)
	for j in FILAS:
		var y := (j + 0.5) * CELDA
		var z := zona_de(y)
		var esc: Vector2 = Datos.ZONAS[z]["escala"]
		var sesgo: float = Datos.ZONAS[z]["sesgo"]
		# Cerca de la superficie no hay roca.
		var arriba := clampf(1.0 - (y - 60.0) / 120.0, 0.0, 1.0)
		var borde_z := roundi(y / ALTO_ZONA)
		var dist_borde := absf(y - borde_z * ALTO_ZONA)
		var banda := 0.0
		var hueco := 0.0
		if borde_z > 0 and borde_z < N_ZONAS:
			banda = maxf(0.0, 1.0 - dist_borde / 95.0)
			hueco = maxf(0.0, 1.0 - dist_borde / 210.0)
		for i in COLS:
			var x := (i + 0.5) * CELDA
			var v := 0.5 + sesgo + ruido.get_noise_2d(x * esc.x, y * esc.y + z * 5000.0) * 0.95
			v += banda * 0.55
			if hueco > 0.0:
				for px in pasos[borde_z]:
					v -= 1.3 * hueco * exp(-pow((x - px) / 66.0, 2.0))
			v -= arriba * 0.7
			var orilla := minf(minf(x, ANCHO - x), ALTO - y)
			v += maxf(0.0, 1.0 - orilla / 90.0) * 1.1
			d[j * COLS + i] = clampf(v, 0.0, 1.0)
	_tallar(inicio, 150.0)
	# Un túnel por frontera, para que siempre se pueda bajar.
	for z in range(1, N_ZONAS):
		var p := Vector2(pasos[z][rng.randi() % 3], z * ALTO_ZONA)
		for sentido in [-1.0, 1.0]:
			var q := p
			var a := 0.0
			for k in 16:
				a = clampf(a + rng.randf_range(-0.5, 0.5), -0.9, 0.9)
				q += Vector2(sin(a), cos(a) * sentido) * 34.0
				q.x = clampf(q.x, 200.0, ANCHO - 200.0)
				_tallar(q, 64.0)


func _tallar(c: Vector2, r: float) -> void:
	for j in range(maxi(0, int((c.y - r) / CELDA)), mini(FILAS, int((c.y + r) / CELDA) + 1)):
		for i in range(maxi(0, int((c.x - r) / CELDA)), mini(COLS, int((c.x + r) / CELDA) + 1)):
			var t := Vector2((i + 0.5) * CELDA, (j + 0.5) * CELDA).distance_to(c) / r
			if t < 1.0:
				var k := j * COLS + i
				d[k] = minf(d[k], lerpf(0.05, 0.62, t * t))


## Marca todo lo que se puede alcanzar nadando desde el inicio y elige una fuente por zona.
func _poner_fuentes(rng: RandomNumberGenerator) -> bool:
	_inundar()
	fuentes.clear()
	for z in N_ZONAS:
		var candidatas := []
		var lejos := inicio if z == 0 else fuentes[z - 1]
		for j in range(int((z + 0.35) * ALTO_ZONA / CELDA), int((z + 0.85) * ALTO_ZONA / CELDA)):
			for i in range(12, COLS - 12):
				var k := j * COLS + i
				if alcanzable[k] == 1 and d[k] < 0.36 and d[k + 2 * COLS] > 0.46:
					var p := Vector2((i + 0.5) * CELDA, (j + 0.5) * CELDA)
					if absf(p.x - lejos.x) > 650.0:
						candidatas.append(p)
		if candidatas.is_empty():
			return false
		fuentes.append(candidatas[rng.randi() % candidatas.size()])
	for f in fuentes:
		_tallar(f + Vector2(0, -20), 70.0)
	_inundar()
	return true


func _inundar() -> void:
	alcanzable.resize(COLS * FILAS)
	alcanzable.fill(0)
	var cola := PackedInt32Array([int(inicio.y / CELDA) * COLS + int(inicio.x / CELDA)])
	alcanzable[cola[0]] = 1
	var n := 0
	while n < cola.size():
		var k := cola[n]
		n += 1
		for v in [k - 1, k + 1, k - COLS, k + COLS]:
			if v >= 0 and v < d.size() and alcanzable[v] == 0 and d[v] < ABIERTO:
				alcanzable[v] = 1
				cola.append(v)


func roca_en(p: Vector2) -> float:
	var x := clampf(p.x / CELDA - 0.5, 0.0, COLS - 1.001)
	var y := clampf(p.y / CELDA - 0.5, 0.0, FILAS - 1.001)
	var i := int(x)
	var j := int(y)
	var fx := x - i
	var k := j * COLS + i
	return lerpf(lerpf(d[k], d[k + 1], fx), lerpf(d[k + COLS], d[k + COLS + 1], fx), y - j)


## Hacia dónde hay más agua.
func salida(p: Vector2) -> Vector2:
	return Vector2(
		roca_en(p - Vector2(9, 0)) - roca_en(p + Vector2(9, 0)),
		roca_en(p - Vector2(0, 9)) - roca_en(p + Vector2(0, 9))).normalized()


## Saca de la roca a un cuerpo de ese radio.
func corregir(p: Vector2, r: float) -> Vector2:
	for a in 8:
		var u := Vector2.from_angle(a * TAU / 8.0)
		var v := roca_en(p + u * r) - 0.5
		if v > 0.0:
			p -= u * minf(v * 30.0, 3.0)
	if roca_en(p) > 0.5:
		p += salida(p) * 3.0
	return p.clamp(Vector2(r, 10 + r * 0.5), Vector2(ANCHO - r, ALTO - r))


# --- Plantas: se enraízan en el piso; algunas dan brotes que se comen ---
func _plantar(rng: RandomNumberGenerator) -> void:
	plantas.clear()
	total_plantas = 0
	for i in range(2, COLS - 2):
		for j in range(2, FILAS - 2):
			if not (d[j * COLS + i] < 0.5 and d[(j + 1) * COLS + i] >= 0.5):
				continue
			var z := zona_de(j * CELDA)
			if rng.randf() > [0.50, 0.72, 0.66, 0.46][z]:
				continue
			var p := Vector2((i + rng.randf()) * CELDA, j * CELDA)
			while p.y < ALTO - 20 and roca_en(p) < 0.5:
				p.y += 1.0
			p.y += 2.0
			var libre := 0.0             # Cuánta agua hay arriba
			while libre < 90.0 and roca_en(p - Vector2(0, libre + 10.0)) < 0.5:
				libre += 8.0
			if libre < 12.0:
				continue
			var tipo := "alga"
			var azar := rng.randf()
			match z:
				0: tipo = "alga" if azar < 0.62 else ("anemona" if azar < 0.82 else "coral")
				1: tipo = "alga" if azar < 0.85 else "hongo"
				2: tipo = "coral" if azar < 0.55 else ("anemona" if azar < 0.78 else "alga")
				3: tipo = "chimenea" if azar < 0.35 else ("hongo" if azar < 0.7 else "alga")
			var alto := clampf(rng.randf_range(14.0, [44.0, 88.0, 34.0, 40.0][z]), 10.0, libre)
			var brotes := []
			if tipo == "alga":
				for b in rng.randi_range(1, 1 + int(alto / 16.0)):
					brotes.append({"t": rng.randf_range(0.4, 1.0), "listo": 0.0})
			elif tipo == "hongo" or tipo == "anemona":
				brotes.append({"t": 1.0, "listo": 0.0})
			_agregar({"p": p, "tipo": tipo, "alto": alto, "zona": z, "fase": rng.randf() * TAU, "var": rng.randi() % 4, "brotes": brotes})


func _agregar(pl: Dictionary) -> void:
	var t := Vector2i(pl["p"] / TROZO)
	if not plantas.has(t):
		plantas[t] = []
	plantas[t].append(pl)
	total_plantas += 1


func plantas_en(r: Rect2) -> Array:
	var l := []
	var a := Vector2i(r.position / TROZO)
	var b := Vector2i(r.end / TROZO)
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			if plantas.has(Vector2i(x, y)):
				l.append_array(plantas[Vector2i(x, y)])
	return l


## Punto de una planta a la altura t (0 raíz, 1 punta), con su vaivén.
static func punto_planta(pl: Dictionary, t: float, tiempo: float) -> Vector2:
	var v := 0.0
	if pl["tipo"] == "alga":
		v = sin(tiempo * 0.9 + pl["fase"] + t * 2.4) * 7.0 * t * t * pl["alto"] / 50.0 + sin(pl["fase"] * 3.0 + t * 5.0) * 2.0 * t
	elif pl["tipo"] == "hongo":
		return pl["p"] - Vector2(0, pl["alto"] * 0.45)
	elif pl["tipo"] == "anemona":
		return pl["p"] - Vector2(0, 9)
	return pl["p"] + Vector2(v, -pl["alto"] * t)


## Agua libre y alcanzable en un anillo alrededor de c. Devuelve Vector2.INF si no encontró.
func lugar_libre(c: Vector2, r_min: float, r_max: float, intentos := 12) -> Vector2:
	for n in intentos:
		var p := c + Vector2.from_angle(randf() * TAU) * randf_range(r_min, r_max)
		if p.x < 40 or p.y < 24 or p.x > ANCHO - 40 or p.y > ALTO - 40:
			continue
		if alcanzable[int(p.y / CELDA) * COLS + int(p.x / CELDA)] == 1:
			return p
	return Vector2.INF


# --- Rumbo: campo de distancias hasta un destino, para que la flecha siga las cuevas ---
var _dist := PackedInt32Array()
var destino := Vector2.INF


func trazar(a: Vector2) -> void:
	destino = a
	_dist.resize(COLS * FILAS)
	_dist.fill(-1)
	var cola := PackedInt32Array([int(a.y / CELDA) * COLS + int(a.x / CELDA)])
	_dist[cola[0]] = 0
	var n := 0
	while n < cola.size():
		var k := cola[n]
		n += 1
		var t := _dist[k] + 1
		if k >= 1 and _dist[k - 1] < 0 and alcanzable[k - 1] == 1:
			_dist[k - 1] = t
			cola.append(k - 1)
		if k + 1 < d.size() and _dist[k + 1] < 0 and alcanzable[k + 1] == 1:
			_dist[k + 1] = t
			cola.append(k + 1)
		if k >= COLS and _dist[k - COLS] < 0 and alcanzable[k - COLS] == 1:
			_dist[k - COLS] = t
			cola.append(k - COLS)
		if k + COLS < d.size() and _dist[k + COLS] < 0 and alcanzable[k + COLS] == 1:
			_dist[k + COLS] = t
			cola.append(k + COLS)


func rumbo(p: Vector2, pasos := 9) -> Vector2:
	if destino == Vector2.INF or p.distance_to(destino) < 60.0:
		return (destino - p).normalized() if destino != Vector2.INF else Vector2.ZERO
	var i := clampi(int(p.x / CELDA), 2, COLS - 3)
	var j := clampi(int(p.y / CELDA), 2, FILAS - 3)
	var k := j * COLS + i
	if _dist[k] < 0:                    # Pegado a la roca: busca la celda vecina con agua
		for v in [k - 1, k + 1, k - COLS, k + COLS, k - COLS - 1, k - COLS + 1, k + COLS - 1, k + COLS + 1, k - 2, k + 2, k - 2 * COLS, k + 2 * COLS]:
			if v >= 0 and v < _dist.size() and _dist[v] >= 0:
				k = v
				break
		if _dist[k] < 0:
			return salida(p)
	for n in pasos:
		var mejor := k
		for v in [k - 1, k + 1, k - COLS, k + COLS]:
			if v >= 0 and v < _dist.size() and _dist[v] >= 0 and _dist[v] < _dist[mejor]:
				mejor = v
		if mejor == k:
			break
		k = mejor
	return (Vector2((k % COLS + 0.5) * CELDA, (int(k / float(COLS)) + 0.5) * CELDA) - p).normalized()
