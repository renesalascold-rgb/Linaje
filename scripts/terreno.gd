class_name Terreno
extends RefCounted
## La tierra: perfil del suelo, charcas, repisas para saltar, árboles madre y plantas.
## Todo crece hacia la derecha: el mar queda a la izquierda.

const ANCHO_ZONA := 3200
const N_ZONAS := 4
const ANCHO := ANCHO_ZONA * N_ZONAS
const ALTO := 760
const COL := 8
const N := ANCHO / COL + 1
const BASE := 560.0
const PARED := 9.0                    ## Subida (en 6 px) que ya no se camina: hay que saltarla
const SALTO_MAX := 36.0               ## La pared más alta que puede haber
const TROZO := 200

var semilla := 0
var h := PackedFloat32Array()         ## Altura del suelo por columna (y hacia abajo)
var charcas: Array = []               ## {x0, x1, nivel}
var repisas: Array = []               ## {x, y, w, zona, var, pie}
var arboles: Array[Vector2] = []
var inicio := Vector2(96, 0)
var plantas := {}                     ## trozo -> Array
var _repisas_en := {}                 ## trozo -> Array
var textura: ImageTexture


static func zona_de(x: float) -> int:
	return clampi(int(x / ANCHO_ZONA), 0, N_ZONAS - 1)


func _init(s: int) -> void:
	semilla = s
	var rng := RandomNumberGenerator.new()
	rng.seed = s * 31 + 7
	_perfil(rng)
	_poner_repisas(rng)
	_plantar(rng)
	_pintar()


func _valor(z: int, clave: String) -> float:
	return Datos.ZONAS_TIERRA[z][clave]


## Mezcla un número de la zona con el de la vecina cerca de la frontera.
func _mezcla(x: float, clave: String) -> float:
	var f := x / ANCHO_ZONA - 0.5
	var z := clampi(int(floorf(f)), 0, N_ZONAS - 2)
	return lerpf(_valor(z, clave), _valor(z + 1, clave), smoothstep(0.40, 0.60, clampf(f - z, 0.0, 1.0)))


func _perfil(rng: RandomNumberGenerator) -> void:
	var r := FastNoiseLite.new()
	r.seed = rng.randi() & 0x7fffffff
	r.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	r.frequency = 0.0032
	r.fractal_octaves = 3
	r.fractal_gain = 0.4
	h.resize(N)
	var avance_ruido := 0.0
	for i in N:
		var x := i * COL as float
		avance_ruido += COL * _mezcla(x, "escala")
		var y := BASE - _mezcla(x, "altura") - r.get_noise_1d(avance_ruido) * _mezcla(x, "amplitud") * 1.5
		var e := _mezcla(x, "escalon")
		if e > 12.0:                     # Terrazas de las cumbres
			var k := y / 34.0
			y = lerpf(y, (floorf(k) + smoothstep(0.42, 0.58, k - floorf(k))) * 34.0, e / 34.0)
		h[i] = y
	# El mar: baja hacia la izquierda
	for i in 40:
		h[i] = maxf(h[i], lerpf(BASE + 90.0, h[40], smoothstep(0.0, 1.0, i / 40.0)))
	# Árboles madre, en terreno parejo
	for z in N_ZONAS:
		var i := int((z + rng.randf_range(0.5, 0.78)) * ANCHO_ZONA / COL)
		_aplanar(i, 9)
		arboles.append(Vector2(i * COL, 0))
	# Charcas
	var tazas := []
	var x := 620.0
	while x < ANCHO - 300:
		var z := zona_de(x)
		var lejos := true
		for a in arboles:
			lejos = lejos and absf(a.x - x) > 190.0
		if lejos:
			var i := int(x / COL)
			var m := rng.randi_range(6, 10)
			_aplanar(i, m + 4)
			for k in range(-m, m + 1):
				h[i + k] += 24.0 * (1.0 - pow(float(k) / m, 2.0))
			tazas.append([i, m])
		x += _valor(z, "charcas") * rng.randf_range(0.8, 1.2)
	_domar()
	for t in tazas:
		var i: int = t[0]
		var m: int = t[1]
		var nivel := maxf(h[i - m - 1], h[i + m + 1]) + 3.0
		var a := i
		var b := i
		while a > i - m - 3 and h[a] > nivel:
			a -= 1
		while b < i + m + 3 and h[b] > nivel:
			b += 1
		if b - a > 5 and h[i] - nivel > 8.0:
			charcas.append({"x0": a * COL + 4.0, "x1": b * COL - 4.0, "nivel": nivel})
	var k := 0
	var n0 := BASE + 16.0
	while h[k] > n0 and k < 60:
		k += 1
	charcas.push_front({"x0": -50.0, "x1": k * COL as float, "nivel": n0})
	inicio = Vector2(maxf(40.0, k * COL - 60.0), 0)
	inicio.y = suelo(inicio.x)
	for z in N_ZONAS:
		arboles[z].y = suelo(arboles[z].x)


func _aplanar(i: int, m: int) -> void:
	var y := h[i]
	for k in range(-m * 2, m * 2 + 1):
		var j := clampi(i + k, 0, N - 1)
		h[j] = lerpf(y, h[j], smoothstep(1.0, 2.0, absf(k) / m))


