class_name Vuelo
extends RefCounted
## El vuelo dentro de un sistema: nave, enemigos, disparos, rocas y luz suelta. Sin dibujo, para poder simularlo.
## El centro (0, 0) es la estrella. Lo que pasa se apunta en `eventos` para que Espacio lo muestre.

const D := preload("res://scripts/datos_espacio.gd")
const R_NAVE := 6.0
const R_CARGA := 96.0                 ## Hasta aquí la luz de la estrella te recarga
const R_QUEMA := 34.0                 ## Más cerca, quema
const ALCANCE_TIRO := 128.0

var g: Galaxia
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var mira := Vector2.RIGHT             ## Hacia dónde apunta la nave
var entrada := Vector2.ZERO
var fuego := false
var impulso := false
var escudo := 0.0
var _sin_golpe := 9.0                 ## Segundos desde el último golpe: el escudo se rehace
var _recarga := 0.0
var _toca := 0.0
var espera_don := 0.0
var escondida := 0.0
var remolino := 0.0
var enemigos: Array = []              ## {t, p, v, vida, max, dir, fase, espera, aturdido, golpe, n, quita}
var tiros: Array = []                 ## {p, v, dano, mio, queda, c}
var sueltos: Array = []               ## {p, v, que ("lumen" o un bien), n, queda}
var escoltas: Array = []              ## {p, v, dir, recarga, vida}
var eventos: Array = []
var limite := 420.0
var blanco := {}                      ## Al que se apunta solo
var pelea := false                    ## Hay enemigos que vencer aquí
var que_hay := ""                     ## "polillas", "remoras", "guardias" o "madre"
var caida := false
var tiempo := 0.0
var brote := Vector2.INF              ## En el final: lo que hay que cuidar
var brote_vida := 100.0
var oleada := -1.0                    ## Segundos que faltan de la defensa final
var _sale := 0.0
var _total := 0.0                     ## Fuerza con la que empezó esta pelea
var _plaga0 := 0.0
var matadas := 0


func _init(galaxia: Galaxia) -> void:
	g = galaxia


# ==================== Entrar a un sistema ====================
func entrar(desde := Vector2.ZERO) -> void:
	var e: Dictionary = g.estrellas[g.aqui]
	enemigos = []
	tiros = []
	sueltos = []
	eventos = []
	blanco = {}
	caida = false
	oleada = -1.0
	brote = Vector2.INF
	limite = 250.0
	for p in e["planetas"]:
		limite = maxf(limite, p["orbita"] + 120.0)
	var u := desde.normalized() if desde != Vector2.ZERO else Vector2.from_angle(randf() * TAU)
	pos = u * (limite - 70.0)
	vel = -u * 60.0
	mira = -u
	escudo = g.parte("escudo")
	escoltas = []
	for k in g.escoltas_max():
		escoltas.append({"p": pos + Vector2(-14, 12 * (k * 2 - 1)), "v": Vector2.ZERO, "dir": mira, "recarga": 1.0, "vida": 40.0, "fuera": 0.0})
	if e["cinturon"]:
		var r: float = 78.0 if e["planetas"].is_empty() else (e["planetas"][0]["orbita"] + (e["planetas"][1]["orbita"] if e["planetas"].size() > 1 else 260.0)) * 0.5
		for k in 11:
			_poner("roca", Vector2.from_angle(TAU * k / 11.0 + randf() * 0.4) * (r + randf_range(-10, 10)))
	que_hay = ""
	var d: int = e["dueno"]
	if e["nido"] and e["plaga"] > 0.0:
		que_hay = "madre"
		_poner("madre", Vector2.from_angle(randf() * TAU) * 120.0)
		for k in 3:
			_poner("capullo", Vector2.from_angle(TAU * k / 3.0 + 0.4) * 170.0)
		for k in 6:
			_poner("polilla", Vector2.from_angle(randf() * TAU) * randf_range(90, 180))
	elif e["plaga"] > 0.0 and g.viva(g.aqui):
		que_hay = "polillas"
		_enjambre(Vector2.from_angle(u.angle() + PI + randf_range(-1.0, 1.0)) * 80.0)     # Se juntan cerca de la luz
	elif e["piratas"] > 0.0:
		que_hay = "remoras"
		var foco := Vector2.from_angle(randf() * TAU) * 190.0
		for k in roundi(e["piratas"] + g.ciclo * 0.014):
			_poner("remora", foco + Vector2.from_angle(randf() * TAU) * 30.0)
	elif d >= 0 and g.pueblos[d]["guerra"]:
		que_hay = "guardias"
		var foco := _planeta_de(d)
		for k in roundi(D.PUEBLOS[d]["defensa"] * (1.25 if g.pueblos[d]["casa"] == g.aqui else 0.8)) + 1:
			_poner("guardia", foco + Vector2.from_angle(randf() * TAU) * 40.0)
	pelea = que_hay != ""
	_total = _fuerza()
	_plaga0 = e["plaga"]


