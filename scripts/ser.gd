class_name Ser
extends RefCounted
## Un habitante del mar. Piensa unas 5 veces por segundo y se mueve en cada cuadro.

var datos: Dictionary
var modo := "pastor"
var cuerpo: Cuerpo
var pos: Vector2
var dir := Vector2.RIGHT
var quiere := Vector2.RIGHT
var radio := 4.0
var vel := 30.0
var prisa := 1.0
var vida := 30.0
var grupo := 0
var aturdido := 0.0
var miedo := 0.0
var presa: Ser = null
var tras_jugador := false
var mordio := false               ## Alcanzó a morder al jugador en esta persecución
var alfa := false                 ## Crece a la par del jugador: siempre es peligroso
var fuerza := 4.8                 ## Segundos que aguanta persiguiendo
var descanso := 0.0
var pensar := 0.0
var espera_mordida := 0.0
var fantasma := false             ## Atraviesa la roca
var muerto := false


func _init(dt: Dictionary, p: Vector2, g := 0) -> void:
	datos = dt
	modo = dt["modo"]
	pos = p
	grupo = g
	radio = randf_range(dt["radio"][0], dt["radio"][1])
	vel = dt["vel"] * randf_range(0.9, 1.1)
	vida = radio * 8.0
	dir = Vector2.from_angle(randf() * TAU)
	quiere = dir
	var genes: Dictionary = dt["genes"].duplicate()
	genes["tono"] = fposmod(genes["tono"] + randf_range(-0.025, 0.025), 1.0)
	cuerpo = Cuerpo.new(genes, radio, p, dir)
	pensar = randf() * 0.2


func volver_alfa(r_jugador: float) -> void:
	alfa = true
	radio = maxf(radio, minf(r_jugador, Datos.RADIO_MAX) * randf_range(Datos.ALFA_TAMANO[0], Datos.ALFA_TAMANO[1]))
	vel = maxf(vel, Especie.velocidad() * 0.86)
	vida = radio * 10.0
	var g: Dictionary = cuerpo.genes
	g["alfa"] = 1
	g["espinas"] = int(g.get("espinas", 0)) + 1
	cuerpo.cambiar(g, radio)
	cuerpo.colocar(pos, dir)


func razonar(o: Oceano) -> void:
	var j := o.pos
	var dj := pos.distance_to(j)
	prisa = 1.0
	if modo == "medusa":
		quiere = Vector2(sin(o.tiempo * 0.3 + grupo), -0.55 if sin(o.tiempo * 0.21 + grupo * 1.7) > 0.0 else 0.4)
		return
	# Vagar
	quiere = quiere.rotated(randf_range(-0.5, 0.5))
	quiere.y *= 0.92

	if modo == "cazador":
		if _cazar(o, dj):
			return
	else:
		# Huir de quien se lo pueda comer
		var susto := Vector2.ZERO
		var alerta := 34.0 + 46.0 * Especie.fiereza()
		if not o.oculto() and Especie.puede_comer(radio) and dj < alerta + o.radio:
			if modo == "cardumen" and Especie.nivel("linterna") > 0 and dj > 26.0 + o.radio and not o.impulsando:
				susto -= (pos - j).normalized() * 0.6        # El señuelo los atrae
			elif Especie.fiereza() > 0.2:
				susto += (pos - j).normalized() * 1.5
		for e in o.seres:
			if e.modo == "cazador" and e.radio * 0.8 > radio:
				var t := pos.distance_to(e.pos)
				if t < 46.0 + e.radio:
					susto += (pos - e.pos) / maxf(t, 1.0)
		if susto != Vector2.ZERO:
			quiere = susto.normalized()
			prisa = 1.25 if susto.length() > 0.7 else 1.0
		elif modo == "cardumen":
			_agruparse(o, dj)
	_evitar_roca(o)


