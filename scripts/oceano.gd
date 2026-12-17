class_name Oceano
extends Node2D
## La partida: jugador, seres, comida, fuentes, cámara y dibujo. Las ventanas y botones están en hud.gd.

signal generacion_lista
signal fuente_tocada(zona: int)
signal murio
signal zona_nueva(zona: int)
signal primera_vez(clave: String)

const MAX_SERES := 32
const MAX_MOTAS := 44

var mundo: Mundo
var hud: Hud
var seres: Array[Ser] = []
var motas: Array = []                 ## Plancton y trozos de presa: {p, v, valor, c, carne}
var chispas: Array = []               ## Partículas
var letreros: Array = []              ## Textos que flotan
var burbujas := 0.0

# Jugador
var cuerpo: Cuerpo
var pos := Vector2.ZERO
var velocidad := Vector2.ZERO
var dir := Vector2.RIGHT
var radio := 4.0
var viva := true
var aliento := 1.0
var impulsando := false
var agotado := false
var invul := 0.0
var espera_don := 0.0
var escondida := 0.0
var remolino := 0.0
var lista := false                    ## Ya puede evolucionar
var entrada := Vector2.ZERO           ## La pone el HUD (o el bot de pruebas)
var boton_impulso := false
var temblor := 0.0

var tiempo := 0.0
var zona := -1
var rincones := {}
var cam := Vector2.ZERO
var vista := Vector2(320, 180)
var _aparecer := 0.0
var _grupos := 1
var _meta_rumbo := -2
var _fuente_cerca := -1
var _anillo := Vector4.ZERO           ## Onda de los dones
var _avisos := {}
var _golpe_embestida := 0.0

var _fondo: ColorRect
var _mat: ShaderMaterial
var _capa_plantas := Node2D.new()
var _capa_brillo := Node2D.new()
var _capa_vida := Node2D.new()
var _capa_frente := Node2D.new()
var _corales: Array[Texture2D] = []


func _ready() -> void:
	if not Especie.hay_especie:
		Especie.nueva()
	mundo = Mundo.new(Especie.semilla)
	if Especie.lugar == Vector2.ZERO:
		Especie.lugar = mundo.inicio
	pos = Especie.lugar
	radio = Especie.radio()
	cuerpo = Cuerpo.new(Especie.genes, radio, pos)
	for n in ["coral_0", "coral_1", "coral_2", "coral_3"]:
		_corales.append(load("res://arte/%s.png" % n))
	_crear_fondo()
	for c in [_capa_plantas, _capa_brillo, _capa_vida, _capa_frente]:
		add_child(c)
	var suma := CanvasItemMaterial.new()
	suma.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_capa_brillo.material = suma
	_capa_plantas.draw.connect(_dibujar_plantas)
	_capa_brillo.draw.connect(_dibujar_brillo)
	_capa_vida.draw.connect(_dibujar_vida)
	_capa_frente.draw.connect(_dibujar_frente)
	vista = get_viewport_rect().size
	cam = pos - vista * 0.5
	hud = Hud.new()
	hud.o = self
	add_child(hud)
	for i in 18:
		_poblar(120.0, 330.0)
	for i in MAX_MOTAS:
		_nueva_mota(20.0, 260.0)
	Sonido.musica("mar")


func _crear_fondo() -> void:
	var capa := CanvasLayer.new()
	capa.layer = -10
	add_child(capa)
	_fondo = ColorRect.new()
	_fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(_fondo)
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://sombreadores/mar.gdshader")
	_fondo.material = _mat
	_mat.set_shader_parameter("mapa", mundo.textura)
	_mat.set_shader_parameter("ruido", ruido_fondo())
	poner_paleta(_mat)


static func ruido_fondo() -> ImageTexture:
	var r := FastNoiseLite.new()
	r.seed = 7
	r.frequency = 0.022
	r.fractal_octaves = 4
	return ImageTexture.create_from_image(r.get_seamless_image(256, 256))


static func poner_paleta(m: ShaderMaterial) -> void:
	for k in ["agua_a", "agua_b", "roca", "borde", "brillo"]:
		var l := PackedVector3Array()
		for z in Datos.ZONAS:
			l.append(Vector3(z[k].r, z[k].g, z[k].b))
		m.set_shader_parameter(k, l)
	var luces := PackedFloat32Array()
	for z in Datos.ZONAS:
		luces.append(z["luz"])
	m.set_shader_parameter("luz", luces)