func _enjambre(foco: Vector2) -> void:
	var f: float = g.estrellas[g.aqui]["plaga"]
	for k in 1 + int(f / 3.2):
		_poner("capullo", Vector2.from_angle(foco.angle() + k * 1.7) * randf_range(70, 120))
	for k in 5 + int(f * 1.7 + g.ciclo * 0.02):
		_poner("polilla", foco + Vector2.from_angle(randf() * TAU) * randf_range(8, 70))
	for k in int(f * 0.6 + g.ciclo * 0.015):
		_poner("escupidora", foco + Vector2.from_angle(randf() * TAU) * randf_range(20, 90))


## Las polillas pueden llegar mientras estás aquí: entran por la orilla.
func _llegan() -> void:
	var e: Dictionary = g.estrellas[g.aqui]
	if pelea or e["plaga"] <= 0.0 or e["nido"] or oleada >= 0.0 or not g.viva(g.aqui):
		return
	_enjambre(Vector2.from_angle(randf() * TAU) * (limite - 40.0))
	que_hay = "polillas"
	pelea = true
	_total = _fuerza()
	_plaga0 = e["plaga"]
	eventos.append({"e": "llegan"})


func _planeta_de(d: int) -> Vector2:
	for p in g.estrellas[g.aqui]["planetas"]:
		if p["pueblo"] == d:
			return lugar(p)
	return Vector2(160, 0)


static func lugar(p: Dictionary) -> Vector2:
	return Vector2.from_angle(p["ang"]) * Vector2(p["orbita"], p["orbita"] * 0.82)


func _poner(t: String, p: Vector2) -> Dictionary:
	var d: Dictionary = D.ENEMIGOS[t]
	var duro := 1.0 if t == "roca" else dureza() * (0.85 if oleada >= 0.0 else 1.0)
	var e := {"t": t, "p": p, "v": Vector2.ZERO, "vida": d["vida"] * duro, "max": d["vida"] * duro, "dir": Vector2.from_angle(randf() * TAU), "fase": randf() * TAU, "espera": randf_range(0.6, 2.2), "aturdido": 0.0, "golpe": 0.0, "radio": d["radio"]}
	enemigos.append(e)
	return e


## Los enemigos se hacen más duros con el tiempo, pero no para siempre.
func dureza() -> float:
	return 1.0 + minf(g.ciclo, 240.0) * 0.008


func _fuerza() -> float:
	var f := 0.0
	for e in enemigos:
		if e["t"] != "roca":
			f += e["max"]
	return f


func vivos() -> int:
	var n := 0
	for e in enemigos:
		n += int(e["t"] != "roca")
	return n


# ==================== Cada cuadro ====================
func avanzar(d: float) -> void:
	tiempo += d
	for p in g.estrellas[g.aqui]["planetas"]:
		p["ang"] = fposmod(p["ang"] + p["vel"] * d, TAU)
	if caida:
		_tiros(d)
		return
	_nave(d)
	_luz(d)
	_disparar(d)
	_escoltas(d)
	_enemigos(d)
	_tiros(d)
	_sueltos(d)
	if oleada >= 0.0:
		_defender(d)
	elif pelea and vivos() == 0:
		_vencer()
	elif not pelea:
		_llegan()


