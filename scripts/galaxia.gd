class_name Galaxia
extends RefCounted
## Las reglas del espacio, sin dibujo: estrellas, mundos, mercados, pueblos, colonias, encargos, rastros y la Penumbra.
## El vuelo y el combate están en Vuelo.

signal aviso(texto: String, estrella: int, urgente: bool)
signal fin(ganaste: bool)

const D := preload("res://scripts/datos_espacio.gd")
const NADIE := -1
const TU := -2                        ## Dueño de una estrella: tú

var estrellas: Array = []
var forma_fija := ""                  ## Solo para pruebas
var forma := "nube"                   ## Cómo se acomodan las estrellas: cambia en cada partida
var tam: Vector2 = D.MAPA             ## Tamaño del mapa
var semilla := 1
var pueblos: Array = []
var ciclo := 0.0
var aqui := 0                         ## Estrella donde estás
var casa := 0
var jardin := 0
var rastros: Array = []               ## {estrella, planeta, visto, hallado}
var encargos: Array = []              ## Aceptados: {de, tipo, estrella, bien, n, paga, rel, hecho, vence}
var nave := {}
var fundadas := 0
var vivos := 0                        ## Mundos donde sembraste vida
var terminada := false
var muertes := 0
var _brota := D.PLAGA_GRACIA
var _avisado := {}


# ==================== Formación ====================
func formar(s: int) -> void:
	var rng := RandomNumberGenerator.new()
	semilla = s
	rng.seed = s * 41 + 5
	for intento in 200:
		if _estrellas(rng):
			break
	_planetas(rng)
	_pueblos(rng)
	_rastros(rng)
	_mercados(rng)
	nave = {"vida": 60.0, "energia": 100.0, "lumen": 60.0, "carga": {"hielo": 0, "metal": 4, "esporas": 0, "gas": 0, "cristal": 0},
		"partes": {"casco": 0, "canon": 0, "escudo": 0, "motor": 0, "vela": 0, "bodega": 0, "antena": 0}, "escoltas": 0}
	aqui = casa
	_ver_cerca()


func _estrellas(rng: RandomNumberGenerator) -> bool:
	estrellas = []
	if forma_fija == "":
		forma = D.FORMAS[rng.randi() % D.FORMAS.size()]
	tam = Vector2(rng.randf_range(500, 620), rng.randf_range(320, 390))
	var n := rng.randi_range(D.N_ESTRELLAS - 4, D.N_ESTRELLAS + 4)
	var u := Vector2.from_angle(rng.randf() * TAU)        # De tu casa hacia el Jardín
	var c := tam * 0.5
	var r := tam * 0.5 - Vector2(30, 30)
	var focos := []
	for k in rng.randi_range(4, 6):
		focos.append(c + Vector2.from_angle(rng.randf() * TAU) * r * rng.randf_range(0.15, 0.8))
	var giro := rng.randf() * TAU
	var puntos: Array[Vector2] = []
	var separa := D.SEPARA * (0.88 if forma in ["anillo", "brazo", "espiral"] else 1.0)
	for k in 6000:
		if puntos.size() >= n:
			break
		var p := _punto(rng, c, r, focos, giro)
		if p.x < 22 or p.y < 22 or p.x > tam.x - 22 or p.y > tam.y - 22:
			continue
		if puntos.all(func(q): return q.distance_to(p) > separa):
			puntos.append(p)
	if puntos.size() < D.N_ESTRELLAS - 8:
		return false
	# Tu casa: la más lejana hacia un lado. El Jardín: apartado del otro lado, solo se llega con una vela mejor.
	puntos.sort_custom(func(a, b): return a.dot(-u) > b.dot(-u))
	var ultima: Vector2 = puntos[-1]
	var fuera := ultima + u * rng.randf_range(100, 110)
	if fuera.x < 18 or fuera.y < 18 or fuera.x > tam.x - 18 or fuera.y > tam.y - 18:
		fuera = ultima + (fuera - ultima).rotated(rng.randf_range(-1.2, 1.2))
		fuera = fuera.clamp(Vector2(18, 18), tam - Vector2(18, 18))
	puntos = puntos.filter(func(q): return q.distance_to(fuera) > D.PARTES["vela"]["valor"][0] + 4.0)
	if puntos.all(func(q): return q.distance_to(fuera) > D.PARTES["vela"]["valor"][1] - 4.0):
		return false
	puntos.append(fuera)
	var usados := {}
	for k in puntos.size():
		var nom := ""
		while nom == "" or usados.has(nom):
			var sl := D.SILABAS
			nom = sl[0][rng.randi() % sl[0].size()] + sl[1][rng.randi() % sl[1].size()] + sl[2][rng.randi() % sl[2].size()]
		usados[nom] = true
		estrellas.append({"pos": puntos[k], "nombre": nom, "tipo": rng.randi() % 5, "luz": 100.0, "plaga": 0.0, "piratas": 0.0, "dueno": NADIE, "visitada": false, "vista": false,
			"planetas": [], "precio": {}, "hay": {}, "cinturon": rng.randf() < 0.5, "nido": false, "oculta": false, "gente": 0.0})
	casa = 0
	jardin = puntos.size() - 1
	estrellas[casa]["tipo"] = 2
	estrellas[jardin]["tipo"] = 4
	estrellas[jardin]["oculta"] = true
	estrellas[jardin]["nombre"] = "el Jardín"
	# Todo debe alcanzarse con la vela de fábrica, menos el Jardín
	var vistas := {casa: true}
	var cola := [casa]
	while not cola.is_empty():
		var a: int = cola.pop_back()
		for b in jardin:
			if not vistas.has(b) and distancia(a, b) <= D.PARTES["vela"]["valor"][0]:
				vistas[b] = true
				cola.append(b)
	return vistas.size() == jardin


## Un punto según la forma de esta galaxia.
func _punto(rng: RandomNumberGenerator, c: Vector2, r: Vector2, focos: Array, giro: float) -> Vector2:
	var ruido := Vector2.from_angle(rng.randf() * TAU) * rng.randf() * 22.0
	match forma:
		"espiral":                                   # Dos brazos que salen del centro
			var t := sqrt(rng.randf())
			var a := t * 3.4 + (PI if rng.randf() < 0.5 else 0.0) + giro
			return c + Vector2.from_angle(a) * r * (0.10 + 0.90 * t) + ruido * 2.2
		"anillo":                                    # Un aro con pocas estrellas dentro
			var a := rng.randf() * TAU
			var k := rng.randf_range(0.58, 1.0) if rng.randf() < 0.85 else rng.randf() * 0.3
			return c + Vector2.from_angle(a) * r * k + ruido * 0.6
		"racimos":                                   # Grupos con huecos entre ellos
			var f: Vector2 = focos[rng.randi() % focos.size()]
			return f + Vector2.from_angle(rng.randf() * TAU) * rng.randf() * 82.0
		"brazo":                                     # Una franja que serpentea de lado a lado
			var t := rng.randf_range(-1.0, 1.0)
			var d := Vector2.from_angle(giro)
			var e := Vector2(d.x * r.x, d.y * r.y) * t + d.orthogonal() * (sin(t * 2.6 + giro) * r.y * 0.42 + rng.randf_range(-60, 60))
			return c + e
	var a := rng.randf() * TAU                        # Nube
	return c + Vector2.from_angle(a) * r * sqrt(rng.randf())


