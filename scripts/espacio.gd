class_name Espacio
extends Partida
## La etapa del espacio: se pilotea la nave viva dentro de un sistema y se salta a otros desde el mapa.
## Las reglas están en Galaxia y el combate en Vuelo; aquí se dibuja, se mueve la cámara y se guarda.

signal acabo(ganaste: bool)
signal mision_nueva

const D := preload("res://scripts/datos_espacio.gd")
const T_SALTO := 1.9

var g: Galaxia
var v: Vuelo
var panel: HudEspacio
var estado := "vuelo"                 ## "vuelo", "salto" o "suelo"
var nave: CuerpoNave
var cerca := -1                       ## Planeta junto a la nave, para bajar
var planeta := -1                     ## Donde se está parado
var salto_a := -1
var salto_t := 0.0
var carga := 0.0                      ## Con enemigos cerca, el salto tarda en cargar
var marcada := -1                     ## Estrella a la que se quiere llegar
var mision := 0
var hechos := {}
var congelado := false
var completa := false

var _mat: ShaderMaterial
var _mundo := Node2D.new()
var _abajo := Node2D.new()
var _planetas: Array = []             ## Un ColorRect con su sombreador por planeta
var _capa := Node2D.new()
var _guarda := 0.0
var _respaldo := 0.0
var _ondas: Array = []                ## Aros que crecen: {p, r, c, t}
var _escoltas: Array = []
var _rumbo := Vector2.RIGHT
var _t_estela := 0.0
var _penumbra := 0.0


func _ready() -> void:
	if not Especie.hay_especie:
		Especie.nueva()
	if Especie.etapa != "espacio":
		Especie.despegar()
	Cuerpo.preparar()
	g = Galaxia.new()
	if Especie.espacio.is_empty():
		g.formar(randi_range(1, 999999))           # Cada viaje al espacio es un cielo distinto
		g.heredar(Especie.nacion)
	else:
		_desempacar(Especie.espacio)
	v = Vuelo.new(g)
	nave = CuerpoNave.new(Especie.genes)
	for k in 3:
		_escoltas.append(CuerpoNave.new(Especie.genes, 3.6))
	_respaldo = g.ciclo
	Especie.empacar = empacar
	var fondo := CanvasLayer.new()
	fondo.layer = -10
	add_child(fondo)
	var f := ColorRect.new()
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://sombreadores/espacio.gdshader")
	_mat.set_shader_parameter("ruido", Oceano.ruido_fondo())
	f.material = _mat
	fondo.add_child(f)
	add_child(_mundo)
	_mundo.add_child(_abajo)
	_mundo.add_child(_capa)
	_abajo.draw.connect(_dibujar_abajo)
	_capa.draw.connect(_dibujar)
	vista = get_viewport_rect().size
	g.aviso.connect(func(t, s, urge): panel.noticia(t, s, urge))
	g.fin.connect(_al_fin)
	panel = HudEspacio.new()
	panel.o = self
	add_child(panel)
	_llegar(Vector2.ZERO)
	if g.ciclo < 0.1:                             # La primera vez se sale de tu mundo
		v.pos = Vuelo.lugar(g.estrellas[g.casa]["planetas"][1]) + Vector2(0, 44)
		v.vel = Vector2(0, 40)
		v.mira = Vector2.DOWN
	_camara(1.0)
	Sonido.musica("espacio")


func _exit_tree() -> void:
	if Especie.empacar.is_valid() and Especie.empacar.get_object() == self:
		Especie.empacar = Callable()


# ==================== Guardado ====================
func empacar() -> void:
	var d := g.empacar()
	d["mision"] = mision
	d["hechos"] = hechos.keys()
	d["marcada"] = marcada
	d["completa"] = completa
	Especie.espacio = d


func _desempacar(d: Dictionary) -> void:
	g.desempacar(d)
	mision = int(d.get("mision", 0))
	marcada = int(d.get("marcada", -1))
	completa = d.get("completa", false)
	for h in d.get("hechos", []):
		hechos[h] = true


