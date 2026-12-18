class_name MapaNaciones
extends Partida
## La etapa de la ciudad: el continente entero con ciudades, caminos, ejércitos y naciones rivales.
## Las reglas están en Naciones; aquí solo se dibuja, se toca y se guarda.

signal toque(region: int)
signal mision_nueva
signal acabo(ganaste: bool, como: String)

const D := preload("res://scripts/datos_naciones.gd")
const LEJOS := 3.0
const ESCALAS := [1.0, 2.0, 3.0]       ## De cerca, a media altura y todo el continente

var c: Continente
var s: Naciones
var panel: HudNaciones
var esc := LEJOS                      ## 3: se ve todo el continente; 1: de cerca
var elegida := -1                     ## Región seleccionada
var modo := ""                        ## "", "mover" (se toca el destino), "arrastrar" o "juntar"
var de := -1                          ## De dónde salen las tropas al mover
var mitad := false                    ## Mover solo la mitad
var sobre := -1                       ## Región bajo el dedo mientras se arrastra
var dedo := Vector2.ZERO
var practica: Practica = null         ## La práctica guiada, si está en curso
static var practicar := false         ## Se pone antes de abrir la escena para entrar a la práctica
var ritmo := 1                        ## 0 es pausa
var mision := 0
var completa := false
var hechos := {}                      ## Lo que pide la guía y ya pasó
var congelado := false

var _mat: ShaderMaterial
var _capa := Node2D.new()
var _tex := {}
var _adorno := {}
var _cam_f := Vector2.ZERO            ## Centro de la cámara, en el mundo
var _cam_va := Vector2.INF
var _arrastre := false
var _apretado := false
var _tomada := -1                     ## Región cuyas tropas quedaron bajo el dedo al apretar
var _desde := Vector2.ZERO
var _cambio := 0.0                    ## Parpadeo al acercar o alejar
var _rutas: Array = []                ## Caminos por donde van camiones: {l, largo, color, n}
var _t_rutas := 0.0
var _balas: Array = []                ## [de, a, t, dura, color]
var _humo := 0.0
var _respaldo := 0
var _dedos := {}                      ## Dedos en la pantalla: índice -> posición
var _pellizco := {}                   ## Mientras hay dos dedos: {d (distancia), m (punto medio)}


func _ready() -> void:
	if not Especie.hay_especie:
		Especie.nueva()
	if Especie.etapa != "ciudad":
		Especie.fundar_ciudad()
	Cuerpo.preparar()
	if practicar:
		practicar = false
		practica = Practica.new(self)
	c = Continente.new(Especie.semilla if practica == null else Practica.SEMILLA)
	c.pintar()
	_adorno = {1.0: c.adornos(1), LEJOS: c.adornos(3)}
	_adorno[2.0] = c.adornos(2)
	for n in ResourceLoader.list_directory("res://arte/naciones"):
		if n.ends_with(".png"):
			_tex[n.trim_suffix(".png")] = load("res://arte/naciones/" + n)
	s = Naciones.new(c)
	var g := CuerpoArriba.simple(Especie.genes)
	if practica:
		practica.preparar(g)
	elif Especie.nacion.is_empty():
		s.fundar("Nación " + Especie.nombre(), Color("7df3e1"), g, Especie.trato_clanes())
		s.heredar(Especie.trato_clanes(), Especie.tribu.get("tradiciones", {}))
	else:
		_desempacar(Especie.nacion)
	_respaldo = int(s.mes / 12.0)
	Especie.empacar = empacar if practica == null else Callable()
	var capa := CanvasLayer.new()
	capa.layer = -10
	add_child(capa)
	var f := ColorRect.new()
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://sombreadores/naciones.gdshader")
	_mat.set_shader_parameter("indice", c.indice)
	_mat.set_shader_parameter("suave", c.suave)
	_mat.set_shader_parameter("ruido", Oceano.ruido_fondo())
	_mat.set_shader_parameter("mundo", Vector2(Continente.ANCHO, Continente.ALTO))
	f.material = _mat
	capa.add_child(f)
	add_child(_capa)
	_capa.draw.connect(_dibujar)
	vista = get_viewport_rect().size
	_cam_f = c.lugares[s.nac[0]["capital"]]
	panel = HudNaciones.new()
	panel.o = self
	add_child(panel)
	_escuchar()
	_hacer_rutas()
	Sonido.musica("nacion")
	if practica:
		practica.empezar()


func _escuchar() -> void:
	s.aviso.connect(func(t, r): panel.noticia(t, r))
	s.suceso.connect(func(x): panel.abrir_suceso(x))
	s.fin.connect(_al_fin)


func _exit_tree() -> void:
	if Especie.empacar.is_valid() and Especie.empacar.get_object() == self:
		Especie.empacar = Callable()


# ==================== Guardado ====================
func empacar() -> void:
	var d := s.empacar()
	d["mision"] = mision
	d["completa"] = completa
	d["hechos"] = hechos.keys()
	Especie.nacion = d


func _desempacar(d: Dictionary) -> void:
	s.desempacar(d, CuerpoArriba.simple(Especie.genes))
	mision = int(d.get("mision", 0))
	completa = d.get("completa", false)
	for h in d.get("hechos", []):
		hechos[h] = true


## Regresa `atras` años guardados antes del último.
func renacer(atras := 1) -> void:
	if Especie.nacion_anos.is_empty():
		Especie.nacion = {}
	else:
		for k in mini(atras - 1, Especie.nacion_anos.size() - 1):
			Especie.nacion_anos.pop_back()
		Especie.nacion = Especie.nacion_anos[-1].duplicate(true)
	Especie.empacar = Callable()
	get_tree().paused = false
	get_tree().reload_current_scene()


func _al_fin(quien: int, como: String) -> void:
	viva = quien == 0
	if quien == 0:
		completa = true
		Especie.nacion_completa = true
	Especie.guardar()
	acabo.emit(quien == 0, como)