func _planetas(rng: RandomNumberGenerator) -> void:
	for s in estrellas.size():
		var n := rng.randi_range(2, 4)
		if s == casa:
			n = 3
		elif s == jardin:
			n = 1
		var tipos := ["rocoso", "rocoso", "desierto", "helado", "helado", "volcan", "gas", "gas", "oceano", "selva"]
		for k in n:
			var t: String = tipos[rng.randi() % tipos.size()]
			_planeta(s, t, 118.0 + k * 74.0 + rng.randf_range(-8, 8), rng)
	var c: Array = estrellas[casa]["planetas"]
	c[0] = _hacer("rocoso", c[0]["orbita"], rng)
	c[1] = _hacer("oceano", c[1]["orbita"], rng)
	c[2] = _hacer("helado", c[2]["orbita"], rng)
	c[1]["calor"] = 50.0
	c[1]["agua"] = 72.0
	c[1]["aire"] = 56.0
	c[1]["vida"] = true
	c[1]["r"] = 30.0
	c[1]["colonia"] = {"gente": 12.0, "edif": {"domo": 2, "puerto": 1}, "hay": 4.0}
	estrellas[casa]["dueno"] = TU
	var j: Array = estrellas[jardin]["planetas"]
	j[0] = _hacer("selva", 130.0, rng)
	j[0]["r"] = 34.0


func _planeta(s: int, t: String, orbita: float, rng: RandomNumberGenerator) -> void:
	estrellas[s]["planetas"].append(_hacer(t, orbita, rng))


func _hacer(t: String, orbita: float, rng: RandomNumberGenerator) -> Dictionary:
	var d: Dictionary = D.PLANETAS[t]
	return {"tipo": t, "orbita": orbita, "ang": rng.randf() * TAU, "vel": 0.011 * sqrt(118.0 / orbita) * (1.0 if rng.randf() < 0.5 else -1.0), "r": roundf(rng.randf_range(15, 23) + (7 if t == "gas" else 0)),
		"calor": clampf(d["calor"] + rng.randf_range(-9, 9), 0, 100), "agua": clampf(d["agua"] + rng.randf_range(-7, 7), 0, 100), "aire": clampf(d["aire"] + rng.randf_range(-7, 7), 0, 100),
		"semilla": rng.randi() % 1000, "colonia": {}, "vida": false, "ruina": false, "saqueada": false, "pueblo": NADIE}


func _pueblos(rng: RandomNumberGenerator) -> void:
	pueblos = []
	var tomadas := [casa]
	for k in D.PUEBLOS.size():
		var mejor := -1
		var v := -1.0
		for s in jardin:
			if s in tomadas or distancia(casa, s) < 80.0:
				continue
			var d := 1e9
			for q in tomadas:
				d = minf(d, distancia(s, q))
			if k == 0:                          # El primer pueblo queda cerca, para aprender a comerciar
				d = 400.0 - absf(distancia(casa, s) - 100.0)
			if d > v:
				v = d
				mejor = s
		tomadas.append(mejor)
		pueblos.append({"casa": mejor, "rel": rng.randf_range(0, 14), "guerra": false, "alianza": false, "conocido": false, "vivo": true, "oferta": {}, "enojo": 0.0})
		_dar(mejor, k, 8.0)
	for vuelta in 2:
		for k in pueblos.size():
			var l := _cercanas(pueblos[k]["casa"]).filter(func(s): return estrellas[s]["dueno"] == NADIE and s != jardin and distancia(casa, s) > 60.0)
			if not l.is_empty():
				_dar(l[0], k, 4.0)


func _dar(s: int, k: int, gente: float) -> void:
	estrellas[s]["dueno"] = k
	estrellas[s]["gente"] = gente
	var l: Array = estrellas[s]["planetas"].filter(func(p): return p["tipo"] != "gas")
	var p: Dictionary = l[0] if not l.is_empty() else estrellas[s]["planetas"][0]
	p["pueblo"] = k


## Índices de las estrellas, de la más cercana a la más lejana.
func _cercanas(s: int) -> Array:
	var l := range(estrellas.size())
	l.erase(s)
	l.sort_custom(func(a, b): return distancia(s, a) < distancia(s, b))
	return l


func _rastros(rng: RandomNumberGenerator) -> void:
	var nido := -1
	var v := -1.0
	for s in jardin:
		if estrellas[s]["dueno"] == NADIE:
			var d := minf(distancia(casa, s), distancia(jardin, s) * 1.3)
			if d > v:
				v = d
				nido = s
	estrellas[nido]["nido"] = true
	estrellas[nido]["plaga"] = D.PLAGA_MAX
	var libres := range(1, jardin).filter(func(s): return estrellas[s]["dueno"] == NADIE and s != nido)
	libres.sort_custom(func(a, b): return absf(distancia(casa, a) - 150.0) < absf(distancia(casa, b) - 150.0))
	var muro: int = libres[0]
	libres.erase(muro)
	libres.sort_custom(func(a, b): return absf(distancia(casa, a) - 270.0) < absf(distancia(casa, b) - 270.0))
	var muerta: int = libres[0]
	estrellas[muro]["planetas"][0] = _hacer("rocoso", estrellas[muro]["planetas"][0]["orbita"], rng)
	estrellas[muro]["planetas"][0]["ruina"] = true
	estrellas[muerta]["planetas"][0] = _hacer("muerto", estrellas[muerta]["planetas"][0]["orbita"], rng)
	estrellas[muerta]["planetas"][0]["r"] = 24.0
	estrellas[casa]["planetas"][2]["ruina"] = true
	var tj: int = pueblos[4]["casa"]
	var pl := func(s: int) -> int:
		for k in estrellas[s]["planetas"].size():
			if estrellas[s]["planetas"][k]["pueblo"] >= 0:
				return k
		return 0
	rastros = []
	for x in [[casa, 2], [muro, 0], [tj, pl.call(tj)], [muerta, 0], [nido, 0], [jardin, 0]]:
		rastros.append({"estrella": x[0], "planeta": x[1], "visto": rastros.is_empty(), "hallado": false})
	# Otras ruinas, que dan recompensas
	var n := 0
	for s in range(1, jardin):
		if n < 6 and estrellas[s]["dueno"] == NADIE and not s in [muro, muerta, nido] and rng.randf() < 0.6:
			var p: Dictionary = estrellas[s]["planetas"][rng.randi() % estrellas[s]["planetas"].size()]
			if p["tipo"] != "gas":
				p["ruina"] = true
				n += 1
	for s in range(1, jardin):
		if estrellas[s]["dueno"] == NADIE and s != nido and distancia(casa, s) > 95.0 and rng.randf() < 0.36:
			estrellas[s]["piratas"] = float(rng.randi_range(2, 4))