## Regresa a un momento guardado antes de perder.
func renacer(atras := 1) -> void:
	for k in mini(atras - 1, Especie.espacio_ciclos.size() - 1):
		Especie.espacio_ciclos.pop_back()
	Especie.espacio = Especie.espacio_ciclos[-1].duplicate(true) if not Especie.espacio_ciclos.is_empty() else {}
	Especie.empacar = Callable()
	get_tree().paused = false
	get_tree().reload_current_scene()


func _al_fin(gana: bool) -> void:
	viva = gana
	Especie.guardar()
	acabo.emit(gana)


# ==================== El tiempo ====================
func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	vista = get_viewport_rect().size
	tiempo += delta
	if not get_tree().paused and not congelado:
		match estado:
			"vuelo": _volar(delta)
			"salto": _saltando(delta)
	_mover_chispas(delta)
	var i := _ondas.size() - 1
	while i >= 0:
		_ondas[i]["t"] += delta * 2.2
		if _ondas[i]["t"] >= 1.0:
			_ondas.remove_at(i)
		i -= 1
	temblor = maxf(temblor - delta * 9.0, 0.0)
	_camara(delta)
	_abajo.queue_redraw()
	_capa.queue_redraw()


func _volar(delta: float) -> void:
	if carga > 0.0:
		carga -= delta
		if carga <= 0.0:
			_arrancar_salto()
			return
	v.avanzar(delta)
	g.pasar(delta / D.SEG_CICLO)
	_sucesos()
	pos = v.pos
	velocidad = v.vel
	viva = not v.caida
	nave.mover(v.mira, delta, v.vel.length())
	for k in v.escoltas.size():
		_escoltas[k].mover(v.escoltas[k]["dir"], delta, v.escoltas[k]["v"].length())
	_t_estela -= delta
	if _t_estela <= 0.0 and v.vel.length() > 26.0 and viva:
		_t_estela = 0.05 if v.impulso else 0.10
		_chispa(v.pos - v.mira * 14.0, -v.mira * 22.0 + _azar(8.0), Color(nave.b.c_brillo, 0.8), 0.5 if v.impulso else 0.35)
	if v.cargando() and randf() < delta * 16.0:       # La luz que entra
		var u := Vector2.from_angle(randf() * TAU)
		_chispa(v.pos + u * 20.0, -u * 42.0, Color("fff3b0"), 0.4)
	cerca = -1
	if not peligro():
		for k in g.estrellas[g.aqui]["planetas"].size():
			var p: Dictionary = g.estrellas[g.aqui]["planetas"][k]
			if Vuelo.lugar(p).distance_to(v.pos) < p["r"] + 16.0:
				cerca = k
	_guia()
	_guarda += delta
	if _guarda > 25.0:
		_guarda = 0.0
		Especie.guardar()
	if g.ciclo > _respaldo + 14.0 and not v.pelea and not g.terminada:
		_respaldo = g.ciclo
		Especie.respaldar_espacio()


func peligro() -> bool:
	return v.oleada >= 0.0 or v.enemigos.any(func(e): return e["t"] != "roca" and e["p"].distance_to(v.pos) < 135.0)


# ==================== Saltar ====================
func saltar_a(s: int) -> bool:
	if estado != "vuelo" or not g.puede_saltar(s) or v.oleada >= 0.0:
		return false
	salto_a = s
	if peligro():
		carga = 2.2
		panel.avisar("Cargando el salto…", 2.2)
	else:
		_arrancar_salto()
	return true


func _arrancar_salto() -> void:
	carga = 0.0
	estado = "salto"
	salto_t = 0.0
	_rumbo = (g.estrellas[salto_a]["pos"] - g.estrellas[g.aqui]["pos"]).normalized()
	Sonido.tocar("salto_luz")
	Especie.vibrar(60)
	panel.controles.soltar_todo()