## Después de ganar se puede seguir jugando.
func seguir() -> void:
	s.terminado = false
	s.libre = true


# ==================== El tiempo ====================
func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	vista = get_viewport_rect().size
	tiempo += delta
	if not get_tree().paused and not congelado:
		# Mientras se escoge a dónde van las tropas, el tiempo espera
		var veces := 0 if modo != "" else (ritmo if practica == null else practica.ritmo())
		for k in veces:
			s.avanzar(delta / D.SEG_MES)
		_vida(delta * veces)
		if practica:
			practica.revisar()
		else:
			_guia()
		if practica == null and int(s.mes / 12.0) > _respaldo and not s.terminado:
			_respaldo = int(s.mes / 12.0)
			Especie.respaldar_nacion()
			Especie.guardar()
	_mover_chispas(delta)
	_camara(delta)
	_capa.queue_redraw()


func _vida(delta: float) -> void:
	_t_rutas -= delta
	if _t_rutas <= 0.0:
		_t_rutas = 4.0
		_hacer_rutas()
	for r in _rutas:
		r["t"] += delta * 13.0
	for e in s.eventos:
		_evento(e)
	s.eventos.clear()
	var i := _balas.size() - 1
	while i >= 0:
		_balas[i][2] += delta
		if _balas[i][2] >= _balas[i][3]:
			for k in 3:
				_chispa(_balas[i][1], _azar(18.0), Color("ffd98a") if k else Color("ff7a3d"), 0.35)
			_balas.remove_at(i)
		i -= 1
	_humo -= delta
	if _humo <= 0.0:
		_humo = 0.22
		for r in s.reg.size():
			if esc > 1.5 or not en_vista(c.lugares[r], 40.0):
				continue
			var q: Dictionary = s.reg[r]
			if q["edif"].has("fabrica") and randf() < 0.7:
				var p := _sitio(r, "fabrica") + Vector2([-5, 7].pick_random(), -18)
				_chispa(p, Vector2(randf_range(3, 8), -9), Color(0.75, 0.78, 0.86, 0.55), 1.4)
			if q["quemada"] > 0.0 and randf() < 0.6:
				_chispa(c.lugares[r] + Vector2(randf_range(-16, 16), randf_range(-14, 2)), Vector2(randf_range(-3, 5), -12), Color("ff7a3d") if randf() < 0.4 else Color(0.2, 0.2, 0.26, 0.7), 1.0)
			if s.hay_pelea(r):
				_disparar(r)


func _disparar(r: int) -> void:
	var l: Array = s.reg[r]["tropas"]
	if l.is_empty():
		return
	var sonar := false
	for k in mini(l.size(), 3):
		var u: Dictionary = l.pick_random()
		var p := _puesto(r, l, u)
		var ataca: bool = u["n"] != s.reg[r]["dueno"]
		var a := c.lugares[r] + (Vector2(randf_range(-14, 14), randf_range(-12, 4)) if ataca else Vector2(-46 + randf_range(-8, 8), 20 + randf_range(-6, 10)))
		_balas.append([p + Vector2(0, -5), a, 0.0, p.distance_to(a) / 150.0, s.nac[u["n"]]["color"]])
		sonar = true
	if sonar and randf() < 0.5:
		Sonido.tocar("disparo", randf_range(0.8, 1.25))


func _evento(e: Dictionary) -> void:
	var r: int = e.get("r", -1)
	match e["tipo"]:
		"obra":
			if s.reg[r]["dueno"] == 0:
				Sonido.tocar("construir")
				letrero("Listo: " + ("ampliada" if e["que"] == "ampliar" else D.EDIFICIOS[e["que"]]["nombre"]), c.lugares[r] + Vector2(0, -26), Color("fff3b0"))
		"conquista", "unida":
			var col: Color = s.nac[e["n"]]["color"]
			for k in 18:
				_chispa(c.lugares[r] + _azar(10.0), _azar(60.0), col, 0.9)
			if e["n"] == 0:
				Sonido.tocar("unirse" if e["tipo"] == "unida" else "tambor_guerra")
				Especie.vibrar(60)
		"invento":
			if e["n"] == 0:
				Sonido.tocar("invento")
				panel.al_inventar(e["i"])
		"alianza":
			if 0 in [e["n"], e["m"]]:
				Sonido.tocar("unirse")
				for k in 24:
					_chispa(c.lugares[r] + _azar(12.0), _azar(55.0), [Color("ffa8e0"), Color("ffd166"), s.nac[e["m"]]["color"]][k % 3], 1.1)
		"batalla":
			Sonido.tocar("disparo" if s.reg[r]["dueno"] != 0 else "alarma")
		"vienen":                             # Aviso con tiempo: todavía van en camino
			Sonido.tocar("alarma")
			Especie.vibrar(120)
			ritmo = mini(ritmo, 1)


# --- La guía del principio ---
func _guia() -> void:
	if mision >= D.MISIONES.size():
		return
	var ok := false
	match D.MISIONES[mision][0]:
		"granja": ok = hechos.has("granja")
		"ciencia": ok = s.nac[0]["estudia"] != "" or not s.nac[0]["inventos"].is_empty()
		"mercado": ok = s.mercados_de(0) > 0
		"invertir": ok = hechos.has("invertir") or s.regiones_de(0).size() >= 3
		"region": ok = s.regiones_de(0).size() >= 3
		"tratado": ok = s.nac[0]["trato"].has(true)
		"ejercito": ok = s.unidades(0) >= 3
		"alianza": ok = s.nac[0]["alianza"].has(true)
		"seis": ok = s.regiones_de(0).size() >= 6
		"ganar": ok = completa
	if ok:
		mision += 1
		s.nac[0]["dinero"] += 12.0
		Sonido.tocar("lista")
		mision_nueva.emit()