func _mercados(rng: RandomNumberGenerator) -> void:
	for s in estrellas.size():
		var e: Dictionary = estrellas[s]
		for g in D.BIENES:
			e["precio"][g] = rng.randf_range(0.88, 1.22)
			e["hay"][g] = 0.0
		if e["dueno"] >= 0:
			var l := D.BIENES.duplicate()
			var sale: String = l[rng.randi() % l.size()]
			for p in e["planetas"]:
				if p["pueblo"] >= 0 and D.PLANETAS[p["tipo"]]["bien"] != "":
					sale = D.PLANETAS[p["tipo"]]["bien"]
			l.erase(sale)
			var pide: String = l[rng.randi() % l.size()]
			l.erase(pide)
			var otro: String = l[rng.randi() % l.size()]
			e["vende"] = [sale, otro]
			e["pide"] = pide
			e["precio"][sale] = rng.randf_range(0.52, 0.66)
			e["precio"][otro] = rng.randf_range(0.80, 0.95)
			e["precio"][pide] = rng.randf_range(1.55, 1.85)
			e["hay"][sale] = 12.0
			e["hay"][otro] = 6.0
		e["base"] = e["precio"].duplicate()


# ==================== Consultas ====================
func distancia(a: int, b: int) -> float:
	return estrellas[a]["pos"].distance_to(estrellas[b]["pos"])

func parte(p: String) -> float:
	return D.PARTES[p]["valor"][nave["partes"][p]]

## Lo que las mutaciones del linaje le dan a la nave viva.
func rasgo(m: String) -> int:
	return Especie.nivel(m)

func vida_max() -> float:
	return roundf(parte("casco") * (1.0 + 0.06 * rasgo("coraza") + 0.04 * rasgo("escamas")) + 8.0 * rasgo("corazon"))

func energia_max() -> float:
	return D.ENERGIA[nave["partes"]["vela"]] + 6.0 * rasgo("joroba")

func dano() -> float:
	return parte("canon") * (1.0 + 0.05 * (rasgo("mandibula") + rasgo("garras") + rasgo("cuernos")))

func velocidad() -> float:
	return parte("motor") * (1.0 + 0.04 * (rasgo("aletas") + rasgo("patas")))

func alcance() -> float:
	return parte("vela") + 5.0 * rasgo("planeo")

func vision() -> float:
	return parte("antena") + 12.0 * (rasgo("ojos") + rasgo("linterna"))

func bodega() -> int:
	return int(parte("bodega"))

func cargado() -> int:
	var t := 0
	for g in nave["carga"]:
		t += nave["carga"][g]
	return t

func viva(s: int) -> bool:
	return estrellas[s]["luz"] > 0.0

func gasto(a: int, b: int) -> float:
	return roundf(distancia(a, b) * D.GASTO_SALTO)

func puede_saltar(b: int) -> bool:
	return b != aqui and distancia(aqui, b) <= alcance() and nave["energia"] >= gasto(aqui, b) and not estrellas[b]["oculta"]

## Colonias tuyas: [[estrella, planeta]].
func colonias() -> Array:
	var l := []
	for s in estrellas.size():
		for k in estrellas[s]["planetas"].size():
			if not estrellas[s]["planetas"][k]["colonia"].is_empty():
				l.append([s, k])
	return l

func tiene_puerto(s: int) -> bool:
	if not viva(s):
		return false
	var d: int = estrellas[s]["dueno"]
	if d >= 0:
		return pueblos[d]["casa"] == s and pueblos[d]["rel"] >= 0.0 and not pueblos[d]["guerra"]
	return estrellas[s]["planetas"].any(func(p): return p["colonia"].get("edif", {}).has("puerto"))

func hay_faro(s: int) -> bool:
	return estrellas[s]["planetas"].any(func(p): return p["colonia"].get("edif", {}).has("faro"))

## Qué tan cómodo es un mundo para tu especie, de 0 a 100.
func habitable(p: Dictionary) -> float:
	if p["tipo"] == "gas":
		return 0.0
	var i := ideal()
	var d: float = absf(p["calor"] - i["calor"]) + absf(p["agua"] - i["agua"]) + absf(p["aire"] - i["aire"])
	return clampf(100.0 - d * 0.62, 0.0, 100.0)

func ideal() -> Dictionary:
	return {"calor": 50.0 + 4.0 * rasgo("escamas"), "agua": 70.0 - 6.0 * rasgo("escamas") - 6.0 * rasgo("joroba"), "aire": 55.0 + 4.0 * rasgo("filtros")}

## El siguiente rastro que se puede seguir, o -1.
func rastro_actual() -> int:
	for k in rastros.size():
		if rastros[k]["visto"] and not rastros[k]["hallado"]:
			return k
	return -1

func camino(a: int, b: int, alc := -1.0) -> Array:
	var r := alc if alc > 0.0 else alcance()
	var costo := {a: 0.0}
	var ant := {}
	var abiertas := [a]
	while not abiertas.is_empty():
		var x: int = abiertas[0]
		for q in abiertas:
			if costo[q] < costo[x]:
				x = q
		abiertas.erase(x)
		if x == b:
			break
		for y in estrellas.size():
			if y == x or (estrellas[y]["oculta"] and y != b):
				continue
			var d := distancia(x, y)
			if d > r:
				continue
			var c: float = costo[x] + d + 12.0 + (30.0 if not viva(y) else 0.0)
			if c < costo.get(y, 1e9):
				costo[y] = c
				ant[y] = x
				if not y in abiertas:
					abiertas.append(y)
	if not ant.has(b):
		return []
	var l := [b]
	while l[0] != a:
		l.push_front(ant[l[0]])
	return l


# ==================== Viajar ====================
func saltar(b: int) -> bool:
	if not puede_saltar(b):
		return false
	nave["energia"] -= gasto(aqui, b)
	var d := distancia(aqui, b)
	aqui = b
	pasar(0.8 + d / 70.0)
	var e: Dictionary = estrellas[b]
	e["visitada"] = true
	if e["dueno"] >= 0:
		pueblos[e["dueno"]]["conocido"] = true
	_ver_cerca()
	return true


func _ver_cerca() -> void:
	estrellas[aqui]["visitada"] = true
	estrellas[aqui]["vista"] = true
	for s in estrellas.size():
		if not estrellas[s]["oculta"] and distancia(aqui, s) <= maxf(vision(), alcance() + 1.0):
			estrellas[s]["vista"] = true


