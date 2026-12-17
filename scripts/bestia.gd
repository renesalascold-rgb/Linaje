class_name Bestia
extends Andante
## Un habitante de la tierra. Puede ser presa, social (se une a tu manada), volador, cazador o rapaz.

var datos: Dictionary
var zona := 0
var idx := 0
var modo := "pastor"
var cuerpo: CuerpoTierra
var radio := 5.0
var vel := 40.0
var vida := 30.0
var vida_max := 30.0
var grupo := 0
var alfa := false
var aliado := false
var muerto := false

var quiere := 0.0
var prisa := 1.0
var confianza := 0.0
var pulso := 0.0                      ## Su brillo: cantar cuando brilla convence más
var contra_jugador := false
var blanco: Bestia = null
var estado := ""                      ## "", "prepara" o "ataca"
var reloj := 0.0
var espera := 0.0                     ## Para volver a morder
var descanso := 0.0
var fuerza := 5.0
var miedo := 0.0
var enojo := 0.0
var aturdido := 0.0
var pensar := 0.0
var vuelo := Vector2.ZERO             ## A dónde quiere volar
var lejos_t := 0.0
var mordio := false
var llamado := 0.0                    ## Oyó el canto del árbol: viene por ti desde lejos


func _init(z: int, i: int, x: float, t: Terreno, g := 0, r := -1.0) -> void:
	zona = z
	idx = i
	datos = Datos.FAUNA_TIERRA[z][i]
	modo = datos["modo"]
	grupo = g
	radio = r if r > 0.0 else randf_range(datos["radio"][0], datos["radio"][1])
	vel = datos["vel"] * randf_range(0.92, 1.08)
	vida_max = radio * {"chico": 1.5, "pastor": 6.0, "volador": 1.5, "cazador": 8.5, "rapaz": 6.5}[modo]
	vida = vida_max
	pie = Vector2(x, t.suelo(x))
	cara = 1.0 if randf() < 0.5 else -1.0
	en_suelo = true
	pulso = randf() * TAU
	pensar = randf() * 0.2
	var gs: Dictionary = datos["genes"].duplicate()
	gs["tono"] = fposmod(gs["tono"] + randf_range(-0.03, 0.03), 1.0)
	cuerpo = CuerpoTierra.new(gs, radio)
	if vuela():
		pie.y -= randf_range(50.0, 90.0)
		en_suelo = false
		vuelo = pie
	cuerpo.parar(self, t)


func vuela() -> bool:
	return modo == "volador" or modo == "rapaz"

func caza() -> bool:
	return (modo == "cazador" or modo == "rapaz") and not aliado

func social() -> bool:
	return (modo == "pastor" or modo == "volador") and not aliado

func centro() -> Vector2:
	return pie - Vector2(0, cuerpo.alzada())

func brilla() -> bool:
	return sin(pulso) > 0.25

func umbral() -> float:
	return 2.6 + radio * 0.28


func volver_alfa(r_jugador: float) -> void:
	alfa = true
	radio = maxf(radio, r_jugador * randf_range(Datos.ALFA_TAMANO[0], Datos.ALFA_TAMANO[1]))
	vel = maxf(vel, Especie.paso_tierra() * 0.92)
	vida_max = radio * 10.0
	vida = vida_max
	var g := cuerpo.genes
	g["alfa"] = 1
	g["espinas"] = int(g.get("espinas", 0)) + 1
	cuerpo.cambiar(g, radio)


# --- Decisiones ---
func razonar(o: Tierra) -> void:
	var c := centro()
	var dj := c.distance_to(o.pos)
	prisa = 1.0
	if aliado:
		_acompanar(o, dj)
		return
	if vuela():
		_volar(o, dj)
		return
	if modo == "cazador" or enojo > 0.0:
		if _perseguir(o, dj):
			return
	# Vagar por ratos
	if randf() < 0.07:
		quiere = [-0.5, 0.0, 0.0, 0.5].pick_random()
	if modo == "cazador":
		if quiere == 0.0 and randf() < 0.1:
			quiere = 0.6 * cara
		return
	# Huir
	var susto := 0.0
	var temor := 22.0 + 80.0 * (1.0 - Especie.fama())
	if modo == "chico":
		temor += 22.0
	if o.viva and not o.oculto() and (miedo > 0.0 or dj < temor * Especie.factor_deteccion()):
		if modo == "chico" or miedo > 0.0 or Especie.fama() < 0.45:
			susto += signf(c.x - o.pos.x)
	for e in o.seres:
		if e.caza() and absf(e.pie.x - pie.x) < 70.0 + e.radio:
			susto += signf(pie.x - e.pie.x) * 1.5
	if susto != 0.0:
		quiere = signf(susto)
		prisa = 1.5
		if modo == "chico" and en_suelo and randf() < 0.5:
			saltar(130.0)
	elif social() and confianza > 0.5 and dj < 130.0:
		quiere = signf(o.pos.x - c.x) * 0.4 if dj > 40.0 else 0.0
		cara = signf(o.pos.x - c.x)