# ==================== Cámara y toques ====================
func _camara(delta: float) -> void:
	if _cam_va != Vector2.INF:
		_cam_f = _cam_f.lerp(_cam_va, 1.0 - exp(-delta * 6.0))
		if _cam_f.distance_to(_cam_va) < 2.0:
			_cam_va = Vector2.INF
	if modo == "arrastrar":                    # Con el dedo en la orilla, el mapa avanza
		var e := Vector2(signf(dedo.x - vista.x * 0.5), signf(dedo.y - vista.y * 0.5))
		var cerca := Vector2(minf(dedo.x, vista.x - dedo.x), minf(dedo.y, vista.y - dedo.y))
		_cam_f += Vector2(e.x * float(cerca.x < 16.0), e.y * float(cerca.y < 14.0)) * delta * 70.0 * esc
		sobre = _destino(dedo)
	var mundo := Vector2(Continente.ANCHO, Continente.ALTO)
	var media := vista * 0.5 * esc
	var holgura := Vector2(70, 36) * esc
	var lo := media - holgura
	var hi := mundo - media + holgura
	_cam_f = Vector2(mundo.x * 0.5 if lo.x > hi.x else clampf(_cam_f.x, lo.x, hi.x), mundo.y * 0.5 if lo.y > hi.y else clampf(_cam_f.y, lo.y, hi.y))
	cam = ((_cam_f - media) / esc).round() * esc
	_cambio = maxf(_cambio - delta * 5.0, 0.0)
	_mat.set_shader_parameter("cam", cam)
	_mat.set_shader_parameter("tam", vista)
	_mat.set_shader_parameter("tiempo", tiempo)
	_mat.set_shader_parameter("esc", esc)
	_mat.set_shader_parameter("eligiendo", 1.0 if modo != "" else 0.0)
	var col := PackedVector4Array()
	var est := PackedVector4Array()
	var llega := {}
	if modo == "juntar":
		for r in s.regiones_de(0):
			llega[r] = true
	elif modo != "":
		llega = s.alcanzables(0, de)
	for r in 36:
		if r < s.reg.size():
			var q: Dictionary = s.reg[r]
			var k: Color = s.nac[q["dueno"]]["color"] if q["dueno"] >= 0 else Color(0, 0, 0, 0)
			col.append(Vector4(k.r, k.g, k.b, k.a))
			est.append(Vector4(1.0 if r == elegida or (r == sobre and modo == "arrastrar") else 0.0, 1.0 if s.hay_pelea(r) else 0.0, 1.0 if llega.has(r) else 0.0, 1.0 if q["quemada"] > 0.0 else 0.0))
		else:
			col.append(Vector4.ZERO)
			est.append(Vector4.ZERO)
	_mat.set_shader_parameter("color", col)
	_mat.set_shader_parameter("estado", est)


func a_pantalla(p: Vector2) -> Vector2:
	return (p - cam) / esc


func en_vista(p: Vector2, margen := 20.0) -> bool:
	return Rect2(cam, vista * esc).grow(margen).has_point(p)


func centrar(p: Vector2) -> void:
	_cam_va = p


## Lleva la cámara a una región y la abre.
func ver(r: int) -> void:
	centrar(c.lugares[r])
	elegida = r
	toque.emit(r)


func ir_a_practica() -> void:
	hechos["practica"] = true
	if practica == null:
		Especie.guardar()
	practicar = true
	get_tree().paused = false
	get_tree().reload_current_scene()


func salir_de_practica() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func acercar(si: bool, p := Vector2.INF) -> void:
	esc = 1.0 if si else LEJOS
	_cambio = 1.0
	_cam_va = Vector2.INF
	if p != Vector2.INF:
		_cam_f = p


## Un paso más cerca o más lejos. Lo que está bajo `ancla` (en la pantalla) se queda en su lugar.
func zoom_paso(dentro: bool, ancla := Vector2.INF) -> bool:
	var i := ESCALAS.find(esc)
	if i < 0:
		i = ESCALAS.size() - 1
	var j := clampi(i + (-1 if dentro else 1), 0, ESCALAS.size() - 1)
	if j == i:
		return false
	if ancla == Vector2.INF:
		ancla = vista * 0.5
	var punto := ancla * esc + cam
	esc = ESCALAS[j]
	_cambio = 0.6
	_cam_va = Vector2.INF
	_cam_f = punto - ancla * esc + vista * 0.5 * esc
	hechos["zoom"] = true
	Sonido.tocar("toque", 1.3 if dentro else 0.8)
	return true


func _unhandled_input(ev: InputEvent) -> void:
	if congelado or get_tree().paused:
		return
	if not _pellizco.is_empty():
		return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
		_apretado = true
		_arrastre = false
		_desde = ev.position
		_tomada = _tropas_en(ev.position) if modo == "" else -1
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		zoom_paso(ev.button_index == MOUSE_BUTTON_WHEEL_UP, ev.position)
	elif ev is InputEventMagnifyGesture:
		if ev.factor > 1.04 or ev.factor < 0.96:
			zoom_paso(ev.factor > 1.0, ev.position)


## Con dos dedos: juntarlos aleja y separarlos acerca; moverlos juntos mueve el mapa.
func _dos_dedos(ev: InputEvent) -> bool:
	if ev is InputEventScreenTouch:
		if ev.pressed:
			_dedos[ev.index] = ev.position
		else:
			_dedos.erase(ev.index)
		if _dedos.size() >= 2 and _pellizco.is_empty() and not congelado and not get_tree().paused:
			var l := _dedos.values()
			_pellizco = {"d": maxf(l[0].distance_to(l[1]), 1.0), "m": (l[0] + l[1]) * 0.5}
			_apretado = false
			_arrastre = false
			if modo == "arrastrar":
				modo = ""
			sobre = -1
		elif _dedos.is_empty():
			_pellizco = {}
		return not _pellizco.is_empty()
	if ev is InputEventScreenDrag:
		_dedos[ev.index] = ev.position
		if _pellizco.is_empty() or _dedos.size() < 2:
			return not _pellizco.is_empty()
		var l := _dedos.values()
		var d: float = maxf(l[0].distance_to(l[1]), 1.0)
		var m: Vector2 = (l[0] + l[1]) * 0.5
		_cam_va = Vector2.INF
		_cam_f -= (m - _pellizco["m"]) * esc
		_pellizco["m"] = m
		var k: float = d / _pellizco["d"]
		if (k > 1.3 or k < 0.77) and zoom_paso(k > 1.0, m):
			_pellizco["d"] = d
		elif k > 1.3 or k < 0.77:
			_pellizco["d"] = d
		return true
	return not _pellizco.is_empty()