## Cuando la nave cae: regresas a casa (o a tu colonia más cercana) sin la carga y sin parte de tu dinero.
func caer() -> void:
	muertes += 1
	nave["lumen"] = floorf(nave["lumen"] * 0.75)
	for g in nave["carga"]:
		nave["carga"][g] = 0
	nave["vida"] = vida_max()
	nave["energia"] = energia_max()
	if viva(casa) and estrellas[casa]["dueno"] == TU:
		aqui = casa
	elif not colonias().is_empty():
		aqui = colonias()[0][0]
	pasar(4.0)
	_ver_cerca()


# ==================== El tiempo ====================
func pasar(d: float) -> void:
	if terminada:
		return
	var antes := int(ciclo)
	ciclo += d
	for k in int(ciclo) - antes:
		_ciclo()


func _ciclo() -> void:
	for s in estrellas.size():
		var e: Dictionary = estrellas[s]
		for p in e["planetas"]:
			if not p["colonia"].is_empty():
				_colonia(s, p)
		if not viva(s):
			continue
		for g in D.BIENES:
			e["precio"][g] = lerpf(e["precio"][g], e["base"][g], 0.035)
		if e["dueno"] >= 0:
			e["hay"][e["vende"][0]] = minf(e["hay"][e["vende"][0]] + 0.55, 16.0)
			e["hay"][e["vende"][1]] = minf(e["hay"][e["vende"][1]] + 0.3, 8.0)
	_penumbra()
	for k in pueblos.size():
		var x: Dictionary = pueblos[k]
		if x["vivo"] and not x["guerra"]:
			x["rel"] = move_toward(x["rel"], 10.0, 0.03)
			if x["conocido"] and x["oferta"].is_empty() and randf() < 0.10:
				x["oferta"] = _ofrecer(k)
	for q in encargos.duplicate():
		if ciclo > q["vence"]:
			encargos.erase(q)
			_rel(q["de"], -6.0)
			aviso.emit("Se venció el encargo de " + D.PUEBLOS[q["de"]]["corto"], q["estrella"], false)
	if colonias().is_empty() and not terminada:
		terminada = true
		fin.emit(false)


func _colonia(s: int, p: Dictionary) -> void:
	var c: Dictionary = p["colonia"]
	var e: Dictionary = estrellas[s]
	if not viva(s):
		p["colonia"] = {}
		e["dueno"] = NADIE
		aviso.emit("Se perdió tu colonia de %s: su estrella se apagó" % e["nombre"], s, true)
		return
	var hab := habitable(p) / 100.0
	var cabe: float = 4.0 + 3.0 * c["edif"].get("domo", 0) + (2.0 if p["vida"] else 0.0)
	var r := rasgo_mundo(p)
	if e["plaga"] > 1.0 and not c["edif"].has("faro"):
		c["gente"] = maxf(c["gente"] - 0.12, 0.5)
	elif c["gente"] < cabe:
		c["gente"] = minf(c["gente"] + 0.10 * hab * (1.5 if c["edif"].has("domo") else 1.0) * (1.4 if r == "fertil" else 1.0), cabe)
	nave["lumen"] += renta(p)
	var g: String = D.PLANETAS[p["tipo"]]["bien"]
	if g != "":
		c["hay"] = minf(c["hay"] + 0.05 * c["gente"] * (2.0 if c["edif"].has("extractor") else 1.0) * (1.3 if r == "vetas" else 1.0), 30.0)
		if c["edif"].has("puerto") and c["hay"] > 20.0:
			nave["lumen"] += (c["hay"] - 20.0) * D.PRECIO[g] * 0.7
			c["hay"] = 20.0


## Lumen por ciclo que deja una colonia.
func renta(p: Dictionary) -> float:
	var c: Dictionary = p["colonia"]
	return c["gente"] * 0.30 * (1.5 if p["vida"] else 1.0) * (1.2 if c["edif"].has("puerto") else 1.0)


# ==================== La Penumbra ====================
func _penumbra() -> void:
	for s in estrellas.size():
		var e: Dictionary = estrellas[s]
		if e["plaga"] <= 0.0 or not viva(s):
			continue
		if e["nido"]:
			continue                               # El nido no se apaga: es su casa
		var freno := 0.0
		if e["dueno"] >= 0:
			freno = D.PUEBLOS[e["dueno"]]["defensa"] * 0.034
		elif hay_faro(s):
			freno = 0.30
		e["plaga"] = clampf(e["plaga"] + D.PLAGA_CRECE - freno, 0.0, D.PLAGA_MAX)
		if e["plaga"] <= 0.0:
			continue
		e["luz"] = maxf(e["luz"] - D.PLAGA_COME * e["plaga"] * (0.45 if hay_faro(s) else 1.0), 0.0)
		if s == aqui and e["luz"] < 40.0 and not _avisado.has("luz%d" % s):
			_avisado["luz%d" % s] = true
			aviso.emit("¡%s se está apagando!" % e["nombre"], s, true)
		if e["luz"] <= 0.0:
			_apagar(s)
	_brota -= 1.0
	if _brota <= 0.0:
		_brota = maxf(D.PLAGA_BROTA - ciclo * 0.026, D.PLAGA_BROTA_MIN)
		_brotar()


func _apagar(s: int) -> void:
	var e: Dictionary = estrellas[s]
	var p: float = e["plaga"]
	e["plaga"] = 0.0
	var d: int = e["dueno"]
	if d >= 0:
		e["dueno"] = NADIE
		for x in e["planetas"]:
			x["pueblo"] = NADIE
		if pueblos[d]["casa"] == s:
			var l := range(estrellas.size()).filter(func(q): return estrellas[q]["dueno"] == d)
			if l.is_empty():
				pueblos[d]["vivo"] = false
				aviso.emit("%s ya no tienen estrella. Se fueron para siempre" % D.PUEBLOS[d]["nombre"], s, true)
			else:
				pueblos[d]["casa"] = l[0]
		if rastros[2]["estrella"] == s and not rastros[2]["hallado"]:   # Nunca perder el hilo: se llevaron la canción
			_mudar_cancion()
	if estrellas[s]["vista"]:
		aviso.emit("%s se apagó" % e["nombre"], s, e["dueno"] == TU)
	# Sin luz que comer, las polillas buscan otra estrella
	for q in _blancos(s).slice(0, 1):
		_infestar(q, maxf(p * 0.5, 1.5))


func _mudar_cancion() -> void:
	var s: int = pueblos[4]["casa"] if pueblos[4]["vivo"] else casa
	rastros[2]["estrella"] = s
	for k in estrellas[s]["planetas"].size():
		if estrellas[s]["planetas"][k]["pueblo"] >= 0 or not estrellas[s]["planetas"][k]["colonia"].is_empty():
			rastros[2]["planeta"] = k
	if not pueblos[4]["vivo"]:
		aviso.emit("Las últimas Tejedoras dejaron su canción en tu mundo", s, true)