## No queda nadie: se cobra lo que toca.
func _vencer() -> void:
	pelea = false
	var gana := 0
	if que_hay == "guardias":
		g.rendir(g.aqui)
	else:
		gana = g.limpiar(g.aqui)
	if que_hay == "madre":
		g.estrellas[g.aqui]["nido"] = false
		g.hallar(4)
	eventos.append({"e": "limpio", "que": que_hay, "gana": gana})


func _nave(d: float) -> void:
	_sin_golpe += d
	_toca -= d
	espera_don = maxf(espera_don - d, 0.0)
	escondida = maxf(escondida - d, 0.0)
	remolino = maxf(remolino - d, 0.0)
	var top := g.velocidad()
	if impulso and g.nave["energia"] > 1.0 and entrada != Vector2.ZERO:
		top *= 1.75
		g.nave["energia"] -= 5.0 * d
	vel = vel.lerp(entrada * top, 1.0 - exp(-d * (2.6 if entrada != Vector2.ZERO else 1.3)))
	pos += vel * d
	if pos.length() > limite:                  # La orilla del sistema te regresa con suavidad
		vel -= pos.normalized() * (pos.length() - limite) * 6.0 * d
		pos = pos.limit_length(limite + 24.0)
	if entrada.length() > 0.2:
		mira = _girar(mira, entrada.normalized(), d * 8.0)
	elif fuego and not blanco.is_empty():
		mira = _girar(mira, (blanco["p"] - pos).normalized(), d * 7.0)
	var m := g.parte("escudo")
	if _sin_golpe > 4.0 and escudo < m:
		escudo = minf(escudo + m * 0.22 * d, m)


static func _girar(a: Vector2, b: Vector2, k: float) -> Vector2:
	return Vector2.from_angle(lerp_angle(a.angle(), b.angle(), 1.0 - exp(-k)))


func cargando() -> bool:
	return g.viva(g.aqui) and pos.length() < R_CARGA and g.nave["energia"] < g.energia_max()


func _luz(d: float) -> void:
	if g.nave["energia"] < g.energia_max() * 0.6:                 # Nunca quedarse varado: de lejos también llega un poco de luz
		g.nave["energia"] += 1.6 * d
	if not g.viva(g.aqui):
		return
	var r := pos.length()
	var e: Dictionary = g.estrellas[g.aqui]
	if r < R_CARGA:
		g.nave["energia"] = minf(g.nave["energia"] + 15.0 * D.ESTRELLAS[e["tipo"]]["carga"] * clampf(e["luz"] / 100.0, 0.3, 1.0) * d, g.energia_max())
		if _sin_golpe > 3.0:                     # La nave está viva: con luz se cura, despacio
			g.nave["vida"] = minf(g.nave["vida"] + g.vida_max() * 0.018 * d, g.vida_max())
	if r < R_QUEMA:
		vel += pos.normalized() * 260.0 * d
		if _toca <= 0.0:
			_toca = 0.5
			herir(5.0, Vector2.ZERO)


# ==================== Disparos ====================
func _elegir_blanco() -> Dictionary:
	var mejor := {}
	var v := 1e9
	for e in enemigos:
		var u: Vector2 = e["p"] - pos
		var l := u.length()
		if l > ALCANCE_TIRO + e["radio"]:
			continue
		var k := l + absf(mira.angle_to(u)) * 55.0 + (70.0 if e["t"] == "roca" else 0.0)
		if k < v:
			v = k
			mejor = e
	return mejor


func _disparar(d: float) -> void:
	_recarga -= d
	blanco = _elegir_blanco()
	if not fuego or _recarga > 0.0:
		return
	_recarga = 0.21
	var u := mira
	if not blanco.is_empty():                  # Apunta solo: con un dedo en la palanca nadie atina
		var t: float = pos.distance_to(blanco["p"]) / 230.0
		u = (blanco["p"] + blanco["v"] * t - pos).normalized()
	_tiro(pos + u * R_NAVE, u * 230.0, g.dano(), true)
	eventos.append({"e": "tiro", "p": pos + u * R_NAVE})


func _tiro(p: Vector2, v: Vector2, dano: float, mio: bool, queda := 0.62) -> void:
	tiros.append({"p": p, "v": v, "dano": dano, "mio": mio, "queda": queda})