## El resto del gesto se atiende antes que los botones, para no perderlo si el dedo pasa sobre uno.
func _input(ev: InputEvent) -> void:
	if _dos_dedos(ev):
		if ev is InputEventScreenDrag or ev is InputEventMouseMotion:
			get_viewport().set_input_as_handled()
		return
	if not _apretado:
		return
	if congelado or get_tree().paused:
		soltar()
		return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
		_apretado = false
		if modo == "arrastrar":
			var r := _destino(ev.position)
			modo = ""
			sobre = -1
			if r >= 0 and r != de:
				ordenar(de, r)
		elif not _arrastre and _tomada >= 0 and modo == "":
			panel.mover_desde(_tomada)                 # Tocar tu banderita: ya escogiste las tropas
		elif not _arrastre:
			_tocar(ev.position * esc + cam)
		get_viewport().set_input_as_handled()
	elif ev is InputEventMouseMotion:
		if not _arrastre and ev.position.distance_to(_desde) > 5.0:
			_arrastre = true
			if _tomada >= 0:
				panel.cerrar()
				modo = "arrastrar"
				de = _tomada
				mitad = false
				Sonido.tocar("toque")
		if modo == "arrastrar":
			dedo = ev.position
			sobre = _destino(dedo)
		elif _arrastre:
			_cam_va = Vector2.INF
			_cam_f -= ev.relative * esc
		get_viewport().set_input_as_handled()


## La banderita puede quedar sobre la región vecina: cerca de donde empezó el dedo cuenta como no moverse.
func _destino(p: Vector2) -> int:
	return de if p.distance_to(_desde) < 13.0 else region_en(p * esc + cam)


func soltar() -> void:
	_apretado = false
	sobre = -1
	if modo == "arrastrar":
		modo = ""


## Dónde va la banderita de las tropas de una región, en la pantalla.
func puesto_bandera(r: int) -> Vector2:
	if esc > 1.5:
		return a_pantalla(c.lugares[r]).round() + Vector2(6 + [0, 3, 4, 5, 6, 7][s.reg[r]["nivel"]] * 0.5, 3)
	return c.lugares[r] - cam + Vector2(54, 12)


## La región cuyas tropas (tuyas) están bajo el dedo, o -1.
func _tropas_en(p: Vector2) -> int:
	var mejor := -1
	var d := 18.0 if esc > 1.5 else 34.0
	for r in s.reg.size():
		if s.reg[r]["dueno"] == 0 and not s.tropas_de(r, 0).is_empty():
			var q := puesto_bandera(r) + (Vector2(5, 0) if esc > 1.5 else Vector2(0, 14))
			if p.distance_to(q) < d:
				d = p.distance_to(q)
				mejor = r
	return mejor


## La región que se quiso tocar: la ciudad más cercana al dedo cuenta más que la frontera exacta.
func region_en(p: Vector2) -> int:
	var r := c.region_en(p)
	var d := 20.0 * (1.4 if esc > 1.5 else 1.0)
	for k in c.lugares.size():
		if p.distance_to(c.lugares[k]) < d:
			d = p.distance_to(c.lugares[k])
			r = k
	return -1 if r == Continente.MAR else r


func _tocar(p: Vector2) -> void:
	var r := region_en(p)
	Sonido.tocar("toque")
	if modo == "mover":
		modo = ""
		if r >= 0 and r != de:
			ordenar(de, r, 0.5 if mitad else 1.0)
		return
	if modo == "juntar":
		modo = ""
		if r >= 0 and s.reg[r]["dueno"] == 0:
			traer(r, s.grupos(0, r))
		return
	elegida = r
	toque.emit(r)


## Para las pruebas: como si tocaras esa región.
func _en_toque_prueba(r: int) -> void:
	elegida = r
	toque.emit(r)


## 0: no alcanza, 1: con bajas, 2: fácil.
static func suerte(f: float, defensa: float) -> int:
	var k := f / maxf(defensa, 1.0)
	return 2 if k > 1.5 else (1 if k > 1.05 else 0)


static func meses(t: float) -> String:
	var n := ceili(t)
	return "menos de un mes" if t < 0.5 else ("1 mes" if n <= 1 else "%d meses" % n)


## Manda las tropas tuyas de una región a otra y avisa qué pasó. `seguro` es para no volver a preguntar.
func ordenar(a: int, b: int, parte := 1.0, seguro := false) -> void:
	var d: int = s.reg[b]["dueno"]
	if d > 0 and not s.nac[0]["guerra"][d]:
		if s.nac[0]["tregua"][d] > s.mes:
			panel.avisar("Hay tregua con %s por %s" % [s.nac[d]["corto"], meses(s.nac[0]["tregua"][d] - s.mes)], 3.5)
		elif s.c.vecinos[b].any(func(v): return s.reg[v]["dueno"] == 0):
			panel.preguntar_guerra(d, ordenar.bind(a, b, parte, true))
		else:
			panel.avisar("Esa región es de %s y no hay guerra con ellos" % s.nac[d]["corto"], 3.0)
		return
	var l := s.tropas_de(a, 0)
	l = l.slice(0, maxi(ceili(l.size() * parte), 1)) if not l.is_empty() else l
	var f := s.fuerza_tropas(l, 0)
	if d != 0 and not seguro and not l.is_empty() and suerte(f, s.defensa(b)) == 0 and s.ruta(0, a, b).size() > 1:
		panel.preguntar_ataque(a, b, parte, f)
		return
	if s.mover(0, a, b, parte):
		hechos["mover"] = true
		Sonido.tocar("motor")
		panel.avisar("%s %s · llegan en %s" % ["Van a atacar" if d != 0 else "Van a", c.nombres[b], meses(s.falta(s.marchas[-1]))], 3.0)
	else:
		panel.avisar("No hay camino por tus tierras hasta ahí", 3.0)