func _agruparse(o: Oceano, dj: float) -> void:
	var centro := Vector2.ZERO
	var rumbo := Vector2.ZERO
	var aparte := Vector2.ZERO
	var n := 0
	for e in o.seres:
		if e != self and e.grupo == grupo and e.modo == modo:
			var t := pos.distance_to(e.pos)
			if t < 80.0:
				centro += e.pos
				rumbo += e.dir
				n += 1
				if t < radio * 3.5:
					aparte += (pos - e.pos) / maxf(t, 1.0)
	if n > 0:
		quiere += (centro / n - pos).normalized() * 0.5 + rumbo / n * 0.6 + aparte * 0.8
	# Con una especie pacífica, los cardúmenes la acompañan.
	if Especie.fiereza() <= 0.2 and dj < 130.0 and dj > 30.0:
		quiere += (o.pos - pos).normalized() * 0.7
	quiere = quiere.normalized()


func _cazar(o: Oceano, dj: float) -> bool:
	if descanso > 0.0:
		return false
	var vista := 78.0 + radio * 3.6
	# ¿El jugador?
	var puede := o.radio < radio * 0.95 and not o.oculto() and o.viva
	var vista_j := vista * Especie.factor_deteccion() * (1.5 if tras_jugador else 1.0)
	if puede and dj < vista_j and miedo <= 0.0:
		if not tras_jugador:
			tras_jugador = true
			mordio = false
			o.aviso_peligro(self)
		quiere = (o.pos + o.velocidad * 0.25 - boca()).normalized()
		prisa = 1.5
		presa = null
		return true
	if tras_jugador:
		soltar(o)
	# ¿Otra presa?
	if presa and (presa.muerto or pos.distance_to(presa.pos) > vista * 1.3):
		presa = null
	if not presa:
		var mejor := vista * 0.8
		for e in o.seres:
			if e.modo != "cazador" and e.radio < radio * 0.75:
				var t := pos.distance_to(e.pos)
				if t < mejor:
					mejor = t
					presa = e
	if presa:
		quiere = (presa.pos - pos).normalized()
		prisa = 1.3
	return false


func boca() -> Vector2:
	return cuerpo.boca_en()


func soltar(o: Oceano) -> void:
	if tras_jugador and not mordio and not muerto:
		o.escapo(self)
	tras_jugador = false
	presa = null
	descanso = randf_range(2.0, 3.6)
	fuerza = randf_range(4.0, 5.6)


func _evitar_roca(o: Oceano) -> void:
	if fantasma:
		return
	var v := o.mundo.roca_en(pos + dir * (radio + 18.0))
	if v > 0.42:
		quiere = (quiere + o.mundo.salida(pos + dir * (radio + 10.0)) * 2.2 * (v + 0.3)).normalized()
	if pos.y < 34.0 + radio:
		quiere.y = absf(quiere.y)


func mover(o: Oceano, delta: float) -> void:
	espera_mordida -= delta
	miedo -= delta
	descanso -= delta
	if aturdido > 0.0:
		aturdido -= delta
		cuerpo.mover(pos, dir, delta, 0.0)
		return
	pensar -= delta
	if pensar <= 0.0:
		pensar = 0.2
		razonar(o)
		if tras_jugador or (modo == "cazador" and presa):
			_evitar_roca(o)
	if miedo > 0.0:
		quiere = (pos - o.pos).normalized()
		prisa = 1.5
	if tras_jugador or presa:
		fuerza -= delta
		if fuerza <= 0.0:
			soltar(o)
	var giro := 3.2 if modo != "cazador" else 2.6
	if quiere.length_squared() > 0.01:
		dir = dir.slerp(quiere.normalized(), minf(giro * delta * (1.0 + prisa * 0.4), 1.0)).normalized()
	var rap := vel * prisa
	if modo == "medusa":
		rap = vel * (0.3 + maxf(0.0, sin(cuerpo.fase)) * 1.8)
		pos += quiere * rap * delta
		dir = Vector2.UP
	else:
		pos += dir * rap * delta
	if not fantasma:
		pos = o.mundo.corregir(pos, minf(radio, 12.0))
	else:
		pos = pos.clamp(Vector2(60, Mundo.ALTO_ZONA * 3 + 90), Vector2(Mundo.ANCHO - 60, Mundo.ALTO - 50))
	cuerpo.mover(pos, dir, delta, rap if modo != "medusa" else 8.0)
	var cerca_presa := tras_jugador or (presa and pos.distance_to(presa.pos) < radio * 4.0)
	cuerpo.boca = move_toward(cuerpo.boca, (0.6 + 0.4 * sin(cuerpo.fase * 1.4)) if cerca_presa else 0.0, delta * 5.0)