func _tiros(d: float) -> void:
	var i := tiros.size() - 1
	while i >= 0:
		var t: Dictionary = tiros[i]
		t["p"] += t["v"] * d
		t["queda"] -= d
		var fuera: bool = t["queda"] <= 0.0
		if t["mio"]:
			for e in enemigos:
				if e["p"].distance_squared_to(t["p"]) < pow(e["radio"] + 3.0, 2.0):
					lastimar(e, t["dano"], t["v"].normalized())
					fuera = true
					break
		elif not caida:
			if pos.distance_squared_to(t["p"]) < pow(R_NAVE + 1.5, 2.0):
				herir(t["dano"], t["v"].normalized())
				fuera = true
			elif brote != Vector2.INF and brote.distance_squared_to(t["p"]) < 100.0:
				_morder_brote(t["dano"] * 0.25)
				fuera = true
			else:
				for x in escoltas:
					if x["fuera"] <= 0.0 and x["p"].distance_squared_to(t["p"]) < 36.0:
						_herir_escolta(x, t["dano"])
						fuera = true
						break
		if fuera:
			tiros.remove_at(i)
		i -= 1


func lastimar(e: Dictionary, dano: float, u := Vector2.ZERO) -> void:
	if e["vida"] <= 0.0:
		return
	e["vida"] -= dano
	e["golpe"] = 1.0
	e["v"] += u * (40.0 if e["t"] not in ["madre", "capullo", "roca"] else 4.0)
	eventos.append({"e": "pega", "p": e["p"]})
	if e["vida"] > 0.0:
		return
	enemigos.erase(e)
	eventos.append({"e": "muere", "p": e["p"], "t": e["t"]})
	if e["t"] == "roca":
		for k in randi_range(1, 2):
			_soltar(e["p"], ["metal", "metal", "hielo", "hielo", "cristal"].pick_random() if randf() < 0.75 else "lumen", 1)
		return
	matadas += 1
	var n: int = D.ENEMIGOS[e["t"]]["lumen"]
	while n > 0:
		var c := mini(n, 2 if e["t"] != "madre" else 15)
		_soltar(e["p"], "lumen", c)
		n -= c
	if e["t"] == "remora" and randf() < 0.6:
		_soltar(e["p"], D.BIENES.pick_random(), 1)
	if e["t"] == "capullo":
		_soltar(e["p"], "esporas", 1)
	# Lo que ya mataste no regresa aunque te vayas a la mitad
	if oleada < 0.0 and _total > 0.0:
		var s: Dictionary = g.estrellas[g.aqui]
		if que_hay == "polillas" and not e.has("nueva"):
			s["plaga"] = maxf(s["plaga"] - 0.9 * _plaga0 * e["max"] / _total, 0.2)
		elif que_hay == "remoras":
			s["piratas"] = maxf(s["piratas"] - 1.0, 0.2)


func _soltar(p: Vector2, que: String, n: int) -> void:
	sueltos.append({"p": p, "v": Vector2.from_angle(randf() * TAU) * randf_range(10, 45), "que": que, "n": n, "queda": 22.0})


func _sueltos(d: float) -> void:
	var i := sueltos.size() - 1
	while i >= 0:
		var s: Dictionary = sueltos[i]
		s["p"] += s["v"] * d
		s["v"] *= 1.0 - minf(d * 1.6, 1.0)
		s["queda"] -= d
		var l: float = s["p"].distance_to(pos)
		var cabe: bool = s["que"] == "lumen" or g.cargado() < g.bodega()
		if l < 46.0 and cabe:
			s["p"] = s["p"].move_toward(pos, (150.0 - l * 2.0) * d)
		if l < R_NAVE + 4.0 and cabe:
			if s["que"] == "lumen":
				g.nave["lumen"] += s["n"]
			else:
				g.guardar_carga(s["que"], s["n"])
			eventos.append({"e": "junta", "p": s["p"], "que": s["que"], "n": s["n"]})
			s["queda"] = 0.0
		if s["queda"] <= 0.0:
			sueltos.remove_at(i)
		i -= 1