## Ninguna pared pasa de lo que se puede saltar, y después de cada una hay donde pararse.
func _domar() -> void:
	var sube := 0.0
	var sentido := 0.0
	var descanso := 0
	for i in range(1, N):
		var dh := h[i] - h[i - 1]
		if absf(dh) > 7.0:
			if signf(dh) == sentido and absf(sube) + absf(dh) > SALTO_MAX or descanso < 5 and signf(dh) != sentido and sentido != 0.0:
				dh = signf(dh) * 5.0
				descanso += 1
			else:
				if signf(dh) != sentido:
					sube = 0.0
				sentido = signf(dh)
				dh = clampf(dh, -SALTO_MAX, SALTO_MAX)
				sube += dh
				descanso = 0
		else:
			descanso += 1
		if descanso >= 5:
			sube = 0.0
			sentido = 0.0
		h[i] = clampf(h[i - 1] + dh, 190.0, ALTO - 60.0)


func suelo(x: float) -> float:
	var f := clampf(x / COL, 0.0, N - 1.001)
	var i := int(f)
	return lerpf(h[i], h[i + 1], f - i)


func pendiente(x: float) -> float:
	return (suelo(x + 7.0) - suelo(x - 7.0)) / 14.0


## La charca que hay en ese punto (o {}), contando solo si el punto está bajo el agua.
func agua_en(p: Vector2) -> Dictionary:
	for c in charcas:
		if p.x > c["x0"] and p.x < c["x1"] and p.y > c["nivel"]:
			return c
	return {}


func charca_cercana(x: float) -> Dictionary:
	var mejor := {}
	var d := INF
	for c in charcas:
		var t := 0.0 if x > c["x0"] and x < c["x1"] else minf(absf(x - c["x0"]), absf(x - c["x1"]))
		if t < d:
			d = t
			mejor = c
	return mejor


# --- Repisas: se atraviesan saltando desde abajo y se pisan desde arriba ---
func _poner_repisas(rng: RandomNumberGenerator) -> void:
	var x := 520.0
	while x < ANCHO - 260:
		var z := zona_de(x)
		var q := Vector2(x, suelo(x) - rng.randf_range(36.0, 44.0))
		var lado := 1.0 if rng.randf() < 0.5 else -1.0
		var n := rng.randi_range(1, 2) if z == 0 else rng.randi_range(2, 5)
		for k in n:
			var w := rng.randf_range(30.0, 52.0) if z != 1 else rng.randf_range(38.0, 64.0)
			var libre := q.y > 70.0
			for s in [-0.5, 0.0, 0.5]:
				libre = libre and suelo(q.x + w * s) - q.y > 26.0
			for a in arboles:
				libre = libre and absf(a.x - q.x) > 80.0
			if not libre:
				break
			var r := {"x": q.x, "y": roundf(q.y), "w": w, "zona": z, "var": rng.randi() % 4, "pie": suelo(q.x), "alta": k == n - 1 and n > 1, "listo": 0.0}
			repisas.append(r)
			for t in range(int((q.x - w) / TROZO), int((q.x + w) / TROZO) + 1):
				if not _repisas_en.has(t):
					_repisas_en[t] = []
				_repisas_en[t].append(r)
			q += Vector2(lado * rng.randf_range(44.0, 60.0), -rng.randf_range(30.0, 40.0))
			if rng.randf() < 0.3:
				lado = -lado
		x += _valor(z, "repisas") * rng.randf_range(0.7, 1.3)


func repisas_en(x: float) -> Array:
	return _repisas_en.get(int(x / TROZO), [])


## La superficie más alta que hay bajo el pie (repisa o suelo).
func piso(x: float, desde_y: float) -> float:
	var y := suelo(x)
	for r in repisas_en(x):
		if absf(x - r["x"]) <= r["w"] * 0.5 and r["y"] >= desde_y - 4.0 and r["y"] < y:
			y = r["y"]
	return y


# --- Plantas ---
func _plantar(rng: RandomNumberGenerator) -> void:
	var x := 330.0
	while x < ANCHO - 60:
		x += rng.randf_range(16.0, 46.0)
		var z := zona_de(x + rng.randf_range(-120, 120))
		var y := suelo(x)
		if absf(pendiente(x)) > 0.9 or not agua_en(Vector2(x, y - 1.0)).is_empty():
			continue
		var cerca_arbol := false
		for a in arboles:
			cerca_arbol = cerca_arbol or absf(a.x - x) < 46.0
		if cerca_arbol:
			continue
		var azar := rng.randf()
		var tipo := "pasto"
		if azar > 0.84:
			tipo = "arbusto"
		elif azar > 0.50:
			tipo = ["junco", "hongo", "cristal", "piedra"][z]
		elif azar > 0.38:
			tipo = ["palma", "hongote", "cactus", "pino"][z]
		var pl := {"p": Vector2(x, y + 1.0), "tipo": tipo, "zona": z, "alto": rng.randf_range(0.7, 1.3), "fase": rng.randf() * TAU, "var": rng.randi() % 4, "frutos": []}
		if tipo == "arbusto":
			for k in rng.randi_range(2, 3):
				pl["frutos"].append({"o": Vector2(rng.randf_range(-8, 8), rng.randf_range(-15, -6)), "listo": 0.0})
		var t := int(x / TROZO)
		if not plantas.has(t):
			plantas[t] = []
		plantas[t].append(pl)


func plantas_en(x0: float, x1: float) -> Array:
	var l := []
	for t in range(int(x0 / TROZO), int(x1 / TROZO) + 1):
		if plantas.has(t):
			l.append_array(plantas[t])
	return l


# --- Perfil para el sombreador: la altura va en dos canales de 8 bits ---
func _pintar() -> void:
	var datos := PackedByteArray()
	datos.resize(N * 2)
	for i in N:
		var v := int(clampf(h[i] / ALTO, 0.0, 1.0) * 65535.0)
		datos[i * 2] = v >> 8
		datos[i * 2 + 1] = v & 255
	textura = ImageTexture.create_from_image(Image.create_from_data(N, 1, false, Image.FORMAT_RG8, datos))