func _blancos(s: int) -> Array:
	return _cercanas(s).filter(func(q): return viva(q) and estrellas[q]["plaga"] <= 0.0 and q != jardin and not estrellas[q]["nido"] and not (q == rastros[3]["estrella"] and not rastros[3]["hallado"]) and not (q == casa and ciclo < D.PLAGA_GRACIA + D.PLAGA_CERCA))


func _brotar() -> void:
	var focos := range(estrellas.size()).filter(func(s): return estrellas[s]["plaga"] > 3.0 and viva(s))
	if focos.is_empty():
		return
	var s: int = focos.pick_random()
	var l := _blancos(s).filter(func(q): return distancia(s, q) < 125.0)
	if l.is_empty():
		l = _blancos(s)
	if not l.is_empty():
		_infestar(l[mini(randi() % 3, l.size() - 1)], 1.6 + ciclo * 0.006)


func _infestar(s: int, p: float) -> void:
	var e: Dictionary = estrellas[s]
	if hay_faro(s):
		p *= 0.5
	e["plaga"] = minf(p, D.PLAGA_MAX)
	if e["dueno"] == TU:
		aviso.emit("¡Las polillas llegaron a %s!" % ("tu estrella" if s == casa else "tu colonia de " + e["nombre"]), s, true)
	elif e["dueno"] >= 0 and pueblos[e["dueno"]]["conocido"] and not pueblos[e["dueno"]]["guerra"]:
		aviso.emit("%s piden ayuda: hay polillas en %s" % [D.PUEBLOS[e["dueno"]]["nombre"], e["nombre"]], s, false)
		if pueblos[e["dueno"]]["oferta"].is_empty():
			pueblos[e["dueno"]]["oferta"] = _encargo(e["dueno"], "plaga", s)


## Quedó limpia una estrella. Regresa lo que ganas.
func limpiar(s: int) -> int:
	var e: Dictionary = estrellas[s]
	var habia: bool = e["plaga"] > 0.0
	var habia_p: bool = e["piratas"] > 0.0
	e["plaga"] = 0.0
	e["piratas"] = 0.0
	var gana := 0
	if habia:
		gana = 35
		if e["dueno"] >= 0:
			_rel(e["dueno"], 14.0)
			gana = 60
	elif habia_p:
		gana = 30
	nave["lumen"] += gana
	_avisado.erase("luz%d" % s)
	for q in encargos:
		if q["estrella"] == s and (q["tipo"] == "plaga" and habia or q["tipo"] == "piratas" and habia_p):
			q["hecho"] = true
	return gana


# ==================== Comercio ====================
func hay_mercado(s: int) -> bool:
	var d: int = estrellas[s]["dueno"]
	return viva(s) and d >= 0 and not pueblos[d]["guerra"] and pueblos[d]["rel"] > -30.0

func precio_compra(s: int, g: String) -> int:
	var r: float = pueblos[estrellas[s]["dueno"]]["rel"] if estrellas[s]["dueno"] >= 0 else 0.0
	return maxi(roundi(D.PRECIO[g] * estrellas[s]["precio"][g] * (1.06 - clampf(r, -30, 80) * 0.0012) * (1.0 - trato(s))), 1)

func precio_venta(s: int, g: String) -> int:
	return maxi(roundi(D.PRECIO[g] * estrellas[s]["precio"][g] * 0.92 * (1.0 + trato(s))), 1)

## Lo que se ganó regateando en ese mercado (0.06 por acierto), mientras dure.
func trato(s: int) -> float:
	var t: Dictionary = estrellas[s].get("trato", {})
	return t.get("k", 0.0) if ciclo < t.get("hasta", -1.0) else 0.0

## Ciclos que le quedan al trato de ese mercado.
func trato_queda(s: int) -> int:
	return maxi(ceili(estrellas[s].get("trato", {}).get("hasta", -1.0) - ciclo - 0.01), 0) if trato(s) > 0.0 else 0

func regatear(s: int, aciertos: int) -> float:
	var e: Dictionary = estrellas[s]
	e["regateo"] = ciclo
	var k := aciertos * D.REBAJA / 100.0
	if k > trato(s):
		e["trato"] = {"k": k, "hasta": ciclo + D.MINI_ESPERA}
	return k

func comprar(g: String, n := 1) -> int:
	var e: Dictionary = estrellas[aqui]
	var t := 0
	for k in n:
		var p := precio_compra(aqui, g)
		if not hay_mercado(aqui) or e["hay"][g] < 1.0 or cargado() >= bodega() or nave["lumen"] < p:
			break
		nave["lumen"] -= p
		nave["carga"][g] += 1
		e["hay"][g] -= 1.0
		e["precio"][g] *= 1.022
		t += 1
	return t

func vender(g: String, n := 1) -> int:
	var t := 0
	for k in n:
		if not hay_mercado(aqui) or nave["carga"][g] <= 0:
			break
		nave["lumen"] += precio_venta(aqui, g)
		nave["carga"][g] -= 1
		estrellas[aqui]["hay"][g] += 1.0
		estrellas[aqui]["precio"][g] *= 0.968
		t += 1
	if t > 0:
		pueblos[estrellas[aqui]["dueno"]]["rel"] = minf(pueblos[estrellas[aqui]["dueno"]]["rel"] + t * 0.18, 100.0)
	return t

## Guarda algo en la bodega. Regresa cuánto cupo.
func guardar_carga(g: String, n: int) -> int:
	var t := mini(n, bodega() - cargado())
	nave["carga"][g] += t
	return t


# ==================== Colonias ====================
func costo_colonia() -> Dictionary:
	return {"lumen": 70 + 30 * fundadas, "metal": 4, "hielo": 2}

func alcanza(k: Dictionary) -> bool:
	for x in k:
		if x == "lumen":
			if nave["lumen"] < k[x]:
				return false
		elif nave["carga"].get(x, 0) < k[x]:
			return false
	return true

func pagar(k: Dictionary) -> bool:
	if not alcanza(k):
		return false
	for x in k:
		if x == "lumen":
			nave["lumen"] -= k[x]
		else:
			nave["carga"][x] -= k[x]
	return true

func puede_colonizar(s: int, k: int) -> bool:
	var p: Dictionary = estrellas[s]["planetas"][k]
	return viva(s) and p["colonia"].is_empty() and p["pueblo"] < 0 and estrellas[s]["dueno"] in [NADIE, TU] and habitable(p) >= D.HAB_COLONIA and s != jardin