# ==================== Daño ====================
func herir(dano: float, u: Vector2) -> void:
	if caida or escondida > 0.0 and u != Vector2.ZERO and randf() < 0.7:
		return
	_sin_golpe = 0.0
	var a := minf(escudo, dano)
	escudo -= a
	dano -= a
	g.nave["vida"] -= dano
	vel += u * 45.0
	eventos.append({"e": "herida", "p": pos, "escudo": dano <= 0.0})
	if g.nave["vida"] <= 0.0:
		g.nave["vida"] = 0.0
		caida = true
		eventos.append({"e": "cae", "p": pos})


func _herir_escolta(x: Dictionary, dano: float) -> void:
	x["vida"] -= dano
	if x["vida"] <= 0.0:
		x["fuera"] = 16.0                          # Se retira a curarse y regresa
		x["vida"] = 40.0
		eventos.append({"e": "muere", "p": x["p"], "t": "escolta"})


func _morder_brote(dano: float) -> void:
	brote_vida = maxf(brote_vida - dano, 0.0)
	eventos.append({"e": "brote", "p": brote})


func usar_don() -> bool:
	if Especie.don == "" or espera_don > 0.0 or caida:
		return false
	espera_don = Datos.DONES[Especie.don]["espera"]
	match Especie.don:
		"destello":
			for e in enemigos:
				if e["p"].distance_to(pos) < 120.0:
					e["aturdido"] = 1.2 if e["t"] == "madre" else 3.2
		"esporas":
			escondida = 4.5
			g.nave["vida"] = minf(g.nave["vida"] + g.vida_max() * 0.15, g.vida_max())
		"remolino":
			remolino = 2.4
		"descarga":
			for e in enemigos.duplicate():
				if e["p"].distance_to(pos) < 92.0:
					lastimar(e, 22.0 + g.dano() * 3.0, (e["p"] - pos).normalized())
					e["aturdido"] = 0.8
	eventos.append({"e": "don", "p": pos})
	return true


# ==================== Compañía ====================
func _escoltas(d: float) -> void:
	for k in escoltas.size():
		var x: Dictionary = escoltas[k]
		if x["fuera"] > 0.0:
			x["fuera"] -= d
			x["p"] = pos - mira * 30.0
			continue
		var lado := -1.0 if k % 2 == 0 else 1.0
		var meta := pos - mira * (14.0 + 6.0 * k) + mira.orthogonal() * lado * (13.0 + 3.0 * k)
		var presa := {}
		var v := 110.0
		for e in enemigos:
			if e["t"] != "roca" and e["p"].distance_to(x["p"]) < v:
				v = e["p"].distance_to(x["p"])
				presa = e
		if not presa.is_empty() and x["p"].distance_to(pos) < 120.0:
			meta = presa["p"] + (x["p"] - presa["p"]).normalized() * 46.0
		x["v"] = x["v"].lerp((meta - x["p"]).limit_length(40.0) * 3.0, 1.0 - exp(-d * 4.0)).limit_length(g.velocidad() * 1.2)
		x["p"] += x["v"] * d
		x["recarga"] -= d
		if not presa.is_empty():
			x["dir"] = _girar(x["dir"], (presa["p"] - x["p"]).normalized(), d * 8.0)
			if x["recarga"] <= 0.0 and v < 100.0:
				x["recarga"] = 0.55
				_tiro(x["p"], x["dir"] * 220.0, 5.0 + g.ciclo * 0.015, true, 0.5)
		elif x["v"].length() > 8.0:
			x["dir"] = _girar(x["dir"], x["v"].normalized(), d * 8.0)


# ==================== Enemigos ====================
## A quién va: la nave, una escolta cercana o el brote.
func _presa(e: Dictionary) -> Vector2:
	var a := pos
	var d := pos.distance_to(e["p"]) if escondida <= 0.0 and not caida else 1e9
	for x in escoltas:
		if x["fuera"] <= 0.0 and x["p"].distance_to(e["p"]) < d * 0.7:
			a = x["p"]
			d = a.distance_to(e["p"])
	if brote != Vector2.INF and d > (85.0 if e["fase"] < 4.0 else 40.0):
		return brote
	return a if d < 1e8 else Vector2.INF


