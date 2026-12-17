class_name MapaNaciones
extends Partida
## La etapa de la ciudad: el continente entero con ciudades, caminos, ejércitos y naciones rivales.
## Las reglas están en Naciones; aquí solo se dibuja, se toca y se guarda.

signal toque(region: int)
signal mision_nueva
signal acabo(ganaste: bool, como: String)

const D := preload("res://scripts/datos_naciones.gd")
const LEJOS := 3.0

var c: Continente
var s: Naciones
var panel: HudNaciones
var esc := LEJOS                      ## 3: se ve todo el continente; 1: de cerca
var elegida := -1                     ## Región seleccionada
var modo := ""                        ## "" o "mover"
var de := -1                          ## De dónde salen las tropas al mover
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
var _desde := Vector2.ZERO
var _cambio := 0.0                    ## Parpadeo al acercar o alejar
var _rutas: Array = []                ## Caminos por donde van camiones: {l, largo, color, n}
var _t_rutas := 0.0
var _balas: Array = []                ## [de, a, t, dura, color]
var _humo := 0.0
var _respaldo := 0


func _ready() -> void:
	if not Especie.hay_especie:
		Especie.nueva()
	if Especie.etapa != "ciudad":
		Especie.fundar_ciudad()
	Cuerpo.preparar()
	c = Continente.new(Especie.semilla)
	c.pintar()
	_adorno = {1.0: c.adornos(1), LEJOS: c.adornos(3)}
	for n in ResourceLoader.list_directory("res://arte/naciones"):
		if n.ends_with(".png"):
			_tex[n.trim_suffix(".png")] = load("res://arte/naciones/" + n)
	s = Naciones.new(c)
	var g := CuerpoArriba.simple(Especie.genes)
	if Especie.nacion.is_empty():
		s.fundar("Nación " + Especie.nombre(), Color("7df3e1"), g, Especie.trato_clanes())
		s.heredar(Especie.trato_clanes(), Especie.tribu.get("tradiciones", {}))
	else:
		_desempacar(Especie.nacion)
	_respaldo = int(s.mes / 12.0)
	Especie.empacar = empacar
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
		for k in ritmo:
			s.avanzar(delta / D.SEG_MES)
		_vida(delta * maxf(ritmo, 0.0))
		_guia()
		if int(s.mes / 12.0) > _respaldo and not s.terminado:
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
		"batalla":
			Sonido.tocar("alarma")
			if s.reg[r]["dueno"] == 0:
				panel.noticia("¡Atacan %s!" % c.nombres[r], r, true)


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
	var mundo := Vector2(Continente.ANCHO, Continente.ALTO)
	var media := vista * 0.5 * esc
	var holgura := Vector2(16, 30) * esc
	var lo := media - holgura
	var hi := mundo - media + holgura
	_cam_f = Vector2(mundo.x * 0.5 if lo.x > hi.x else clampf(_cam_f.x, lo.x, hi.x), mundo.y * 0.5 if lo.y > hi.y else clampf(_cam_f.y, lo.y, hi.y))
	cam = ((_cam_f - media) / esc).round() * esc
	_cambio = maxf(_cambio - delta * 5.0, 0.0)
	_mat.set_shader_parameter("cam", cam)
	_mat.set_shader_parameter("tam", vista)
	_mat.set_shader_parameter("tiempo", tiempo)
	_mat.set_shader_parameter("esc", esc)
	_mat.set_shader_parameter("eligiendo", 1.0 if modo == "mover" else 0.0)
	var col := PackedVector4Array()
	var est := PackedVector4Array()
	var llega := s.alcanzables(0, de) if modo == "mover" else {}
	for r in 36:
		if r < s.reg.size():
			var q: Dictionary = s.reg[r]
			var k: Color = s.nac[q["dueno"]]["color"] if q["dueno"] >= 0 else Color(0, 0, 0, 0)
			col.append(Vector4(k.r, k.g, k.b, k.a))
			est.append(Vector4(1.0 if r == elegida else 0.0, 1.0 if s.hay_pelea(r) else 0.0, 1.0 if llega.has(r) else 0.0, 1.0 if q["quemada"] > 0.0 else 0.0))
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


func acercar(si: bool, p := Vector2.INF) -> void:
	esc = 1.0 if si else LEJOS
	_cambio = 1.0
	_cam_va = Vector2.INF
	if p != Vector2.INF:
		_cam_f = p


func _unhandled_input(ev: InputEvent) -> void:
	if congelado or get_tree().paused:
		return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_apretado = true
			_arrastre = false
			_desde = ev.position
		elif _apretado:
			_apretado = false
			if not _arrastre:
				_tocar(ev.position * esc + cam)
	elif ev is InputEventMouseMotion and _apretado:
		if not _arrastre and ev.position.distance_to(_desde) > 5.0:
			_arrastre = true
		if _arrastre:
			_cam_va = Vector2.INF
			_cam_f -= ev.relative * esc
	elif ev is InputEventMagnifyGesture:
		if ev.factor > 1.04 and esc > 1.5:
			acercar(true, ev.position * esc + cam)
		elif ev.factor < 0.96 and esc < 1.5:
			acercar(false)


