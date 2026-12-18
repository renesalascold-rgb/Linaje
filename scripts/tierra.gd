class_name Tierra
extends Partida
## La etapa de tierra: correr, saltar, morder, cantar, cuidar la humedad y encender los árboles madre.

const MAX_SERES := 17
const MAX_MOTAS := 14
const ESCALA := [1.0, 1.125, 1.25, 1.5, 1.6875, 2.0]   ## Pentatónica: cada canto sigue la melodía

var terreno: Terreno
var andante := Andante.new()
var seres: Array[Bestia] = []
var motas: Array = []                 ## Luciérnagas y trozos de carne: {p, v, valor, c, carne}
var blanco: Bestia = null             ## Lo último que mordiste: tu manada también lo ataca
var noche := 0.0
var invul := 0.0
var remolino := 0.0
var boton_salto := false
var _salto_antes := false
var _salto_buf := 0.0
var _espera_morder := 0.0
var _espera_cantar := 0.0
var _nota := 0
var _nota_t := 0.0
var _ondas: Array = []                ## Ondas del canto: {p, r, c, vida}
var _aparecer := 0.0
var _grupos := 1
var despertar := [0.0, 0.0, 0.0, 0.0]  ## Avance del canto a cada árbol dormido
var _oleada := [false, false, false, false]
var _anillo := Vector4.ZERO
var _copas: Array = []                ## Ramas y hojas de cada árbol madre

var _mat: ShaderMaterial
var _capa_fondo := Node2D.new()
var _capa_brillo := Node2D.new()
var _capa_vida := Node2D.new()
var _capa_frente := Node2D.new()


func _ready() -> void:
	if not Especie.hay_especie:
		Especie.nueva()
	if Especie.etapa != "tierra":
		Especie.salir_a_tierra()
	terreno = Terreno.new(Especie.semilla)
	if Especie.lugar == Vector2.ZERO:
		Especie.lugar = terreno.inicio
	andante.pie = Especie.lugar
	andante.en_suelo = true
	radio = Especie.radio()
	_nuevo_cuerpo()
	_crecer_arboles()
	var capa := CanvasLayer.new()
	capa.layer = -10
	add_child(capa)
	var f := ColorRect.new()
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = material_tierra(terreno)
	f.material = _mat
	capa.add_child(f)
	for c in [_capa_fondo, _capa_brillo, _capa_vida, _capa_frente]:
		add_child(c)
	var suma := CanvasItemMaterial.new()
	suma.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_capa_brillo.material = suma
	_capa_fondo.draw.connect(_dibujar_fondo)
	_capa_brillo.draw.connect(_dibujar_brillo)
	_capa_vida.draw.connect(_dibujar_vida)
	_capa_frente.draw.connect(_dibujar_frente)
	vista = get_viewport_rect().size
	cam = pos - vista * 0.5
	for m in Especie.manada:
		_sumar(int(m["zona"]), int(m["idx"]), m["radio"], andante.pie.x - 20.0)
	for i in 5:
		_poblar(130.0, 380.0)
	for i in MAX_MOTAS:
		_nueva_mota(20.0, 260.0)
	var capa_amb := CanvasLayer.new()
	capa_amb.layer = 2
	add_child(capa_amb)
	var amb := AmbienteTierra.new()
	amb.o = self
	capa_amb.add_child(amb)
	hud = HudTierra.new()
	hud.o = self
	add_child(hud)
	Sonido.musica("tierra")


static func material_tierra(t: Terreno) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://sombreadores/tierra.gdshader")
	m.set_shader_parameter("perfil", t.textura)
	m.set_shader_parameter("ancho_zona", float(Terreno.ANCHO_ZONA))
	m.set_shader_parameter("alto", float(Terreno.ALTO))
	m.set_shader_parameter("ruido", Oceano.ruido_fondo())
	for k in ["cielo_a", "cielo_b", "lejos", "suelo", "borde", "brillo"]:
		var l := PackedVector3Array()
		for z in Datos.ZONAS_TIERRA:
			l.append(Vector3(z[k].r, z[k].g, z[k].b))
		m.set_shader_parameter(k, l)
	return m


func _nuevo_cuerpo() -> void:
	cuerpo = CuerpoTierra.new(Especie.genes, radio)
	cuerpo.parar(andante, terreno)
	pos = andante.pie - Vector2(0, cuerpo.alzada())


func manada() -> Array:
	return seres.filter(func(e): return e.aliado)


func oculto() -> bool:
	return escondida > 0.0 or invul > 1.2


func flecha() -> Dictionary:
	if Especie.humedad < 0.32:
		var c := terreno.charca_cercana(pos.x)
		if terreno.agua_en(andante.pie).is_empty():
			var x := clampf(pos.x, c["x0"], c["x1"])
			return {"u": Vector2(signf(x - pos.x), 0), "c": Color("5fb8ff")}
		return {}
	for z in Terreno.N_ZONAS:
		if not Especie.arboles[z]:
			var a := terreno.arboles[z] - Vector2(0, 30)
			if en_vista(a, -14.0):
				return {}
			return {"u": Vector2(signf(a.x - pos.x), 0), "c": Datos.ZONAS_TIERRA[z]["arbol"]}
	return {}


# --- Ciclo ---
func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	tiempo += delta
	vista = get_viewport_rect().size
	noche = smoothstep(0.35, 0.75, 0.5 - 0.5 * cos(tiempo / Datos.DIA * TAU))
	if viva:
		_mover_jugador(delta)
	for e in seres:
		e.vivir(self, delta)
	_limpiar()
	_comida(delta)
	_aparecer -= delta
	if _aparecer <= 0.0:
		_aparecer = 0.6
		if seres.size() < MAX_SERES:
			_poblar(vista.x * 0.5 + 40.0, vista.x * 0.5 + 200.0)
	_arboles(delta)
	_efectos(delta)
	_camara(delta)
	for c in [_capa_fondo, _capa_brillo, _capa_vida, _capa_frente]:
		c.queue_redraw()