func oculto() -> bool:
	return escondida > 0.0 or invul > 1.2


# --- Ciclo ---
func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	tiempo += delta
	vista = get_viewport_rect().size
	if viva:
		_mover_jugador(delta)
	_mover_seres(delta)
	_comida(delta)
	_poblacion(delta)
	_fuentes(delta)
	_efectos(delta)
	_camara(delta)
	for c in [_capa_plantas, _capa_brillo, _capa_vida, _capa_frente]:
		c.queue_redraw()


func _mover_jugador(delta: float) -> void:
	radio = move_toward(radio, Especie.radio(), delta * 3.0)
	cuerpo.crecer(radio)
	invul -= delta
	espera_don -= delta
	escondida -= delta
	_golpe_embestida -= delta
	# Impulso
	var quiere := boton_impulso and entrada.length() > 0.1 and not agotado
	if quiere and not impulsando:
		Especie.anotar("nado")
		Sonido.tocar("impulso", randf_range(0.95, 1.1))
	impulsando = quiere
	if impulsando:
		aliento -= delta / Especie.aliento_max()
		if aliento <= 0.0:
			agotado = true
		if randf() < delta * 26.0:
			_chispa(pos - dir * radio, -dir * 24.0 + _azar(12.0), Color(0.8, 1, 1, 0.7), 0.5)
	else:
		aliento = minf(aliento + delta * 0.55, 1.0)
		if aliento > 0.3 or not boton_impulso:
			agotado = agotado and aliento < 0.3
	var rap := Especie.velocidad() * (Datos.IMPULSO if impulsando else 1.0)
	velocidad = velocidad.lerp(entrada.limit_length(1.0) * rap, 1.0 - exp(-delta * (5.5 if impulsando else 4.0)))
	if entrada.length() > 0.1:
		dir = dir.slerp(entrada.normalized(), 1.0 - exp(-delta * 8.0)).normalized()
	pos += velocidad * delta
	pos = mundo.corregir(pos, minf(radio, 11.0))
	cuerpo.mover(pos, dir, delta, velocidad.length())
	# Luz: baja muy despacio; los simbiontes la reponen.
	var v := -Especie.hambre() + 0.75 * Especie.nivel("simbiontes")
	Especie.vida = clampf(Especie.vida + v * delta, 0.0, Especie.vida_max())
	if Especie.vida <= 0.0:
		_morir()
	# Exploración
	var r := Vector2i(pos / 240.0)
	if not rincones.has(r):
		rincones[r] = true
		if rincones.size() > 1:
			Especie.anotar("viaje")
	var z := Mundo.zona_de(pos.y)
	if z != zona:
		zona = z
		zona_nueva.emit(z)
	_rumbo()


func _rumbo() -> void:
	var m := -1
	if not Especie.fuentes[zona]:
		m = zona
	else:
		for z in Mundo.N_ZONAS:
			if not Especie.fuentes[z]:
				m = z
				break
	if m != _meta_rumbo:
		_meta_rumbo = m
		if m >= 0:
			mundo.trazar(mundo.fuentes[m])
		else:
			mundo.destino = Vector2.INF


func _mover_seres(delta: float) -> void:
	for e in seres:
		e.mover(self, delta)
	if viva:
		_contactos(delta)
	# Cazadores que se comen a otros
	for e in seres:
		if e.presa and not e.presa.muerto and e.descanso <= 0.0:
			if e.boca().distance_to(e.presa.pos) < e.radio * 0.8 + e.presa.radio * 0.6:
				_reventar(e.presa, 1)
				e.presa = null
				e.descanso = randf_range(4.0, 8.0)
	var i := seres.size() - 1
	while i >= 0:
		var e := seres[i]
		if e.muerto or e.pos.distance_to(pos) > 430.0 + e.radio * 4.0:
			if e.tras_jugador:
				e.soltar(self)
			seres.remove_at(i)
		i -= 1