func _enemigos(d: float) -> void:
	for e in enemigos.duplicate():
		e["golpe"] = maxf(e["golpe"] - d * 6.0, 0.0)
		e["fase"] = e["fase"] if brote != Vector2.INF else fposmod(e["fase"] + d * 2.0, TAU)
		var t: String = e["t"]
		if remolino > 0.0 and not t in ["madre", "roca", "capullo"] and e["p"].distance_to(pos) < 130.0:
			e["v"] = e["v"].lerp((pos - e["p"]).normalized() * 70.0, 1.0 - exp(-d * 6.0))
			e["p"] += e["v"] * d
			e["vida"] -= 14.0 * d
			if e["vida"] <= 0.0:
				e["vida"] = 0.1
				lastimar(e, 1.0)
			continue
		if t == "roca":
			e["p"] = e["p"].rotated(0.016 * d) + e["v"] * d
			e["v"] *= 1.0 - minf(d, 1.0)
			_chocar(e, 5.0)
			continue
		if e["aturdido"] > 0.0:
			e["aturdido"] -= d
			e["v"] *= 1.0 - minf(d * 3.0, 1.0)
			e["p"] += e["v"] * d
			continue
		e["espera"] -= d
		match t:
			"polilla": _polilla(e, d)
			"capullo": _capullo(e)
			"madre": _madre(e, d)
			_: _tirador(e, d)
		e["p"] += e["v"] * d
		_chocar(e, D.ENEMIGOS[t]["dano"] if t != "capullo" else 4.0)


func _chocar(e: Dictionary, dano: float) -> void:
	if _toca <= 0.0 and e["p"].distance_to(pos) < e["radio"] + R_NAVE - 1.0 and escondida <= 0.0:
		_toca = 0.45
		var u: Vector2 = (pos - e["p"]).normalized()
		herir(dano * dureza(), u)
		e["v"] -= u * 90.0
		if e["t"] != "madre":
			lastimar(e, 6.0 + 4.0 * g.rasgo("espinas"), -u)


func _polilla(e: Dictionary, d: float) -> void:
	var a := _presa(e)
	var vel_m: float = D.ENEMIGOS["polilla"]["vel"] * (1.0 + g.ciclo * 0.0008)
	var meta := Vector2.ZERO
	if brote == Vector2.INF and (a == Vector2.INF or a.distance_to(e["p"]) > 165.0):      # Tranquilas, rondan la luz
		var r: float = e["p"].length()
		meta = e["p"].rotated(PI * 0.5).normalized() * vel_m * 0.35 - e["p"].normalized() * (r - 75.0) * 0.4
	else:
		var u: Vector2 = a - e["p"]
		meta = u.normalized().rotated(sin(tiempo * 3.0 + e["max"] + e["fase"]) * 0.75) * vel_m
		if a == brote and u.length() < 12.0:
			_morder_brote(1.7 * d)
			meta = Vector2.from_angle(e["fase"] + tiempo * 4.0) * 20.0
	e["v"] = e["v"].lerp(meta, 1.0 - exp(-d * 3.0))
	if e["v"].length() > 4.0:
		e["dir"] = _girar(e["dir"], e["v"].normalized(), d * 9.0)


## Escupidoras, rémoras y guardias: se acercan, dan vueltas y tiran.
func _tirador(e: Dictionary, d: float) -> void:
	var a := _presa(e)
	var dd: Dictionary = D.ENEMIGOS[e["t"]]
	var lejos: float = {"escupidora": 74.0, "remora": 52.0, "guardia": 62.0}[e["t"]]
	if a == Vector2.INF or (a.distance_to(e["p"]) > 185.0 and brote == Vector2.INF):
		e["v"] = e["v"].lerp(Vector2.from_angle(e["fase"]) * 14.0, 1.0 - exp(-d * 2.0))
		return
	var u: Vector2 = a - e["p"]
	var l := u.length()
	u /= maxf(l, 0.1)
	var gira := 1.0 if int(e["max"] * 10.0 + e["radio"]) % 2 == 0 else -1.0
	var meta: Vector2 = (u * clampf((l - lejos) / 20.0, -1.0, 1.0) + u.orthogonal() * gira * 0.65) * dd["vel"]
	e["v"] = e["v"].lerp(meta, 1.0 - exp(-d * 2.6))
	e["dir"] = _girar(e["dir"], u, d * 6.0)
	if e["espera"] <= 0.0 and l < 125.0:
		e["espera"] = {"escupidora": 2.2, "remora": 1.5, "guardia": 1.35}[e["t"]] * randf_range(0.85, 1.2)
		_tiro(e["p"] + u * e["radio"], u.rotated(randf_range(-0.1, 0.1)) * 116.0, dd["dano"] * dureza(), false, 1.6)
		eventos.append({"e": "escupe", "p": e["p"]})