func _saltando(delta: float) -> void:
	salto_t += delta
	v.mira = Vuelo._girar(v.mira, _rumbo, delta * 9.0)
	nave.mover(v.mira, delta, 160.0)
	v.pos += v.mira * delta * (40.0 + 260.0 * smoothstep(0.2, 0.6, salto_t))
	pos = v.pos
	if salto_a >= 0 and salto_t > T_SALTO * 0.6:
		var de: Vector2 = g.estrellas[g.aqui]["pos"]
		var s := salto_a
		salto_a = -1
		g.saltar(s)
		_llegar(de - g.estrellas[s]["pos"])
	if salto_t >= T_SALTO:
		estado = "vuelo"


func _llegar(desde: Vector2) -> void:
	v.entrar(desde)
	pos = v.pos
	cam = _cam_meta()
	chispas.clear()
	_ondas.clear()
	_poner_planetas()
	var e: Dictionary = g.estrellas[g.aqui]
	if marcada == g.aqui:
		marcada = -1
	for q in g.cumplir():
		panel.encargo_cumplido(q)
	if desde == Vector2.ZERO:
		return
	hechos["mapa"] = true
	var dice := ""
	match v.que_hay:
		"polillas": dice = "¡Hay polillas comiéndose su luz!"
		"remoras": dice = "¡Cuidado, rémoras! Roban lo que traes"
		"guardias": dice = "Sus guardias vienen por ti"
		"madre": dice = "El nido de la Madre"
	panel.al_llegar(e["nombre"], dice)
	if v.pelea:
		Sonido.tocar("alarma")
	Especie.guardar()


func _poner_planetas() -> void:
	for c in _planetas:
		c.queue_free()
	_planetas.clear()
	for p in g.estrellas[g.aqui]["planetas"]:
		var c := ColorRect.new()
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.material = material_planeta(p)
		_mundo.add_child(c)
		_mundo.move_child(c, _capa.get_index())
		_planetas.append(c)


const TIPOS := ["oceano", "selva", "rocoso", "desierto", "helado", "volcan", "gas", "muerto"]
static var _ruido: ImageTexture

## El mismo material sirve en el espacio, en el mapa y en las ventanas.
static func material_planeta(p: Dictionary) -> ShaderMaterial:
	if _ruido == null:
		_ruido = Oceano.ruido_fondo()
	var m := ShaderMaterial.new()
	m.shader = load("res://sombreadores/planeta.gdshader")
	m.set_shader_parameter("ruido", _ruido)
	m.set_shader_parameter("semilla", float(p["semilla"]))
	m.set_shader_parameter("tipo", TIPOS.find(p["tipo"]))
	var t: Dictionary = D.PLANETAS[p["tipo"]]
	for k in ["a", "b", "c"]:
		m.set_shader_parameter(k, t[k])
	m.set_shader_parameter("anillo", 1.0 if p["tipo"] == "gas" and int(p["semilla"]) % 3 == 0 else 0.0)
	return m


## Lo que cambia con los cuidados: se ve desde el espacio.
static func vestir(m: ShaderMaterial, p: Dictionary, radio: float, sol: Vector2, luz: float, t: float) -> float:
	var lado := ceilf(radio) * (4.2 if p["tipo"] == "gas" else 2.0) + 4.0
	m.set_shader_parameter("lado", lado)
	m.set_shader_parameter("radio", radio)
	m.set_shader_parameter("sol", sol)
	m.set_shader_parameter("luz", luz)
	m.set_shader_parameter("tiempo", t)
	m.set_shader_parameter("agua", p["agua"] / 100.0)
	m.set_shader_parameter("aire", p["aire"] / 100.0)
	m.set_shader_parameter("hielo", clampf((42.0 - p["calor"]) / 42.0, 0.0, 1.0) if p["agua"] > 18.0 else 0.0)
	m.set_shader_parameter("verde", (1.0 if p["vida"] else (0.55 if p["tipo"] in ["selva", "oceano"] else 0.0)) if p["tipo"] != "gas" else 0.0)
	var gente: float = p["colonia"].get("gente", 6.0 if p["pueblo"] >= 0 else 0.0)
	m.set_shader_parameter("ciudades", clampf(gente / 10.0, 0.25, 1.0) if gente > 0.0 else 0.0)
	return lado