func _mover_jugador(delta: float) -> void:
	radio = move_toward(radio, Especie.radio(), delta * 2.0)
	cuerpo.crecer(radio)
	invul -= delta
	espera_don -= delta
	escondida -= delta
	_espera_morder -= delta
	_espera_cantar -= delta
	_nota_t -= delta
	# Salto: con un poco de perdón antes y después de la orilla
	if boton_salto and not _salto_antes:
		_salto_buf = 0.13
	_salto_buf -= delta
	if _salto_buf > 0.0 and (andante.en_suelo or andante.coyote > 0.0):
		_salto_buf = 0.0
		andante.saltar(Especie.salto())
		Especie.anotar("salto")
		Sonido.tocar("salto", randf_range(0.95, 1.08))
		for i in 4:
			_chispa(andante.pie, Vector2(randf_range(-26, 26), -8), Datos.ZONAS_TIERRA[Terreno.zona_de(pos.x)]["borde"], 0.4)
	if not boton_salto and _salto_antes and andante.v.y < -90.0:
		andante.v.y *= 0.5
	_salto_antes = boton_salto
	# Planear
	var planea := Especie.nivel("planeo") > 0 and boton_salto and andante.v.y > 0.0 and not andante.en_suelo
	andante.caida = 1.0
	if planea:
		andante.v.y = minf(andante.v.y, 88.0 - 20.0 * Especie.nivel("planeo"))
	cuerpo.planeando = move_toward(cuerpo.planeando, 1.0 if planea else 0.0, delta * 7.0)
	var en_aire := not andante.en_suelo
	var rap := andante.v.y
	andante.caminar(terreno, clampf(entrada.x * 1.15, -1.0, 1.0), Especie.paso_tierra(), delta, entrada.y > 0.78)
	if en_aire and andante.en_suelo and rap > 180.0:
		Sonido.tocar("aterriza", randf_range(0.9, 1.1))
		for i in 5:
			_chispa(andante.pie, Vector2(randf_range(-34, 34), -10), Datos.ZONAS_TIERRA[Terreno.zona_de(pos.x)]["borde"], 0.4)
	cuerpo.andar(andante, terreno, delta)
	pos = andante.pie - Vector2(0, cuerpo.alzada())
	velocidad = andante.v
	# Humedad y luz
	var z := Terreno.zona_de(pos.x)
	if andante.mojado:
		if Especie.humedad < 0.97 and randf() < delta * 9.0:
			_chispa(andante.pie + Vector2(randf_range(-8, 8), -6), Vector2(0, -22), Color("9fe0ff"), 0.5)
		Especie.humedad = minf(Especie.humedad + delta * 0.45, 1.0)
	else:
		Especie.humedad = maxf(Especie.humedad - Datos.SECADO * Datos.ZONAS_TIERRA[z]["seco"] * Especie.secado() * lerpf(1.1, 0.7, noche) * delta, 0.0)
	if Especie.humedad < 0.32:
		primera_vez.emit("seco")
	var cambio := -Especie.hambre() + 0.75 * Especie.nivel("simbiontes")
	if Especie.humedad <= 0.0:
		cambio -= Datos.DANO_SECO
	Especie.vida = clampf(Especie.vida + cambio * delta, 0.0, Especie.vida_max())
	if Especie.vida <= 0.0:
		_morir()
	var r := int(pos.x / 260.0)
	if not rincones.has(r):
		rincones[r] = true
		if rincones.size() > 1:
			Especie.anotar("viaje")
	if z != zona:
		zona = z
		zona_nueva.emit(z)


func _limpiar() -> void:
	var i := seres.size() - 1
	while i >= 0:
		var e := seres[i]
		if e.muerto or (not e.aliado and absf(e.pie.x - pos.x) > vista.x * 0.5 + 340.0):
			if e == blanco:
				blanco = null
			seres.remove_at(i)
			if e.aliado:
				_apuntar_manada()
		i -= 1


# --- Acciones ---
func morder() -> void:
	if _espera_morder > 0.0 or not viva:
		return
	_espera_morder = 0.40
	cuerpo.boca = 1.0
	cuerpo.lengua_t = 1.0
	Sonido.tocar("mordida", randf_range(0.92, 1.1))
	andante.v.x += andante.cara * 62.0
	var alcance: float = radio * 2.0 + 11.0 + cuerpo.alcance_lengua()
	var mejor: Bestia = null
	var d := INF
	for e in seres:
		if e.muerto or e.aliado:
			continue
		var v := e.centro() - pos
		var t := maxf(absf(v.x) - e.radio, 0.0)
		if t < alcance and absf(v.y) < radio * 1.6 + e.radio + 12.0 and (v.x * andante.cara > -e.radio):
			if t < d:
				d = t
				mejor = e
	if mejor:
		blanco = mejor
		herir(mejor, Especie.fuerza(), pos, true)


## Daño a una bestia. `mio` si lo hizo el jugador.
func herir(e: Bestia, cuanto: float, desde: Vector2, mio: bool) -> void:
	if e.muerto:
		return
	e.vida -= cuanto
	e.cuerpo.golpe = 1.0
	var s := signf(e.pie.x - desde.x)
	var cuernos := Especie.nivel("cuernos") if mio else 0
	e.v.x += s * (70.0 + 60.0 * cuernos) * clampf(8.0 / e.radio, 0.4, 1.3)
	if cuernos > 0 and randf() < 0.3 * cuernos:
		e.aturdido = 0.9
	if e.estado == "prepara" and mio:
		e.estado = ""
		e.espera = 0.7
	for i in 6:
		_chispa(e.centro() + _azar(e.radio), _azar(44.0), e.cuerpo.c_luz, 0.5)
	if mio:
		Sonido.tocar("embestida", randf_range(0.95, 1.2))
		e.confianza = 0.0
		if e.modo == "pastor" and e.radio > radio * 1.1:
			e.enojo = 6.0
			e.descanso = 0.0
		elif not e.caza():
			e.miedo = 5.0
			for q in seres:
				if q.grupo == e.grupo:
					q.miedo = 4.0
	if e.vida <= 0.0:
		e.muerto = true
		if e.aliado:
			letrero("Perdiste un aliado", pos - Vector2(0, radio + 16), Color("ff8f9c"))
			Sonido.tocar("golpe", 0.7)
		else:
			if mio or (e == blanco):
				Especie.anotar("caza", 1 if not e.caza() else 2)
			if mio:
				Especie.vibrar(25)
			var n := clampi(int(e.radio * 0.7), 1, 6)
			for i in n:
				motas.append({"p": e.centro() + _azar(e.radio), "v": Vector2(randf_range(-40, 40), randf_range(-80, -30)), "valor": pow(e.radio, 1.12) * 0.75 / n, "c": e.cuerpo.c_luz, "carne": true, "t": 0.0})
		for i in 10:
			_chispa(e.centro(), _azar(60.0), e.cuerpo.c_base, 0.7)


func cantar() -> void:
	if _espera_cantar > 0.0 or not viva:
		return
	_espera_cantar = 0.5
	_nota = _nota + 1 if _nota_t > 0.0 else 0
	_nota_t = 2.2
	Sonido.tocar("canto", ESCALA[[0, 2, 4, 3, 5, 4, 2, 1][_nota % 8]])
	cuerpo.boca = 1.0
	_ondas.append({"p": cuerpo.boca_en(), "r": 4.0, "c": cuerpo.c_brillo, "vida": 1.0})
	var z := arbol_dormido()
	if z >= 0:
		_cantar_arbol(z)
	var e := por_convencer(105.0)
	if not e:
		return
	if Especie.fama() < 0.25 and randf() < 0.5:
		e.miedo = 1.5
		letrero("Te teme", e.centro() - Vector2(0, e.radio + 8), Color("ff8f9c"))
		return
	var bien := e.brilla()
	e.confianza += (1.6 if bien else 0.45) * Especie.voz()
	e.cara = signf(pos.x - e.pie.x)
	if bien:
		Especie.anotar("canto")
		_ondas.append({"p": e.centro(), "r": 3.0, "c": Color("ffa8e0"), "vida": 1.0})
		Sonido.tocar("responde", ESCALA[[2, 4, 5, 5, 4, 2, 3, 0][_nota % 8]])
		for i in 5:
			_chispa(e.centro() - Vector2(0, e.radio), Vector2(randf_range(-16, 16), -26), Color("ffa8e0"), 0.8)
	if e.confianza >= e.umbral():
		_unir(e)


