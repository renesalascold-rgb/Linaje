class_name Aldeano
extends RefCounted
## Todo el que se mueve en la comarca: tu gente, los clanes, las presas y las fieras.

const TUYO := 0                       ## bando: 0 tuyo, 1 a 7 clanes, 8 presas, 9 fieras

var bando := 0
var oficio := "libre"                 ## tuyos: libre, recolector, lenador, cantero, guerrero, cantor, guardian
var pos := Vector2.ZERO               ## clanes: vecino, saqueador. Otros: presa, fiera
var radio := 3.2
var vida := 30.0
var vida_max := 30.0
var dano := 5.0
var vel := 35.0
var cuerpo: CuerpoArriba
var ser := [-1, -1]                   ## De dónde salen sus genes: FAUNA_TIERRA[zona][idx], o -1 si es de tu especie
var muerto := false
var alfa := false

var tarea := ""
var nodo = null                       ## Recurso que está trabajando (Dictionary)
var obra = null                       ## Edificio en el que está (Dictionary)
var rival: Aldeano = null
var carga := ""
var cuanto := 0.0
var reloj := 0.0
var espera := 0.0
var pensar := 0.0
var lugar := 0.0                      ## Ángulo propio alrededor del fuego
var botin := 0.0
var destino := -1                     ## Saqueadores: -1 va por ti; si no, por ese aliado tuyo
var furia := 0.0                      ## Segundos que lleva destruyendo
var sin_camino := 0.0

var _camino := PackedVector2Array()
var _i := 0
var _meta := Vector2.INF
var _rapidez := 0.0
var _hacia := Vector2.DOWN


func _init(genes: Dictionary, r: float, p: Vector2, b := 0, of := "libre") -> void:
	bando = b
	oficio = of
	radio = r
	pos = p
	lugar = randf() * TAU
	pensar = randf() * 0.4
	cuerpo = CuerpoArriba.new(CuerpoArriba.simple(genes), r)
	cuerpo.poner(p, Vector2.from_angle(randf() * TAU))


func tuyo() -> bool:
	return bando == TUYO


# --- Moverse ---
func ir(o, p: Vector2) -> void:
	if _meta.distance_to(p) < 7.0 and (_i < _camino.size() or pos.distance_to(p) < 8.0):
		return
	_meta = p
	_camino = o.comarca.camino(pos, p)
	_i = 0
	sin_camino = 0.0 if not _camino.is_empty() else 3.0


func quieto() -> void:
	_camino = PackedVector2Array()
	_i = 0
	_meta = Vector2.INF


func llego(d := 5.0) -> bool:
	return _meta != Vector2.INF and (pos.distance_to(_meta) < d or (_i >= _camino.size() and not _camino.is_empty()))


func _avanzar(o, delta: float, f: float) -> void:
	_rapidez = 0.0
	if _i >= _camino.size():
		return
	var v := _camino[_i] - pos
	var paso: float = vel * f * delta
	if v.length() <= maxf(paso, 2.0):
		pos = _camino[_i] if v.length() <= paso else pos + v
		_i += 1
	else:
		pos += v.normalized() * paso
	_hacia = v
	_rapidez = vel * f


func mirar(p: Vector2) -> void:
	_hacia = p - pos


# --- Cada cuadro ---
func vivir(o, delta: float) -> void:
	espera -= delta
	reloj -= delta
	sin_camino -= delta
	pensar -= delta
	cuerpo.baile = move_toward(cuerpo.baile, 0.0, delta * 3.0)
	if pensar <= 0.0:
		pensar = 0.3 if tuyo() or rival else 0.5
		_decidir(o)
	var f := 1.0
	match tarea:
		"trabaja": _trabajar(o, delta)
		"obra": _construir(o, delta)
		"canta", "velada":
			if llego(6.0) or _camino.is_empty():
				cuerpo.baile = 1.0
				mirar(o.comarca.hogar)
		"pelea": _pelear(o)
		"huye": f = 1.35
	if tarea == "pelea":
		f = 1.2
	if carga != "":
		f *= 0.88
	_avanzar(o, delta, f)
	cuerpo.trabajo = fposmod(cuerpo.trabajo + delta * 1.5, 1.0) if tarea in ["trabaja", "obra", "canta"] and _rapidez == 0.0 else cuerpo.trabajo
	cuerpo.carga = carga
	cuerpo.andar(pos, _hacia, delta, _rapidez)