# ==================== Bajar y subir ====================
func bajar(k: int) -> void:
	if estado != "vuelo" or k < 0:
		return
	estado = "suelo"
	planeta = k
	v.vel = Vector2.ZERO
	panel.controles.soltar_todo()
	Sonido.tocar("aterriza")
	panel.abrir_mundo(k)
	if g.al_bajar(g.estrellas[g.aqui]["planetas"][k]):
		panel.avisar("Las auroras llenaron tu luz", 3.0)
	Especie.guardar()


func despegar() -> void:
	estado = "vuelo"
	var p: Dictionary = g.estrellas[g.aqui]["planetas"][planeta]
	var u := (v.pos - Vuelo.lugar(p)).normalized()
	v.pos = Vuelo.lugar(p) + u * (p["r"] + 14.0)
	v.vel = u * 60.0
	v.mira = u
	v.escudo = g.parte("escudo")
	planeta = -1
	# Las escoltas que se hayan ganado aquí salen contigo
	while v.escoltas.size() < g.escoltas_max():
		v.escoltas.append({"p": v.pos, "v": Vector2.ZERO, "dir": u, "recarga": 1.0, "vida": 40.0, "fuera": 0.0})
	Sonido.tocar("impulso")


## Después de caer: se amanece en casa.
func volver_a_casa() -> void:
	g.caer()
	if g.terminada:
		return
	estado = "vuelo"
	viva = true
	v.entrar()
	_poner_planetas()
	for p in g.estrellas[g.aqui]["planetas"]:
		if not p["colonia"].is_empty():
			v.pos = Vuelo.lugar(p) + Vector2(0, p["r"] + 18.0)
			v.vel = Vector2(0, 20)
	pos = v.pos
	cam = _cam_meta()
	Especie.guardar()


# ==================== Lo que pasa al volar ====================
func _sucesos() -> void:
	for e in v.eventos:
		match e["e"]:
			"tiro": Sonido.tocar("tiro_nave", randf_range(0.94, 1.06))
			"escupe": Sonido.tocar("tiro_nave", 0.55)
			"pega":
				for k in 2:
					_chispa(e["p"], _azar(40.0), Color("eafff8"), 0.2)
			"muere":
				var c: Color = {"roca": Color("a8a0b4"), "guardia": Color("ffd98a"), "remora": Color("ffb27a"), "escolta": Color("7df3e1")}.get(e["t"], Color("b08ae0"))
				for k in (60 if e["t"] == "madre" else 12):
					_chispa(e["p"] + _azar(4.0), _azar(90.0 if e["t"] == "madre" else 60.0), c if k % 3 else Color("fff3b0"), randf_range(0.4, 0.9))
				_onda(e["p"], 18.0 if e["t"] != "madre" else 90.0, c)
				Sonido.tocar("golpe", randf_range(1.0, 1.4) if e["t"] != "madre" else 0.5)
				if e["t"] == "madre":
					temblor = 9.0
					Especie.vibrar(300)
			"junta":
				if e["que"] == "lumen":
					Sonido.tocar("moneda", randf_range(1.2, 1.5))
				else:
					Sonido.tocar("comer", 1.2)
					letrero("+%d %s" % [e["n"], D.NOMBRE_BIEN[e["que"]]], e["p"], Color("cfe8ff"))
			"herida":
				nave.golpe = 1.0
				temblor = maxf(temblor, 1.5 if e["escudo"] else 3.0)
				Sonido.tocar("golpe", 1.5 if e["escudo"] else 0.8)
				Especie.vibrar(30)
			"cae":
				for k in 50:
					_chispa(e["p"], _azar(80.0), nave.b.c_brillo if k % 2 else Color("ff9a6b"), randf_range(0.6, 1.4))
				_onda(e["p"], 60.0, Color("ff9a6b"))
				temblor = 6.0
				Sonido.tocar("muerte")
				panel.al_caer()
			"don":
				Sonido.tocar("don_" + Especie.don)
				var c: Color = Datos.DONES[Especie.don]["color"]
				_onda(e["p"], 110.0, c)
				for k in 24:
					_chispa(e["p"] + _azar(12.0), _azar(60.0), c, randf_range(0.5, 1.4))
			"llegan":
				Sonido.tocar("alarma")
				panel.noticia("¡Llegan polillas!", g.aqui, true)
			"madre": Sonido.tocar("antiguo", 1.3)
			"nace": _onda(e["p"], 12.0, Color("ff9ad8"))
			"brote": _chispa(e["p"] + _azar(6.0), _azar(30.0), Color("9dff9a"), 0.5)
			"limpio": _al_limpiar(e)
			"brote_vive": panel.abrir_siembra()
			"brote_muere":
				Sonido.tocar("muerte")
				panel.al_perder_brote()
	v.eventos.clear()