## El árbol dormido que está a tu lado, o -1.
func arbol_dormido() -> int:
	var z := Terreno.zona_de(pos.x)
	if not Especie.arboles[z] and absf(terreno.arboles[z].x - pos.x) < 74.0:
		return z
	return -1


## Cada canto lo despierta un poco; la manada canta contigo. Pero también te oyen los cazadores.
func _cantar_arbol(z: int) -> void:
	despertar[z] += 1.0 + 0.5 * manada().size()
	var a := terreno.arboles[z]
	_ondas.append({"p": a - Vector2(0, 60), "r": 6.0, "c": Datos.ZONAS_TIERRA[z]["arbol"], "vida": 1.0})
	for e in manada():
		_ondas.append({"p": e.centro(), "r": 3.0, "c": Color("ffa8e0"), "vida": 0.7})
	for i in 6:
		_chispa(a + Vector2(randf_range(-40, 40), randf_range(-100, -50)), Vector2(0, 14), Datos.ZONAS_TIERRA[z]["arbol"], 1.2)
	if not _oleada[z]:
		_oleada[z] = true
		primera_vez.emit("oleada")
		for k in 1 + int((z + 1) * 0.6 + Especie.gen_tierra * 0.2):
			_llegar_cazador(z, (1.0 if k % 2 == 0 else -1.0) * (vista.x * 0.5 + 40.0 + 45.0 * k))
	if despertar[z] >= Datos.CANTOS_ARBOL[z]:
		_despertar_arbol(z)


func _llegar_cazador(z: int, dx: float) -> void:
	var x := clampf(pos.x + dx, 60.0, Terreno.ANCHO - 60.0)
	var l := range(Datos.FAUNA_TIERRA[z].size()).filter(func(i): return Datos.FAUNA_TIERRA[z][i]["modo"] in ["cazador", "rapaz"])
	var e := Bestia.new(z, l.pick_random(), x, terreno, -2)
	if randf() < Especie.prob_alfa():
		e.volver_alfa(radio)
	e.llamado = 14.0
	seres.append(e)


## El ser social más cercano a tu voz.
func por_convencer(hasta: float) -> Bestia:
	var mejor: Bestia = null
	for e in seres:
		if e.social() and not e.muerto:
			var t := e.centro().distance_to(pos)
			if t < hasta:
				hasta = t
				mejor = e
	return mejor


func _unir(e: Bestia) -> void:
	var m := manada()
	if m.size() >= Especie.cupo_manada():
		m.sort_custom(func(a, b): return a.radio < b.radio)
		if m[0].radio >= e.radio:
			e.confianza = 0.0
			letrero("Tu manada está llena", pos - Vector2(0, radio + 16), Interfaz.SUAVE)
			return
		m[0].aliado = false
		m[0].confianza = 0.0
		letrero("Uno se despide", m[0].centro() - Vector2(0, 14), Interfaz.SUAVE)
	e.aliado = true
	e.miedo = 0.0
	e.enojo = 0.0
	e.contra_jugador = false
	Especie.anotar("canto", 3)
	_alimentar(5.0 * (1.0 + 0.3 * e.zona))
	letrero("¡Se unió a tu manada!", e.centro() - Vector2(0, e.radio + 12), Color("ffa8e0"))
	Sonido.tocar("unirse")
	Especie.vibrar(40)
	_apuntar_manada()
	primera_vez.emit("manada")


func _sumar(z: int, i: int, r: float, x: float) -> void:
	var e := Bestia.new(z, i, x, terreno, -1, r)
	e.aliado = true
	seres.append(e)


func _apuntar_manada() -> void:
	Especie.manada = manada().filter(func(e): return not e.muerto).map(func(e): return {"zona": e.zona, "idx": e.idx, "radio": e.radio})


func usar_don() -> void:
	if Especie.don == "" or espera_don > 0.0 or not viva:
		return
	espera_don = Datos.DONES[Especie.don]["espera"]
	Sonido.tocar("don_" + Especie.don)
	match Especie.don:
		"destello":
			_anillo = Vector4(pos.x, pos.y, 4.0, 1.0)
			for e in seres:
				if not e.aliado and e.centro().distance_to(pos) < 120.0 + e.radio:
					e.aturdido = 2.8
					e.contra_jugador = false
		"esporas":
			escondida = 4.5
			for i in 40:
				_chispa(pos + _azar(16.0), _azar(30.0), Color(Datos.DONES["esporas"]["color"], 0.8), randf_range(2.5, 4.5))
		"remolino":
			remolino = 2.2
		"descarga":
			_anillo = Vector4(pos.x, pos.y, 4.0, 1.0)
			temblor = 3.0
			for e in seres.duplicate():
				if not e.aliado and e.centro().distance_to(pos) < 85.0 + e.radio:
					herir(e, 30.0 + Especie.gen_tierra * 5.0, pos, true)
					e.aturdido = 1.0


# --- Daño, muerte y evolución ---
func recibir(e: Bestia) -> void:
	if invul > 0.0 or not viva:
		return
	Especie.anotar("golpe")
	if Especie.nivel("espinas") > 0:
		herir(e, 8.0 * Especie.nivel("espinas"), pos, false)
	_danar((Datos.DANO_BASE + e.radio * Datos.DANO_POR_RADIO) * Datos.DANO_TIERRA * (1.0 if e.caza() else 0.7), e.centro())


func _danar(cuanto: float, desde: Vector2) -> void:
	Especie.vida -= Especie.dano_recibido(cuanto)
	invul = 1.0
	cuerpo.golpe = 1.0
	temblor = 4.0
	andante.v = Vector2(signf(pos.x - desde.x) * 150.0, -110.0)
	andante.en_suelo = false
	Sonido.tocar("golpe", randf_range(0.9, 1.1))
	Especie.vibrar(60)
	for i in 10:
		_chispa(pos, _azar(60.0), cuerpo.c_brillo, 0.7)
	if Especie.vida <= 0.0:
		_morir()


func _morir() -> void:
	if not viva:
		return
	viva = false
	Especie.vida = 0.0
	Especie.muertes += 1
	for i in 40:
		_chispa(pos + _azar(radio), _azar(70.0) - Vector2(0, 20), cuerpo.c_brillo if i % 2 else cuerpo.c_luz, 1.6)
	for e in seres:
		e.contra_jugador = false
	Sonido.tocar("muerte")
	murio.emit()


func renacer() -> void:
	Especie.avance *= 0.5
	lista = false
	Especie.vida = Especie.vida_max()
	Especie.humedad = 1.0
	andante = Andante.new()
	andante.pie = Especie.lugar
	andante.en_suelo = true
	invul = 4.0
	viva = true
	seres = seres.filter(func(e): return e.aliado)
	motas.clear()
	letreros.clear()
	radio = Especie.radio()
	_nuevo_cuerpo()
	for e in seres:
		e.pie = andante.pie - Vector2(24, 0)
		e.vida = e.vida_max
	cam = pos - vista * 0.5
	for i in 4:
		_poblar(160.0, 380.0)
	Especie.guardar()