func colonizar(s: int, k: int) -> bool:
	if not puede_colonizar(s, k) or not pagar(costo_colonia()):
		return false
	estrellas[s]["planetas"][k]["colonia"] = {"gente": 1.0, "edif": {}, "hay": 0.0}
	estrellas[s]["dueno"] = TU
	fundadas += 1
	return true

func cuidado(p: Dictionary, que: String, signo: int) -> bool:
	var d: Dictionary = D.CUIDADOS[que]
	var k := {"lumen": d["lumen"], d["bien"]: d["n"]} if signo > 0 or que == "calor" else {"lumen": d["lumen"]}
	if p["tipo"] == "gas" or (signo > 0 and p[que] >= 100.0) or (signo < 0 and p[que] <= 0.0) or not pagar(k):
		return false
	p[que] = clampf(p[que] + D.PASO_CUIDADO * signo, 0.0, 100.0)
	return true

func costo_cuidado(que: String, signo: int) -> Dictionary:
	var d: Dictionary = D.CUIDADOS[que]
	return {"lumen": d["lumen"], d["bien"]: d["n"]} if signo > 0 or que == "calor" else {"lumen": d["lumen"]}

func sembrar_vida(p: Dictionary) -> bool:
	if p["vida"] or habitable(p) < D.HAB_VIDA or not pagar({"esporas": 3}):
		return false
	p["vida"] = true
	vivos += 1
	return true

func cupo(p: Dictionary) -> int:
	return 1 + int(p["colonia"].get("gente", 0.0) / 2.5) + (1 if rasgo_mundo(p) == "luna" else 0)

func costo_edificio(t: String) -> Dictionary:
	var d: Dictionary = D.EDIFICIOS[t]
	var k := {"lumen": d["lumen"], "metal": d["metal"]}
	if d.has("cristal"):
		k["cristal"] = d["cristal"]
	return k

func puede_edificar(p: Dictionary, t: String) -> bool:
	var c: Dictionary = p["colonia"]
	if c.is_empty():
		return false
	var n := 0
	for e in c["edif"]:
		n += c["edif"][e]
	return n < cupo(p) and (t == "domo" and c["edif"].get("domo", 0) < 3 or not c["edif"].has(t)) and alcanza(costo_edificio(t))

func edificar(p: Dictionary, t: String) -> bool:
	if not puede_edificar(p, t) or not pagar(costo_edificio(t)):
		return false
	p["colonia"]["edif"][t] = p["colonia"]["edif"].get(t, 0) + 1
	return true

## Recoge lo que ha producido una colonia.
func recoger(p: Dictionary) -> int:
	var g: String = D.PLANETAS[p["tipo"]]["bien"]
	if p["colonia"].is_empty() or g == "":
		return 0
	var n := guardar_carga(g, int(p["colonia"]["hay"]))
	p["colonia"]["hay"] -= n
	return n


# ==================== La nave ====================
func costo_parte(p: String) -> Dictionary:
	var n: int = nave["partes"][p]
	if n >= 3:
		return {}
	var c: Dictionary = D.COSTO_PARTE[n]
	var k := {"lumen": c["lumen"], "metal": c["metal"]}
	if c["cristal"] > 0:
		k["cristal"] = c["cristal"]
	return k

func mejorar(p: String) -> bool:
	if nave["partes"][p] >= 3 or not tiene_puerto(aqui) or not pagar(costo_parte(p)):
		return false
	var v := vida_max()
	nave["partes"][p] += 1
	nave["vida"] += vida_max() - v
	_ver_cerca()
	return true

func costo_reparar() -> int:
	return ceili((vida_max() - nave["vida"]) * 0.45)

func reparar() -> bool:
	var k := costo_reparar()
	if k <= 0 or not tiene_puerto(aqui) or not pagar({"lumen": k}):
		return false
	nave["vida"] = vida_max()
	return true

func escoltas_max() -> int:
	var n := 0
	for c in colonias():
		n += estrellas[c[0]]["planetas"][c[1]]["colonia"]["edif"].get("astillero", 0)
	for x in pueblos:
		n += int(x["alianza"] and x["vivo"])
	return mini(n, 3)


# ==================== Pueblos ====================
func _rel(k: int, n: float) -> void:
	if n > 0.0:
		n *= 1.0 + 0.08 * rasgo("cresta")
	pueblos[k]["rel"] = clampf(pueblos[k]["rel"] + n, -100.0, 100.0)

func regalar(k: int) -> bool:
	if nave["lumen"] < 50.0:
		return false
	nave["lumen"] -= 50.0
	_rel(k, 10.0)
	return true

func puede_aliarse(k: int) -> bool:
	return pueblos[k]["rel"] >= 55.0 and not pueblos[k]["alianza"] and not pueblos[k]["guerra"]

func aliarse(k: int) -> bool:
	if not puede_aliarse(k):
		return false
	pueblos[k]["alianza"] = true
	for s in estrellas.size():
		if estrellas[s]["dueno"] == k:
			estrellas[s]["vista"] = true
	return true

func declarar(k: int) -> void:
	pueblos[k]["guerra"] = true
	pueblos[k]["alianza"] = false
	pueblos[k]["oferta"] = {}
	encargos = encargos.filter(func(q): return q["de"] != k)
	_rel(k, -70.0)
	for m in pueblos.size():
		if m != k:
			_rel(m, -8.0)

func costo_paz(k: int) -> int:
	return roundi(80.0 + 160.0 * D.PUEBLOS[k]["guerra"])

func paz(k: int) -> bool:
	if not pueblos[k]["guerra"] or not pagar({"lumen": costo_paz(k)}):
		return false
	pueblos[k]["guerra"] = false
	pueblos[k]["rel"] = -20.0
	return true

## Venciste a todos los guardias: la estrella es tuya y su gente también.
func rendir(s: int) -> void:
	var e: Dictionary = estrellas[s]
	var k: int = e["dueno"]
	e["dueno"] = TU
	for p in e["planetas"]:
		if p["pueblo"] == k:
			p["pueblo"] = NADIE
			p["colonia"] = {"gente": maxf(e["gente"] * 0.6, 2.0), "edif": {"domo": 1}, "hay": 5.0}
			var i := ideal()                       # Llegaron a un mundo ya cuidado, aunque no a tu gusto
			for q in i:
				p[q] = lerpf(p[q], i[q], 0.45)
	if k == 4 and rastros[2]["estrella"] == s and rastros[2]["visto"] and not rastros[2]["hallado"]:
		hallar(2)
	if pueblos[k]["casa"] == s:
		var l := range(estrellas.size()).filter(func(q): return estrellas[q]["dueno"] == k)
		if l.is_empty():
			pueblos[k]["vivo"] = false
		else:
			pueblos[k]["casa"] = l[0]
	if k == 4 and not rastros[2]["hallado"] and rastros[2]["estrella"] == s:
		rastros[2]["estrella"] = s
	for m in pueblos.size():
		if m != k:
			_rel(m, -10.0)


