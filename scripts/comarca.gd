class_name Comarca
extends RefCounted
## El mapa de la tribu visto desde arriba: agua, bosque, roca, recursos, caminos y lo que falta por descubrir.

const CELDA := 16
const COLS := 148
const FILAS := 110
const ANCHO := COLS * CELDA
const ALTO := FILAS * CELDA

var hogar := Vector2(ANCHO, ALTO) * 0.5
var clanes: Array[Vector2] = []
var agua := PackedFloat32Array()      ## > 0.5 es agua
var bosque := PackedFloat32Array()
var roca := PackedFloat32Array()      ## > 0.5 es peñasco (no se pasa)
var nodos: Array = []                 ## {id, tipo, p, n, max, regresa, var}
var vistas := PackedByteArray()       ## 255 descubierto
var textura: ImageTexture
var tex_vista: ImageTexture
var _img_vista: Image
var _astar := AStarGrid2D.new()
var _sucia := true


func _init(semilla: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 17 + 3
	for k in DatosTribu.CLANES.size():
		var base: Vector2 = [Vector2(0.27, 0.84), Vector2(0.70, 0.86), Vector2(0.88, 0.22), Vector2(0.13, 0.17), Vector2(0.11, 0.54), Vector2(0.50, 0.13), Vector2(0.90, 0.58)][k]
		clanes.append(Vector2(base.x * ANCHO + rng.randf_range(-70, 70), base.y * ALTO + rng.randf_range(-50, 50)))
	for intento in 8:
		_terreno(rng.randi())
		if _conectado():
			break
	_recursos(rng)
	vistas.resize(COLS * FILAS)
	vistas.fill(0)
	var datos := PackedByteArray()
	datos.resize(COLS * FILAS * 3)
	for i in COLS * FILAS:
		datos[i * 3] = int(agua[i] * 255.0)
		datos[i * 3 + 1] = int(bosque[i] * 255.0)
		datos[i * 3 + 2] = int(roca[i] * 255.0)
	textura = ImageTexture.create_from_image(Image.create_from_data(COLS, FILAS, false, Image.FORMAT_RGB8, datos))
	_img_vista = Image.create_from_data(COLS, FILAS, false, Image.FORMAT_R8, vistas)
	tex_vista = ImageTexture.create_from_image(_img_vista)


func _ruido(s: int, f: float) -> FastNoiseLite:
	var r := FastNoiseLite.new()
	r.seed = s & 0x7fffffff
	r.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	r.frequency = f
	r.fractal_octaves = 3
	return r


func _terreno(s: int) -> void:
	var ra := _ruido(s, 0.034)
	var rb := _ruido(s + 11, 0.045)
	var rr := _ruido(s + 29, 0.05)
	agua.resize(COLS * FILAS)
	bosque.resize(COLS * FILAS)
	roca.resize(COLS * FILAS)
	for j in FILAS:
		for i in COLS:
			var p := Vector2((i + 0.5) * CELDA, (j + 0.5) * CELDA)
			# Claros alrededor de cada fuego
			var claro := clampf(1.0 - p.distance_to(hogar) / 260.0, 0.0, 1.0)
			for c in clanes:
				claro = maxf(claro, clampf(1.0 - p.distance_to(c) / 170.0, 0.0, 1.0))
			var orilla := minf(minf(p.x, ANCHO - p.x), minf(p.y, ALTO - p.y))
			var k := j * COLS + i
			agua[k] = clampf(0.36 + ra.get_noise_2d(i, j) * 0.62 - claro * 0.55 + maxf(0.0, 1.0 - orilla / 70.0) * 0.5, 0.0, 1.0)
			roca[k] = clampf(0.30 + rr.get_noise_2d(i, j) * 0.62 - claro * 0.55 - maxf(0.0, agua[k] - 0.38) * 2.0, 0.0, 1.0)
			bosque[k] = clampf(0.5 + rb.get_noise_2d(i, j) * 0.9 - claro * 0.35, 0.0, 1.0)
	for c in clanes:
		_abrir_paso(hogar, c, ra)
	_astar.region = Rect2i(0, 0, COLS, FILAS)
	_astar.cell_size = Vector2(CELDA, CELDA)
	_astar.offset = Vector2(CELDA, CELDA) * 0.5
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.update()
	for j in FILAS:
		for i in COLS:
			if agua[j * COLS + i] > 0.47 or roca[j * COLS + i] > 0.47:
				_astar.set_point_solid(Vector2i(i, j))


## Un paso serpenteante sin agua ni peñascos, para que siempre se pueda llegar.
func _abrir_paso(a: Vector2, b: Vector2, r: FastNoiseLite) -> void:
	var lado := (b - a).normalized().orthogonal()
	for k in 81:
		var t := k / 80.0
		var p := a.lerp(b, t) + lado * r.get_noise_2d(t * 60.0, a.x + b.y) * 260.0 * sin(t * PI)
		var c := celda(p)
		for j in range(maxi(c.y - 2, 0), mini(c.y + 3, FILAS)):
			for i in range(maxi(c.x - 2, 0), mini(c.x + 3, COLS)):
				var m := 0.36 + 0.045 * Vector2(i - c.x, j - c.y).length()
				var q := j * COLS + i
				agua[q] = minf(agua[q], m)
				roca[q] = minf(roca[q], m)


func _conectado() -> bool:
	for c in clanes:
		if _astar.get_id_path(celda(hogar), celda(c)).is_empty():
			return false
	return true


static func celda(p: Vector2) -> Vector2i:
	return Vector2i(clampi(int(p.x / CELDA), 0, COLS - 1), clampi(int(p.y / CELDA), 0, FILAS - 1))


func libre(p: Vector2) -> bool:
	return p.x > 8 and p.y > 8 and p.x < ANCHO - 8 and p.y < ALTO - 8 and not _astar.is_point_solid(celda(p))


func estorbo(p: Vector2, peso: float) -> void:
	_astar.set_point_weight_scale(celda(p), peso)


## Camino que rodea agua y peñascos. Vacío si no hay por dónde.
func camino(a: Vector2, b: Vector2) -> PackedVector2Array:
	var ca := celda(a)
	var cb := celda(b)
	if _astar.is_point_solid(cb) or _astar.is_point_solid(ca):
		var q := orilla(b) if _astar.is_point_solid(cb) else b
		ca = celda(orilla(a)) if _astar.is_point_solid(ca) else ca
		cb = celda(q)
		b = q
	var l := _astar.get_point_path(ca, cb)
	if l.is_empty():
		return l
	if l.size() > 1:
		l.remove_at(0)
	l[l.size() - 1] = b
	return l


## La celda libre más cercana.
func orilla(p: Vector2) -> Vector2:
	for r in range(0, 9):
		for k in maxi(1, r * 8):
			var q := p + Vector2.from_angle(TAU * k / maxi(1, r * 8)) * r * CELDA
			if libre(q):
				return q
	return p


func _recursos(rng: RandomNumberGenerator) -> void:
	nodos.clear()
	var puestos := {}
	var libre_de := func(p: Vector2, d: float) -> bool:
		var c := Vector2i(p / 24.0)
		for y in range(-2, 3):
			for x in range(-2, 3):
				for q in puestos.get(c + Vector2i(x, y), []):
					if q.distance_to(p) < d:
						return false
		return true
	var poner := func(tipo: String, p: Vector2) -> void:
		var n: int = {"arbol": 16, "arbusto": 12, "roca": 30}[tipo]
		nodos.append({"id": nodos.size(), "tipo": tipo, "p": p.round(), "n": n, "max": n, "regresa": 0.0, "var": rng.randi() % 4})
		var c := Vector2i(p / 24.0)
		if not puestos.has(c):
			puestos[c] = []
		puestos[c].append(p)
	# Lo indispensable cerca de casa
	for l in [["arbol", 16, 105.0, 230.0], ["arbusto", 9, 85.0, 210.0], ["roca", 6, 130.0, 250.0]]:
		var n := 0
		for k in 600:
			if n >= l[1]:
				break
			var p := hogar + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(l[2], l[3])
			if libre(p) and libre_de.call(p, 19.0):
				poner.call(l[0], p)
				n += 1
	for k in 8600:
		if nodos.size() > 760:
			break
		var p := Vector2(rng.randf_range(20, ANCHO - 20), rng.randf_range(20, ALTO - 20))
		var cerca := p.distance_to(hogar) < 100.0
		for c in clanes:
			cerca = cerca or p.distance_to(c) < 74.0
		if cerca or not libre(p) or not libre_de.call(p, 17.0):
			continue
		var i := celda(p)
		var b := bosque[i.y * COLS + i.x]
		var t := rng.randf()
		if t < (b - 0.42) * 2.2:
			poner.call("arbol", p)
		elif t > 0.955:
			poner.call("arbusto", p)
		elif t > 0.925 - maxf(0.0, roca[i.y * COLS + i.x] - 0.3) * 0.6 and t < 0.94:
			poner.call("roca", p)


## Con frío los arbustos no vuelven a dar.
func crecer(tiempo: float, frio := false) -> void:
	for n in nodos:
		if n["n"] <= 0 and tiempo >= n["regresa"] and not (frio and n["tipo"] == "arbusto"):
			n["n"] = n["max"]


func tomar(n: Dictionary, cuanto: int, tiempo: float) -> int:
	if n["n"] <= 0:
		return 0
	var t := mini(cuanto, n["n"])
	n["n"] -= t
	if n["n"] <= 0:
		n["regresa"] = tiempo + {"arbol": 150.0, "arbusto": 62.0, "roca": 280.0}[n["tipo"]]
	return t


# --- Lo descubierto ---
func descubrir(p: Vector2, r: float) -> void:
	var c := celda(p)
	var rc := int(r / CELDA)
	for j in range(maxi(c.y - rc, 0), mini(c.y + rc + 1, FILAS)):
		for i in range(maxi(c.x - rc, 0), mini(c.x + rc + 1, COLS)):
			var k := j * COLS + i
			if vistas[k] < 255:
				var d := Vector2(i - c.x, j - c.y).length() * CELDA / r
				if d < 1.0:
					var v := 255 if d < 0.8 else 140
					if v > vistas[k]:
						vistas[k] = v
						_sucia = true


func descubierto(p: Vector2) -> bool:
	var c := celda(p)
	return vistas[c.y * COLS + c.x] > 130


func refrescar() -> void:
	if _sucia:
		_sucia = false
		_img_vista.set_data(COLS, FILAS, false, Image.FORMAT_R8, vistas)
		tex_vista.update(_img_vista)