func evolucionar(op: Dictionary) -> void:
	_apuntar_manada()
	Especie.evolucionar(op)
	lista = false
	_nuevo_cuerpo()
	invul = 2.5
	_anillo = Vector4(pos.x, pos.y, 4.0, 1.0)
	for i in 30:
		_chispa(pos + _azar(radio), _azar(80.0), cuerpo.c_brillo if i % 2 else cuerpo.c_luz, 1.2)
	Sonido.tocar("evolucion")
	Especie.vibrar(90)


func _alimentar(valor: float) -> void:
	Especie.vida = minf(Especie.vida + valor * Datos.CURA_COMIDA, Especie.vida_max())
	Especie.avance += valor
	if Especie.avance >= Especie.meta() and not lista:
		lista = true
		Sonido.tocar("lista")
		generacion_lista.emit()


func aviso_peligro() -> void:
	primera_vez.emit("peligro")
	if not _avisos.has("alarma") or tiempo - _avisos["alarma"] > 3.0:
		_avisos["alarma"] = tiempo
		Sonido.tocar("alarma")


func escapo(e: Bestia) -> void:
	if viva and absf(e.pie.x - pos.x) < 380.0 and absf(e.pie.x - pos.x) > 60.0:
		Especie.anotar("huida")
		letrero("¡Escapaste!", pos - Vector2(0, radio + 14), Color("c9b8ff"))


# --- Comida ---
func _comida(delta: float) -> void:
	var boca := cuerpo.boca_en()
	var toma: float = radio + 6.0 + cuerpo.alcance_lengua() * 0.5
	var i := motas.size() - 1
	while i >= 0:
		var m: Dictionary = motas[i]
		m["t"] += delta
		if m["carne"]:
			m["v"].y += 300.0 * delta
			m["p"] += m["v"] * delta
			var y := terreno.piso(m["p"].x, m["p"].y - 4.0) - 2.0
			if m["p"].y > y:
				m["p"].y = y
				m["v"] = Vector2(m["v"].x * 0.6, -m["v"].y * 0.3)
		else:
			m["v"] = m["v"].lerp(Vector2(sin(tiempo * 0.9 + i * 1.7), cos(tiempo * 1.3 + i)) * 13.0, delta * 2.0)
			m["p"] += m["v"] * delta
		var t := minf(m["p"].distance_to(boca), m["p"].distance_to(pos))
		if viva and t < toma and m["t"] > 0.25:
			_alimentar(m["valor"])
			if not m["carne"]:
				Especie.anotar("pasto")
			_chispa(m["p"], _azar(14.0), m["c"], 0.35)
			Sonido.tocar("brote" if not m["carne"] else "comer", randf_range(0.9, 1.3))
			motas.remove_at(i)
		elif absf(m["p"].x - pos.x) > 320.0 or (m["carne"] and m["t"] > 25.0):
			motas.remove_at(i)
		i -= 1
	if motas.size() < MAX_MOTAS and randf() < delta * (1.5 + 2.5 * noche):
		_nueva_mota(190.0, 270.0)
	if not viva:
		return
	for pl in terreno.plantas_en(pos.x - 50.0, pos.x + 50.0):
		for f in pl["frutos"]:
			if f["listo"] <= tiempo and (pl["p"] + f["o"]).distance_to(boca) < toma + 4.0:
				f["listo"] = tiempo + randf_range(35.0, 60.0)
				_comer_fruto(pl["p"] + f["o"], 1.2 * (1.0 + 0.4 * Especie.nivel("filtros")) * (1.0 + 0.25 * pl["zona"]), pl["zona"])
				primera_vez.emit("fruto")
	for r in terreno.repisas_en(pos.x):
		if r["alta"] and r["listo"] <= tiempo and Vector2(r["x"], r["y"] - 9.0).distance_to(pos) < toma + 7.0:
			r["listo"] = tiempo + 90.0
			Especie.humedad = minf(Especie.humedad + 0.3, 1.0)
			_comer_fruto(Vector2(r["x"], r["y"] - 9.0), 5.0 * (1.0 + 0.25 * r["zona"]), r["zona"])
			letrero("Néctar", pos - Vector2(0, radio + 14), Datos.ZONAS_TIERRA[r["zona"]]["comida"])
			Especie.anotar("salto", 6)


func _comer_fruto(p: Vector2, valor: float, z: int) -> void:
	_alimentar(valor)
	Especie.anotar("pasto", 3)
	Sonido.tocar("brote", randf_range(0.7, 0.9))
	for k in 5:
		_chispa(p, _azar(22.0), Datos.ZONAS_TIERRA[z]["comida"], 0.5)


func _nueva_mota(a: float, b: float) -> void:
	var x := pos.x + (a + randf() * (b - a)) * (1.0 if randf() < 0.5 else -1.0)
	if x < 30 or x > Terreno.ANCHO - 30:
		return
	var z := Terreno.zona_de(x)
	var y := terreno.suelo(x) - randf_range(10.0, 34.0)
	for i in randi_range(1, 3):
		motas.append({"p": Vector2(x, y) + _azar(12.0), "v": Vector2.ZERO, "valor": 0.4 * (1.0 + 0.25 * z), "c": Datos.ZONAS_TIERRA[z]["comida"], "carne": false, "t": 1.0})


# --- Población ---
func _poblar(a: float, b: float) -> void:
	var x := pos.x + randf_range(a, b) * (1.0 if randf() < 0.55 else -1.0)
	if x < 260.0 or x > Terreno.ANCHO - 60.0 or not terreno.agua_en(Vector2(x, terreno.suelo(x) - 1.0)).is_empty():
		return
	var z := Terreno.zona_de(x)
	var cazadores := 0
	var sociales := 0
	for e in seres:
		cazadores += int(e.caza())
		sociales += int(e.social())
	var tope := (1 if tiempo > 20.0 or Especie.gen_tierra > 1 else 0) + int(Especie.gen_tierra > 1) + int(Especie.gen_tierra > 3) + int(Especie.gen_tierra > 4) + int(Especie.gen_tierra > 5) + int(z > 0) + int(z > 2) + int(noche > 0.6)
	for t in Terreno.N_ZONAS:
		if Especie.arboles[t] and absf(terreno.arboles[t].x - x) < 170.0:
			tope = 0                          # Junto a un árbol encendido hay paz
	var l := []
	var total := 0
	for i in Datos.FAUNA_TIERRA[z].size():
		var d: Dictionary = Datos.FAUNA_TIERRA[z][i]
		if d["modo"] in ["cazador", "rapaz"] and cazadores >= tope or d["modo"] == "pastor" and sociales >= 5:
			continue
		l.append(i)
		total += d["peso"]
	if total == 0:
		return
	var n := randi() % total
	for i in l:
		var d: Dictionary = Datos.FAUNA_TIERRA[z][i]
		n -= d["peso"]
		if n < 0:
			_grupos += 1
			for k in randi_range(1, d.get("grupo", 1)):
				var e := Bestia.new(z, i, x + k * 14.0, terreno, _grupos)
				if e.caza() and randf() < Especie.prob_alfa():
					e.volver_alfa(radio)
					primera_vez.emit("alfa")
				seres.append(e)
			return