func _contactos(_delta: float) -> void:
	var boca := cuerpo.boca_en()
	var abierta := 0.0
	for e in seres:
		if e.muerto:
			continue
		var t := pos.distance_to(e.pos)
		if t > 60.0 + radio + e.radio * 4.0:
			continue
		if Especie.puede_comer(e.radio, radio):
			var db := boca.distance_to(e.pos) if e.modo == "medusa" else minf(boca.distance_to(e.pos), e.cuerpo.distancia(boca) + e.radio * 0.6)
			if db < radio * 1.2 + e.radio + 12.0:
				abierta = 1.0
			if db < radio * 0.85 + e.radio * 0.7 + Especie.alcance() * 0.5:
				_comer_ser(e)
			continue
		# Más grande que tú
		var toca := e.cuerpo.distancia(pos) < radio * 0.8 if e.modo != "medusa" else t < radio * 0.7 + e.radio
		if not toca:
			continue
		if impulsando and _golpe_embestida <= 0.0 and e.modo != "medusa":
			_golpe_embestida = 0.45
			_herir(e, 9.0 + 7.0 * Especie.nivel("mandibula") + 5.0 * Especie.nivel("espinas"))
			velocidad = (pos - e.pos).normalized() * 70.0
			Sonido.tocar("embestida", randf_range(0.9, 1.1))
		if invul > 0.0 or e.aturdido > 0.0:
			continue
		if e.modo == "medusa":
			_danar(8.0 + e.radio * 0.6, e.pos)
		elif e.modo == "cazador" and e.espera_mordida <= 0.0 and radio < e.radio * 0.95 and not oculto():
			if e.boca().distance_to(pos) < e.radio * 0.9 + radio:
				e.espera_mordida = 1.4
				e.mordio = true
				_danar(Datos.DANO_BASE + e.radio * Datos.DANO_POR_RADIO, e.pos)
				Especie.anotar("golpe")
				if Especie.nivel("espinas") > 0:
					_herir(e, 22.0 * Especie.nivel("espinas"))
					e.miedo = 2.5
					e.soltar(self)
	cuerpo.boca = move_toward(cuerpo.boca, abierta, 0.18)


func _comer_ser(e: Ser) -> void:
	e.muerto = true
	Especie.anotar("caza")
	var valor := pow(e.radio, 1.15) * 0.6
	_alimentar(valor)
	for i in 5 + int(e.radio):
		_chispa(e.pos + _azar(e.radio), _azar(34.0), e.cuerpo.c_luz if i % 2 else e.cuerpo.c_brillo, 0.6)
	Sonido.tocar("comer", clampf(1.35 - e.radio * 0.045, 0.6, 1.4))
	if e.radio > 4.0:
		Especie.vibrar(18)
	primera_vez.emit("presa")


func _alimentar(valor: float) -> void:
	Especie.vida = minf(Especie.vida + valor * 2.6, Especie.vida_max())
	Especie.avance += valor
	if Especie.avance >= Especie.meta() and not lista:
		lista = true
		Sonido.tocar("lista")
		generacion_lista.emit()


func _danar(cuanto: float, desde: Vector2) -> void:
	Especie.vida -= Especie.dano_recibido(cuanto)
	invul = 1.0
	cuerpo.golpe = 1.0
	temblor = 4.0
	velocidad = (pos - desde).normalized() * 130.0
	Sonido.tocar("golpe", randf_range(0.9, 1.1))
	Especie.vibrar(60)
	for i in 10:
		_chispa(pos, _azar(60.0), cuerpo.c_brillo, 0.7)
	if Especie.vida <= 0.0:
		_morir()


func _herir(e: Ser, cuanto: float) -> void:
	e.vida -= cuanto
	e.cuerpo.golpe = 1.0
	for i in 5:
		_chispa(e.pos + _azar(e.radio), _azar(40.0), e.cuerpo.c_luz, 0.5)
	if e.vida <= 0.0 and not e.muerto:
		Especie.anotar("caza", 2)
		_reventar(e, 4)


## Muere y deja trozos que cualquiera puede comer.
func _reventar(e: Ser, trozos: int) -> void:
	e.muerto = true
	for i in trozos:
		motas.append({"p": e.pos + _azar(e.radio), "v": _azar(22.0), "valor": pow(e.radio, 1.15) * 0.6 / trozos, "c": e.cuerpo.c_luz, "carne": true})
	for i in 8:
		_chispa(e.pos, _azar(46.0), e.cuerpo.c_base, 0.7)


func _morir() -> void:
	if not viva:
		return
	viva = false
	Especie.vida = 0.0
	Especie.muertes += 1
	for i in 40:
		_chispa(pos + _azar(radio), _azar(70.0), cuerpo.c_brillo if i % 2 else cuerpo.c_luz, 1.6)
	for e in seres:
		e.tras_jugador = false
		e.presa = null
	Sonido.tocar("muerte")
	murio.emit()