## Manda varios grupos a una región tuya o enemiga. Al atacar, llegan juntos.
func traer(r: int, l: Array) -> void:
	var ataca: bool = s.reg[r]["dueno"] != 0
	if s.mandar(0, l, r, ataca) > 0:
		var t := 0.0
		for g in l:
			t = maxf(t, g["t"])
		hechos["mover"] = true
		if panel._cual == "region":                # Para que se vea el camino
			panel.cerrar()
			elegida = -1
		Sonido.tocar("motor")
		panel.avisar("%s %s · llegan en %s" % ["Van a atacar" if ataca else "Van a", c.nombres[r], meses(t)], 3.0)
	else:
		panel.avisar("No hay tropas que puedan llegar ahí", 3.0)


# ==================== Rutas de camiones ====================
func _hacer_rutas() -> void:
	var antes := {}
	for r in _rutas:
		antes[r["id"]] = r["t"]
	_rutas = []
	for n in s.nac.size():
		if not s.nac[n]["vivo"]:
			continue
		var cap: int = s.nac[n]["capital"]
		for m in range(n + 1, s.nac.size()):
			if s.nac[m]["vivo"] and s.nac[n]["trato"][m]:
				_ruta_de("%d>%d" % [n, m], _saltos(cap, s.nac[m]["capital"]), [s.nac[n]["color"], s.nac[m]["color"]], true, antes)
		var k := 0
		for r in s.regiones_de(n):
			if r != cap and k < (4 if n == 0 else 2):
				var l := _saltos(cap, r, n)
				if l.size() > 1:
					k += 1
					_ruta_de("%d:%d" % [n, r], l, [s.nac[n]["color"], s.nac[n]["color"]], false, antes)


func _ruta_de(id: String, saltos: Array, colores: Array, trato: bool, antes: Dictionary) -> void:
	if saltos.size() < 2:
		return
	var l := PackedVector2Array()
	for k in saltos.size() - 1:
		var t := c.camino(saltos[k], saltos[k + 1])
		l.append_array(t if k == 0 else t.slice(1))
	var largo := 0.0
	for k in l.size() - 1:
		largo += l[k].distance_to(l[k + 1])
	_rutas.append({"id": id, "l": l, "largo": largo, "col": colores, "trato": trato, "t": antes.get(id, randf() * largo)})


## Regiones por las que se pasa de a hasta b. Con `n`, solo por tierra de esa nación.
func _saltos(a: int, b: int, n := -2) -> Array:
	var ant := {a: -1}
	var cola := [a]
	while not cola.is_empty():
		var r: int = cola.pop_front()
		if r == b:
			var l := []
			while r != -1:
				l.push_front(r)
				r = ant[r]
			return l
		for v in c.vecinos[r]:
			if not ant.has(v) and (n == -2 or s.reg[v]["dueno"] == n):
				ant[v] = r
				cola.append(v)
	return []


static func en_linea(l: PackedVector2Array, d: float) -> Array:
	for k in l.size() - 1:
		var t := l[k].distance_to(l[k + 1])
		if d <= t:
			return [l[k].lerp(l[k + 1], d / maxf(t, 0.01)), l[k + 1].x >= l[k].x]
		d -= t
	return [l[-1], true]


# ==================== Dibujo ====================
func sprite(ci: CanvasItem, n: String, p: Vector2, col: Color, volteado := false) -> void:
	var t: Texture2D = _tex[n]
	var z := t.get_size()
	var q := (p - Vector2(z.x * 0.5, z.y)).round()
	var r := Rect2(q, Vector2(-z.x if volteado else z.x, z.y))
	ci.draw_texture_rect(t, r, false)
	if _tex.has(n + "_c"):
		ci.draw_texture_rect(_tex[n + "_c"], r, false, col)


func _dibujar() -> void:
	_capa.draw_texture(_adorno[esc], -cam / esc)
	if esc > 1.5:
		_dibujar_lejos()
	else:
		_dibujar_cerca()
	_dibujar_orden()
	if _cambio > 0.0:
		_capa.draw_rect(Rect2(Vector2.ZERO, vista), Color(Interfaz.NOCHE, _cambio * 0.8))