func _perseguir(o: Tierra, dj: float) -> bool:
	if descanso > 0.0 or estado != "":
		return estado != ""
	var vista := (110.0 + radio * 5.0 + 45.0 * o.noche) * (1.5 if contra_jugador else 1.0)
	if llamado > 0.0:
		vista = 600.0
	var mejor := INF
	blanco = null
	var antes := contra_jugador
	contra_jugador = false
	if o.viva and not o.oculto() and dj < vista * Especie.factor_deteccion() and miedo <= 0.0:
		mejor = dj * 0.75
		contra_jugador = true
	for e in o.seres:
		if e != self and not e.muerto and not e.caza() and e.radio < radio * 1.25 and (enojo <= 0.0 or e.aliado):
			var d := e.centro().distance_to(centro())
			if d < vista * 0.7 and d < mejor:
				mejor = d
				blanco = e
				contra_jugador = false
	if contra_jugador and not antes:
		mordio = false
		o.aviso_peligro()
	if antes and not contra_jugador and not mordio and not blanco:
		o.escapo(self)
	if not contra_jugador and not blanco:
		return false
	var a := o.pos if contra_jugador else blanco.centro()
	var dx := a.x - pie.x
	quiere = signf(dx) if absf(dx) > radio else 0.0
	cara = signf(dx) if dx != 0.0 else cara
	prisa = 1.0
	if en_suelo and espera <= 0.0 and absf(dx) < radio * 2.0 + 34.0 and absf(a.y - centro().y) < 60.0:
		estado = "prepara"
		reloj = 0.36
	elif en_suelo and a.y < centro().y - 34.0 and absf(dx) < 60.0 and randf() < 0.25:
		saltar(225.0)
	return true


func _acompanar(o: Tierra, dj: float) -> void:
	blanco = null
	var mejor := 125.0 if not vuela() else 150.0
	for e in o.seres:
		if e.muerto or e.aliado:
			continue
		if (e.caza() and (e.contra_jugador or (e.blanco and e.blanco.aliado))) or e == o.blanco:
			var d := e.centro().distance_to(o.pos)
			if d < mejor:
				mejor = d
				blanco = e
	var lugar := o.manada().find(self)
	var meta_x := o.andante.pie.x - o.andante.cara * (20.0 + 17.0 * lugar)
	if blanco:
		meta_x = blanco.pie.x
	if vuela():
		vuelo = Vector2(meta_x, (blanco.centro().y if blanco else o.pos.y - 34.0 - 8.0 * lugar) + sin(o.tiempo * 2.0 + lugar) * 5.0)
		return
	var dx := meta_x - pie.x
	var hueco := radio + 4.0 if blanco else 9.0
	quiere = clampf(dx / 22.0, -1.0, 1.0) if absf(dx) > hueco else 0.0
	prisa = maxf(1.0, Especie.paso_tierra() * 1.12 / vel) if dj > 40.0 or blanco else 1.0
	if en_suelo and not blanco and o.andante.en_suelo and o.pos.y < centro().y - 26.0 and randf() < 0.3:
		saltar(Especie.salto())


func _volar(o: Tierra, dj: float) -> void:
	var y0 := o.terreno.suelo(pie.x)
	if modo == "rapaz" and estado == "" and espera <= 0.0 and o.viva and not o.oculto() and miedo <= 0.0 and dj < (600.0 if llamado > 0.0 else 170.0 + 50.0 * o.noche) * Especie.factor_deteccion():
		if not contra_jugador:
			contra_jugador = true
			mordio = false
			o.aviso_peligro()
		vuelo = Vector2(o.pos.x - signf(o.pos.x - pie.x) * 46.0, o.pos.y - 66.0)
		if centro().distance_to(vuelo) < 34.0:
			estado = "prepara"
			reloj = 0.42
		return
	if contra_jugador and estado == "" and dj > 280.0:
		contra_jugador = false
		if not mordio:
			o.escapo(self)
	if randf() < 0.12 or absf(vuelo.x - pie.x) < 10.0:
		vuelo = Vector2(pie.x + randf_range(-110, 110), y0 - (randf_range(34, 74) if modo == "volador" else randf_range(80, 120)))
	if modo == "volador" and o.viva and dj < 20.0 + 46.0 * (1.0 - Especie.fama()) and confianza < 0.5:
		vuelo = pie + Vector2(signf(pie.x - o.pos.x) * 70.0, -40.0)
		prisa = 1.6
	elif confianza > 0.5 and dj < 120.0:
		vuelo = o.pos + Vector2(signf(pie.x - o.pos.x) * 26.0, -24.0)