func _al_limpiar(e: Dictionary) -> void:
	Sonido.tocar("lista")
	var n: String = g.estrellas[g.aqui]["nombre"]
	match e["que"]:
		"polillas":
			hechos["limpiar"] = true
			panel.avisar("%s vuelve a brillar" % n + (" · +%d de lumen" % e["gana"] if e["gana"] > 0 else ""), 4.0)
			_onda(Vector2.ZERO, 200.0, D.ESTRELLAS[g.estrellas[g.aqui]["tipo"]]["color"])
		"remoras": panel.avisar("Ya no hay rémoras en %s · +%d de lumen" % [n, e["gana"]], 4.0)
		"guardias": panel.avisar("%s ahora es tuya" % n, 4.0)
		"madre": panel.abrir_hallazgo(4)
	for q in g.cumplir():
		panel.encargo_cumplido(q)
	Especie.guardar()


func _onda(p: Vector2, r: float, c: Color) -> void:
	_ondas.append({"p": p, "r": r, "c": c, "t": 0.0})


func usar_don() -> void:
	if estado == "vuelo":
		v.usar_don()


# --- La guía ---
func _guia() -> void:
	if mision >= D.MISIONES.size():
		return
	var ok := false
	match D.MISIONES[mision][0]:
		"volar": ok = v.tiempo > 2.5 and v.vel.length() > 30.0 and v.entrada != Vector2.ZERO
		"rastro0": ok = g.rastros[0]["hallado"]
		"mapa": ok = hechos.has("mapa")
		"comercio": ok = hechos.has("vender")
		"parte": ok = g.nave["partes"].values().any(func(x): return x > 0)
		"limpiar": ok = hechos.has("limpiar")
		"rastro1": ok = g.rastros[1]["hallado"]
		"colonia": ok = g.fundadas > 0 or g.colonias().size() > 1
		"rastros": ok = g.rastros[5]["visto"]
		"jardin": ok = completa
	if ok:
		mision += 1
		if mision > 1:
			g.nave["lumen"] += 10.0
		Sonido.tocar("lista")
		mision_nueva.emit()


## A dónde apuntar la flecha violeta: {p (punto en este sistema)} o {s (otra estrella)}.
func objetivo() -> Dictionary:
	var k := g.rastro_actual()
	if marcada >= 0 and marcada != g.aqui:
		return {"s": marcada}
	for i in g.rastros.size():
		var r: Dictionary = g.rastros[i]
		if r["visto"] and not r["hallado"] and r["estrella"] == g.aqui and i != 4:
			return {"p": Vuelo.lugar(g.estrellas[g.aqui]["planetas"][r["planeta"]]), "k": r["planeta"]}
	return {"s": g.rastros[k]["estrella"]} if k >= 0 else {}