func renacer() -> void:
	Especie.avance *= 0.5
	lista = false
	Especie.vida = Especie.vida_max()
	pos = Especie.lugar
	velocidad = Vector2.ZERO
	invul = 4.0
	viva = true
	aliento = 1.0
	seres.clear()
	motas.clear()
	letreros.clear()
	radio = Especie.radio()
	cuerpo = Cuerpo.new(Especie.genes, radio, pos)
	cam = pos - vista * 0.5
	for i in 14:
		_poblar(140.0, 330.0)
	for i in MAX_MOTAS:
		_nueva_mota(20.0, 260.0)
	Especie.guardar()


func evolucionar(op: Dictionary) -> void:
	Especie.evolucionar(op)
	lista = false
	var viejos := cuerpo.puntos
	cuerpo = Cuerpo.new(Especie.genes, radio, pos, dir)
	for i in mini(viejos.size(), cuerpo.puntos.size()):
		cuerpo.puntos[i] = viejos[i]
	invul = 2.5
	onda(pos, cuerpo.c_brillo)
	for i in 30:
		_chispa(pos + _azar(radio), _azar(80.0), cuerpo.c_brillo if i % 2 else cuerpo.c_luz, 1.2)
	Sonido.tocar("evolucion")
	Especie.vibrar(90)


func onda(p: Vector2, _c: Color) -> void:
	_anillo = Vector4(p.x, p.y, 4.0, 1.0)


# --- Dones ---
func usar_don() -> void:
	if Especie.don == "" or espera_don > 0.0 or not viva:
		return
	espera_don = Datos.DONES[Especie.don]["espera"]
	var c: Color = Datos.DONES[Especie.don]["color"]
	Sonido.tocar("don_" + Especie.don)
	match Especie.don:
		"destello":
			onda(pos, c)
			for e in seres:
				if e.pos.distance_to(pos) < 115.0 + e.radio:
					e.aturdido = 2.8
					if e.tras_jugador:
						e.soltar(self)
		"esporas":
			escondida = 4.5
			for i in 46:
				_chispa(pos + _azar(16.0), _azar(30.0), Color(c, 0.8), randf_range(2.5, 4.5))
		"remolino":
			remolino = 2.2
		"descarga":
			onda(pos, c)
			temblor = 3.0
			for e in seres.duplicate():
				if e.pos.distance_to(pos) < 85.0 + e.radio and not e.muerto:
					_herir(e, 55.0 + Especie.generacion * 6.0)
					e.aturdido = 1.0


# --- Comida suelta y brotes ---
func _comida(delta: float) -> void:
	var boca := cuerpo.boca_en()
	var toma := radio * 0.9 + 2.5 + Especie.alcance()
	var i := motas.size() - 1
	while i >= 0:
		var m: Dictionary = motas[i]
		m["v"] = m["v"] * (1.0 - delta * 0.8) + Vector2(sin(tiempo * 0.7 + i), 0.5) * delta * 5.0
		m["p"] += m["v"] * delta
		var t: float = m["p"].distance_to(boca)
		if viva and t < toma + 16.0 and t > 1.0:
			m["p"] += (boca - m["p"]) / t * delta * 46.0
		if viva and t < toma:
			_alimentar(m["valor"] * (1.0 if m["carne"] else 1.0 + 0.4 * Especie.nivel("filtros")))
			if not m["carne"]:
				Especie.anotar("pasto")
			_chispa(m["p"], _azar(14.0), m["c"], 0.35)
			Sonido.tocar("brote", randf_range(0.9, 1.35))
			motas.remove_at(i)
		elif t > 300.0 or mundo.roca_en(m["p"]) > 0.56:
			motas.remove_at(i)
		i -= 1
	if motas.size() < MAX_MOTAS and randf() < delta * 9.0:
		_nueva_mota(190.0, 270.0)
	if not viva:
		return
	for pl in mundo.plantas_en(Rect2(boca - Vector2(60, 60), Vector2(120, 190))):
		for b in pl["brotes"]:
			if b["listo"] <= tiempo and Mundo.punto_planta(pl, b["t"], tiempo).distance_to(boca) < toma + 2.0:
				b["listo"] = tiempo + randf_range(30.0, 50.0)
				_alimentar(1.1 * (1.0 + 0.4 * Especie.nivel("filtros")) * (1.0 + 0.35 * pl["zona"]))
				Especie.anotar("pasto")
				Sonido.tocar("brote", randf_range(0.7, 0.9))
				primera_vez.emit("brote")
				for k in 4:
					_chispa(Mundo.punto_planta(pl, b["t"], tiempo), _azar(20.0), Datos.ZONAS[pl["zona"]]["comida"], 0.5)