func _dibujar_lejos() -> void:
	var ci := _capa
	for r in _rutas:
		if r["trato"]:
			var l: PackedVector2Array = r["l"]
			for k in range(0, l.size(), 2):
				Cuerpo.px(ci, a_pantalla(l[k]), Color(1, 0.95, 0.7, 0.75))
			for q in 2:
				var d := fposmod(r["t"] * 1.6 + q * r["largo"], r["largo"] * 2.0)
				var ida: bool = d < r["largo"]
				var x := en_linea(l, d if ida else r["largo"] * 2.0 - d)
				Cuerpo.px(ci, a_pantalla(x[0]) - Vector2(1, 1), Interfaz.NOCHE, 3.0)
				Cuerpo.px(ci, a_pantalla(x[0]) - Vector2(0.5, 0.5), r["col"][0 if ida else 1], 2.0)
	for r in s.reg.size():
		var q: Dictionary = s.reg[r]
		var p := a_pantalla(c.lugares[r]).round()
		var col: Color = s.nac[q["dueno"]]["color"] if q["dueno"] >= 0 else Color("c8c0b0")
		var z: int = [0, 3, 4, 5, 6, 7][q["nivel"]]
		if q["edif"].has("muralla"):
			ci.draw_rect(Rect2(p - Vector2(z, z) * 0.5 - Vector2(3, 3), Vector2(z + 5, z + 5)).abs(), Color("a3b0d2"), false, 1.0)
		ci.draw_rect(Rect2((p - Vector2(z, z) * 0.5 - Vector2.ONE).round(), Vector2(z + 2, z + 2)), Interfaz.NOCHE)
		ci.draw_rect(Rect2((p - Vector2(z, z) * 0.5).round(), Vector2(z, z)), col.lightened(0.25))
		ci.draw_rect(Rect2((p - Vector2(z, z) * 0.5).round(), Vector2(z, 1)), Color("fffdf0"))
		if q["capital"] == q["dueno"] and q["dueno"] >= 0:
			_corona(p + Vector2(0, -z * 0.5 - 6))
		var k := 0
		for n in _bandos(r):
			_banderita(puesto_bandera(r) + Vector2(0, k * 9), n, s.fuerza_tropas(s.tropas_de(r, n), n))
			k += 1
		if s.hay_pelea(r) and int(tiempo * 4.0) % 2 == 0:
			Cuerpo.disco(ci, p, 3.0, Color("ff5a4a"))
		if q.get("toma", 0.0) > 0.0:
			_aro(p + Vector2(0, z * 0.5 + 4), q["toma"] / s.asedio(r), 14, Color("ff5a4a"))
		elif q["inf"].get(0, 0.0) > 4.0:
			_aro(p + Vector2(0, z * 0.5 + 4), q["inf"][0] / 100.0, 12)
	for m in s.marchas:
		_camino_marcha(m)
	for m in s.marchas:
		var p := _pos_marcha(m)
		_banderita(a_pantalla(p[0]), m["n"], s.fuerza_tropas(m["tropas"], m["n"]), true)
	_chispas_lejos()


## De quién son las tropas que hay en una región; primero las del dueño.
func _bandos(r: int) -> Array:
	var l := {}
	if not s.tropas_de(r, s.reg[r]["dueno"]).is_empty():
		l[s.reg[r]["dueno"]] = true
	for u in s.reg[r]["tropas"]:
		l[u["n"]] = true
	return l.keys()


## Puntitos hasta el destino: las tuyas en tu color y las que vienen por ti en rojo.
func _camino_marcha(m: Dictionary) -> void:
	var a: int = m["ruta"][-1]
	var contra: bool = m["n"] != 0 and s.reg[a]["dueno"] == 0
	if m["n"] != 0 and not contra:
		return
	var col := Color("ff5a4a") if contra else Color("eafff8")
	_linea_ruta(m["ruta"].slice(m["i"]), col, m["t"])
	if contra and int(tiempo * 3.0) % 2 == 0:
		var p := a_pantalla(c.lugares[a]).round()
		for u in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			_capa.draw_rect(Rect2(p + u * 9.0 - Vector2(2 if u.x > 0 else 0, 0), Vector2(3, 1)), col)
			_capa.draw_rect(Rect2(p + u * 9.0 - Vector2(0, 2 if u.y > 0 else 0), Vector2(1, 3)), col)


## Dibuja una ruta con puntos que avanzan. `desde` (0 a 1) salta lo ya recorrido del primer tramo.
func _linea_ruta(ruta: Array, col: Color, desde := 0.0) -> void:
	var l := PackedVector2Array()
	for k in ruta.size() - 1:
		var t := c.camino(ruta[k], ruta[k + 1])
		l.append_array(t if k == 0 else t.slice(1))
	var tramo := 0.0
	var t0 := c.camino(ruta[0], ruta[1])
	for k in t0.size() - 1:
		tramo += t0[k].distance_to(t0[k + 1])
	var largo := 0.0
	for k in l.size() - 1:
		largo += l[k].distance_to(l[k + 1])
	var paso := 5.0 * esc
	var d := tramo * desde + fposmod(tiempo * 14.0 * esc * 0.5, paso)
	while d < largo:
		var p := a_pantalla(en_linea(l, d)[0]).round()
		_capa.draw_rect(Rect2(p - Vector2(1, 1), Vector2(4, 4)), Interfaz.NOCHE)
		_capa.draw_rect(Rect2(p, Vector2(2, 2)), col)
		d += paso
	var fin := a_pantalla(l[-1]).round()
	var u := (l[-1] - l[-2]).normalized()
	var lado := u.orthogonal()
	Cuerpo.tri(_capa, fin + u * 5.0, fin - u * 4.0 + lado * 5.0, fin - u * 4.0 - lado * 5.0, Interfaz.NOCHE)
	Cuerpo.tri(_capa, fin + u * 3.0, fin - u * 3.0 + lado * 3.0, fin - u * 3.0 - lado * 3.0, col)