# ==================== Cámara ====================
func _cam_meta() -> Vector2:
	return v.pos + (v.mira * 18.0 if estado == "vuelo" else Vector2.ZERO) - vista * 0.5


func _camara(delta: float) -> void:
	cam = cam.lerp(_cam_meta(), 1.0 - exp(-delta * 5.0))
	var c := (cam + _azar(temblor)).round()
	_mundo.position = -c
	var e: Dictionary = g.estrellas[g.aqui]
	_penumbra = move_toward(_penumbra, clampf(e["plaga"] / 7.0, 0.0, 1.0) if v.que_hay in ["polillas", "madre", "final"] and v.pelea else 0.0, delta * 0.8)
	_mat.set_shader_parameter("tam", vista)
	_mat.set_shader_parameter("cam", c)
	_mat.set_shader_parameter("tiempo", tiempo)
	_mat.set_shader_parameter("semilla", float(g.aqui) + g.semilla * 0.0137)
	_mat.set_shader_parameter("color", D.ESTRELLAS[e["tipo"]]["color"])
	_mat.set_shader_parameter("luz", e["luz"] / 100.0)
	_mat.set_shader_parameter("penumbra", _penumbra)
	_mat.set_shader_parameter("salto", sin(clampf(salto_t / T_SALTO, 0.0, 1.0) * PI) if estado == "salto" else 0.0)
	_mat.set_shader_parameter("rumbo", -_rumbo)
	_mat.set_shader_parameter("nube_a", Color.from_hsv(fposmod(0.72 + g.aqui * 0.083, 1.0), 0.62, 0.36))
	_mat.set_shader_parameter("nube_b", Color.from_hsv(fposmod(0.55 + g.aqui * 0.131, 1.0), 0.66, 0.36))
	var en_salto := estado == "salto" and salto_t > 0.35
	for k in _planetas.size():
		var p: Dictionary = e["planetas"][k]
		var l := Vuelo.lugar(p).round()
		_planetas[k].visible = not en_salto and en_vista(l, p["r"] * 2.2 + 6.0)
		if _planetas[k].visible:
			var lado := vestir(_planetas[k].material, p, p["r"], -l.normalized(), e["luz"] / 100.0, tiempo + p["semilla"])
			_planetas[k].size = Vector2(lado, lado)
			_planetas[k].position = l - Vector2(lado, lado) * 0.5


func a_pantalla(p: Vector2) -> Vector2:
	return p + _mundo.position


# ==================== Dibujo ====================
func _dibujar_abajo() -> void:
	if estado == "salto" and salto_t > 0.35:
		return
	var e: Dictionary = g.estrellas[g.aqui]
	for p in e["planetas"]:
		var r: float = p["orbita"]
		var n := int(r * 0.32)
		for i in n:
			var q := Vector2.from_angle(TAU * i / n) * Vector2(r, r * 0.82)
			if en_vista(q, 4.0):
				Cuerpo.px(_abajo, q, Color(0.42, 0.52, 0.78, 0.28))
	if g.viva(g.aqui):                            # Hasta aquí carga la luz
		for i in 70:
			var q := Vector2.from_angle(TAU * i / 70.0 + tiempo * 0.04) * Vuelo.R_CARGA
			if en_vista(q, 4.0):
				Cuerpo.px(_abajo, q, Color(D.ESTRELLAS[e["tipo"]]["color"], 0.55 if v.cargando() else 0.25), 1.0)