func _nueva_mota(a: float, b: float) -> void:
	var c := mundo.lugar_libre(pos, a, b, 5)
	if c == Vector2.INF:
		return
	var z := Mundo.zona_de(c.y)
	for i in randi_range(2, 5):
		motas.append({"p": c + _azar(16.0), "v": _azar(5.0), "valor": 0.45 * (1.0 + 0.35 * z), "c": Datos.ZONAS[z]["comida"], "carne": false})


# --- Población ---
func _poblacion(delta: float) -> void:
	_aparecer -= delta
	if _aparecer <= 0.0:
		_aparecer = 0.35
		if seres.size() < MAX_SERES:
			_poblar(vista.length() * 0.5 + 30.0, 400.0)


func _poblar(a: float, b: float) -> void:
	var p := mundo.lugar_libre(pos, a, b, 8)
	if p == Vector2.INF:
		return
	var z := Mundo.zona_de(p.y)
	var cazadores := 0
	var medusas := 0
	var antiguo := false
	for e in seres:
		cazadores += int(e.modo == "cazador")
		medusas += int(e.modo == "medusa")
		antiguo = antiguo or e.fantasma
	if z == 3 and not antiguo and p.y > Mundo.ALTO_ZONA * 3 + 350 and randf() < 0.10:
		var g := Ser.new(Datos.ANTIGUO, pos + Vector2.from_angle(randf() * TAU) * 390.0)
		g.fantasma = true
		g.vida = 900.0
		seres.append(g)
		if not _avisos.has("antiguo"):
			_avisos["antiguo"] = true
			Sonido.tocar("antiguo")
			primera_vez.emit("antiguo")
		return
	var max_caz := 1 if Especie.generacion == 1 else 3 + z
	var l: Array = Datos.FAUNA[z].filter(func(d): return not (d["modo"] == "cazador" and cazadores >= max_caz) and not (d["modo"] == "medusa" and medusas >= 4))
	var total := 0
	for d in l:
		total += d["peso"]
	var n := randi() % total
	for d in l:
		n -= d["peso"]
		if n < 0:
			_grupos += 1
			for i in d.get("grupo", 1):
				var q: Vector2 = p + (_azar(22.0) if i > 0 else Vector2.ZERO)
				if mundo.roca_en(q) < 0.45:
					var s := Ser.new(d, q, _grupos)
					if d["modo"] == "cazador" and randf() < Especie.prob_alfa():
						s.volver_alfa(radio)
						primera_vez.emit("alfa")
					seres.append(s)
			return


func aviso_peligro(_e: Ser) -> void:
	primera_vez.emit("peligro")
	if not _avisos.has("alarma") or tiempo - _avisos["alarma"] > 3.0:
		_avisos["alarma"] = tiempo
		Sonido.tocar("alarma")


func escapo(e: Ser) -> void:
	if viva and e.pos.distance_to(pos) < 380.0:
		Especie.anotar("huida")
		letrero("¡Escapaste!", pos - Vector2(0, radio + 12), Color("c9b8ff"))


# --- Fuentes ---
func _fuentes(delta: float) -> void:
	if not viva:
		return
	for z in Mundo.N_ZONAS:
		var f := mundo.fuentes[z]
		var t := pos.distance_to(f)
		if t < 34.0 + radio * 0.5:
			if Especie.fuentes[z]:
				Especie.vida = minf(Especie.vida + 14.0 * delta, Especie.vida_max())
				Especie.lugar = f - Vector2(0, 24)
			if _fuente_cerca != z:
				_fuente_cerca = z
				if not Especie.fuentes[z]:
					Especie.fuentes[z] = true
					Especie.lugar = f - Vector2(0, 24)
					Especie.vida = Especie.vida_max()
					onda(f, Color.WHITE)
					Sonido.tocar("fuente")
					Especie.guardar()
				fuente_tocada.emit(z)
		elif _fuente_cerca == z and t > 80.0:
			_fuente_cerca = -1


# --- Partículas, textos y cámara ---
func _azar(r: float) -> Vector2:
	return Vector2.from_angle(randf() * TAU) * randf() * r