func _ofrecer(k: int) -> Dictionary:
	var l := range(1, jardin).filter(func(s): return viva(s) and s != aqui and distancia(pueblos[k]["casa"], s) < 190.0)
	l.shuffle()
	for s in l:
		if estrellas[s]["plaga"] > 0.0 and not estrellas[s]["nido"] and randf() < 0.6:
			return _encargo(k, "plaga", s)
		if estrellas[s]["piratas"] > 0.0 and randf() < 0.7:
			return _encargo(k, "piratas", s)
		if estrellas[s]["dueno"] >= 0 and estrellas[s]["dueno"] != k and not pueblos[estrellas[s]["dueno"]]["guerra"]:
			return _encargo(k, "entrega", s)
		if not estrellas[s]["visitada"] and randf() < 0.5:
			return _encargo(k, "mirar", s)
	return {}


func _encargo(k: int, tipo: String, s: int) -> Dictionary:
	var d := distancia(pueblos[k]["casa"], s)
	var q := {"de": k, "tipo": tipo, "estrella": s, "bien": "", "n": 0, "paga": 0, "rel": 12.0, "hecho": false, "vence": ciclo + 70.0}
	match tipo:
		"entrega":
			q["bien"] = D.BIENES[randi() % D.BIENES.size()]
			q["n"] = randi_range(3, 6)
			q["paga"] = roundi(D.PRECIO[q["bien"]] * q["n"] * 1.7 + d * 0.35)
		"plaga": q["paga"] = roundi(80.0 + estrellas[s]["plaga"] * 14.0)
		"piratas": q["paga"] = roundi(70.0 + estrellas[s]["piratas"] * 16.0)
		"mirar":
			q["paga"] = roundi(40.0 + d * 0.4)
			q["rel"] = 8.0
	return q


func aceptar(k: int) -> bool:
	if pueblos[k]["oferta"].is_empty() or encargos.size() >= 3:
		return false
	var q: Dictionary = pueblos[k]["oferta"]
	q["vence"] = ciclo + 70.0
	encargos.append(q)
	pueblos[k]["oferta"] = {}
	estrellas[q["estrella"]]["vista"] = true
	return true


## Revisa si algún encargo se cumple en esta estrella. Regresa los cumplidos.
func cumplir() -> Array:
	var l := []
	for q in encargos.duplicate():
		var ok: bool = q["hecho"]
		if q["estrella"] == aqui:
			match q["tipo"]:
				"mirar": ok = true
				"entrega":
					if nave["carga"][q["bien"]] >= q["n"] and hay_mercado(aqui):
						nave["carga"][q["bien"]] -= q["n"]
						ok = true
		if ok:
			encargos.erase(q)
			nave["lumen"] += q["paga"]
			_rel(q["de"], q["rel"])
			l.append(q)
	return l


# ==================== Los rastros ====================
func hallar(k: int) -> void:
	if rastros[k]["hallado"]:
		return
	rastros[k]["hallado"] = true
	rastros[k]["visto"] = true
	match k:
		0: rastros[1]["visto"] = true
		1:
			rastros[2]["visto"] = true
			rastros[3]["visto"] = true
		2, 3:
			if rastros[2]["hallado"] and rastros[3]["hallado"]:
				rastros[4]["visto"] = true
	if range(5).all(func(i): return rastros[i]["hallado"]):      # El mapa de las alas solo se entiende con lo demás
		rastros[5]["visto"] = true
		estrellas[jardin]["oculta"] = false
	for r in rastros:
		if r["visto"]:
			estrellas[r["estrella"]]["vista"] = true

func puede_cancion() -> bool:
	return rastros[2]["visto"] and not rastros[2]["hallado"] and (pueblos[4]["rel"] >= D.REL_CANCION or not pueblos[4]["vivo"])

func comprar_cancion() -> bool:
	if rastros[2]["hallado"] or not pagar({"lumen": D.PRECIO_CANCION}):
		return false
	hallar(2)
	return true

func puede_despertar() -> bool:
	var r: Dictionary = rastros[3]
	return r["visto"] and not r["hallado"] and habitable(estrellas[r["estrella"]]["planetas"][r["planeta"]]) >= D.HAB_DORMIDA


func despertar() -> bool:
	if not puede_despertar():
		return false
	var p: Dictionary = estrellas[rastros[3]["estrella"]]["planetas"][rastros[3]["planeta"]]
	p["vida"] = true
	vivos += 1
	hallar(3)
	return true