func _decidir(o) -> void:
	if rival and (rival.muerto or rival.pos.distance_to(pos) > 190.0):
		rival = null
		if tarea == "pelea":
			tarea = ""
	match oficio:
		"guerrero", "guardian": _de_guerrero(o)
		"vecino": _de_vecino(o)
		"saqueador": _de_saqueador(o)
		"fiera": _de_fiera(o)
		"presa": _de_presa(o)
		_:
			if not _asustado(o):
				_de_trabajo(o)


## La gente sin armas corre al fuego si un enemigo se acerca.
func _asustado(o) -> bool:
	var e: Aldeano = o.enemigo_cerca(pos, 60.0, TUYO)
	if not e or pos.distance_to(o.comarca.hogar) < 26.0:
		if tarea == "huye":
			tarea = ""
		if e and espera <= 0.0 and e.pos.distance_to(pos) < 14.0:
			rival = e                        # Acorralado: se defiende
			tarea = "pelea"
		return tarea == "pelea" and rival != null
	soltar_nodo()
	tarea = "huye"
	ir(o, o.comarca.hogar + (pos - o.comarca.hogar).normalized() * 16.0)
	return true


func soltar_nodo() -> void:
	if nodo != null:
		nodo["quien"] = maxi(int(nodo.get("quien", 0)) - 1, 0)
		nodo = null
	if obra != null:
		obra["manos"] = maxi(int(obra.get("manos", 0)) - 1, 0)
		obra = null


func cambiar_oficio(n: String) -> void:
	soltar_nodo()
	rival = null
	tarea = ""
	oficio = n
	cuerpo.herramienta = {"recolector": "canasta", "lenador": "hacha", "cantero": "pico", "guerrero": "lanza", "cantor": "tambor", "guardian": ""}.get(n, "")
	pensar = 0.0


# --- Trabajo ---
func _de_trabajo(o) -> void:
	if tarea in ["trabaja", "obra"] and (nodo != null or obra != null):
		return
	if tarea == "lleva":
		if llego(15.0):
			o.entregar(self)
			tarea = ""
		else:
			ir(o, o.deposito(pos))
			return
	if carga != "":
		tarea = "lleva"
		ir(o, o.deposito(pos))
		return
	if tarea == "va" and nodo != null:
		if nodo.get("n", 1) <= 0 and not nodo.has("crece") or nodo.has("crece") and nodo["crece"] < 1.0:
			soltar_nodo()
			tarea = ""
		elif llego(14.0):
			quieto()
			tarea = "trabaja"
			mirar(nodo["p"])
			reloj = DatosTribu.OFICIOS[oficio]["tiempo"] / o.ritmo(oficio)
			return
		elif sin_camino > 0.0:
			nodo["vedado"] = o.tiempo + 60.0
			soltar_nodo()
			tarea = ""
		else:
			return
	if tarea == "va" and obra != null:
		if obra["hecho"] >= 1.0:
			soltar_nodo()
			tarea = ""
		elif llego(20.0):
			quieto()
			tarea = "obra"
			mirar(obra["p"])
			return
		else:
			return
	# De noche se juntan junto al fuego, salvo que les pidas trabajar
	if o.es_noche() and not o.trabajar_noche and oficio != "cantor":
		_a_la_velada(o)
		return
	if oficio == "cantor":
		_de_cantor(o)
		return
	var e = o.obra_para(self)
	if e != null:
		obra = e
		e["manos"] = int(e.get("manos", 0)) + 1
		tarea = "va"
		ir(o, e["p"] + (pos - e["p"]).normalized() * 17.0)
		return
	if oficio == "libre":
		tarea = "velada"
		if randf() < 0.12 or _meta == Vector2.INF:
			ir(o, o.comarca.hogar + Vector2.from_angle(randf() * TAU) * randf_range(26.0, 64.0))
		return
	var n = o.recurso_para(self)
	if n != null:
		nodo = n
		n["quien"] = int(n.get("quien", 0)) + 1
		tarea = "va"
		ir(o, n["p"] + (pos - n["p"]).normalized() * 9.0)
	else:
		_a_la_velada(o)