func _dibujar() -> void:
	var c := _capa
	if not (estado == "salto" and salto_t > 0.35):
		_dibujar_mundos(c)
		for s in v.sueltos:
			var q: Vector2 = s["p"]
			if en_vista(q, 8.0):
				if s["que"] == "lumen":
					Cuerpo.halo(c, q, 6.0, Color(1.0, 0.95, 0.6, 0.35))
					Cuerpo.disco(c, q, 2.0 if s["n"] > 2 else 1.5, Color("fff3b0"))
				else:
					Interfaz.icono(c, q - Vector2(4, 4), s["que"])
		for e in v.enemigos:
			_dibujar_enemigo(c, e)
		if v.brote != Vector2.INF:
			_dibujar_brote(c)
	if viva:
		for k in mini(v.escoltas.size(), 3):
			if v.escoltas[k]["fuera"] <= 0.0 and estado == "vuelo":
				_escoltas[k].dibujar(c, v.escoltas[k]["p"], {"motor": 1})
		nave.dibujar(c, v.pos, g.nave["partes"], v.escudo / maxf(g.parte("escudo"), 1.0) if g.parte("escudo") > 0.0 and v.pelea else 0.0, 0.45 if v.escondida > 0.0 else 1.0)
		if v.remolino > 0.0:
			for i in 34:
				var t := i / 34.0
				Cuerpo.px(c, v.pos + Vector2.from_angle(t * TAU * 2.4 - tiempo * 7.0) * (12.0 + t * 110.0), Color("ff9ee8", 0.7), 2.0)
	for t in v.tiros:
		var u: Vector2 = t["v"].normalized()
		if t["mio"]:
			c.draw_line((t["p"] - u * 5.0).round(), t["p"].round(), nave.b.c_brillo, 1.0)
			Cuerpo.px(c, t["p"], Color.WHITE, 2.0)
		else:
			Cuerpo.disco(c, t["p"], 2.5, Color("5a1030"))
			Cuerpo.disco(c, t["p"], 1.5, Color("ff8fb0"))
	for o in _ondas:
		var r: float = o["r"] * (1.0 - pow(1.0 - o["t"], 2.0))
		c.draw_arc(o["p"], maxf(r, 1.0), 0, TAU, 28, Color(o["c"], 1.0 - o["t"]), 1.0)
	if not v.blanco.is_empty() and viva and v.blanco["t"] != "roca" and estado == "vuelo":
		var b: Dictionary = v.blanco
		var r: float = b["radio"] + 4.0
		for k in 4:
			var u := Vector2.from_angle(PI * 0.25 + k * PI * 0.5)
			Cuerpo.px(c, b["p"] + u * r * 1.2 - Vector2.ONE, Color("ffe08a"), 2.0)
	_dibujar_chispas(c)
	_dibujar_letreros(c)


func _dibujar_mundos(c: Node2D) -> void:
	var e: Dictionary = g.estrellas[g.aqui]
	var ob := objetivo()
	for k in e["planetas"].size():
		var p: Dictionary = e["planetas"][k]
		var l := Vuelo.lugar(p).round()
		if not en_vista(l, 70.0):
			continue
		var r: float = p["r"]
		if ob.get("k", -1) == k:
			for i in 12:
				var u := Vector2.from_angle(TAU * i / 12.0 + tiempo * 0.8)
				Cuerpo.px(c, l + u * (r + 7.0 + sin(tiempo * 3.0) * 1.5), Color("c9a8ff"), 2.0)
		var marcas := []
		if not p["colonia"].is_empty():
			marcas.append("casa")
		if p["ruina"] and not p["saqueada"] and g.estrellas[g.aqui]["visitada"]:
			marcas.append("lupa")
		var ras := g.rasgo_mundo(p)
		if ras != "" and p["pueblo"] < 0:
			marcas.append(D.RASGOS[ras]["icono"])
		if p["colonia"].get("edif", {}).has("faro"):
			var a := tiempo * 1.4
			for s in [0.0, PI]:
				var u := Vector2.from_angle(a + s)
				Cuerpo.tri(c, l + u * r, l + u.rotated(0.16) * (r + 60.0), l + u.rotated(-0.16) * (r + 60.0), Color(1.0, 0.95, 0.65, 0.16))
		var d := l.distance_to(v.pos)
		if d < r + 110.0:
			var n := "%s %s" % [e["nombre"], ["I", "II", "III", "IV", "V"][k]]
			var col := Interfaz.SUAVE
			if p["pueblo"] >= 0:
				n = D.PUEBLOS[p["pueblo"]]["nombre"]
				col = D.PUEBLOS[p["pueblo"]]["color"].lightened(0.2)
			elif not p["colonia"].is_empty():
				col = Interfaz.ACENTO
			var y := l.y + r + 11.0
			Interfaz.texto(c, Vector2(l.x, y), n, col, HORIZONTAL_ALIGNMENT_CENTER)
			for i in marcas.size():
				Interfaz.icono(c, Vector2(l.x - marcas.size() * 5 + i * 10, y + 3), marcas[i])