# ==================== Ruinas y recolectar ====================
## Los tres pasos de una ruina: siempre los mismos para ese mundo.
func pasos_ruina(p: Dictionary) -> Array:
	var l := range(D.RUINAS.size())
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p["semilla"]) + 3
	for i in range(l.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var x: int = l[i]
		l[i] = l[j]
		l[j] = x
	return l.slice(0, 3)

## La mutación de tu especie que sirve en ese paso, o "".
func sabe(l: Array) -> String:
	for m in l:
		if rasgo(m) > 0:
			return m
	return ""

func alcanza_paso(e: Dictionary) -> bool:
	for k in e:
		match k:
			"vida": if nave["vida"] + e[k] < 1.0: return false
			"energia": if nave["energia"] + e[k] < 0.0: return false
			_: if nave["carga"][k] + e[k] < 0: return false
	return true

func pagar_paso(e: Dictionary) -> bool:
	if not alcanza_paso(e):
		return false
	for k in e:
		match k:
			"vida": nave["vida"] += e[k]
			"energia": nave["energia"] += e[k]
			_: nave["carga"][k] += e[k]
	return true

## Lo que hay al fondo de una ruina: lumen y algo para la bodega.
func premio_ruina(p: Dictionary) -> Dictionary:
	p["saqueada"] = true
	var g: String = ["cristal", "cristal", "gas", "esporas"][int(p["semilla"]) % 4]
	var l := roundi(70.0 + minf(ciclo, 300.0) * 0.35)
	nave["lumen"] += l
	return {"lumen": l, "bien": g, "n": guardar_carga(g, 3)}

func puede_recoger(p: Dictionary) -> bool:
	return viva(aqui) and p["colonia"].is_empty() and p["pueblo"] < 0 and bien_de(p) != "" and ciclo >= p.get("junta", -99.0) + 10.0 and cargado() < bodega()

## Cuánto se lleva uno sin esfuerzo.
func poco(p: Dictionary) -> int:
	return 3 if rasgo_mundo(p) == "vetas" else 2

## Sin colonia también se saca algo de un mundo, pero poco y de vez en cuando.
func recolectar(p: Dictionary) -> int:
	if not puede_recoger(p):
		return 0
	p["junta"] = ciclo
	return guardar_carga(bien_de(p), poco(p))


# ==================== Lo especial de cada mundo ====================
## Su rasgo: sale de su semilla, así que siempre es el mismo. "" si no tiene.
func rasgo_mundo(p: Dictionary) -> String:
	var r := (int(p["semilla"]) * 7 + 3) % 10
	match p["tipo"]:
		"gas": return "auroras" if r < 4 else ""
		"muerto": return "fosiles" if r < 5 else ""
	return ["luna", "luna", "vetas", "vetas", "fertil", "fertil", "auroras", "fosiles", "", ""][r]

## El bien que se saca de un mundo; los muertos solo tienen lo que esconden.
func bien_de(p: Dictionary) -> String:
	var b: String = D.PLANETAS[p["tipo"]]["bien"]
	return b if b != "" else D.VETA[p["tipo"]]

## Campamento, Poblado o Ciudad, según su gente.
func nivel_colonia(p: Dictionary) -> String:
	var n := ""
	for x in D.NIVEL_COLONIA:
		if p["colonia"].get("gente", 0.0) >= x[0]:
			n = x[1]
	return n

## Al bajar: los mundos con auroras llenan tu luz.
func al_bajar(p: Dictionary) -> bool:
	if rasgo_mundo(p) == "auroras" and viva(aqui) and nave["energia"] < energia_max():
		nave["energia"] = energia_max()
		return true
	return false


# ==================== Minijuegos ====================
## Ciclos que faltan para volver a jugar ese minijuego en ese mundo (0 si ya se puede).
func espera_mini(p: Dictionary, clave: String) -> int:
	return maxi(ceili(p.get(clave, -99.0) + D.MINI_ESPERA - ciclo), 0)

## Excavar o atrapar: cada acierto saca bien; los raros, lo que esconde el mundo.
func premio_mini(p: Dictionary, aciertos: int, raros := 0) -> Dictionary:
	var b := bien_de(p)
	var r := rasgo_mundo(p)
	p["mini"] = ciclo
	p["junta"] = ciclo
	var n := roundi(aciertos * 0.42 * (1.35 if r == "vetas" else 1.0))
	var x := {"bien": b, "n": guardar_carga(b, n), "veta": D.VETA[p["tipo"]], "nv": 0, "lumen": 0}
	x["nv"] = guardar_carga(x["veta"], raros)
	if r == "fosiles":
		x["lumen"] = aciertos * 4
	x["lumen"] += aciertos
	nave["lumen"] += x["lumen"]
	return x

## A tiempo en tu colonia: cada acierto adelanta dos ciclos de trabajo.
func impulsar(p: Dictionary, aciertos: int) -> Dictionary:
	var c: Dictionary = p["colonia"]
	c["impulso"] = ciclo
	var l0: float = nave["lumen"]
	var h0: float = c["hay"]
	var g0: float = c["gente"]
	for k in aciertos * 2:
		_colonia(aqui, p)
	return {"lumen": roundi(nave["lumen"] - l0), "hay": int(c["hay"]) - int(h0), "gente": c["gente"] - g0}

## A tiempo al cuidar: cada acierto acerca 5 puntos lo que más le falta, sin gastar.
func cuidar_a_mano(p: Dictionary, aciertos: int) -> float:
	p["mano"] = ciclo
	var i := ideal()
	var h0 := habitable(p)
	for k in aciertos:
		var peor := "calor"
		for q in i:
			if absf(p[q] - i[q]) > absf(p[peor] - i[peor]):
				peor = q
		p[peor] = move_toward(p[peor], i[peor], 5.0)
	return habitable(p) - h0


# ==================== Lo que traes de las naciones ====================
func heredar(nacion: Dictionary) -> void:
	var l: Array = nacion.get("nac", [])
	if l.is_empty():
		return
	nave["lumen"] += minf(l[0].get("inventos", {}).size() * 6.0, 90.0)
	var t: int = l[0].get("trato", []).count(true)
	for x in pueblos:
		x["rel"] += 4.0 * t
	if l[0].get("gusto", {}).get("guerra", 0.0) > 0.9:
		nave["partes"]["canon"] = 1


# ==================== Guardado ====================
func empacar() -> Dictionary:
	var es := []
	for e in estrellas:
		var y: Dictionary = e.duplicate(true)
		y["pos"] = [e["pos"].x, e["pos"].y]
		es.append(y)
	return {"version": 1, "forma": forma, "tam": [tam.x, tam.y], "semilla": semilla, "estrellas": es, "pueblos": pueblos.duplicate(true), "ciclo": ciclo, "aqui": aqui, "casa": casa, "jardin": jardin, "rastros": rastros.duplicate(true),
		"encargos": encargos.duplicate(true), "nave": nave.duplicate(true), "fundadas": fundadas, "vivos": vivos, "terminada": terminada, "muertes": muertes, "brota": _brota, "avisado": _avisado.duplicate()}


func desempacar(d: Dictionary) -> void:
	forma = d.get("forma", "nube")
	tam = Vector2(d["tam"][0], d["tam"][1]) if d.has("tam") else D.MAPA
	semilla = int(d.get("semilla", 1))
	estrellas = []
	for y in d["estrellas"]:
		var e: Dictionary = y.duplicate(true)
		e["pos"] = Vector2(e["pos"][0], e["pos"][1])
		e["tipo"] = int(e["tipo"])
		e["dueno"] = int(e["dueno"])
		for p in e["planetas"]:
			p["semilla"] = int(p["semilla"])
			p["pueblo"] = int(p["pueblo"])
			if not p["colonia"].is_empty():
				for t in p["colonia"]["edif"]:
					p["colonia"]["edif"][t] = int(p["colonia"]["edif"][t])
		estrellas.append(e)
	pueblos = d["pueblos"].duplicate(true)
	for x in pueblos:
		x["casa"] = int(x["casa"])
		_encargo_entero(x["oferta"])
	for k in ["aqui", "casa", "jardin", "fundadas", "vivos", "muertes"]:
		set(k, int(d[k]))
	ciclo = d["ciclo"]
	rastros = d["rastros"].duplicate(true)
	for r in rastros:
		r["estrella"] = int(r["estrella"])
		r["planeta"] = int(r["planeta"])
	encargos = d["encargos"].duplicate(true)
	for q in encargos:
		_encargo_entero(q)
	nave = d["nave"].duplicate(true)
	for g in nave["carga"]:
		nave["carga"][g] = int(nave["carga"][g])
	for p in nave["partes"]:
		nave["partes"][p] = int(nave["partes"][p])
	nave["escoltas"] = int(nave["escoltas"])
	terminada = d["terminada"]
	_brota = d["brota"]
	_avisado = d["avisado"].duplicate()


static func _encargo_entero(q: Dictionary) -> void:
	for k in ["de", "estrella", "n", "paga"]:
		if q.has(k):
			q[k] = int(q[k])