func _chispa(p: Vector2, v: Vector2, c: Color, dura: float) -> void:
	if chispas.size() < 160:
		chispas.append([p, v, c, dura, dura])


func letrero(t: String, p: Vector2, c: Color) -> void:
	letreros.append({"t": t, "p": p, "c": c, "vida": 1.4})


func _efectos(delta: float) -> void:
	var i := chispas.size() - 1
	while i >= 0:
		var c: Array = chispas[i]
		c[0] += c[1] * delta
		c[1] *= 1.0 - delta * 2.2
		c[3] -= delta
		if c[3] <= 0.0:
			chispas.remove_at(i)
		i -= 1
	i = letreros.size() - 1
	while i >= 0:
		letreros[i]["vida"] -= delta
		letreros[i]["p"] += Vector2(0, -12.0 * delta)
		if letreros[i]["vida"] <= 0.0:
			letreros.remove_at(i)
		i -= 1
	if _anillo.w > 0.0:
		_anillo.z += 210.0 * delta
		_anillo.w -= delta * 1.5
	if remolino > 0.0:
		remolino -= delta
		for e in seres:
			var v := pos - e.pos
			if Especie.puede_comer(e.radio, radio) and v.length() < 130.0:
				e.pos += (v.normalized() * 95.0 + v.normalized().orthogonal() * 60.0) * delta
		for m in motas:
			var v: Vector2 = pos - m["p"]
			if v.length() < 130.0:
				m["v"] = v.normalized() * 110.0 + v.normalized().orthogonal() * 50.0
		_chispa(pos + Vector2.from_angle(tiempo * 9.0) * randf_range(40, 110), Vector2.from_angle(tiempo * 9.0 + 2.4) * 90.0, Datos.DONES["remolino"]["color"], 0.5)
	temblor = maxf(temblor - delta * 12.0, 0.0)


func _camara(delta: float) -> void:
	var meta_cam := pos + velocidad * 0.35 - vista * 0.5
	cam = cam.lerp(meta_cam, 1.0 - exp(-delta * 4.5))
	cam = cam.clamp(Vector2.ZERO, Vector2(Mundo.ANCHO, Mundo.ALTO) - vista)
	var c := (cam + _azar(temblor)).round()
	position = -c
	_mat.set_shader_parameter("cam", c)
	_mat.set_shader_parameter("tam", vista)
	_mat.set_shader_parameter("jugador", pos)
	_mat.set_shader_parameter("vision", Especie.vision())
	_mat.set_shader_parameter("tiempo", tiempo)
	_mat.set_shader_parameter("destello", _anillo)


func en_vista(p: Vector2, margen := 20.0) -> bool:
	return Rect2(cam, vista).grow(margen).has_point(p)