func _dibujar_enemigo(c: Node2D, e: Dictionary) -> void:
	var p: Vector2 = e["p"]
	if not en_vista(p, 60.0):
		return
	var gol: float = e["golpe"]
	var f: float = tiempo + e["max"]
	match e["t"]:
		"polilla": CuerpoNave.polilla(c, p, e["dir"], f, 5.0, gol, false, e["aturdido"] > 0.0)
		"escupidora": CuerpoNave.polilla(c, p, e["dir"], f * 0.7, 8.0, gol, true, e["aturdido"] > 0.0)
		"capullo": CuerpoNave.capullo(c, p, f, e["vida"] / e["max"], gol)
		"madre": CuerpoNave.madre(c, p, e["dir"], tiempo, gol * 0.35, 1.0 - e["vida"] / e["max"])
		"remora": CuerpoNave.nave(c, p, e["dir"], f, Color("c07a4a"), gol, 0)
		"guardia":
			var d: int = g.estrellas[g.aqui]["dueno"]
			CuerpoNave.nave(c, p, e["dir"], f, D.PUEBLOS[maxi(d, 0)]["color"], gol, 1 + maxi(d, 0) % 2)
		"roca": CuerpoNave.roca(c, p, e["fase"], tiempo * 0.3, gol)
	if e["aturdido"] > 0.0:
		for k in 3:
			Cuerpo.px(c, p + Vector2.from_angle(tiempo * 5.0 + k * TAU / 3.0) * Vector2(7, 3) - Vector2(0, e["radio"] + 2.0), Color("fff3b0"))
	if e["vida"] < e["max"] and not e["t"] in ["roca", "madre"]:
		var w: float = e["radio"] * 2.0
		c.draw_rect(Rect2((p + Vector2(-w * 0.5, -e["radio"] - 6.0)).round(), Vector2(w, 2)), Interfaz.NOCHE)
		c.draw_rect(Rect2((p + Vector2(-w * 0.5, -e["radio"] - 6.0)).round(), Vector2(roundf(w * e["vida"] / e["max"]), 2)), Color("ff8f9c"))


func _dibujar_brote(c: Node2D) -> void:
	var p := v.brote.round() + Vector2(0, -g.estrellas[g.aqui]["planetas"][0]["r"] + 2.0)
	var k := 1.0 - clampf(v.oleada / 75.0, 0.0, 1.0)
	Cuerpo.halo(c, p, 24.0 + sin(tiempo * 3.0) * 4.0, Color(0.6, 1.0, 0.7, 0.35))
	var alto := 5.0 + 16.0 * k
	for i in int(alto):
		Cuerpo.px(c, p + Vector2(sin(i * 0.35 + tiempo) * 1.5, -i), Color("9fe8a0"), 2.0)
	var h := p + Vector2(sin(alto * 0.35 + tiempo) * 1.5, -alto)
	for s in [-1.0, 1.0]:
		Cuerpo.tri(c, h, h + Vector2(s * (4.0 + 6.0 * k), -3.0 - 4.0 * k), h + Vector2(s * 2.0, 2.0), Color("c8ffb0"))
	Cuerpo.disco(c, h + Vector2(0, -2), 2.0 + k * 2.0, Color("fff3b0"))