## Mientras se arrastra: la flecha hasta donde está el dedo y lo que pasaría al soltar.
func _dibujar_orden() -> void:
	if modo == "mover" and de >= 0:                # Las tropas escogidas brillan
		var q := puesto_bandera(de) + (Vector2(6, 0) if esc > 1.5 else Vector2(0, 14))
		var r := 11.0 + sin(tiempo * 6.0) * 1.5
		for i in 20:
			Cuerpo.px(_capa, q + Vector2.from_angle(TAU * i / 20.0 + tiempo) * r, Color("fff3b0"), 2.0)
	if modo != "arrastrar":
		return
	var l := s.tropas_de(de, 0)
	var f := s.fuerza_tropas(l, 0)
	var t1 := ""
	var t2 := "Suelta en una región"
	var col := Interfaz.TINTA
	if sobre == de:
		t2 = "Suelta aquí para dejarlas"
	elif sobre >= 0:
		var d: int = s.reg[sobre]["dueno"]
		var q := s.ruta(0, de, sobre)
		t1 = c.nombres[sobre]
		if d > 0 and not s.nac[0]["guerra"][d]:
			t2 = "Es de %s: no hay guerra" % s.nac[d]["corto"]
			col = Color("ffb27a")
		elif q.size() < 2:
			t2 = "No hay camino"
			col = Color("ffb27a")
		elif d == 0:
			t2 = "Llegan en " + meses(s.tarda(0, q, l))
			col = Interfaz.ACENTO
		else:
			var z := suerte(f, s.defensa(sobre))
			t2 = "%d contra %d: %s" % [f, s.defensa(sobre), ["no alcanza", "ganas con bajas", "ganas fácil"][z]]
			col = [Color("ff8a7a"), Color("fff3b0"), Color("8fe0a8")][z]
		if q.size() > 1:
			_linea_ruta(q, col)
	_banderita(dedo + Vector2(-6, -8), 0, f, true)
	var w := maxf(Interfaz.fuente.get_string_size(t1, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x, Interfaz.fuente.get_string_size(t2, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x) + 8
	var p := Vector2(clampf(dedo.x - w * 0.5, 3, vista.x - w - 3), dedo.y - 42.0 if dedo.y > 60.0 else dedo.y + 16.0).round()
	_capa.draw_rect(Rect2(p, Vector2(w, 21 if t1 != "" else 12)), Color(Interfaz.NOCHE, 0.88))
	_capa.draw_rect(Rect2(p, Vector2(2, 21 if t1 != "" else 12)), col)
	if t1 != "":
		Interfaz.texto(_capa, p + Vector2(5, 8), t1)
	Interfaz.texto(_capa, p + Vector2(5, 18 if t1 != "" else 9), t2, col)


func _chispas_lejos() -> void:
	for k in chispas:
		Cuerpo.px(_capa, a_pantalla(k[0]), Color(k[2], k[2].a * minf(1.0, 2.0 * k[3] / k[4])))


func _corona(p: Vector2) -> void:
	p = p.round()
	_capa.draw_rect(Rect2(p + Vector2(-4, -2), Vector2(8, 6)), Interfaz.NOCHE)
	for x in [-3, 0, 2]:
		_capa.draw_rect(Rect2(p + Vector2(x, -1), Vector2(1, 2)), Color("ffd166"))
	_capa.draw_rect(Rect2(p + Vector2(-3, 1), Vector2(6, 2)), Color("ffd166"))


## El número es la fuerza, la misma que se compara con la defensa. Las tuyas llevan borde claro: se pueden arrastrar.
func _banderita(p: Vector2, n: int, cuantos: int, anda := false) -> void:
	p = p.round()
	var col: Color = s.nac[n]["color"]
	var t := str(cuantos)
	var w := 5 + t.length() * 4
	if n == 0:
		_capa.draw_rect(Rect2(p + Vector2(-2, -5), Vector2(w + 4, 11)), Interfaz.NOCHE)
	_capa.draw_rect(Rect2(p + Vector2(-1, -4), Vector2(w + 2, 9)), Color("fffdf0") if n == 0 or (anda and int(tiempo * 5.0) % 2 == 0) else Interfaz.NOCHE)
	_capa.draw_rect(Rect2(p + Vector2(0, -3), Vector2(w, 7)), col.darkened(0.15))
	_capa.draw_string(Interfaz.fuente, p + Vector2(3, 3), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Interfaz.NOCHE)


func _aro(p: Vector2, v: float, w: int, col := Color("ffd166")) -> void:
	p = (p - Vector2(w * 0.5, 0)).round()
	_capa.draw_rect(Rect2(p - Vector2.ONE, Vector2(w + 2, 4)), Interfaz.NOCHE)
	_capa.draw_rect(Rect2(p, Vector2(w, 2)), Color("35527a"))
	_capa.draw_rect(Rect2(p, Vector2(roundf(w * clampf(v, 0.0, 1.0)), 2)), col)


func _pos_marcha(m: Dictionary) -> Array:
	var l := c.camino(m["ruta"][m["i"]], m["ruta"][m["i"] + 1])
	var largo := 0.0
	for k in l.size() - 1:
		largo += l[k].distance_to(l[k + 1])
	return en_linea(l, largo * clampf(m["t"], 0.0, 1.0))


## Dónde se dibuja cada edificio alrededor de la ciudad.
const SITIOS := {"granja": Vector2(-38, 22), "aserradero": Vector2(38, 20), "mina": Vector2(-40, -8), "pozo": Vector2(40, -8), "fabrica": Vector2(-28, -24), "mercado": Vector2(0, 36), "academia": Vector2(28, -24), "cuartel": Vector2(22, 38), "obra": Vector2(-20, 37)}

func _sitio(r: int, tipo: String) -> Vector2:
	var p: Vector2 = SITIOS[tipo] * Vector2(1.0, 0.92)
	if s.reg[r]["edif"].has("muralla"):
		p *= 1.12
	return c.lugares[r] + p


func _puesto(r: int, l: Array, u: Dictionary) -> Vector2:
	var ataca: bool = u["n"] != s.reg[r]["dueno"]
	var k := 0
	for x in l:
		if is_same(x, u):
			break
		if (x["n"] != s.reg[r]["dueno"]) == ataca:
			k += 1
	return c.lugares[r] + (Vector2(-50 - (k % 3) * 15, 14 + int(k / 3.0) * 11 + (k % 3) * 2) if ataca else Vector2(48 - (k % 3) * 15 + 14, 30 + int(k / 3.0) * 10 - (k % 3) * 2))


func _dibujar_cerca() -> void:
	var ci := _capa
	ci.draw_set_transform(-cam)
	for r in _rutas:
		var dos := 1 if r["largo"] < 140.0 else 2
		for q in dos:
			var d := fposmod(r["t"] + q * r["largo"], r["largo"] * 2.0)
			var ida: bool = d < r["largo"]
			var x := en_linea(r["l"], d if ida else r["largo"] * 2.0 - d)
			if en_vista(x[0]):
				sprite(ci, "camion", x[0] + Vector2(0, 4 if ida else 1), r["col"][0 if ida else 1], x[1] != ida)
	var orden := range(s.reg.size())
	orden.sort_custom(func(a, b): return c.lugares[a].y < c.lugares[b].y)
	for r in orden:
		if en_vista(c.lugares[r], 78.0):
			_dibujar_region(r)
	ci.draw_set_transform(Vector2.ZERO)
	for m in s.marchas:
		_camino_marcha(m)
	ci.draw_set_transform(-cam)
	for m in s.marchas:
		var l := c.camino(m["ruta"][m["i"]], m["ruta"][m["i"] + 1])
		var largo := 0.0
		for k in l.size() - 1:
			largo += l[k].distance_to(l[k + 1])
		for k in mini(m["tropas"].size(), 5):
			var x := en_linea(l, maxf(largo * m["t"] - k * 13.0, 0.0))
			if largo * m["t"] - k * 13.0 >= 0.0 and en_vista(x[0]):
				_vehiculo(x[0] + Vector2(0, 5), m["tropas"][k], not x[1])
		var f := en_linea(l, largo * m["t"])
		if en_vista(f[0]):
			_banderita(f[0] + Vector2(-4, -18), m["n"], s.fuerza_tropas(m["tropas"], m["n"]))
	for b in _balas:
		var t: float = b[2] / b[3]
		var p: Vector2 = b[0].lerp(b[1], t) + Vector2(0, -sin(t * PI) * 10.0)
		Cuerpo.px(ci, p - Vector2(1, 1), Interfaz.NOCHE, 3.0)
		Cuerpo.px(ci, p, b[4].lightened(0.4), 1.0)
	_dibujar_chispas(ci)
	_dibujar_letreros(ci)
	ci.draw_set_transform(Vector2.ZERO)


func _vehiculo(p: Vector2, u: Dictionary, izquierda: bool) -> void:
	var alto := 0.0
	if u["t"] == "dirigible":
		alto = 12.0 + sin(tiempo * 2.0 + p.x) * 1.5
	else:
		alto = absf(sin(tiempo * 9.0 + p.x)) * 0.6
	_capa.draw_rect(Rect2((p + Vector2(-7, -1)).round(), Vector2(14, 2)), Color(0.02, 0.03, 0.08, 0.35))
	sprite(_capa, u["t"], p - Vector2(0, alto), s.nac[u["n"]]["color"], izquierda)
	var v: float = u["v"] / D.VEHICULOS[u["t"]]["vida"]
	if v < 0.98:
		_capa.draw_rect(Rect2((p + Vector2(-5, 1)).round(), Vector2(10, 1)), Color("2a1a24"))
		_capa.draw_rect(Rect2((p + Vector2(-5, 1)).round(), Vector2(roundf(10 * v), 1)), Color("ff7a6b"))


func _dibujar_region(r: int) -> void:
	var ci := _capa
	var q: Dictionary = s.reg[r]
	var p := c.lugares[r]
	var col: Color = s.nac[q["dueno"]]["color"] if q["dueno"] >= 0 else Color("cbbfa8")
	for t in ["fabrica", "academia", "mina", "pozo"]:
		if q["edif"].has(t):
			_edificio(r, t, q["edif"][t], col)
	var muro: bool = q["edif"].has("muralla")
	if muro:
		sprite(ci, "muralla_atras", p + Vector2(0, 24), col)
	sprite(ci, "ciudad_%d" % q["nivel"], p + Vector2(0, 14), col)
	if muro:
		sprite(ci, "muralla_frente", p + Vector2(0, 24), col)
	for t in ["granja", "aserradero", "mercado", "cuartel"]:
		if q["edif"].has(t):
			_edificio(r, t, q["edif"][t], col)
	for k in q["obras"].size():
		var o: Dictionary = q["obras"][k]
		var x := _sitio(r, "obra") + Vector2(-20 * k, 0)
		sprite(ci, "obra", x, col)
		_aro(x + Vector2(0, 3), 1.0 - o["falta"] / o["total"], 14)
	var cuantos := {}
	for u in q["tropas"]:
		cuantos[u["n"]] = cuantos.get(u["n"], 0) + 1
		if cuantos[u["n"]] <= 9:
			_vehiculo(_puesto(r, q["tropas"], u), u, u["n"] == q["dueno"])
	for n in cuantos:
		_banderita(p + (Vector2(54, 12) if n == q["dueno"] else Vector2(-70, -4)), n, s.fuerza_tropas(s.tropas_de(r, n), n))
	# Nombre, corona e influencia
	var y := p.y + (38.0 if muro else 28.0) if not q["edif"].has("mercado") else p.y + 50.0
	y = p.y + 24.0 if not muro and not q["edif"].has("mercado") else y
	Interfaz.texto(ci, Vector2(p.x, y), c.nombres[r], col.lightened(0.35) if q["dueno"] >= 0 else Color("e8e0d0"), HORIZONTAL_ALIGNMENT_CENTER)
	if q["capital"] == q["dueno"] and q["dueno"] >= 0:
		_corona(p + Vector2(0, 8 - [0, 22, 28, 36, 46, 58][q["nivel"]]))
	if q.get("toma", 0.0) > 0.0:
		_aro(Vector2(p.x, y + 3), q["toma"] / s.asedio(r), 30, Color("ff5a4a"))
	elif q["inf"].get(0, 0.0) > 1.0:
		_aro(Vector2(p.x, y + 3), q["inf"][0] / 100.0, 24)


func _edificio(r: int, t: String, cuantos: int, col: Color) -> void:
	var p := _sitio(r, t)
	for k in mini(cuantos, 3):
		sprite(_capa, t, p + Vector2(signf(SITIOS[t].x) * 7.0 * k, -4.0 * k if SITIOS[t].y < 0 else 4.0 * k), col)