func _a_la_velada(o) -> void:
	tarea = "velada"
	lugar += 0.02
	ir(o, o.comarca.hogar + Vector2.from_angle(lugar) * Vector2(1.0, 0.8) * (25.0 + 9.0 * fposmod(lugar * 3.7, 2.0)))


func _de_cantor(o) -> void:
	if o.visita >= 0:
		tarea = "visita"
		ir(o, o.comarca.clanes[o.visita] + Vector2.from_angle(lugar) * 26.0)
		return
	tarea = "canta"
	var c: Vector2 = o.lugar_de_canto()
	ir(o, c + Vector2.from_angle(lugar) * Vector2(1.0, 0.75) * (23.0 if c == o.comarca.hogar else 13.0))


func _trabajar(o, _delta: float) -> void:
	if nodo == null:
		tarea = ""
		return
	if reloj > 0.0:
		return
	var d: Dictionary = DatosTribu.OFICIOS[oficio]
	carga = d["da"]
	cuanto = d["carga"] * o.carga_extra()
	if nodo.has("crece"):
		nodo["crece"] = 0.0
		cuanto = 10.0 * o.carga_extra()
	else:
		cuanto = o.comarca.tomar(nodo, roundi(cuanto), o.tiempo)
	if cuanto <= 0.0:
		carga = ""
	soltar_nodo()
	tarea = "lleva" if carga != "" else ""
	o.al_juntar(self)
	if carga != "":
		ir(o, o.deposito(pos))


func _construir(o, delta: float) -> void:
	if obra == null or obra["hecho"] >= 1.0:
		soltar_nodo()
		tarea = ""
		return
	o.avanzar_obra(obra, delta)


# --- Pelea ---
func _pelear(o) -> void:
	if not rival or rival.muerto:
		tarea = ""
		rival = null
		return
	var d := pos.distance_to(rival.pos)
	if d > radio + rival.radio + 4.0:
		if _meta.distance_to(rival.pos) > 9.0 or _i >= _camino.size():
			ir(o, rival.pos)
		return
	quieto()
	mirar(rival.pos)
	if espera <= 0.0:
		espera = randf_range(0.85, 1.15)
		cuerpo.trabajo = 0.1
		o.golpear(self, rival)


func _de_guerrero(o) -> void:
	if carga != "":
		tarea = "lleva"
		if pos.distance_to(o.deposito(pos)) < 17.0:
			o.entregar(self)
			tarea = ""
		else:
			ir(o, o.deposito(pos))
		return
	var enviado: bool = o.envio != Vector2.INF and oficio == "guerrero"
	var alcance := 95.0 if enviado else 130.0
	var e: Aldeano = o.enemigo_cerca(pos, alcance, TUYO)
	if not e and not enviado:
		e = o.enemigo_cerca(o.comarca.hogar, o.territorio() + 30.0, TUYO)
	if e:
		rival = e
		tarea = "pelea"
		return
	if enviado:
		tarea = "enviado"
		var lado := Vector2.from_angle(lugar) * (8.0 + 6.0 * fposmod(lugar, 2.0))
		ir(o, o.envio + lado)
		return
	if not o.es_noche() and oficio == "guerrero" and o.necesita_comida():
		var p: Aldeano = o.presa_cerca(pos)
		if p:
			rival = p
			tarea = "pelea"
			return
	# Ronda
	tarea = "ronda"
	if llego(8.0) or _meta == Vector2.INF or pos.distance_to(o.comarca.hogar) > o.territorio():
		lugar += randf_range(0.5, 1.0)
		ir(o, o.comarca.orilla(o.comarca.hogar + Vector2.from_angle(lugar) * o.territorio() * (0.62 if not o.es_noche() else 0.5)))