# --- Cada cuadro ---
func vivir(o: Tierra, delta: float) -> void:
	espera -= delta
	miedo -= delta
	enojo -= delta
	descanso -= delta
	llamado -= delta
	pulso += delta * 3.1
	confianza = maxf(confianza - delta * 0.10, 0.0)
	if aliado:
		vida = minf(vida + delta * vida_max * 0.02, vida_max)
	if aturdido > 0.0:
		aturdido -= delta
		estado = ""
		if vuela():
			v = v.lerp(Vector2(0, 30), delta * 4.0)
			pie += v * delta
			pie.y = minf(pie.y, o.terreno.suelo(pie.x) - 4.0)
		else:
			caminar(o.terreno, 0.0, vel, delta)
		cuerpo.andar(self, o.terreno, delta)
		return
	pensar -= delta
	if pensar <= 0.0:
		pensar = 0.15
		razonar(o)
	if estado == "prepara":
		reloj -= delta
		quiere = 0.0
		cuerpo.boca = 1.0
		if reloj <= 0.0:
			_lanzarse(o)
	elif estado == "ataca":
		reloj -= delta
		if _tocar(o) or reloj <= 0.0 or (en_suelo and reloj < 0.4):
			estado = ""
	elif aliado and blanco and espera <= 0.0 and not blanco.muerto and centro().distance_to(blanco.centro()) < radio + blanco.radio + 10.0:
		espera = 1.1
		cuerpo.boca = 1.0
		o.herir(blanco, radio * 0.72 * (1.0 + 0.25 * Especie.nivel("lazo")), centro(), false)
	if contra_jugador or blanco:
		fuerza -= delta
		if fuerza <= 0.0 and not aliado:
			fuerza = randf_range(5.0, 7.5)
			descanso = randf_range(2.0, 3.5)
			if contra_jugador and not mordio:
				o.escapo(self)
			contra_jugador = false
			blanco = null
			quiere = -cara * 0.5
	if vuela():
		_aire(o, delta)
	else:
		if estado == "ataca" and not en_suelo:
			fisica(o.terreno, delta)
		else:
			caminar(o.terreno, quiere, vel * prisa, delta, aliado and o.pos.y > centro().y + 30.0)
		if pared and en_suelo and quiere != 0.0:
			if randf() < 0.85 or aliado:
				saltar(215.0)
			else:
				quiere = -quiere
	cuerpo.boca = move_toward(cuerpo.boca, 0.0, delta * 2.0) if estado == "" else 1.0
	cuerpo.andar(self, o.terreno, delta)
	if aliado:
		_no_perderse(o, delta)


func _lanzarse(o: Tierra) -> void:
	estado = "ataca"
	reloj = 0.75
	espera = randf_range(1.2, 1.8)
	var a := o.pos if contra_jugador else (blanco.centro() if blanco else o.pos)
	var d := a - centro()
	if vuela():
		v = d.normalized() * 235.0
	else:
		cara = signf(d.x) if d.x != 0.0 else cara
		v = Vector2(cara * clampf(absf(d.x) * 3.2, 110.0, 215.0), -clampf(95.0 - d.y * 2.2, 80.0, 215.0))
		en_suelo = false
		en_repisa = false


## ¿La embestida alcanzó a alguien?
func _tocar(o: Tierra) -> bool:
	var c := centro() + Vector2(cara * radio * 0.6, 0)
	if contra_jugador and o.viva and c.distance_to(o.pos) < radio + o.radio + 2.0:
		mordio = true
		o.recibir(self)
		v.x *= -0.4
		return true
	if blanco and not blanco.muerto and c.distance_to(blanco.centro()) < radio + blanco.radio + 2.0:
		o.herir(blanco, radio * 1.5, c, false)
		return true
	return false


func _aire(o: Tierra, delta: float) -> void:
	if estado == "prepara":
		v = v.lerp(Vector2(0, -24), delta * 5.0)
	elif estado == "" :
		var d := vuelo - pie
		var tope := vel * prisa * (1.0 if not aliado else maxf(1.0, Especie.paso_tierra() * 1.25 / vel))
		v = v.lerp(d.limit_length(tope * 0.5) * 2.0 if d.length() < tope * 0.5 else d.normalized() * tope, 1.0 - exp(-delta * 3.0))
	pie += v * delta
	if absf(v.x) > 6.0:
		cara = signf(v.x)
	if contra_jugador and estado == "prepara":
		cara = signf(o.pos.x - pie.x)
	pie.x = clampf(pie.x, 12.0, Terreno.ANCHO - 12.0)
	pie.y = clampf(pie.y, 20.0, o.terreno.suelo(pie.x) - 3.0)
	en_suelo = false


func _no_perderse(o: Tierra, delta: float) -> void:
	var t := pie.distance_to(o.andante.pie)
	lejos_t = lejos_t + delta if t > 130.0 else 0.0
	if t > 330.0 or lejos_t > 4.0:
		lejos_t = 0.0
		pie = Vector2(clampf(o.andante.pie.x - o.andante.cara * 30.0, 20.0, Terreno.ANCHO - 20.0), 0)
		pie.y = o.terreno.suelo(pie.x) - (40.0 if vuela() else 0.0)
		v = Vector2.ZERO
		en_suelo = not vuela()
		en_repisa = false
		cuerpo.parar(self, o.terreno)