# --- Dibujo ---
func _dibujar_plantas() -> void:
	var ci := _capa_plantas
	for pl in mundo.plantas_en(Rect2(cam - Vector2(30, 10), vista + Vector2(60, 110))):
		var z: Dictionary = Datos.ZONAS[pl["zona"]]
		var oscuro: Color = z["borde"].lerp(z["brillo"], 0.10)
		var claro: Color = z["borde"].lerp(z["brillo"], 0.55)
		match pl["tipo"]:
			"alga":
				var n := maxi(3, int(pl["alto"] / 6.0))
				var ant: Vector2 = pl["p"]
				for i in range(1, n + 1):
					var q := Mundo.punto_planta(pl, float(i) / n, tiempo)
					ci.draw_line(ant.round(), q.round(), oscuro if i < n * 0.6 else claro, 2.0)
					var s := 1.0 if (i + pl["var"]) % 2 == 0 else -1.0
					var h := 7.0 * (1.15 - float(i) / n) + 2.0
					Cuerpo.tri(ci, q + Vector2(0, 2), q + Vector2(s * h, -h * 0.8), q + Vector2(0, -2.5), claro if i % 2 == 0 else oscuro.lerp(claro, 0.45))
					ant = q
			"anemona":
				for k in 7:
					var a := -PI * 0.5 + (k - 3) * 0.30
					var o: Vector2 = pl["p"] + Vector2((k - 3) * 1.3, 0)
					var q := o + Vector2.from_angle(a + sin(tiempo * 1.2 + pl["fase"] + k * 0.6) * 0.18) * (9.0 - absf(k - 3))
					ci.draw_line(o.round(), q.round(), claro, 1.0)
					Cuerpo.px(ci, q - Vector2(1, 1), z["brillo"], 2.0)
			"hongo":
				var h: float = pl["alto"] * 0.45
				var q: Vector2 = pl["p"] - Vector2(0, h)
				ci.draw_rect(Rect2((pl["p"] - Vector2(1, h)).round(), Vector2(2, roundf(h))), oscuro)
				var w: float = 4.0 + pl["var"] * 1.5
				for y in 4:
					var m := roundf(w * sqrt(1.0 - pow(y / 4.0, 2.0)))
					ci.draw_rect(Rect2((q + Vector2(-m, -y)).round(), Vector2(m * 2.0, 1)), claro if y > 1 else oscuro.lerp(claro, 0.5))
			"coral":
				var t := _corales[pl["var"]]
				ci.draw_texture(t, (pl["p"] - Vector2(t.get_width() * 0.5, t.get_height() - 2)).round(), z["borde"].lerp(z["brillo"], 0.35 + 0.1 * pl["var"]))
			"chimenea":
				var h: int = 10 + pl["var"] * 4
				for y in h:
					var m := roundf(6.0 - 3.0 * y / h + sin(y * 1.3 + pl["fase"]) * 0.8)
					ci.draw_rect(Rect2((pl["p"] + Vector2(-m, -y)).round(), Vector2(m * 2.0, 1)), z["roca"].lerp(z["borde"], 0.25 + 0.5 * y / h))
				ci.draw_rect(Rect2((pl["p"] + Vector2(-2, -h)).round(), Vector2(4, 1)), z["brillo"])
				for k in 5:
					var u := fposmod(tiempo * 0.35 + k * 0.2 + pl["fase"], 1.0)
					Cuerpo.px(ci, pl["p"] + Vector2(sin(u * 9.0 + k) * 4.0 * u, -h - u * 46.0), Color(z["brillo"].lerp(Color("55405a"), u), 1.0 - u), 2.0)
		for b in pl["brotes"]:
			if b["listo"] <= tiempo:
				var q := Mundo.punto_planta(pl, b["t"], tiempo)
				Cuerpo.disco(ci, q, 2.5, oscuro)
				Cuerpo.disco(ci, q, 1.5, z["comida"])
	for z in Mundo.N_ZONAS:
		if en_vista(mundo.fuentes[z], 90.0):
			_dibujar_fuente(ci, z)


func _dibujar_fuente(ci: CanvasItem, z: int) -> void:
	var f := mundo.fuentes[z]
	var base := f
	while base.y < f.y + 90.0 and mundo.roca_en(base) < 0.5:
		base.y += 2.0
	var c: Color = Datos.DONES[Datos.ZONAS[z]["don"]]["color"]
	var piedra: Color = Datos.ZONAS[z]["borde"].lerp(Color("cfd6e6"), 0.35)
	for k in 5:
		var h: float = [9, 15, 5, 14, 10][k]
		var x := (k - 2) * 11.0
		var y := base.y - 40.0              # Cada piedra se apoya en su propio piso
		while y < base.y + 40.0 and mundo.roca_en(Vector2(f.x + x, y)) < 0.5:
			y += 2.0
		var r := Rect2(Vector2(f.x + x - 3, y - h).round(), Vector2(6, h + 4))
		ci.draw_rect(r.grow(1), Color("0a0c18"))
		ci.draw_rect(r, piedra.darkened(0.35))
		ci.draw_rect(Rect2(r.position, Vector2(6, 2)), piedra)
		Cuerpo.px(ci, r.position + Vector2(2, 5), c if Especie.fuentes[z] else piedra.darkened(0.1), 2.0)
	for k in 14:
		var u := fposmod(tiempo * 0.22 + k / 14.0, 1.0)
		var p := base + Vector2(sin(u * 8.0 + k * 1.9) * (5.0 + 9.0 * u), -6.0 - u * 74.0)
		Cuerpo.px(ci, p, Color(c, (1.0 - u) * (0.55 if Especie.fuentes[z] else 1.0)), 2.0 if k % 3 else 3.0)