func _tocar(p: Vector2) -> void:
	# La ciudad más cercana al dedo cuenta más que la frontera exacta
	var r := c.region_en(p)
	var d := 20.0 * (1.4 if esc > 1.5 else 1.0)
	for k in c.lugares.size():
		if p.distance_to(c.lugares[k]) < d:
			d = p.distance_to(c.lugares[k])
			r = k
	if r == Continente.MAR:
		r = -1
	Sonido.tocar("toque")
	if modo == "mover":
		modo = ""
		if r >= 0 and r != de:
			ordenar(de, r)
		return
	elegida = r
	toque.emit(r)


## Manda las tropas tuyas de una región a otra y avisa qué pasó.
## Para las pruebas: como si tocaras esa región.
func _en_toque_prueba(r: int) -> void:
	elegida = r
	toque.emit(r)


func ordenar(a: int, b: int) -> void:
	if s.mover(0, a, b):
		Sonido.tocar("motor")
		panel.avisar(("Van a atacar " if s.reg[b]["dueno"] != 0 else "Van a ") + c.nombres[b], 2.5)
	elif s.reg[b]["dueno"] > 0 and not s.nac[0]["guerra"][s.reg[b]["dueno"]]:
		panel.avisar("Para entrar ahí tendrías que declararles la guerra", 3.0)
	else:
		panel.avisar("No hay camino por tus tierras hasta ahí", 3.0)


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
		var mias := {}
		for u in q["tropas"]:
			mias[u["n"]] = mias.get(u["n"], 0) + 1
		var k := 0
		for n in mias:
			_banderita(p + Vector2(6 + z * 0.5, 3 + k * 8), n, mias[n])
			k += 1
		if s.hay_pelea(r) and int(tiempo * 4.0) % 2 == 0:
			Cuerpo.disco(ci, p, 3.0, Color("ff5a4a"))
		if q["inf"].get(0, 0.0) > 4.0:
			_aro(p + Vector2(0, z * 0.5 + 4), q["inf"][0] / 100.0, 12)
	for m in s.marchas:
		var p := _pos_marcha(m)
		_banderita(a_pantalla(p[0]), m["n"], m["tropas"].size(), true)
	_chispas_lejos()


func _chispas_lejos() -> void:
	for k in chispas:
		Cuerpo.px(_capa, a_pantalla(k[0]), Color(k[2], k[2].a * minf(1.0, 2.0 * k[3] / k[4])))


func _corona(p: Vector2) -> void:
	p = p.round()
	_capa.draw_rect(Rect2(p + Vector2(-4, -2), Vector2(8, 6)), Interfaz.NOCHE)
	for x in [-3, 0, 2]:
		_capa.draw_rect(Rect2(p + Vector2(x, -1), Vector2(1, 2)), Color("ffd166"))
	_capa.draw_rect(Rect2(p + Vector2(-3, 1), Vector2(6, 2)), Color("ffd166"))


func _banderita(p: Vector2, n: int, cuantos: int, anda := false) -> void:
	p = p.round()
	var col: Color = s.nac[n]["color"]
	var t := str(cuantos)
	var w := 5 + t.length() * 4
	_capa.draw_rect(Rect2(p + Vector2(-1, -4), Vector2(w + 2, 9)), Color("fffdf0") if anda and int(tiempo * 5.0) % 2 == 0 else Interfaz.NOCHE)
	_capa.draw_rect(Rect2(p + Vector2(0, -3), Vector2(w, 7)), col.darkened(0.15))
	_capa.draw_string(Interfaz.fuente, p + Vector2(3, 3), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Interfaz.NOCHE)


func _aro(p: Vector2, v: float, w: int) -> void:
	p = (p - Vector2(w * 0.5, 0)).round()
	_capa.draw_rect(Rect2(p - Vector2.ONE, Vector2(w + 2, 4)), Interfaz.NOCHE)
	_capa.draw_rect(Rect2(p, Vector2(w, 2)), Color("35527a"))
	_capa.draw_rect(Rect2(p, Vector2(roundf(w * clampf(v, 0.0, 1.0)), 2)), Color("ffd166"))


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
		if x == u:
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
		if en_vista(f[0]) and m["tropas"].size() > 1:
			_banderita(f[0] + Vector2(-4, -16), m["n"], m["tropas"].size())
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
		if cuantos[n] > 3:
			_banderita(p + (Vector2(54, 12) if n == q["dueno"] else Vector2(-70, -4)), n, cuantos[n])
	# Nombre, corona e influencia
	var y := p.y + (38.0 if muro else 28.0) if not q["edif"].has("mercado") else p.y + 50.0
	y = p.y + 24.0 if not muro and not q["edif"].has("mercado") else y
	Interfaz.texto(ci, Vector2(p.x, y), c.nombres[r], col.lightened(0.35) if q["dueno"] >= 0 else Color("e8e0d0"), HORIZONTAL_ALIGNMENT_CENTER)
	if q["capital"] == q["dueno"] and q["dueno"] >= 0:
		_corona(p + Vector2(0, 8 - [0, 22, 28, 36, 46, 58][q["nivel"]]))
	if q["inf"].get(0, 0.0) > 1.0:
		_aro(Vector2(p.x, y + 3), q["inf"][0] / 100.0, 24)


func _edificio(r: int, t: String, cuantos: int, col: Color) -> void:
	var p := _sitio(r, t)
	for k in mini(cuantos, 3):
		sprite(_capa, t, p + Vector2(signf(SITIOS[t].x) * 7.0 * k, -4.0 * k if SITIOS[t].y < 0 else 4.0 * k), col)