# --- Árboles madre ---
func _arboles(delta: float) -> void:
	if not viva:
		return
	for z in Terreno.N_ZONAS:
		if not Especie.arboles[z]:
			despertar[z] = maxf(despertar[z] - delta * 0.12, 0.0)
			if despertar[z] <= 0.0:
				_oleada[z] = false
			if absf(terreno.arboles[z].x - pos.x) < 74.0:
				primera_vez.emit("arbol")
		elif absf(terreno.arboles[z].x - pos.x) < 34.0 and absf(terreno.arboles[z].y - pos.y) < 90.0:
			Especie.vida = minf(Especie.vida + 9.0 * delta, Especie.vida_max())
			Especie.humedad = minf(Especie.humedad + 0.15 * delta, 1.0)
			Especie.lugar = terreno.arboles[z]


func _despertar_arbol(z: int) -> void:
	Especie.arboles[z] = true
	Especie.lugar = terreno.arboles[z]
	Especie.vida = Especie.vida_max()
	Especie.humedad = 1.0
	_anillo = Vector4(terreno.arboles[z].x, terreno.arboles[z].y - 50.0, 4.0, 1.0)
	Sonido.tocar("fuente")
	Especie.vibrar(120)
	_apuntar_manada()
	Especie.guardar()
	for e in seres:                           # La luz espanta a los cazadores
		if e.caza():
			e.contra_jugador = false
			e.estado = ""
			e.descanso = 8.0
			e.llamado = 0.0
			e.quiere = signf(e.pie.x - terreno.arboles[z].x)
	for i in 40:
		_chispa(terreno.arboles[z] + Vector2(randf_range(-40, 40), randf_range(-90, -40)), _azar(40.0), Datos.ZONAS_TIERRA[z]["arbol"], 1.6)
	fuente_tocada.emit(z)


func _crecer_arboles() -> void:
	for z in Terreno.N_ZONAS:
		var rng := RandomNumberGenerator.new()
		rng.seed = Especie.semilla * 5 + z
		var ramas := []
		var hojas := []
		_rama(rng, Vector2.ZERO, -PI * 0.5, 24.0, 8.0, 5, ramas, hojas, z)
		_copas.append({"ramas": ramas, "hojas": hojas})


func _rama(rng: RandomNumberGenerator, p: Vector2, a: float, l: float, g: float, n: int, ramas: Array, hojas: Array, z: int) -> void:
	var q := p + Vector2.from_angle(a) * l
	ramas.append([p, q, g])
	if n <= 2:
		for k in 3:
			hojas.append(q + Vector2(rng.randf_range(-8, 8), rng.randf_range(-7, 5)))
	if n == 0:
		return
	var abre: float = [0.55, 0.42, 0.70, 0.36][z]
	for s in [-1.0, 1.0]:
		_rama(rng, q, a + s * abre * rng.randf_range(0.7, 1.3) - (a + PI * 0.5) * 0.12, l * rng.randf_range(0.68, 0.86), maxf(g * 0.66, 1.0), n - 1, ramas, hojas, z)


# --- Efectos y cámara ---
func _efectos(delta: float) -> void:
	_mover_chispas(delta)
	var i := _ondas.size() - 1
	while i >= 0:
		_ondas[i]["r"] += 95.0 * delta
		_ondas[i]["vida"] -= delta * 1.25
		if _ondas[i]["vida"] <= 0.0:
			_ondas.remove_at(i)
		i -= 1
	if _anillo.w > 0.0:
		_anillo.z += 210.0 * delta
		_anillo.w -= delta * 1.5
	if remolino > 0.0:
		remolino -= delta
		for e in seres:
			var v := pos - e.centro()
			if not e.aliado and e.radio < radio * 0.8 and v.length() < 140.0:
				e.pie += Vector2(v.normalized().x * 110.0, 0) * delta
				e.aturdido = maxf(e.aturdido, 0.2)
		for m in motas:
			var v: Vector2 = pos - m["p"]
			if v.length() < 150.0:
				m["v"] = v.normalized() * 130.0
		_chispa(pos + Vector2.from_angle(tiempo * 9.0) * randf_range(40, 110), Vector2.from_angle(tiempo * 9.0 + 2.4) * 90.0, Datos.DONES["remolino"]["color"], 0.5)
	temblor = maxf(temblor - delta * 12.0, 0.0)


func _camara(delta: float) -> void:
	var meta_cam := pos + Vector2(andante.cara * 24.0 + andante.v.x * 0.28, -16.0) - vista * 0.5
	cam.x = lerpf(cam.x, meta_cam.x, 1.0 - exp(-delta * 4.0))
	cam.y = lerpf(cam.y, meta_cam.y, 1.0 - exp(-delta * 5.0))
	cam = cam.clamp(Vector2(0, -140), Vector2(Terreno.ANCHO, Terreno.ALTO) - vista)
	var c := (cam + _azar(temblor)).round()
	position = -c
	poner_luz(_mat, c, vista, pos, tiempo, noche)
	_mat.set_shader_parameter("vision", 70.0 + 22.0 * Especie.nivel("ojos") + 12.0 * Especie.nivel("linterna"))
	_mat.set_shader_parameter("destello", _anillo)
	var l := PackedVector4Array()
	for z in Terreno.N_ZONAS:
		var a := terreno.arboles[z]
		l.append(Vector4(a.x, a.y - 50.0, 170.0 if Especie.arboles[z] else 60.0, 1.1 if Especie.arboles[z] else 0.35))
	for k in 4:
		l.append(Vector4.ZERO)
	_mat.set_shader_parameter("luces", l)


static func poner_luz(m: ShaderMaterial, c: Vector2, v: Vector2, j: Vector2, t: float, n: float) -> void:
	m.set_shader_parameter("cam", c)
	m.set_shader_parameter("tam", v)
	m.set_shader_parameter("jugador", j)
	m.set_shader_parameter("tiempo", t)
	m.set_shader_parameter("noche", n)
	m.set_shader_parameter("hora", fposmod(t / Datos.DIA, 1.0))


# --- Dibujo ---
func _tinte(c: Color, p := Vector2.INF) -> Color:
	var l := lerpf(1.0, 0.52, noche)
	if p != Vector2.INF:
		l = minf(l + maxf(0.0, 1.0 - p.distance_to(pos) / 90.0) * 0.5 * noche, 1.0)
	return Color(c.r * l, c.g * l, c.b * l, c.a)


func _dibujar_fondo() -> void:
	var ci := _capa_fondo
	for z in Terreno.N_ZONAS:
		if absf(terreno.arboles[z].x - cam.x - vista.x * 0.5) < vista.x * 0.5 + 130.0:
			_dibujar_arbol(ci, z)
	for r in terreno.repisas:
		if r["x"] > cam.x - 50.0 and r["x"] < cam.x + vista.x + 50.0:
			_dibujar_repisa(ci, r)
	for pl in terreno.plantas_en(maxf(cam.x - 30.0, 0.0), cam.x + vista.x + 30.0):
		_dibujar_planta(ci, pl)