func _de_vecino(o) -> void:
	var k := bando - 1
	var casa: Vector2 = o.comarca.clanes[k]
	if o.clanes[k]["guerra"] or o.clanes[k]["cerco"] > 0.0 or (rival and o.mio(k)):
		var e: Aldeano = o.enemigo_cerca(casa, 120.0, bando)
		if e:
			rival = e
			tarea = "pelea"
			return
	if tarea == "pelea":
		tarea = ""
	if o.es_noche() or randf() < 0.10 or _meta == Vector2.INF:
		ir(o, o.comarca.orilla(casa + Vector2.from_angle(randf() * TAU) * randf_range(20.0, 34.0 if o.es_noche() else 72.0)))
	tarea = "vaga"


func _de_saqueador(o) -> void:
	var casa: Vector2 = o.comarca.clanes[bando - 1]
	if botin > 0.0 or vida < vida_max * 0.22:
		tarea = "huye"
		ir(o, casa)
		if pos.distance_to(casa) < 30.0:
			o.volvio_saqueador(self)
		return
	var e: Aldeano = o.enemigo_cerca(pos, 44.0, bando)
	if e and (e.oficio in ["guerrero", "guardian"] or randf() < 0.6):
		rival = e
		tarea = "pelea"
		return
	tarea = "ataca"
	if destino >= 0:                         # Va por un aliado tuyo: se planta junto a su fuego
		if not o.mio(destino):
			botin = 1.0
			return
		ir(o, o.comarca.clanes[destino] + Vector2.from_angle(lugar) * 24.0)
		return
	# Los clanes crecidos no solo roban: primero destruyen lo que encuentran
	if o.clanes[bando - 1]["nivel"] >= 2 and furia < 16.0:
		var b = null
		var t := 110.0
		for x in o.edificios:
			var q: float = x["p"].distance_to(pos) * (0.6 if x["tipo"] == "torre" else 1.0)
			if q < t:
				t = q
				b = x
		if b != null:
			if pos.distance_to(b["p"]) < 25.0:
				quieto()
				mirar(b["p"])
				furia += 0.5
				cuerpo.trabajo = 0.1
				o.golpear_edificio(self, b)
			else:
				ir(o, b["p"] + (pos - b["p"]).normalized() * 18.0)
			return
	var d: Vector2 = o.deposito(pos)
	ir(o, d + (pos - d).normalized() * 14.0)
	if pos.distance_to(d) < 22.0:
		botin = o.robar(self)


func _de_fiera(o) -> void:
	if not o.es_noche():
		tarea = "huye"
		if llego(12.0) or _meta == Vector2.INF:
			ir(o, o.comarca.orilla(pos + (pos - o.comarca.hogar).normalized() * 160.0))
		return
	var e: Aldeano = null
	var d := 260.0
	for a in o.gente:
		if not a.muerto and (not o.en_luz(a.pos) or a.pos.distance_to(pos) < 26.0):
			var t: float = a.pos.distance_to(pos)
			if t < d:
				d = t
				e = a
	if e:
		rival = e
		tarea = "pelea"
	else:
		if tarea == "pelea":
			tarea = ""
			rival = null
		if llego(10.0) or _meta == Vector2.INF or randf() < 0.08:      # Acecha en la orilla de la luz
			lugar += randf_range(-0.9, 0.9)
			ir(o, o.comarca.orilla(o.comarca.hogar + Vector2.from_angle(lugar) * (o.radio_luz() + 24.0)))
		tarea = "acecha"


func _de_presa(o) -> void:
	var e: Aldeano = null
	for a in o.gente:
		if a.oficio == "guerrero" and a.pos.distance_to(pos) < 48.0:
			e = a
	if e:
		tarea = "huye"
		ir(o, o.comarca.orilla(pos + (pos - e.pos).normalized().rotated(randf_range(-0.7, 0.7)) * 70.0))
	elif randf() < 0.16 or _meta == Vector2.INF:
		tarea = "vaga"
		ir(o, o.comarca.orilla(pos + Vector2.from_angle(randf() * TAU) * randf_range(15.0, 50.0)))