func _capullo(e: Dictionary) -> void:
	e["v"] *= 0.9
	if e["espera"] <= 0.0 and vivos() < 22:
		e["espera"] = 6.5
		if e["p"].distance_to(pos) < 240.0:
			var h := _poner("polilla", e["p"] + Vector2.from_angle(randf() * TAU) * 10.0)
			h["nueva"] = true
			eventos.append({"e": "nace", "p": e["p"]})


func _madre(e: Dictionary, d: float) -> void:
	var u: Vector2 = pos - e["p"]
	var l := u.length()
	var furia: float = 1.0 - e["vida"] / e["max"]
	e["v"] = e["v"].lerp((u.normalized() if l > 70.0 else u.normalized().orthogonal()) * D.ENEMIGOS["madre"]["vel"] * (1.0 + furia * 0.9), 1.0 - exp(-d * 1.5))
	e["dir"] = _girar(e["dir"], u.normalized(), d * 2.5)
	if e["espera"] <= 0.0 and l < 230.0:
		e["paso"] = int(e.get("paso", 0)) + 1
		e["espera"] = 2.5 - furia * 0.9
		match e["paso"] % 3:
			0:                                     # Corona de polvo, con un hueco para pasar
				var hueco := randi() % 14
				for k in 14:
					if k != hueco and k != (hueco + 1) % 14:
						_tiro(e["p"], Vector2.from_angle(TAU * k / 14.0) * 78.0, 13.0, false, 2.6)
			1:
				for k in 3 + int(furia * 3.0):
					_tiro(e["p"] + u.normalized() * 18.0, u.normalized().rotated((k - 1.5) * 0.2) * 120.0, 11.0, false, 1.8)
			2:
				if vivos() < 12:
					for k in 2 + int(furia * 2.0):
						_poner("polilla", e["p"] + Vector2.from_angle(randf() * TAU) * 24.0)
		eventos.append({"e": "madre", "p": e["p"]})


# ==================== El final: cuidar el brote ====================
func empezar_final(donde: Vector2, dura := 75.0) -> void:
	brote = donde
	brote_vida = 100.0
	oleada = dura
	_sale = 1.5
	pelea = true
	que_hay = "final"


func _defender(d: float) -> void:
	brote = lugar(g.estrellas[g.aqui]["planetas"][0])
	brote_vida = minf(brote_vida + 0.8 * d, 100.0)          # Se rehace despacio
	oleada -= d
	_sale -= d
	if oleada <= 0.0:
		oleada = -1.0
		brote = Vector2.INF
		for e in enemigos.duplicate():
			if e["t"] != "roca":
				eventos.append({"e": "muere", "p": e["p"], "t": e["t"]})
				enemigos.erase(e)
		pelea = false
		eventos.append({"e": "brote_vive"})
		return
	if brote_vida <= 0.0:
		oleada = -1.0
		brote = Vector2.INF
		pelea = false
		for e in enemigos.duplicate():
			if e["t"] != "roca":
				enemigos.erase(e)
		eventos.append({"e": "brote_muere"})
		return
	if _sale <= 0.0 and vivos() < 18:
		_sale = 4.2
		var u := Vector2.from_angle(randf() * TAU)
		var p := brote + u * 210.0
		for k in 4:
			_poner("polilla", p + Vector2.from_angle(randf() * TAU) * 18.0)
		if randf() < 0.55:
			_poner("escupidora", p)