func _dibujar_arbol(ci: CanvasItem, z: int) -> void:
	var p := terreno.arboles[z] + Vector2(0, 2)
	var c: Color = Datos.ZONAS_TIERRA[z]["arbol"]
	var tronco: Color = _tinte(Datos.ZONAS_TIERRA[z]["borde"].lerp(Color("2a2438"), 0.55))
	var vivo: bool = Especie.arboles[z]
	var parte: float = 1.0 if vivo else despertar[z] / Datos.CANTOS_ARBOL[z]
	for k in [-1.0, 1.0]:
		Cuerpo.tri(ci, p + Vector2(k * 15.0, 0), p + Vector2(0, -20), p + Vector2(k * 2.0, 0), tronco)
	for r in _copas[z]["ramas"]:
		var m := Vector2(sin(tiempo * 0.6 + r[1].y * 0.03) * -r[1].y * 0.012, 0)
		var m0 := Vector2(sin(tiempo * 0.6 + r[0].y * 0.03) * -r[0].y * 0.012, 0)
		ci.draw_line((p + r[0] + m0).round(), (p + r[1] + m).round(), tronco, maxf(roundf(r[2]), 1.0))
		if vivo and r[2] > 2.0:
			ci.draw_line((p + r[0] + m0).round(), (p + r[1] + m).round(), Color(c, 0.35 + 0.15 * sin(tiempo * 2.0 - r[0].y * 0.06)), 1.0)
	var i := 0
	for h in _copas[z]["hojas"]:
		var q: Vector2 = p + h + Vector2(sin(tiempo * 0.6 + h.y * 0.03) * -h.y * 0.012, sin(tiempo * 1.1 + i) * 0.8)
		var col := c.lerp(Color.WHITE, 0.25 if i % 3 == 0 else 0.0) if vivo or fposmod(i * 0.618, 1.0) < parte else tronco.lerp(Color("8a90a8"), 0.35)
		Cuerpo.disco(ci, q, 2.5 if i % 2 else 1.5, Color(col, 0.95))
		i += 1


func _dibujar_repisa(ci: CanvasItem, r: Dictionary) -> void:
	var z: int = r["zona"]
	var d: Dictionary = Datos.ZONAS_TIERRA[z]
	var p := Vector2(r["x"], r["y"])
	var w: float = r["w"]
	var claro := _tinte(d["borde"].lerp(d["brillo"], 0.35), p)
	var medio := _tinte(d["borde"], p)
	var oscuro := _tinte(d["borde"].lerp(d["suelo"], 0.6), p)
	match z:
		0:                                   # Tronco varado sobre raíces
			for k in [-0.32, 0.3]:
				var x: float = p.x + w * k
				ci.draw_line(Vector2(x, p.y + 3).round(), Vector2(x + k * 18.0, terreno.suelo(x + k * 18.0) + 1.0).round(), oscuro, 2.0)
			ci.draw_rect(Rect2(roundf(p.x - w * 0.5), p.y, roundf(w), 5), oscuro)
			ci.draw_rect(Rect2(roundf(p.x - w * 0.5), p.y, roundf(w), 2), claro)
			Cuerpo.disco(ci, Vector2(p.x + w * 0.5, p.y + 2.5), 2.5, medio)
		1:                                   # Hongo gigante
			var base := terreno.suelo(p.x) + 2.0
			ci.draw_rect(Rect2(roundf(p.x - 3), p.y + 4, 6, base - p.y - 4), oscuro)
			ci.draw_rect(Rect2(roundf(p.x - 3), p.y + 4, 2, base - p.y - 4), medio)
			for y in 7:
				var m := roundf(w * 0.5 * [0.80, 0.93, 1.0, 1.0, 0.92, 0.70, 0.40][y])
				ci.draw_rect(Rect2(roundf(p.x) - m, p.y + y, m * 2.0, 1), claro if y < 2 else (medio if y < 5 else oscuro))
			for k in 4:
				Cuerpo.px(ci, p + Vector2((k - 1.5) * w * 0.2 + r["var"] * 2.0 - 3.0, 2.0 + k % 2), d["comida"], 2.0)
		2, 3:                                # Losa flotante
			var fondo: float = 11.0 + r["var"] * 3.0
			Cuerpo.tri(ci, p + Vector2(-w * 0.46, 3), p + Vector2(w * 0.46, 3), p + Vector2(w * 0.1 * (r["var"] - 1.5), fondo), oscuro)
			Cuerpo.tri(ci, p + Vector2(-w * 0.46, 3), p + Vector2(w * 0.05, 3), p + Vector2(-w * 0.16, fondo * 0.75), medio)
			ci.draw_rect(Rect2(roundf(p.x - w * 0.5), p.y, roundf(w), 4), medio)
			ci.draw_rect(Rect2(roundf(p.x - w * 0.5), p.y, roundf(w), 1), claro)
	if r["alta"]:
		var q := p + Vector2(0, -9)
		ci.draw_line(p.round(), (q + Vector2(0, 2)).round(), medio, 1.0)
		if r["listo"] <= tiempo:
			Cuerpo.disco(ci, q, 4.5, oscuro)
			Cuerpo.disco(ci, q, 3.5, d["comida"])
			Cuerpo.px(ci, q - Vector2(2, 2), Color.WHITE, 2.0)