func _dibujar_brillo() -> void:
	var ci := _capa_brillo
	for pl in mundo.plantas_en(Rect2(cam - Vector2(30, 10), vista + Vector2(60, 110))):
		for b in pl["brotes"]:
			if b["listo"] <= tiempo:
				Cuerpo.halo(ci, Mundo.punto_planta(pl, b["t"], tiempo), 10.0, Color(Datos.ZONAS[pl["zona"]]["comida"], 0.30))
	for m in motas:
		Cuerpo.halo(ci, m["p"], 6.0, Color(m["c"], 0.28))
	for z in Mundo.N_ZONAS:
		if en_vista(mundo.fuentes[z], 90.0):
			var c: Color = Datos.DONES[Datos.ZONAS[z]["don"]]["color"]
			Cuerpo.halo(ci, mundo.fuentes[z], 76.0, Color(c, (0.2 if Especie.fuentes[z] else 0.38) + 0.06 * sin(tiempo * 2.0)))
	for e in seres:
		if en_vista(e.pos, 60.0):
			e.cuerpo.dibujar_halo(ci)
	if viva:
		cuerpo.dibujar_halo(ci)
		if Especie.don == "remolino" and remolino > 0.0:
			Cuerpo.halo(ci, pos, 76.0, Color(Datos.DONES["remolino"]["color"], 0.3))


func _dibujar_vida() -> void:
	var ci := _capa_vida
	for m in motas:
		if m["carne"]:
			Cuerpo.disco(ci, m["p"], 2.0, m["c"])
		else:
			Cuerpo.px(ci, m["p"], m["c"], 2.0)
	for e in seres:
		if en_vista(e.pos, 30.0 + e.radio * 12.0):
			e.cuerpo.dibujar(ci)
			if e.aturdido > 0.0:
				for k in 3:
					Cuerpo.px(ci, e.pos + Vector2.from_angle(tiempo * 5.0 + k * TAU / 3.0) * Vector2(e.radio + 3.0, 3.0) - Vector2(0, e.radio + 4.0), Color("fff3b0"), 2.0)
	if viva and not (invul > 0.0 and invul < 1.0 and int(tiempo * 14.0) % 2 == 0):
		ci.draw_set_transform(Vector2.ZERO)
		cuerpo.dibujar(ci)


func _dibujar_frente() -> void:
	var ci := _capa_frente
	for c in chispas:
		Cuerpo.px(ci, c[0], Color(c[2], c[2].a * minf(1.0, 2.0 * c[3] / c[4])), 2.0 if c[3] / c[4] > 0.5 else 1.0)
	if escondida > 0.0:
		for k in 9:
			Cuerpo.disco(ci, pos + Vector2.from_angle(k * 0.7 + tiempo * 0.8) * (9.0 + 6.0 * sin(tiempo + k * 2.0)), 5.0 + radio * 0.4, Color(Datos.DONES["esporas"]["color"], 0.16 * minf(escondida, 1.0)))
	# Señales: círculo verde, te lo puedes comer; triángulo rojo, te puede comer.
	for e in seres:
		var t := e.pos.distance_to(pos)
		if not viva or t > 105.0 + e.radio or not en_vista(e.pos, 0.0):
			continue
		var p := (e.pos - Vector2(0, e.radio * (1.0 if e.modo == "medusa" else 1.2) + 6.0)).round()
		if Especie.puede_comer(e.radio, radio):
			if e.modo != "cardumen" or e.radio > radio * 0.55:
				Cuerpo.px(ci, p - Vector2(2, 2), Color("0a0c18"), 4.0)
				Cuerpo.px(ci, p - Vector2(1, 1), Color("8dff7a"), 2.0)
		elif e.tras_jugador or (e.modo != "pastor" and e.modo != "cardumen" and radio < e.radio * 0.95):
			var g := 4.0 if e.tras_jugador and int(tiempo * 6.0) % 2 == 0 else 3.0
			for y in int(g) + 1:
				ci.draw_rect(Rect2(p + Vector2(-g + y - 1, y - g - 1), Vector2((g - y) * 2.0 + 3.0, 2)), Color("0a0c18"))
			for y in int(g) + 1:
				ci.draw_rect(Rect2(p + Vector2(-g + y, y - g), Vector2((g - y) * 2.0 + 1.0, 1)), Color("ff5a5a"))
	for l in letreros:
		Interfaz.texto(ci, l["p"], l["t"], Color(l["c"], minf(l["vida"] * 2.0, 1.0)), HORIZONTAL_ALIGNMENT_CENTER)


func _notification(que: int) -> void:
	if que == NOTIFICATION_APPLICATION_PAUSED or que == NOTIFICATION_WM_CLOSE_REQUEST:
		Especie.guardar()