func _dibujar_planta(ci: CanvasItem, pl: Dictionary) -> void:
	var d: Dictionary = Datos.ZONAS_TIERRA[pl["zona"]]
	var p: Vector2 = pl["p"]
	var claro := _tinte(d["borde"].lerp(d["brillo"], 0.45), p)
	var medio := _tinte(d["borde"].lerp(d["brillo"], 0.12), p)
	var oscuro := _tinte(d["borde"].lerp(d["suelo"], 0.45), p)
	var a: float = pl["alto"]
	var viento: float = sin(tiempo * 1.1 + pl["fase"])
	match pl["tipo"]:
		"pasto":
			for k in 4:
				var x := p.x + k * 3.0 - 5.0
				var hh: float = (4.0 + (k * 7 + pl["var"]) % 4) * a
				ci.draw_line(Vector2(x, p.y).round(), Vector2(x + viento + (k - 1.5), p.y - hh).round(), claro if k % 2 else medio, 1.0)
		"arbusto":
			for q in [Vector2(-7, -5), Vector2(7, -5), Vector2(0, -8), Vector2(-3, -11), Vector2(4, -12)]:
				Cuerpo.disco(ci, p + q + Vector2(viento * 0.5, 0), 5.5, oscuro)
			for q in [Vector2(-7, -6), Vector2(6, -6), Vector2(0, -10), Vector2(3, -13)]:
				Cuerpo.disco(ci, p + q + Vector2(viento * 0.5, 0), 3.5, medio)
			for q in [Vector2(-8, -8), Vector2(2, -14), Vector2(6, -8)]:
				Cuerpo.px(ci, p + q + Vector2(viento * 0.5, 0), claro, 2.0)
		"junco":
			for k in 3:
				var x := p.x + k * 4.0 - 4.0
				var q := Vector2(x + viento * 2.0, p.y - (15.0 + k * 5.0) * a)
				ci.draw_line(Vector2(x, p.y).round(), q.round(), medio, 1.0)
				ci.draw_rect(Rect2((q - Vector2(1, 2)).round(), Vector2(2, 5)), claro)
		"hongo", "hongote":
			var hh := (8.0 if pl["tipo"] == "hongo" else 34.0) * a
			var w := (5.0 if pl["tipo"] == "hongo" else 13.0) * a
			ci.draw_rect(Rect2(roundf(p.x - w * 0.14), roundf(p.y - hh), maxf(roundf(w * 0.28), 2.0), roundf(hh)), oscuro)
			for y in int(w * 0.6) + 1:
				var m := roundf(w * sqrt(maxf(1.0 - pow(y / (w * 0.62), 2.0), 0.0)))
				ci.draw_rect(Rect2(roundf(p.x) - m, roundf(p.y - hh - y), m * 2.0, 1), claro if y > w * 0.35 else medio)
			for k in 3:
				Cuerpo.px(ci, p + Vector2((k - 1) * w * 0.5, -hh - 2 - k % 2), d["comida"], 1.0 if w < 8.0 else 2.0)
		"cristal":
			for k in 3:
				var hh: float = (9.0 + ((k * 5 + pl["var"]) % 3) * 5.0) * a
				var x := p.x + (k - 1) * 5.0
				var q := Vector2(x + (k - 1) * 4.0, p.y - hh)
				Cuerpo.tri(ci, Vector2(x - 3, p.y), Vector2(x + 3, p.y), q, medio)
				Cuerpo.tri(ci, Vector2(x - 3, p.y), Vector2(x, p.y), q, claro)
		"piedra":
			Cuerpo.disco(ci, p + Vector2(0, -2), 5.5 * a, oscuro)
			Cuerpo.disco(ci, p + Vector2(-1, -4), 3.5 * a, medio)
			Cuerpo.px(ci, p + Vector2(-3, -6), claro, 2.0)
		"palma":
			var q := p + Vector2(6.0 * a + viento * 2.0, -36.0 * a)
			var m := p + Vector2(0, -20.0 * a)
			ci.draw_line(p.round(), m.round(), oscuro, 3.0)
			ci.draw_line(m.round(), q.round(), oscuro, 2.0)
			for k in 6:
				var u := Vector2.from_angle(-PI * (0.02 + 0.19 * k)) * 17.0 * a
				Cuerpo.tri(ci, q, q + u * 0.6 + Vector2(0, -2), q + u + Vector2(0, 7 + viento), claro if k % 2 else medio)
		"cactus":
			var hh := 24.0 * a
			ci.draw_rect(Rect2(roundf(p.x - 3), roundf(p.y - hh), 6, roundf(hh)), oscuro)
			ci.draw_rect(Rect2(roundf(p.x - 3), roundf(p.y - hh), 2, roundf(hh)), medio)
			for s in [-1.0, 1.0]:
				var y := p.y - hh * (0.45 if s > 0.0 else 0.62)
				ci.draw_rect(Rect2(roundf(p.x + (3.0 if s > 0.0 else -9.0)), roundf(y), 6, 3), oscuro)
				ci.draw_rect(Rect2(roundf(p.x + (7.0 if s > 0.0 else -10.0)), roundf(y - 9), 3, 12), oscuro)
			Cuerpo.px(ci, Vector2(p.x - 1, p.y - hh - 2), d["comida"], 2.0)
		"pino":
			var hh := 40.0 * a
			ci.draw_rect(Rect2(roundf(p.x - 1), roundf(p.y - hh * 0.4), 3, roundf(hh * 0.4)), oscuro)
			for k in 4:
				var y := p.y - hh * (0.18 + 0.2 * k)
				var w := (13.0 - k * 2.8) * a
				Cuerpo.tri(ci, Vector2(p.x - w, y), Vector2(p.x + w, y), Vector2(p.x + viento, y - hh * 0.32), oscuro)
				Cuerpo.tri(ci, Vector2(p.x - w, y), Vector2(p.x - w * 0.1, y), Vector2(p.x + viento, y - hh * 0.32), medio)
			Cuerpo.px(ci, Vector2(p.x + viento, p.y - hh), claro, 2.0)
	for f in pl["frutos"]:
		if f["listo"] <= tiempo:
			var q: Vector2 = p + f["o"] + Vector2(viento * 0.5, 0)
			Cuerpo.disco(ci, q, 2.5, oscuro)
			Cuerpo.disco(ci, q, 1.5, d["comida"])


func _dibujar_brillo() -> void:
	var ci := _capa_brillo
	var f := lerpf(0.35, 1.0, noche)
	for pl in terreno.plantas_en(maxf(cam.x - 30.0, 0.0), cam.x + vista.x + 30.0):
		for k in pl["frutos"]:
			if k["listo"] <= tiempo:
				Cuerpo.halo(ci, pl["p"] + k["o"], 10.0, Color(Datos.ZONAS_TIERRA[pl["zona"]]["comida"], 0.30 * f))
		if pl["tipo"] in ["hongote", "cristal"]:
			Cuerpo.halo(ci, pl["p"] - Vector2(0, (36.0 if pl["tipo"] == "hongote" else 8.0) * pl["alto"]), 16.0, Color(Datos.ZONAS_TIERRA[pl["zona"]]["brillo"], 0.22 * f))
	for r in terreno.repisas:
		if r["alta"] and r["listo"] <= tiempo and en_vista(Vector2(r["x"], r["y"]), 30.0):
			Cuerpo.halo(ci, Vector2(r["x"], r["y"] - 9.0), 24.0, Color(Datos.ZONAS_TIERRA[r["zona"]]["comida"], 0.35 + 0.1 * sin(tiempo * 3.0)))
	for z in Terreno.N_ZONAS:
		if Especie.arboles[z] and en_vista(terreno.arboles[z] - Vector2(0, 60), 110.0):
			var c: Color = Datos.ZONAS_TIERRA[z]["arbol"]
			Cuerpo.halo(ci, terreno.arboles[z] - Vector2(0, 74), 76.0, Color(c, 0.22 + 0.05 * sin(tiempo * 1.5)))
	for m in motas:
		Cuerpo.halo(ci, m["p"], 6.0 if m["carne"] else 10.0, Color(m["c"], 0.30 * (0.6 + 0.4 * f)))
	for e in seres:
		if en_vista(e.centro(), 60.0):
			if e.social() and e.centro().distance_to(pos) < 130.0:
				Cuerpo.halo(ci, e.centro(), e.radio * 3.0 + 6.0, Color("ffa8e0", 0.55 * maxf(0.0, sin(e.pulso))))
			Cuerpo.halo(ci, e.centro(), e.radio * 2.4 + 4.0, Color("ff3b3b") * Color(1, 1, 1, 0.3) if e.alfa else Color(e.cuerpo.c_brillo, 0.20 * f))
	if viva:
		Cuerpo.halo(ci, pos, radio * 2.8 + 8.0, Color(cuerpo.c_brillo, 0.24 * f))
		if cuerpo.gen("linterna") > 0:
			Cuerpo.halo(ci, cuerpo._punta_linterna(), 10.0 + 4.0 * cuerpo.gen("linterna"), Color(cuerpo.c_brillo, 0.5 * f))


func _dibujar_vida() -> void:
	var ci := _capa_vida
	for m in motas:
		if m["carne"]:
			Cuerpo.disco(ci, m["p"], 2.5, Color("3a1420"))
			Cuerpo.disco(ci, m["p"], 1.5, m["c"])
		else:
			Cuerpo.px(ci, m["p"], m["c"], 2.0)
	for e in seres:
		if en_vista(e.centro(), 40.0 + e.radio * 8.0):
			e.cuerpo.dibujar(ci)
			if e.aturdido > 0.0:
				for k in 3:
					Cuerpo.px(ci, e.centro() + Vector2.from_angle(tiempo * 5.0 + k * TAU / 3.0) * Vector2(e.radio + 3.0, 3.0) - Vector2(0, e.radio + 8.0), Color("fff3b0"), 2.0)
	if viva and not (invul > 0.0 and invul < 1.0 and int(tiempo * 14.0) % 2 == 0):
		cuerpo.dibujar(ci)


func _dibujar_agua(ci: CanvasItem) -> void:
	for c in terreno.charcas:
		if c["x1"] < cam.x - 4.0 or c["x0"] > cam.x + vista.x + 4.0:
			continue
		var z := Terreno.zona_de((c["x0"] + c["x1"]) * 0.5)
		var agua: Color = Datos.ZONAS_TIERRA[z]["cielo_b"].lerp(Color("3fa8d8"), 0.65)
		agua = agua.darkened(0.45 * noche)
		var x := maxf(c["x0"], floorf(cam.x / 2.0) * 2.0 - 2.0)
		while x < minf(c["x1"], cam.x + vista.x + 2.0):
			var ola := roundf(sin(x * 0.12 + tiempo * 1.8) * 0.8)
			var y := roundf(c["nivel"] + ola)
			var hondo := terreno.suelo(x) - y
			if hondo > 0.0:
				ci.draw_rect(Rect2(roundf(x), y, 2, ceilf(hondo)), Color(agua, 0.55))
				ci.draw_rect(Rect2(roundf(x), y, 2, 1), Color(0.85, 0.97, 1.0, 0.85))
				if fposmod(x * 0.37 + tiempo * 3.0, 17.0) < 2.0 and hondo > 6.0:
					ci.draw_rect(Rect2(roundf(x), y + 4.0, 2, 1), Color(0.85, 0.97, 1.0, 0.4))
			x += 2.0


func _dibujar_frente() -> void:
	var ci := _capa_frente
	_dibujar_agua(ci)
	_dibujar_chispas(ci)
	for w in _ondas:
		var n := int(w["r"] * 1.6)
		for i in n:
			if i % 3 != 2:
				Cuerpo.px(ci, w["p"] + Vector2.from_angle(TAU * i / n) * w["r"], Color(w["c"], w["vida"] * 0.8), 2.0)
	var za := arbol_dormido()
	if za >= 0 and viva:
		var p := terreno.arboles[za] + Vector2(-22, 7)
		var lleno: float = despertar[za] / Datos.CANTOS_ARBOL[za]
		ci.draw_rect(Rect2((p - Vector2.ONE).round(), Vector2(46, 6)), Color("0a0c18"))
		ci.draw_rect(Rect2(p.round(), Vector2(44, 4)), Color("26304f"))
		ci.draw_rect(Rect2(p.round(), Vector2(roundf(44.0 * minf(lleno, 1.0)), 4)), Datos.ZONAS_TIERRA[za]["arbol"])
	if escondida > 0.0:
		for k in 9:
			Cuerpo.disco(ci, pos + Vector2.from_angle(k * 0.7 + tiempo * 0.8) * (9.0 + 6.0 * sin(tiempo + k * 2.0)), 5.0 + radio * 0.6, Color(Datos.DONES["esporas"]["color"], 0.16 * minf(escondida, 1.0)))
	if not viva:
		_dibujar_letreros(ci)
		return
	var oye := por_convencer(105.0)
	for e in seres:
		var c := e.centro()
		if not en_vista(c, 0.0):
			continue
		var p := (c - Vector2(0, e.radio * 1.5 + 9.0 + 3.0 * e.cuerpo.gen("zanco"))).round()
		if e.aliado:
			_corazon(ci, p, Color("ffa8e0"))
			if e.vida < e.vida_max * 0.98:
				ci.draw_rect(Rect2(p + Vector2(-6, 5), Vector2(12, 2)), Color("0a0c18"))
				ci.draw_rect(Rect2(p + Vector2(-6, 5), Vector2(roundf(12.0 * e.vida / e.vida_max), 2)), Color("8dff7a"))
		elif e.caza() or e.enojo > 0.0:
			var fuerte := e.estado == "prepara"
			var g := 5.0 if fuerte else 3.0
			if e.contra_jugador or c.distance_to(pos) < 150.0:
				for y in int(g) + 1:
					ci.draw_rect(Rect2(p + Vector2(-g + y - 1, y - g - 1), Vector2((g - y) * 2.0 + 3.0, 2)), Color("0a0c18"))
				for y in int(g) + 1:
					ci.draw_rect(Rect2(p + Vector2(-g + y, y - g), Vector2((g - y) * 2.0 + 1.0, 1)), Color("fff3b0") if fuerte and int(tiempo * 14.0) % 2 == 0 else Color("ff5a5a"))
			if e.vida < e.vida_max:
				ci.draw_rect(Rect2(p + Vector2(-8, 3), Vector2(16, 3)), Color("0a0c18"))
				ci.draw_rect(Rect2(p + Vector2(-7, 4), Vector2(roundf(14.0 * maxf(e.vida, 0.0) / e.vida_max), 1)), Color("ff5a5a"))
		elif e == oye:
			# Nota musical; se enciende cuando conviene cantar
			var bien := e.brilla()
			var col := Color("ffa8e0") if bien else Color("6d7f9c")
			ci.draw_rect(Rect2(p + Vector2(-1, -8), Vector2(6, 9)), Color("0a0c18"))
			ci.draw_rect(Rect2(p + Vector2(2, -7), Vector2(1, 6)), col)
			ci.draw_rect(Rect2(p + Vector2(2, -7), Vector2(3, 1)), col)
			ci.draw_rect(Rect2(p + Vector2(0, -2), Vector2(3, 2)), col)
			var n := ceili(e.umbral())
			for k in n:
				Cuerpo.px(ci, p + Vector2(k * 3 - n * 1.5, 3), Color("ffa8e0") if e.confianza > k else Color("26304f"), 2.0)
		elif e.modo == "chico" and c.distance_to(pos) < 100.0:
			Cuerpo.px(ci, p - Vector2(2, 2), Color("0a0c18"), 4.0)
			Cuerpo.px(ci, p - Vector2(1, 1), Color("8dff7a"), 2.0)
	_dibujar_letreros(ci)


func _corazon(ci: CanvasItem, p: Vector2, c: Color) -> void:
	ci.draw_rect(Rect2(p + Vector2(-3, -4), Vector2(7, 7)), Color("0a0c18"))
	ci.draw_rect(Rect2(p + Vector2(-2, -3), Vector2(2, 3)), c)
	ci.draw_rect(Rect2(p + Vector2(1, -3), Vector2(2, 3)), c)
	ci.draw_rect(Rect2(p + Vector2(-1, -2), Vector2(3, 3)), c)
	Cuerpo.px(ci, p + Vector2(0, 1), c)
