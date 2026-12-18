class_name HudEspacio
extends CanvasLayer
## Interfaz del espacio: barras de la nave, mapa de estrellas, mundos donde se baja, rastros, consejos y el final.

const D := preload("res://scripts/datos_espacio.gd")
const ANCHO_LADO := 172.0

var o: Espacio
var controles: ControlesEspacio
var margen := Vector2.ZERO
var _arriba := Control.new()
var _velo := ColorRect.new()
var _ventana: Control
var _cual := ""
var _refrescos: Array[Callable] = []
var _t := 0.0
var _aviso := ""
var _aviso_t := 0.0
var _noticias: Array = []             ## {t, urgente}
var _noticia_t := 0.0
var _mision_t := 0.0
var _titulo_t := 0.0
var _titulo_a := ""
var _titulo_b := ""
var _tarjeta: PanelContainer
var _tarjeta_d := {}
var _callados := {}                   ## Consejos cerrados: clave -> ciclo en que pueden volver
var _revisa := 0.0
var _mapa: MapaEstelar
var _lado_mapa: VBoxContainer
var _mundo_k := -1
var _pestana := ""
var _cuerpo: VBoxContainer            ## Lo de adentro del panel del mundo
var _horizonte: Horizonte
var _parte := "canon"                 ## Parte elegida en el puerto
var _edif := "domo"
var _ruina := -1                      ## Paso de la ruina en curso, o -1
var _regalo := ""
var _guia: Guia                       ## La guía abierta, si hay
var _mini: Minijuego                  ## El minijuego abierto, si hay
var _retrato: ColorRect               ## El mundo que gira en su ficha
var _retrato_p := {}


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	margen = Interfaz.margenes(o.get_viewport_rect().size)
	_arriba.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_arriba.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arriba.draw.connect(_dibujar)
	add_child(_arriba)
	controles = ControlesEspacio.new()
	controles.o = o
	controles.margen = margen
	add_child(controles)
	controles.pausa.connect(abrir_pausa)
	controles.mapa.connect(abrir_mapa)
	_velo.color = Color(Interfaz.NOCHE, 0.72)
	_velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_velo.visible = false
	add_child(_velo)
	o.mision_nueva.connect(func(): _mision_t = 4.0)
	o.acabo.connect(_al_acabar)
	if o.g.ciclo < 0.1:
		titulo("Tu mundo aprendió a volar", "Arrastra el dedo a la izquierda para pilotear")


func _process(delta: float) -> void:
	_aviso_t -= delta
	_t -= delta
	_mision_t -= delta
	_titulo_t -= delta
	_noticia_t -= delta
	_revisa -= delta
	if _noticia_t <= 0.0 and not _noticias.is_empty():
		_noticias.pop_front()
		_noticia_t = 3.2
	var libre: bool = _cual == "" and o.estado == "vuelo" and not o.congelado and _guia == null
	controles.visible = libre
	if libre and o.v.tiempo > 1.2 and not o.hechos.has("guia_inicio"):
		guia("inicio")
	elif libre and o.v.pelea and o.v.que_hay == "polillas" and o.v.tiempo > 2.0 and not o.hechos.has("guia_pelea"):
		guia("pelea")
	if _retrato and is_instance_valid(_retrato) and not _retrato_p.is_empty():
		var lado := Espacio.vestir(_retrato.material, _retrato_p, 7.0 if _retrato_p["tipo"] == "gas" else 13.0, Vector2(-0.8, -0.6), 1.0, Time.get_ticks_msec() / 1000.0 + _retrato_p["semilla"])
		_retrato.size = Vector2(lado, lado)
		_retrato.position = (Vector2(18, 18) - _retrato.size * 0.5).round()
	if _revisa <= 0.0:
		_revisa = 0.5
		_poner_tarjeta(_consejo() if libre else {})
	if _tarjeta:
		_tarjeta.visible = libre
		_tarjeta.position = Vector2(5 + margen.x, 50)
	if _t <= 0.0:
		_t = 0.2
		for f in _refrescos:
			f.call()
	_arriba.visible = not _velo.visible and _cual == ""
	_arriba.queue_redraw()


## Una guía corta: sale una vez por partida (o siempre, si se pide desde la pausa).
func guia(clave: String, forzar := false) -> void:
	if _guia != null or not D.GUIAS.has(clave):
		return
	if not forzar and (o.hechos.has("guia_" + clave) or o.has_meta("bot") and not o.has_meta("guia")):
		return
	o.hechos["guia_" + clave] = true
	controles.soltar_todo()
	_guia = Guia.crear(D.GUIAS[clave])
	_guia.cerrada.connect(func(): _guia = null)
	add_child(_guia)
	Sonido.tocar("noticia", 1.2)


func abrir_guias() -> void:
	var v := _abrir("guias", 3)
	_titulo(v, "Guía: ¿cómo se juega?", Color("ffd166"), abrir_pausa)
	var l := [["inicio", "Volar y qué hacer"], ["mapa", "Saltar a otra estrella"], ["mercado", "Comerciar"], ["puerto", "Hacer crecer la nave"],
		["cuidar", "Cuidar mundos y colonias"], ["colonia", "Tu colonia"], ["recoger", "Sacar recursos y minijuegos"], ["pelea", "Las polillas"]]
	var rej := GridContainer.new()
	rej.columns = 2
	rej.add_theme_constant_override("h_separation", 3)
	rej.add_theme_constant_override("v_separation", 3)
	v.add_child(rej)
	for x in l:
		rej.add_child(_boton(x[1], guia.bind(x[0], true), false, 124, 18))
	_fila(v, [_boton("Tus recursos", abrir_recursos, true, 124, 18)])


func avisar(t: String, dura := 3.5) -> void:
	_aviso = t
	_aviso_t = dura


func titulo(a: String, b := "", dura := 3.2) -> void:
	_titulo_a = a
	_titulo_b = b
	_titulo_t = dura


func noticia(t: String, _s := -1, urgente := false) -> void:
	var n := {"t": t, "urgente": urgente}
	if urgente:
		_noticias.push_front(n)
		_noticia_t = 4.5
		Sonido.tocar("noticia")
	else:
		if _noticias.is_empty():
			_noticia_t = 3.2
		_noticias.append(n)
		if _noticias.size() > 4:
			_noticias.remove_at(1)


# ==================== Lo de arriba ====================
func _dibujar() -> void:
	var c := _arriba
	var v := c.size
	var g := o.g
	var x := 5.0 + margen.x
	if o.estado == "salto":
		_dibujar_titulo(c, v)
		return
	_barra_recursos(c, Vector2(x, 2), o.v.escudo)
	if o.v.cargando():                            # Mientras carga, brillitos que corren por la barra
		for i in 3:
			c.draw_rect(Rect2(x + 76 + fposmod(o.tiempo * 30.0 + i * 13.0, 30.0), 6, 2, 4), Color(1, 1, 1, 0.8))
	# La guía
	var y := 28.0
	if o.mision < D.MISIONES.size():
		var t: String = D.MISIONES[o.mision][1]
		_tira(Vector2(x, y), t, 12.0)
		Interfaz.icono(c, Vector2(x + 1, y + 1), "bandera")
		Interfaz.texto(c, Vector2(x + 11, y + 8), t, Color("fff3b0") if _mision_t > 0.0 and int(_mision_t * 5.0) % 2 == 0 else Interfaz.SUAVE)
		y += 12.0
	# Lo que pasa en este sistema
	var e: Dictionary = g.estrellas[g.aqui]
	var arriba := ""
	var col := Interfaz.TINTA
	if o.v.oleada >= 0.0:
		arriba = "Cuida el brote · %d s" % ceili(o.v.oleada)
		col = Color("9dff9a")
		_barra_centro(c, v, o.v.brote_vida / 100.0, Color("9dff9a"))
	elif o.v.pelea:
		var madre: Array = o.v.enemigos.filter(func(q): return q["t"] == "madre")
		if not madre.is_empty():
			arriba = "La Madre"
			col = Color("ff9ad8")
			_barra_centro(c, v, madre[0]["vida"] / madre[0]["max"], Color("ff9ad8"))
		else:
			arriba = {"remoras": "Rémoras", "guardias": "Guardias"}.get(o.v.que_hay, "Polillas") + ": %d" % o.v.vivos()
			col = Color("ffb0c8")
	elif e["plaga"] > 0.0 and g.viva(g.aqui):
		arriba = "Luz de %s: %d%%" % [e["nombre"], e["luz"]]
		col = Color("c9a8ff")
	if o.carga > 0.0:
		arriba = "Cargando el salto…"
		col = Color("fff3b0")
	if arriba != "":
		if o.v.oleada >= 0.0 or arriba == "La Madre":
			Interfaz.texto(c, Vector2(v.x * 0.5, 38), arriba, col, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			Interfaz.texto(c, Vector2(v.x - 6 - margen.y, 36), arriba, col, HORIZONTAL_ALIGNMENT_RIGHT)
	_flecha(c, v)
	if not _noticias.is_empty():
		var n: Dictionary = _noticias[0]
		var ancho := Interfaz.fuente.get_string_size(n["t"], HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		var p := Vector2(roundf(v.x * 0.5 - ancho * 0.5) - 4, v.y - 58)
		c.draw_rect(Rect2(p, Vector2(ancho + 8, 11)), Color(Color("5a1c2c") if n["urgente"] else Interfaz.NOCHE, 0.8))
		Interfaz.texto(c, p + Vector2(4, 8), n["t"], Color("ffd0c8") if n["urgente"] else Interfaz.TINTA)
	if _aviso_t > 0.0:
		var aw := Interfaz.fuente.get_string_size(_aviso, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		var a := minf(_aviso_t * 2.0, 1.0)
		c.draw_rect(Rect2(roundf(v.x * 0.5 - aw * 0.5) - 4, 48, aw + 8, 12), Color(Interfaz.NOCHE, 0.8 * a))
		Interfaz.texto(c, Vector2(v.x * 0.5, 57), _aviso, Color(Interfaz.TINTA, a), HORIZONTAL_ALIGNMENT_CENTER)
	_dibujar_titulo(c, v)


func _dibujar_titulo(c: Control, v: Vector2) -> void:
	if _titulo_t <= 0.0:
		return
	var a := minf(_titulo_t * 1.5, 1.0)
	Interfaz.texto(c, Vector2(v.x * 0.5, v.y * 0.34), _titulo_a, Color(Interfaz.ACENTO, a), HORIZONTAL_ALIGNMENT_CENTER, 16)
	if _titulo_b != "":
		Interfaz.texto(c, Vector2(v.x * 0.5, v.y * 0.34 + 13), _titulo_b, Color(Color("ffd0c8") if _titulo_b.begins_with("¡") else Interfaz.SUAVE, a), HORIZONTAL_ALIGNMENT_CENTER)


## Flecha violeta en la orilla hacia lo que se busca en este sistema.
func _flecha(c: Control, v: Vector2) -> void:
	var ob := o.objetivo()
	if not ob.has("p") or o.v.pelea:
		return
	var q := o.a_pantalla(ob["p"])
	if Rect2(Vector2(8, 8), v - Vector2(16, 16)).has_point(q):
		return
	var m := v * 0.5
	var u := (q - m).normalized()
	var k := minf((m.x - 14.0) / maxf(absf(u.x), 0.001), (m.y - 16.0) / maxf(absf(u.y), 0.001))
	var p := m + u * k + u * sin(o.tiempo * 5.0) * 2.0
	Cuerpo.tri(c, p + u * 7.0, p - u * 3.0 + u.orthogonal() * 5.0, p - u * 3.0 - u.orthogonal() * 5.0, Color("c9a8ff"))
	Cuerpo.disco(c, p - u * 6.0, 2.0, Color("c9a8ff"))


## Vida, luz, lumen y el buche, en una sola tira. Se toca para ver qué es cada cosa.
func _barra_recursos(c: Control, p: Vector2, escudo := 0.0) -> void:
	var g := o.g
	var r := Rect2(p, Vector2(208, 23))
	var nuevo := not o.hechos.has("recursos")
	c.draw_rect(r, Color(Interfaz.NOCHE, 0.74))
	c.draw_rect(r, Color("ffd166") if nuevo and int(o.tiempo * 2.0) % 2 == 0 else Color(Interfaz.LINEA, 0.9), false, 1.0)
	var x := p.x + 3.0
	var y := p.y + 2.0
	var vm := g.vida_max()
	_barrita(c, Vector2(x, y), "corazon", g.nave["vida"] / vm, Color("ff8fa8"), 44.0)
	if g.parte("escudo") > 0.0:
		c.draw_rect(Rect2(x + 11, y + 7, roundf(33.0 * escudo / g.parte("escudo")), 1), Color("8fd8ff"))
	var em := g.energia_max()
	var poca: bool = g.nave["energia"] < em * 0.25
	_barrita(c, Vector2(x + 62, y), "energia", g.nave["energia"] / em, Color("ff9a6b") if poca and int(o.tiempo * 3.0) % 2 == 0 else Color("ffe08a"), 40.0)
	for sx in [58.0, 112.0, 158.0]:
		c.draw_rect(Rect2(x + sx, y, 1, 9), Color(Interfaz.LINEA, 0.7))
	Interfaz.icono(c, Vector2(x + 115, y), "lumen")
	Interfaz.texto(c, Vector2(x + 125, y + 8), "%d" % g.nave["lumen"], Color("fff3b0"))
	Interfaz.icono(c, Vector2(x + 161, y), "bienes")
	Interfaz.texto(c, Vector2(x + 171, y + 8), "%d/%d" % [g.cargado(), g.bodega()], Color("ffd98a") if g.cargado() >= g.bodega() else Interfaz.TINTA)
	c.draw_rect(Rect2(p.x + 2, y + 10, r.size.x - 4, 1), Color(Interfaz.LINEA, 0.5))
	var cx := x
	var hay := false
	for b in D.BIENES:
		var n: int = g.nave["carga"][b]
		if n <= 0:
			continue
		hay = true
		Interfaz.icono(c, Vector2(cx, y + 12), b)
		Interfaz.texto(c, Vector2(cx + 10, y + 19), "%d" % n, Interfaz.TINTA)
		cx += 16.0 + Interfaz.fuente.get_string_size("%d" % n, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	if not hay:
		Interfaz.texto(c, Vector2(cx, y + 19), "Buche vacío", Interfaz.SUAVE)
	if nuevo:
		Interfaz.texto(c, Vector2(p.x + r.size.x - 4, y + 19), "toca aquí", Color("ffd166"), HORIZONTAL_ALIGNMENT_RIGHT)


func _barrita(c: Control, p: Vector2, ic: String, k: float, col: Color, w: float) -> void:
	Interfaz.icono(c, p, ic)
	c.draw_rect(Rect2(p + Vector2(11, 2), Vector2(w - 11, 4)), col.darkened(0.65))
	c.draw_rect(Rect2(p + Vector2(11, 2), Vector2(roundf((w - 11) * clampf(k, 0.0, 1.0)), 4)), col)


func toca_recursos(p: Vector2) -> bool:
	return _cual == "" and o.estado == "vuelo" and Rect2(Vector2(3.0 + margen.x, 0), Vector2(212, 27)).has_point(p)


## Qué es cada recurso, cuánto tienes, para qué sirve y de dónde sale.
func abrir_recursos() -> void:
	o.hechos["recursos"] = true
	var g := o.g
	var v := _abrir("recursos", 1)
	_titulo(v, "Tus recursos")
	var l := [["lumen", "lumen", "%d" % g.nave["lumen"]], ["energia", "energia", "%d/%d" % [g.nave["energia"], g.energia_max()]]]
	for b in D.BIENES:
		l.append([b, b, "%d" % g.nave["carga"][b]])
	for x in l:
		var info: Dictionary = D.INFO[x[0]]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 4)
		h.add_child(_dibujo(Vector2(62, 18), func(c: Control):
			Interfaz.icono(c, Vector2(0, 1), x[1])
			Interfaz.texto(c, Vector2(11, 8), info["nombre"], Interfaz.ACENTO)
			Interfaz.texto(c, Vector2(11, 17), x[2], Interfaz.TINTA)))
		h.add_child(Interfaz.rotulo(info["sirve"] + ".\nSale: " + info["sale"].to_lower() + ".", Interfaz.SUAVE, 8, false, 226))
		v.add_child(h)
	v.add_child(Interfaz.rotulo("Tu buche lleva %d de %d. Crece en un puerto (Buche)." % [g.cargado(), g.bodega()], Color("ffd98a"), 8, false, 290))


func _barra_centro(c: Control, v: Vector2, k: float, col: Color) -> void:
	var w := 120.0
	var p := Vector2(roundf(v.x * 0.5 - w * 0.5), 41)
	c.draw_rect(Rect2(p - Vector2(1, 1), Vector2(w + 2, 5)), Interfaz.NOCHE)
	c.draw_rect(Rect2(p, Vector2(w, 3)), col.darkened(0.6))
	c.draw_rect(Rect2(p, Vector2(roundf(w * clampf(k, 0.0, 1.0)), 3)), col)


func _tira(p: Vector2, t: String, extra := 0.0) -> void:
	_arriba.draw_rect(Rect2(p, Vector2(Interfaz.fuente.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 6 + extra, 11)), Color(Interfaz.NOCHE, 0.7))


func _ficha(p: Vector2, w: float, ic: String, t: String, col: Color) -> void:
	_arriba.draw_rect(Rect2(p, Vector2(w, 12)), Color(Interfaz.NOCHE, 0.7))
	Interfaz.icono(_arriba, p + Vector2(2, 2), ic)
	Interfaz.texto(_arriba, p + Vector2(12, 9), t, col)


func _medida(p: Vector2, ic: String, k: float, col: Color, w: float) -> void:
	_arriba.draw_rect(Rect2(p - Vector2(1, 1), Vector2(w + 2, 12)), Color(Interfaz.NOCHE, 0.7))
	Interfaz.icono(_arriba, p + Vector2(1, 1), ic)
	_arriba.draw_rect(Rect2(p + Vector2(11, 3), Vector2(w - 13, 4)), col.darkened(0.65))
	_arriba.draw_rect(Rect2(p + Vector2(11, 3), Vector2(roundf((w - 13) * clampf(k, 0.0, 1.0)), 4)), col)


# ==================== Consejos ====================
func toca_tarjeta(p: Vector2) -> bool:
	return _tarjeta != null and _tarjeta.visible and _tarjeta.get_global_rect().grow(3).has_point(p)


func _consejo() -> Dictionary:
	var g := o.g
	if not Especie.ajustes.get("consejos", true) or o.v.tiempo < 4.0:
		return {}
	var l := []
	var add := func(clave: String, texto: String, boton: String, f: Callable) -> void:
		if _callados.get(clave, -1.0) < g.ciclo:
			l.append({"clave": clave, "texto": texto, "boton": boton, "f": f})
	for c in g.colonias():
		if g.estrellas[c[0]]["plaga"] > 0.0 and c[0] != g.aqui:
			add.call("plaga%d" % c[0], "Hay polillas en tu mundo de %s. Si su estrella se apaga, lo pierdes" % g.estrellas[c[0]]["nombre"], "Ir", func():
				o.marcada = c[0]
				abrir_mapa(c[0]))
	if o.v.pelea and o.v.vivos() > 5 and Especie.don != "" and o.v.espera_don <= 0.0:
		add.call("don", "Te rodean. Usa tu don: el botón de color, arriba del impulso", "", Callable())
	if not o.v.pelea and g.nave["vida"] < g.vida_max() * 0.35:
		add.call("herida", "Tu nave está herida. Se cura junto a la estrella, o rápido en un puerto", "", Callable())
	if not o.v.pelea and g.nave["energia"] < g.energia_max() * 0.3 and g.viva(g.aqui):
		add.call("luz", "Te queda poca luz para saltar. Vuela cerca de la estrella para cargar", "", Callable())
	if not o.v.pelea:
		for q in D.PARTES:
			var k := g.costo_parte(q)
			if not k.is_empty() and g.nave["lumen"] >= k["lumen"] + 20:
				add.call("parte", "Te alcanza para hacer crecer tu nave. Baja a un puerto", "Mapa", abrir_mapa.bind(-1))
				break
	if g.cargado() >= g.bodega() and not o.v.pelea:
		add.call("lleno", "Tu buche está lleno. Vende en un mundo que lo pague bien", "Mapa", abrir_mapa.bind(-1))
	return l[0] if not l.is_empty() else {}


func _poner_tarjeta(d: Dictionary) -> void:
	if d.get("clave", "") == _tarjeta_d.get("clave", "#"):
		return
	if _tarjeta:
		_tarjeta.queue_free()
		_tarjeta = null
	_tarjeta_d = d
	if d.is_empty():
		return
	_tarjeta = PanelContainer.new()
	_tarjeta.add_theme_stylebox_override("panel", Interfaz.caja(Color(Interfaz.FONDO, 0.92), Color("ffd166"), 3))
	add_child(_tarjeta)
	move_child(_tarjeta, _velo.get_index())
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 3)
	_tarjeta.add_child(h)
	h.add_child(Interfaz.con_icono("idea"))
	h.add_child(Interfaz.rotulo(d["texto"], Interfaz.TINTA, 8, false, 118))
	if d["boton"] != "":
		var b := Interfaz.boton(d["boton"], func():
			_callados[d["clave"]] = o.g.ciclo + 3.0
			_poner_tarjeta({})
			d["f"].call(), true, 34)
		b.custom_minimum_size.y = 18
		h.add_child(b)
	var x := Interfaz.boton("X", func():
		_callados[d["clave"]] = o.g.ciclo + 12.0
		_poner_tarjeta({}), false, 18)
	x.custom_minimum_size.y = 18
	h.add_child(x)


## El botón visible que empieza con ese texto (para las pruebas y el video).
func buscar_boton(t: String, n: Node = self) -> Button:
	for h in n.get_children():
		if h is Button and h.is_visible_in_tree() and not h.disabled and not h.is_queued_for_deletion() and h.text.begins_with(t):
			return h
		var b := buscar_boton(t, h)
		if b:
			return b
	return null


# ==================== Ventanas ====================
func cerrar() -> void:
	if _ventana:
		_ventana.queue_free()
		_ventana = null
	_cual = ""
	_t = 0.0
	_refrescos.clear()
	_velo.visible = false
	_mapa = null
	get_tree().paused = false


func _abrir(cual: String, sep := 4) -> VBoxContainer:
	cerrar()
	_cual = cual
	controles.soltar_todo()
	var fondo := CenterContainer.new()
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(fondo)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Interfaz.caja(Color(Interfaz.FONDO, 0.96), Interfaz.LINEA, 4))
	fondo.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(v)
	_velo.visible = true
	get_tree().paused = true
	_ventana = fondo
	return v


func _titulo(v: VBoxContainer, t: String, c := Interfaz.ACENTO, atras := Callable()) -> void:
	var h := HBoxContainer.new()
	var l := Interfaz.rotulo(t, c, 8, false)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var b := Interfaz.boton("<" if atras.is_valid() else "X", atras if atras.is_valid() else cerrar, false, 22)
	b.custom_minimum_size.y = 18
	h.add_child(b)
	v.add_child(h)


func _fila(v: Container, botones: Array, sep := 4) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", sep)
	for b in botones:
		h.add_child(b)
	v.add_child(h)
	return h


func _dibujo(tam: Vector2, f: Callable) -> Control:
	var c := Control.new()
	c.custom_minimum_size = tam
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(f.bind(c))
	_refrescos.append(c.queue_redraw)
	return c


func _boton(t: String, f: Callable, principal := false, ancho := 0, alto := 20) -> Button:
	var b := Interfaz.boton(t, f, principal, ancho)
	b.custom_minimum_size.y = alto
	return b


static func _precio(k: Dictionary) -> String:
	var l := []
	for x in k:
		l.append(("$%d" if x == "lumen" else "%d " + D.NOMBRE_BIEN[x].to_lower()) % k[x] if x != "lumen" else "%d lumen" % k[x])
	return " · ".join(l)


# ==================== Mapa ====================
func abrir_mapa(s := -1) -> void:
	if o.estado != "vuelo":
		return
	cerrar()
	_cual = "mapa"
	controles.soltar_todo()
	get_tree().paused = true
	var raiz := Control.new()
	raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(raiz)
	_ventana = raiz
	_mapa = MapaEstelar.new()
	_mapa.o = o
	_mapa.libre = ANCHO_LADO + 4.0
	raiz.add_child(_mapa)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Interfaz.caja(Color(Interfaz.FONDO, 0.95), Interfaz.LINEA, 4))
	p.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	p.offset_left = -ANCHO_LADO - margen.y
	p.offset_right = -margen.y
	raiz.add_child(p)
	_lado_mapa = VBoxContainer.new()
	_lado_mapa.add_theme_constant_override("separation", 3)
	p.add_child(_lado_mapa)
	_mapa.elegida.connect(_ver_estrella)
	guia("mapa")
	if s < 0:
		var ob := o.objetivo()
		s = ob.get("s", -1)
	if s >= 0 and o.g.estrellas[s]["vista"] and not o.g.estrellas[s]["oculta"]:
		_mapa.sel = s
		_mapa.centrar(s)
	_ver_estrella(_mapa.sel)


func _ver_estrella(s: int) -> void:
	for h in _lado_mapa.get_children():
		h.queue_free()
	_refrescos.clear()
	var v := _lado_mapa
	var g := o.g
	if s < 0:
		_titulo(v, "Mapa de estrellas")
		v.add_child(Interfaz.rotulo("Arrastra para moverte y toca una estrella para verla.", Interfaz.SUAVE, 8, false, 162))
		v.add_child(Interfaz.rotulo("El aro verde es hasta donde llega un salto.", Interfaz.SUAVE, 8, false, 162))
		_leyenda(v)
		var sp := Control.new()
		sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(sp)
		_fila(v, [_boton("Rastros", abrir_rastros, false, 76), _boton("Volver", cerrar, true, 76)])
		return
	var e: Dictionary = g.estrellas[s]
	var d: int = e["dueno"]
	_titulo(v, e["nombre"] + (" · aquí estás" if s == g.aqui else ""), D.ESTRELLAS[e["tipo"]]["color"])
	var lineas := []
	lineas.append(["sol", "Estrella %s%s" % [D.ESTRELLAS[e["tipo"]]["nombre"], "" if g.viva(s) else " · apagada", ], Interfaz.SUAVE if g.viva(s) else Color("ff8f9c")])
	if d == Galaxia.TU:
		lineas.append(["casa", "Tuya", Interfaz.ACENTO])
	elif d >= 0:
		var x: Dictionary = g.pueblos[d]
		lineas.append(["gente", D.PUEBLOS[d]["nombre"] + (" · en guerra" if x["guerra"] else (" · aliados" if x["alianza"] else "")), Color("ff8f9c") if x["guerra"] else D.PUEBLOS[d]["color"].lightened(0.2)])
	var ve: bool = g.distancia(g.aqui, s) <= g.vision() or d == Galaxia.TU or (d >= 0 and g.pueblos[d]["alianza"]) or s == g.aqui
	if e["nido"]:
		lineas.append(["polilla", "El nido de las polillas", Color("ff9ad8")])
	elif e["plaga"] > 0.0 and ve:
		lineas.append(["polilla", "Polillas: " + ("pocas" if e["plaga"] < 3.0 else ("muchas" if e["plaga"] < 7.0 else "un enjambre")), Color("c9a8ff")])
	if e["piratas"] > 0.0 and ve:
		lineas.append(["mira", "Rémoras: roban y pelean", Color("ffb27a")])
	if e["visitada"] or ve:
		var mejor := 0.0
		for p in e["planetas"]:
			mejor = maxf(mejor, g.habitable(p))
		lineas.append(["mundo", "%d mundos · el mejor, %d%% cómodo" % [e["planetas"].size(), mejor], Interfaz.SUAVE])
	if d >= 0 and (e["visitada"] or ve):
		lineas.append([e["vende"][0], "Vende barato: " + D.NOMBRE_BIEN[e["vende"][0]].to_lower(), Color("8fe0a8")])
		lineas.append([e["pide"], "Paga bien: " + D.NOMBRE_BIEN[e["pide"]].to_lower(), Color("ffd98a")])
	for k in g.rastros.size():
		var r: Dictionary = g.rastros[k]
		if r["visto"] and not r["hallado"] and r["estrella"] == s:
			lineas.append(["huella", D.RASTROS[k]["nombre"], Color("c9a8ff")])
	for q in g.encargos:
		if q["estrella"] == s:
			lineas.append(["bandera", "Encargo de " + D.PUEBLOS[q["de"]]["corto"], Color("fff3b0")])
	for l in lineas:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 3)
		h.add_child(Interfaz.con_icono(l[0]))
		h.add_child(Interfaz.rotulo(l[1], l[2], 8, false, 150))
		v.add_child(h)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sp)
	if s == g.aqui:
		_fila(v, [_boton("Rastros", abrir_rastros, false, 76), _boton("Volver", cerrar, true, 76)])
		return
	var gasto := g.gasto(g.aqui, s)
	var c := g.camino(g.aqui, s)
	if g.puede_saltar(s):
		v.add_child(Interfaz.rotulo("Saltar gasta %d de luz (tienes %d)" % [gasto, g.nave["energia"]], Interfaz.SUAVE))
	elif g.distancia(g.aqui, s) <= g.alcance():
		v.add_child(Interfaz.rotulo("Necesitas %d de luz. Carga junto a tu estrella" % gasto, Color("ffb27a"), 8, true, 160))
	elif c.size() > 1:
		v.add_child(Interfaz.rotulo("Está lejos: %d saltos" % (c.size() - 1), Interfaz.SUAVE))
	else:
		v.add_child(Interfaz.rotulo("No llegas: necesitas una vela mejor", Color("ffb27a")))
	var b1 := _boton("Saltar", func():
		var x: int = s if g.puede_saltar(s) else c[1]
		if x != s:
			o.marcada = s
		cerrar()
		o.saltar_a(x), true, 76)
	b1.disabled = not g.puede_saltar(s) and not (c.size() > 2 and g.puede_saltar(c[1]))
	if c.size() > 2 and not g.puede_saltar(s):
		b1.text = "Primer salto"
	var b2 := _boton("Seguir esta" if o.marcada != s else "Ya la sigues", func():
		o.marcada = s
		_ver_estrella(s), false, 76)
	b2.disabled = o.marcada == s
	_fila(v, [b2, b1])


func _leyenda(v: VBoxContainer) -> void:
	for l in [["huella", "Un rastro de tu origen"], ["polilla", "Polillas comiendo luz"], ["bandera", "Un encargo"], ["casa", "Tuyas: aro verde"]]:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 3)
		h.add_child(Interfaz.con_icono(l[0]))
		h.add_child(Interfaz.rotulo(l[1], Interfaz.TINTA, 8, false))
		v.add_child(h)


func abrir_rastros() -> void:
	var v := _abrir("rastros", 3)
	var g := o.g
	_titulo(v, "Quién sembró la vida en tu mar · %d de %d" % [g.rastros.filter(func(r): return r["hallado"]).size(), g.rastros.size()])
	for k in g.rastros.size():
		var r: Dictionary = g.rastros[k]
		var t: String
		var c := Interfaz.SUAVE
		if r["hallado"]:
			t = D.RASTROS[k]["nombre"] + ": " + D.RASTROS[k]["hallazgo"]
			c = Interfaz.TINTA
		elif r["visto"]:
			t = D.RASTROS[k]["pista"] % g.estrellas[r["estrella"]]["nombre"]
			c = Color("c9a8ff")
		else:
			t = "Todavía no sabes nada de esto."
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 4)
		h.add_child(Interfaz.con_icono("semilla" if r["hallado"] else ("huella" if r["visto"] else "lupa")))
		h.add_child(Interfaz.rotulo(t, c, 8, false, 280))
		v.add_child(h)


# ==================== Bajar a un mundo ====================
func abrir_mundo(k: int) -> void:
	cerrar()
	_cual = "mundo"
	_mundo_k = k
	_ruina = -1
	var g := o.g
	var p: Dictionary = g.estrellas[g.aqui]["planetas"][k]
	p["visita"] = true
	get_tree().paused = true
	var raiz := Control.new()
	raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(raiz)
	_ventana = raiz
	_horizonte = Horizonte.crear(p, g.estrellas[g.aqui])
	_horizonte.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_horizonte.muro = g.rastros[1]["estrella"] == g.aqui and g.rastros[1]["planeta"] == k
	raiz.add_child(_horizonte)
	raiz.add_child(_ficha_mundo(p))
	var tira := _dibujo(Vector2(208, 23), func(c: Control): _barra_recursos(c, Vector2.ZERO, g.parte("escudo")))
	tira.position = Vector2(5 + margen.x, o.vista.y - 52)
	tira.visible = o.vista.x - ANCHO_LADO - margen.y - 10 >= 208.0
	raiz.add_child(tira)
	var sale := _boton("Despegar", _despegar, true, 70, 22)
	sale.position = Vector2(5 + margen.x, o.vista.y - 27)
	raiz.add_child(sale)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Interfaz.caja(Color(Interfaz.FONDO, 0.93), Interfaz.LINEA, 3))
	panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	panel.offset_left = -ANCHO_LADO - margen.y
	panel.offset_right = -margen.y
	panel.offset_top = 2
	panel.offset_bottom = -2
	raiz.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	panel.add_child(v)
	var pes := HBoxContainer.new()
	pes.add_theme_constant_override("separation", 2)
	v.add_child(pes)
	_cuerpo = VBoxContainer.new()
	_cuerpo.add_theme_constant_override("separation", 3)
	_cuerpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_cuerpo)
	var l := _pestanas(p)
	for x in l:
		var b := _boton(x[1], _pestana_ver.bind(x[0]), false, 0, 18)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.set_meta("clave", x[0])
		pes.add_child(b)
	if not l.is_empty():
		_pestana_ver(l[0][0] if _pestana == "" or not l.any(func(x): return x[0] == _pestana) else _pestana)
	if _rastro_aqui(k) >= 0:
		_pestana_ver("rastro")


func _pestanas(p: Dictionary) -> Array:
	var g := o.g
	var l := []
	var k := _rastro_aqui(_mundo_k)
	if k >= 0:
		l.append(["rastro", "Rastro"])
	if p["pueblo"] >= 0:
		if g.hay_mercado(g.aqui):
			l.append(["mercado", "Mercado"])
		l.append(["hablar", "Hablar"])
	elif not p["colonia"].is_empty():
		l.append(["colonia", "Colonia"])
	if g.tiene_puerto(g.aqui) and (p["pueblo"] >= 0 and g.pueblos[p["pueblo"]]["casa"] == g.aqui or p["colonia"].get("edif", {}).has("puerto")):
		l.append(["puerto", "Nave"])
	if p["pueblo"] < 0 and p["tipo"] != "gas":
		l.append(["cuidar", "Cuidar"])
	if p["ruina"] and not p["saqueada"] and k < 0:
		l.append(["ruina", "Ruinas"])
	if p["pueblo"] < 0 and p["colonia"].is_empty() and g.bien_de(p) != "":
		l.append(["recoger", "Recoger"])
	return l.slice(0, 4)


## El rastro que se puede hallar en este mundo, o -1.
func _rastro_aqui(k: int) -> int:
	var g := o.g
	for i in g.rastros.size():
		var r: Dictionary = g.rastros[i]
		if r["visto"] and not r["hallado"] and r["estrella"] == g.aqui and r["planeta"] == k and i != 4:
			return i
	return -1


## La ficha del mundo: cómo es, qué da, qué esconde y qué tiene de especial.
func _ficha_mundo(p: Dictionary) -> Control:
	var g := o.g
	var caja := PanelContainer.new()
	caja.add_theme_stylebox_override("panel", Interfaz.caja(Color(Interfaz.NOCHE, 0.8), Interfaz.LINEA, 3))
	caja.position = Vector2(5 + margen.x, 3)
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ancho := clampf(o.vista.x - ANCHO_LADO - margen.y - margen.x - 18.0, 112.0, 170.0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	caja.add_child(v)
	var cab := _dibujo(Vector2(ancho, 36), _cabecera)
	cab.clip_contents = false
	v.add_child(cab)
	_retrato = ColorRect.new()
	_retrato.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_retrato.material = Espacio.material_planeta(p)
	_retrato_p = p
	cab.add_child(_retrato)
	cab.move_child(_retrato, 0)
	var lineas := []
	var b := g.bien_de(p)
	if p["pueblo"] < 0:
		var t: String = ("Da " + D.NOMBRE_BIEN[b].to_lower()) if D.PLANETAS[p["tipo"]]["bien"] != "" else "Bajo el polvo"
		lineas.append([b, t + " · esconde " + D.NOMBRE_BIEN[D.VETA[p["tipo"]]].to_lower(), Interfaz.TINTA])
	var r := g.rasgo_mundo(p) if p["pueblo"] < 0 else ""
	if r != "":
		lineas.append([D.RASGOS[r]["icono"], D.RASGOS[r]["nombre"] + ": " + D.RASGOS[r]["que"].to_lower(), Color("ffd166")])
	if not p["colonia"].is_empty():
		var c: Dictionary = p["colonia"]
		lineas.append(["gente", "%s · %.1f de gente · +%.1f lumen" % [g.nivel_colonia(p), c["gente"], g.renta(p)], Interfaz.ACENTO])
	for x in lineas:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 3)
		h.add_child(Interfaz.con_icono(x[0]))
		h.add_child(Interfaz.rotulo(x[1], x[2], 8, false, ancho - 12))
		v.add_child(h)
	return caja


func _cabecera(c: Control) -> void:
	var g := o.g
	var p: Dictionary = g.estrellas[g.aqui]["planetas"][_mundo_k]
	var n: String = D.PUEBLOS[p["pueblo"]]["nombre"] if p["pueblo"] >= 0 else "%s %s" % [g.estrellas[g.aqui]["nombre"], ["I", "II", "III", "IV", "V"][_mundo_k]]
	var x := 38.0
	Interfaz.texto(c, Vector2(x, 8), n, Interfaz.ACENTO if not p["colonia"].is_empty() else Interfaz.TINTA)
	Interfaz.texto(c, Vector2(x, 18), D.PLANETAS[p["tipo"]]["nombre"] + (" · con vida" if p["vida"] else ""), Interfaz.SUAVE)
	if p["tipo"] != "gas":
		var h := g.habitable(p)
		var w := c.size.x - x - 30.0
		Interfaz.icono(c, Vector2(x - 1, 22), "cara" if h >= D.HAB_COLONIA else "triste")
		c.draw_rect(Rect2(x + 10, 25, w, 4), Color("2a2440"))
		c.draw_rect(Rect2(x + 10, 25, roundf(w * h / 100.0), 4), Color("8fe0a8") if h >= D.HAB_COLONIA else Color("ffb27a"))
		c.draw_rect(Rect2(x + 10 + roundf(w * D.HAB_COLONIA / 100.0), 24, 1, 6), Interfaz.TINTA)
		Interfaz.texto(c, Vector2(c.size.x, 30), "%d%%" % h, Interfaz.TINTA, HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		Interfaz.texto(c, Vector2(x, 30), "No se puede vivir aquí", Interfaz.SUAVE)


func _despegar() -> void:
	cerrar()
	o.despegar()


func _pestana_ver(cual: String) -> void:
	_pestana = cual
	_refrescos.clear()
	for h in _cuerpo.get_children():
		h.queue_free()
	for b in _cuerpo.get_parent().get_child(0).get_children():
		var si: bool = b.get_meta("clave") == cual
		b.add_theme_stylebox_override("normal", Interfaz.caja(Interfaz.ACENTO if si else Interfaz.PANEL, Interfaz.LINEA))
		for k in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(k, Interfaz.NOCHE if si else Interfaz.TINTA)
	var p: Dictionary = o.g.estrellas[o.g.aqui]["planetas"][_mundo_k]
	if cual in ["mercado", "puerto", "cuidar", "colonia", "recoger"]:
		guia.call_deferred(cual)
	match cual:
		"mercado": _ver_mercado(p)
		"hablar": _ver_hablar(p)
		"puerto": _ver_puerto()
		"colonia": _ver_colonia(p)
		"cuidar": _ver_cuidar(p)
		"ruina": _ver_ruina(p)
		"recoger": _ver_recoger(p)
		"rastro": _ver_rastro(p)


func _otra_vez() -> void:
	_pestana_ver(_pestana)


# --- Mercado ---
func _ver_mercado(p: Dictionary) -> void:
	var g := o.g
	var e: Dictionary = g.estrellas[g.aqui]
	var v := _cuerpo
	v.add_child(_dibujo(Vector2(166, 10), func(c: Control):
		Interfaz.texto(c, Vector2(0, 8), "Tienes %d lumen · buche %d/%d" % [g.nave["lumen"], g.cargado(), g.bodega()], Interfaz.SUAVE)))
	for b in D.BIENES:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 2)
		var info := _dibujo(Vector2(58, 18), func(c: Control):
			Interfaz.icono(c, Vector2(0, 5), b)
			var col := Color("8fe0a8") if b in e["vende"] else (Color("ffd98a") if b == e["pide"] else Interfaz.TINTA)
			Interfaz.texto(c, Vector2(10, 9), D.NOMBRE_BIEN[b], col)
			Interfaz.texto(c, Vector2(10, 17), "tú %d · ellos %d" % [g.nave["carga"][b], e["hay"][b]], Interfaz.SUAVE))
		h.add_child(info)
		var cp := _boton("Comprar %d" % g.precio_compra(g.aqui, b), func():
			if g.comprar(b, 1) > 0:
				Sonido.tocar("moneda", 0.9)
			_otra_vez(), false, 52, 18)
		cp.disabled = g.nave["lumen"] < g.precio_compra(g.aqui, b) or e["hay"][b] < 1.0 or g.cargado() >= g.bodega()
		var vd := _boton("Vender %d" % g.precio_venta(g.aqui, b), func():
			if g.vender(b, 1) > 0:
				Sonido.tocar("moneda", 1.2)
				o.hechos["vender"] = true
			_otra_vez(), b == e["pide"], 52, 18)
		vd.disabled = g.nave["carga"][b] <= 0
		h.add_child(cp)
		h.add_child(vd)
		v.add_child(h)
	var tr := g.trato(g.aqui)
	if tr > 0.0:
		v.add_child(Interfaz.rotulo("Regateaste: %d%% mejor por %d ciclos" % [roundi(tr * 100.0), g.trato_queda(g.aqui)], Color("ffd166"), 8, false, 164))
	else:
		v.add_child(Interfaz.rotulo("Verde: lo venden barato. Amarillo: lo pagan bien.", Interfaz.SUAVE, 8, false, 164))
	var esp := g.espera_mini(e, "regateo")
	var rg := _boton("Regatear" if esp == 0 else "Regatear %d" % esp, abrir_mini.bind("regatear", "regateo"), true, 74, 18)
	rg.disabled = esp > 0
	var t := _boton("Vender todo", func():
		var n := 0
		for b in D.BIENES:
			n += g.vender(b, 99)
		if n > 0:
			Sonido.tocar("moneda")
			o.hechos["vender"] = true
		_otra_vez(), false, 86, 18)
	t.disabled = g.cargado() == 0
	_fila(v, [t, rg])


# --- Hablar con un pueblo ---
func _ver_hablar(p: Dictionary) -> void:
	var g := o.g
	var d: int = p["pueblo"]
	var x: Dictionary = g.pueblos[d]
	var dd: Dictionary = D.PUEBLOS[d]
	var v := _cuerpo
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	var s: Array = dd["ser"]
	h.add_child(Retrato.crear(Datos.FAUNA_TIERRA[s[0]][s[1]]["genes"], 5.0, Vector2(48, 30)))
	var dice: String = "\"%s\"" % (dd["saludo"][int(g.ciclo) % 2] if not x["guerra"] else "No tenemos nada que hablar.")
	h.add_child(Interfaz.rotulo(dice, dd["color"].lightened(0.3), 8, false, 112))
	v.add_child(h)
	v.add_child(_dibujo(Vector2(166, 10), func(c: Control):
		Interfaz.texto(c, Vector2(0, 8), "Confianza", Interfaz.SUAVE)
		c.draw_rect(Rect2(50, 3, 80, 4), Color("2a2440"))
		var m := 50.0 + 40.0
		c.draw_rect(Rect2(m, 2, 1, 6), Interfaz.TINTA)
		var r: float = x["rel"]
		c.draw_rect(Rect2(minf(m, m + r * 0.4), 3, absf(r * 0.4), 4), Color("8fe0a8") if r >= 0.0 else Color("ff8f9c"))
		Interfaz.texto(c, Vector2(134, 8), "Aliados" if x["alianza"] else ("En guerra" if x["guerra"] else "%d" % r), Interfaz.ACENTO if x["alianza"] else Interfaz.TINTA)))
	if x["guerra"]:
		var b := _boton("Paz por %d lumen" % g.costo_paz(d), func():
			if g.paz(d):
				Sonido.tocar("unirse")
			abrir_mundo(_mundo_k), true, 120)
		b.disabled = g.nave["lumen"] < g.costo_paz(d)
		_fila(v, [b])
		return
	if not x["oferta"].is_empty():
		var q: Dictionary = x["oferta"]
		v.add_child(Interfaz.rotulo(_texto_encargo(q), Color("fff3b0"), 8, false, 164))
		var a := _boton("Aceptar", func():
			if g.aceptar(d):
				Sonido.tocar("lista")
				avisar("Lo marqué en tu mapa")
			_otra_vez(), true, 70, 18)
		a.disabled = g.encargos.size() >= 3
		_fila(v, [a])
	var bs := []
	var r := _boton("Regalar 50", func():
		if g.regalar(d):
			Sonido.tocar("moneda")
		_otra_vez(), false, 76, 18)
	r.disabled = g.nave["lumen"] < 50.0
	bs.append(r)
	if not x["alianza"]:
		var al := _boton("Aliarse", func():
			if g.aliarse(d):
				Sonido.tocar("unirse")
				avisar("Ahora te acompaña una nave suya y ves sus estrellas", 4.0)
			_otra_vez(), true, 76, 18)
		al.disabled = not g.puede_aliarse(d)
		bs.append(al)
	_fila(v, bs)
	if not x["alianza"]:
		v.add_child(Interfaz.rotulo("Se alían con confianza de 55. Suben con comercio, regalos y encargos.", Interfaz.SUAVE, 8, false, 164))
	var gu := _boton("Declarar guerra", func(): _confirmar_guerra(d), false, 100, 18)
	_fila(v, [gu])


func _texto_encargo(q: Dictionary) -> String:
	var n: String = o.g.estrellas[q["estrella"]]["nombre"]
	match q["tipo"]:
		"entrega": return "Lleva %d de %s a %s · paga %d" % [q["n"], D.NOMBRE_BIEN[q["bien"]].to_lower(), n, q["paga"]]
		"plaga": return "Limpia de polillas %s · paga %d" % [n, q["paga"]]
		"piratas": return "Echa a las rémoras de %s · paga %d" % [n, q["paga"]]
	return "Ve a ver qué hay en %s · paga %d" % [n, q["paga"]]


func encargo_cumplido(q: Dictionary) -> void:
	Sonido.tocar("lista")
	noticia("%s te paga %d por el encargo" % [D.PUEBLOS[q["de"]]["corto"], q["paga"]])


func _confirmar_guerra(d: int) -> void:
	var v := _abrir("guerra")
	_titulo(v, "¿Guerra con %s?" % D.PUEBLOS[d]["nombre"], Color("ff8f9c"))
	v.add_child(Interfaz.rotulo("Sus guardias te atacarán en sus estrellas. Si los vences, sus mundos serán tuyos.\nLos demás pueblos confiarán menos en ti.", Interfaz.TINTA, 8, true, 240))
	_fila(v, [_boton("Mejor no", func(): abrir_mundo(_mundo_k), false, 80), _boton("Declarar", func():
		o.g.declarar(d)
		Sonido.tocar("tambor_guerra")
		_despegar()
		o.v.entrar(o.v.pos)
		o.v.pos = Vuelo.lugar(o.g.estrellas[o.g.aqui]["planetas"][_mundo_k]) + Vector2(0, 30), false, 80)])


# --- La nave ---
func _ver_puerto() -> void:
	var g := o.g
	var v := _cuerpo
	if g.nave["vida"] < g.vida_max():
		var rp := _boton("Reparar · %d lumen" % g.costo_reparar(), func():
			if g.reparar():
				Sonido.tocar("construir")
			_otra_vez(), true, 120, 18)
		rp.disabled = g.nave["lumen"] < g.costo_reparar()
		_fila(v, [rp])
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 2)
	grid.add_theme_constant_override("v_separation", 2)
	v.add_child(grid)
	for q in D.PARTES:
		var n: int = g.nave["partes"][q]
		var b := _boton("", func():
			_parte = q
			_otra_vez(), q == _parte, 41, 20)
		var c := _dibujo(Vector2(41, 20), func(cc: Control):
			var nom: String = D.PARTES[q]["nombre"]
			var w := Interfaz.fuente.get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			cc.draw_string(Interfaz.fuente, Vector2(roundf(20.5 - w * 0.5), 10), nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Interfaz.NOCHE if q == _parte else Interfaz.TINTA)
			for i in 3:
				cc.draw_rect(Rect2(11 + i * 7, 13, 5, 3), Color("7df3e1") if i < n else Color("35527a")))
		b.add_child(c)
		grid.add_child(b)
	var n: int = g.nave["partes"][_parte]
	var d: Dictionary = D.PARTES[_parte]
	var demo := DemoEspacio.crear(_parte, Vector2(166, 40), mini(n + 1, 3))
	v.add_child(demo)
	v.add_child(Interfaz.rotulo(d["que"][0], Interfaz.TINTA, 8, false, 164))
	var ahora: String = d["dato"] % d["valor"][n]
	v.add_child(Interfaz.rotulo(ahora + (" → %d" % d["valor"][n + 1] if n < 3 else " · al máximo"), Interfaz.SUAVE, 8, false, 164))
	if n < 3:
		var k := g.costo_parte(_parte)
		var m := _boton("Crecer · " + _precio(k), func():
			if g.mejorar(_parte):
				Sonido.tocar("evolucion")
				Especie.vibrar(60)
			_otra_vez(), true, 160, 20)
		m.disabled = not g.alcanza(k)
		_fila(v, [m])


# --- Tu colonia ---
func _ver_colonia(p: Dictionary) -> void:
	var g := o.g
	var c: Dictionary = p["colonia"]
	var v := _cuerpo
	var bien: String = D.PLANETAS[p["tipo"]]["bien"]
	var ocupa := 0
	for e in c["edif"]:
		ocupa += c["edif"][e]
	v.add_child(_dibujo(Vector2(166, 9), func(cc: Control):
		Interfaz.icono(cc, Vector2(0, 0), "gente")
		Interfaz.texto(cc, Vector2(10, 7), "%s · edificios %d de %d" % [g.nivel_colonia(p), ocupa, g.cupo(p)], Interfaz.TINTA)))
	var fila0 := HBoxContainer.new()
	fila0.add_theme_constant_override("separation", 2)
	v.add_child(fila0)
	if bien != "":
		var r := _boton("Recoger %d" % int(c["hay"]), func():
			if g.recoger(p) > 0:
				Sonido.tocar("comer")
			_otra_vez(), false, 56, 18)
		r.disabled = int(c["hay"]) < 1 or g.cargado() >= g.bodega()
		fila0.add_child(r)
	var esp := g.espera_mini(c, "impulso")
	var im := _boton("Impulsar" if esp == 0 else "Impulsar %d" % esp, abrir_mini.bind("ritmo", "impulso"), true, 56, 18)
	im.disabled = esp > 0
	fila0.add_child(im)
	var ex := _boton("Excavar" if g.espera_mini(p, "mini") == 0 else "Excavar %d" % g.espera_mini(p, "mini"), abrir_mini.bind("excavar" if p["tipo"] != "gas" else "atrapar", "mini"), false, 50, 18)
	ex.disabled = g.espera_mini(p, "mini") > 0 or g.cargado() >= g.bodega()
	fila0.add_child(ex)
	var rejilla := GridContainer.new()
	rejilla.columns = 3
	rejilla.add_theme_constant_override("h_separation", 2)
	rejilla.add_theme_constant_override("v_separation", 2)
	v.add_child(rejilla)
	for t in D.EDIFICIOS:
		var tiene: int = c["edif"].get(t, 0)
		var b := _boton(D.EDIFICIOS[t]["nombre"] + ("" if tiene == 0 else " %d" % tiene), func():
			_edif = t
			_otra_vez(), t == _edif, 54, 18)
		rejilla.add_child(b)
	v.add_child(DemoEspacio.crear(_edif, Vector2(166, 22)))
	v.add_child(Interfaz.rotulo(D.EDIFICIOS[_edif]["nombre"] + ": " + D.EDIFICIOS[_edif]["que"], Interfaz.TINTA, 8, false, 164))
	var k := g.costo_edificio(_edif)
	var hb := _boton("Construir · " + _precio(k), func():
		if g.edificar(p, _edif):
			Sonido.tocar("construir")
			if _edif == "astillero":
				avisar("Al despegar te acompaña una escolta")
		_otra_vez(), true, 160, 18)
	hb.disabled = not g.puede_edificar(p, _edif)
	if ocupa >= g.cupo(p):
		hb.text = "Con más gente cabe más"
	_fila(v, [hb])


# --- Cuidar un mundo ---
func _ver_cuidar(p: Dictionary) -> void:
	var g := o.g
	var v := _cuerpo
	var i := g.ideal()
	v.add_child(Interfaz.rotulo("Acércalo a la raya blanca: lo que tu especie necesita.", Interfaz.SUAVE, 8, false, 164))
	for q in ["calor", "agua", "aire"]:
		var d: Dictionary = D.CUIDADOS[q]
		v.add_child(_dibujo(Vector2(166, 10), func(c: Control):
			Interfaz.icono(c, Vector2(0, 1), d["icono"])
			Interfaz.texto(c, Vector2(11, 8), d["nombre"], Interfaz.TINTA)
			c.draw_rect(Rect2(44, 3, 100, 4), Color("2a2440"))
			var cerca: bool = absf(p[q] - i[q]) < 10.0
			c.draw_rect(Rect2(44, 3, roundf(p[q]), 4), Color("8fe0a8") if cerca else Color("ffb27a"))
			c.draw_rect(Rect2(44 + roundf(i[q]), 1, 1, 8), Color.WHITE)
			Interfaz.texto(c, Vector2(148, 8), "%d" % p[q], Interfaz.SUAVE)))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 2)
		for sg in [-1, 1]:
			var k := g.costo_cuidado(q, sg)
			var b := _boton("", func():
				if g.cuidado(p, q, sg):
					Sonido.tocar("brote")
					o.hechos["cuidar"] = true
				_otra_vez(), false, 82, 16)
			b.disabled = not g.alcanza(k) or (sg > 0 and p[q] >= 100.0) or (sg < 0 and p[q] <= 0.0)
			var dis := b.disabled
			b.add_child(_dibujo(Vector2(82, 16), func(cc: Control):
				var col := Color(Interfaz.TINTA, 0.45 if dis else 1.0)
				cc.draw_string(Interfaz.fuente, Vector2(4, 11), ("- " if sg < 0 else "+ ") + (d["menos"] if sg < 0 else d["mas"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, col)
				var x := 78.0
				for z in k.keys():
					var ic: String = "lumen" if z == "lumen" else z
					x -= 8.0
					Interfaz.icono(cc, Vector2(x, 4), ic)
					var n := str(k[z])
					x -= Interfaz.fuente.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 1.0
					cc.draw_string(Interfaz.fuente, Vector2(x, 11), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, col)
					x -= 3.0))
			h.add_child(b)
		v.add_child(h)
	var bs := []
	var cp := g.costo_colonia()
	if p["colonia"].is_empty():
		var col := _boton("Fundar colonia", func():
			var k := _mundo_k
			if g.colonizar(g.aqui, k):
				Sonido.tocar("unirse")
				Especie.vibrar(80)
				avisar("Fundaste una colonia", 4.0)
				_pestana = "colonia"
				abrir_mundo(k), true, 100, 18)
		col.disabled = not (g.puede_colonizar(g.aqui, _mundo_k) and g.alcanza(cp))
		bs.append(col)
		bs.append(_boton_mano(p))
		v.add_child(Interfaz.rotulo(("Colonia: " + _precio(cp)) if g.habitable(p) >= D.HAB_COLONIA else "Para una colonia debe estar al %d%%" % D.HAB_COLONIA, Interfaz.SUAVE, 8, false, 164))
	elif not p["vida"]:
		var sv := _boton("Sembrar vida · 3 esporas", func():
			if g.sembrar_vida(p):
				Sonido.tocar("evolucion")
				avisar("Ahora hay vida de tu linaje aquí", 4.0)
			_otra_vez(), true, 150, 18)
		sv.disabled = g.habitable(p) < D.HAB_VIDA or g.nave["carga"]["esporas"] < 3
		bs.append(sv)
		if g.habitable(p) < 99.0:
			bs.append(_boton_mano(p, 50))
		if g.habitable(p) < D.HAB_VIDA:
			v.add_child(Interfaz.rotulo("Para sembrar vida debe estar al %d%%" % D.HAB_VIDA, Interfaz.SUAVE))
	_fila(v, bs)


func _boton_mano(p: Dictionary, ancho := 58) -> Button:
	var esp := o.g.espera_mini(p, "mano")
	var b := _boton("A mano" if esp == 0 else "A mano · %d" % esp, abrir_mini.bind("ritmo", "mano"), false, ancho, 18)
	b.disabled = esp > 0
	return b


# --- Recoger sin colonia ---
func _ver_recoger(p: Dictionary) -> void:
	var g := o.g
	var b := g.bien_de(p)
	var v := _cuerpo
	var nb: String = D.NOMBRE_BIEN[b].to_lower()
	var lleno := g.cargado() >= g.bodega()
	v.add_child(Interfaz.rotulo("Aquí hay %s. Llévate un poco sin esfuerzo, o juega para sacar mucho más." % nb, Interfaz.TINTA, 8, false, 164))
	var r := _boton("Llevarme %d de %s" % [g.poco(p), nb], func():
		if g.recolectar(p) > 0:
			Sonido.tocar("comer")
		_otra_vez(), false, 150, 18)
	r.disabled = not g.puede_recoger(p)
	_fila(v, [r])
	if not g.puede_recoger(p) and not lleno:
		v.add_child(Interfaz.rotulo("Para llevarte más, vuelve en unos ciclos.", Interfaz.SUAVE, 8, true, 164))
	var modo := "atrapar" if p["tipo"] == "gas" else "excavar"
	v.add_child(_dibujo(Vector2(166, 30), func(c: Control):
		c.draw_rect(Rect2(0, 0, 166, 30), Color(Interfaz.PANEL, 0.8))
		c.draw_rect(Rect2(0, 0, 166, 30), Interfaz.LINEA, false, 1.0)
		Interfaz.icono(c, Vector2(4, 4), b, 2.0)
		Interfaz.texto(c, Vector2(24, 10), "Minijuego: " + D.MINI[modo]["nombre"], Color("ffd166"))
		Interfaz.texto(c, Vector2(24, 20), "Saca de 3 a 8 de %s" % nb, Interfaz.TINTA)
		Interfaz.texto(c, Vector2(24, 28), "y a veces " + D.NOMBRE_BIEN[D.VETA[p["tipo"]]].to_lower(), Interfaz.SUAVE)))
	var esp := g.espera_mini(p, "mini")
	var j := _boton(("Jugar: " + D.MINI[modo]["nombre"]) if esp == 0 else "Otra vez en %d ciclos" % esp, abrir_mini.bind(modo, "mini"), true, 150, 20)
	j.disabled = esp > 0 or lleno
	_fila(v, [j])
	if lleno:
		v.add_child(Interfaz.rotulo("Tu buche está lleno: vende algo primero.", Color("ffb27a"), 8, true, 164))


# ==================== Minijuegos ====================
## modo: "excavar", "atrapar" o "ritmo". para: "mini" (sacar bienes), "impulso" (colonia) o "mano" (cuidar).
func abrir_mini(modo: String, para: String) -> void:
	var g := o.g
	var k := _mundo_k
	var p: Dictionary = g.estrellas[g.aqui]["planetas"][k]
	var pes := _pestana
	var v := _abrir("mini", 3)
	var nom: String = {"mini": D.MINI[modo]["nombre"], "impulso": "Impulsar tu colonia", "mano": "Cuidar a mano", "regateo": "Regatear con " + D.PUEBLOS[maxi(p["pueblo"], 0)]["corto"]}[para]
	_titulo(v, nom + " · " + D.PLANETAS[p["tipo"]]["nombre"], Color("ffd166"), func():
		_pestana = pes
		abrir_mundo(k))
	_mini = Minijuego.crear(modo, p, g.bien_de(p), D.VETA[p["tipo"]])
	_mini.tema = "cuidar" if para == "mano" else "colonia"
	v.add_child(_mini)
	var como: String = D.MINI[modo]["como"]
	match para:
		"impulso": como += " Cada acierto adelanta dos ciclos el trabajo de tu colonia."
		"mano": como += " Cada acierto acerca el mundo a lo que tu especie necesita, sin gastar."
	v.add_child(Interfaz.rotulo(como, Interfaz.SUAVE, 8, true, 250))
	_mini.terminado.connect(func(a: int, r: int):
		_premio_mini(para, p, a, r, k, pes))


func _premio_mini(para: String, p: Dictionary, a: int, r: int, k: int, pes: String) -> void:
	var g := o.g
	var lineas := []
	var bueno := a >= ({"mini": 8, "regateo": 2}.get(para, 3) as int)
	match para:
		"mini":
			var x := g.premio_mini(p, a, r)
			lineas.append([x["bien"], "+%d de %s" % [x["n"], D.NOMBRE_BIEN[x["bien"]].to_lower()]])
			if x["nv"] > 0:
				lineas.append([x["veta"], "+%d de %s (estaba escondido)" % [x["nv"], D.NOMBRE_BIEN[x["veta"]].to_lower()]])
			if x["lumen"] > 0:
				lineas.append(["lumen", "+%d de lumen" % x["lumen"]])
			if g.cargado() >= g.bodega():
				lineas.append(["bienes", "Tu buche se llenó"])
		"impulso":
			var x := g.impulsar(p, a)
			lineas.append(["energia", "Tu colonia adelantó %d ciclos" % (a * 2)])
			lineas.append(["lumen", "+%d de lumen" % x["lumen"]])
			if x["hay"] > 0:
				lineas.append([g.bien_de(p), "+%d de %s para recoger" % [x["hay"], D.NOMBRE_BIEN[g.bien_de(p)].to_lower()]])
			if x["gente"] >= 0.1:
				lineas.append(["gente", "+%.1f de gente" % x["gente"]])
		"regateo":
			var x := g.regatear(g.aqui, a)
			if a > 0:
				lineas.append(["lumen", "Compras %d%% más barato aquí" % roundi(x * 100.0)])
				lineas.append(["bienes", "y vendes %d%% más caro, por %d ciclos" % [roundi(x * 100.0), D.MINI_ESPERA]])
			else:
				lineas.append(["triste", "No te bajaron nada esta vez"])
		"mano":
			var x := g.cuidar_a_mano(p, a)
			o.hechos["cuidar"] = true
			lineas.append(["cara", "El mundo está %d%% más cómodo" % roundi(x) if x >= 0.5 else "El mundo casi no cambió"])
	Sonido.tocar("moneda" if a > 0 else "golpe")
	Especie.guardar()
	var v := _abrir("premio", 4)
	v.add_child(Interfaz.rotulo("¡Muy bien!" if bueno else ("Algo es algo" if a > 0 else "Esta vez no"), Interfaz.ACENTO if bueno else Interfaz.TINTA, 16))
	v.add_child(Interfaz.rotulo("%d %s" % [a, "acierto" if a == 1 else "aciertos"], Interfaz.SUAVE))
	for x in lineas:
		var h := HBoxContainer.new()
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_theme_constant_override("separation", 4)
		h.add_child(Interfaz.con_icono(x[0]))
		h.add_child(Interfaz.rotulo(x[1], Interfaz.TINTA, 8, false))
		v.add_child(h)
	v.add_child(Interfaz.rotulo("Se puede volver a jugar aquí en %d ciclos." % D.MINI_ESPERA, Interfaz.SUAVE))
	_fila(v, [_boton("Seguir", func():
		_mini = null
		_pestana = pes
		abrir_mundo(k), true, 90)])


# --- Ruinas: tres pasos donde sirve lo que tu especie sabe hacer ---
func _ver_ruina(p: Dictionary, al_final := Callable()) -> void:
	var g := o.g
	var v := _cuerpo
	var l := g.pasos_ruina(p)
	if _ruina < 0:
		v.add_child(Interfaz.rotulo("Algo muy viejo está enterrado aquí. Lo que tu especie aprendió en el mar y en la tierra te puede abrir el paso.", Interfaz.TINTA, 8, false, 164))
		_fila(v, [_boton("Entrar", func():
			_ruina = 0
			_otra_vez(), true, 90)])
		return
	if _ruina >= l.size():
		return
	var r: Dictionary = D.RUINAS[l[_ruina]]
	v.add_child(Interfaz.rotulo("Paso %d de 3" % (_ruina + 1), Interfaz.SUAVE))
	v.add_child(Interfaz.rotulo(r["texto"], Interfaz.TINTA, 8, false, 164))
	var siguiente := func(dice: String):
		avisar(dice, 3.0)
		_ruina += 1
		if _ruina >= l.size():
			if al_final.is_valid():
				al_final.call()
			else:
				var x := g.premio_ruina(p)
				Sonido.tocar("invento")
				avisar("Al fondo: %d lumen y %d de %s" % [x["lumen"], x["n"], D.NOMBRE_BIEN[x["bien"]].to_lower()], 4.0)
				_pestana = ""
				abrir_mundo(_mundo_k)
			return
		_otra_vez()
	var m := g.sabe(r["gen"])
	var b1 := _boton(("Usar " + Datos.MUTACIONES[m]["nombre"].to_lower()) if m != "" else "Te falta: " + Datos.MUTACIONES[r["gen"][0]]["nombre"].to_lower(), func():
		Sonido.tocar("lista")
		siguiente.call(r["si"]), true, 160, 18)
	b1.disabled = m == ""
	_fila(v, [b1])
	var b2 := _boton(r["otra"][0] + " (" + _costo_paso(r["otra"][1]) + ")", func():
		if g.pagar_paso(r["otra"][1]):
			Sonido.tocar("golpe")
			siguiente.call("Pasaste, aunque costó"), false, 160, 18)
	b2.disabled = not g.alcanza_paso(r["otra"][1])
	_fila(v, [b2])
	_fila(v, [_boton(r["lento"] + " (3 ciclos)", func():
		g.pasar(3.0)
		siguiente.call("Tardaste, pero pasaste"), false, 160, 18)])


static func _costo_paso(e: Dictionary) -> String:
	var l := []
	for k in e:
		l.append("%d %s" % [-e[k], {"vida": "de vida", "energia": "de luz"}.get(k, D.NOMBRE_BIEN.get(k, k).to_lower())])
	return ", ".join(l)


# --- Rastros ---
func _ver_rastro(p: Dictionary) -> void:
	var g := o.g
	var k := _rastro_aqui(_mundo_k)
	var v := _cuerpo
	if k < 0:
		return
	v.add_child(Interfaz.rotulo(D.RASTROS[k]["nombre"], Color("c9a8ff")))
	match k:
		0, 1:
			_ver_ruina(p, func():
				g.hallar(k)
				p["saqueada"] = true
				abrir_hallazgo(k))
		2:
			if not g.pueblos[4]["vivo"] or g.estrellas[g.aqui]["dueno"] == Galaxia.TU:
				v.add_child(Interfaz.rotulo("La canción quedó aquí, grabada en una piedra que suena con el viento.", Interfaz.TINTA, 8, false, 164))
				_fila(v, [_boton("Escucharla", func():
					g.hallar(2)
					abrir_hallazgo(2), true, 100)])
				return
			v.add_child(Interfaz.rotulo("Las Tejedoras guardan una canción que no es suya. Solo la comparten con quien confían.", Interfaz.TINTA, 8, false, 164))
			v.add_child(Interfaz.rotulo("Confianza %d de %d" % [g.pueblos[4]["rel"], D.REL_CANCION], Interfaz.ACENTO if g.puede_cancion() else Color("ffb27a")))
			var b := _boton("Pedirla · %d lumen" % D.PRECIO_CANCION, func():
				if g.comprar_cancion():
					abrir_hallazgo(2), true, 130)
			b.disabled = not g.puede_cancion() or g.nave["lumen"] < D.PRECIO_CANCION
			_fila(v, [b])
		3:
			v.add_child(Interfaz.rotulo("Bajo la tierra muerta duerme una semilla. Solo despierta si el mundo vuelve a ser cómodo (%d%%)." % D.HAB_DORMIDA, Interfaz.TINTA, 8, false, 164))
			var b := _boton("Despertarla", func():
				if g.despertar():
					abrir_hallazgo(3), true, 100)
			b.disabled = not g.puede_despertar()
			_fila(v, [b, _boton("Cuidar", _pestana_ver.bind("cuidar"), false, 60)])
		5:
			v.add_child(Interfaz.rotulo("Un surco abierto y nadie alrededor. Si siembras, las polillas vendrán por el brote: cuídalo hasta que crezca.", Interfaz.TINTA, 8, false, 164))
			_fila(v, [_boton("Sembrar", _empezar_final, true, 100)])


func _empezar_final() -> void:
	var p: Dictionary = o.g.estrellas[o.g.aqui]["planetas"][_mundo_k]
	_despegar()
	o.v.empezar_final(Vuelo.lugar(p))
	o.v.pos = Vuelo.lugar(p) + Vector2(0, p["r"] + 26.0)
	Sonido.tocar("alarma")
	titulo("Cuida el brote", "¡Vienen las polillas!")


func abrir_hallazgo(k: int) -> void:
	var g := o.g
	Sonido.tocar("evolucion")
	Especie.vibrar(120)
	var v := _abrir("hallazgo", 5)
	v.add_child(Interfaz.rotulo(D.RASTROS[k]["nombre"], Color("c9a8ff"), 16))
	v.add_child(_dibujo(Vector2(220, 40), func(c: Control):
		var t := Time.get_ticks_msec() / 1000.0
		Cuerpo.halo(c, Vector2(110, 20), 36.0, Color(0.8, 0.66, 1.0, 0.4))
		for i in 12:
			var u := Vector2.from_angle(i * TAU / 12.0 + t * 0.3)
			Cuerpo.px(c, Vector2(110, 20) + u * (14.0 + 4.0 * sin(t * 2.0 + i)), Color("fff3b0"), 2.0)
		Interfaz.icono(c, Vector2(102, 12), "semilla", 2.0)))
	v.add_child(Interfaz.rotulo(D.RASTROS[k]["hallazgo"], Interfaz.TINTA, 8, true, 250))
	var sig := g.rastro_actual()
	if sig >= 0 and sig != k:
		v.add_child(Interfaz.rotulo("Sigue: " + D.RASTROS[sig]["pista"] % g.estrellas[g.rastros[sig]["estrella"]]["nombre"], Color("c9a8ff"), 8, true, 250))
	_fila(v, [_boton("Seguir", func():
		cerrar()
		if o.estado == "suelo":
			abrir_mundo(_mundo_k), true, 90)])


# ==================== Caer, perder, ganar ====================
func al_llegar(nombre: String, dice: String) -> void:
	titulo(nombre, dice, 2.6)


func al_caer() -> void:
	await get_tree().create_timer(1.2).timeout
	var v := _abrir("cae", 5)
	v.add_child(Interfaz.rotulo("Tu nave cayó", Color("ff8f9c"), 16))
	v.add_child(Interfaz.rotulo("Tu gente te recoge en casa. Pierdes lo que traías en el buche y una cuarta parte del lumen.", Interfaz.TINTA, 8, true, 240))
	_fila(v, [_boton("Volver a casa", func():
		cerrar()
		o.volver_a_casa(), true, 110)])


func al_perder_brote() -> void:
	var v := _abrir("brote", 5)
	v.add_child(Interfaz.rotulo("Se comieron el brote", Color("ff8f9c"), 16))
	v.add_child(Interfaz.rotulo("El surco sigue ahí. Haz crecer tu nave y vuelve a sembrar.", Interfaz.TINTA, 8, true, 240))
	_fila(v, [_boton("Seguir", cerrar, true, 90)])


func abrir_siembra() -> void:
	var g := o.g
	g.hallar(5)
	o.completa = true
	Especie.espacio_completa = true
	Especie.guardar()
	Sonido.tocar("evolucion")
	var v := _abrir("siembra", 4)
	v.add_child(Interfaz.rotulo("El brote creció", Interfaz.ACENTO, 16))
	v.add_child(Interfaz.rotulo(D.RASTROS[5]["hallazgo"], Interfaz.TINTA, 8, true, 280))
	v.add_child(Interfaz.rotulo("¿Qué le dejas a la vida que nacerá en este mar?", Interfaz.SUAVE))
	var l := Datos.MUTACIONES.keys().filter(func(m): return Especie.nivel(m) > 0 and Datos.MUTACIONES[m].get("etapa", "mar") != "tierra")
	l.sort_custom(func(a, b): return Especie.nivel(a) > Especie.nivel(b))
	if l.is_empty():
		l = ["aletas"]
	var fila := []
	for m in l.slice(0, 3):
		fila.append(_boton(Datos.MUTACIONES[m]["nombre"], func():
			_regalo = m
			_final(), true, 86))
	_fila(v, fila)
	v.add_child(Interfaz.rotulo("La especie nueva nacerá con eso.", Interfaz.SUAVE))


func _final() -> void:
	var v := _abrir("final", 5)
	v.add_child(Interfaz.rotulo("Sembraste un mar nuevo", Interfaz.ACENTO, 16))
	v.add_child(Retrato.crear(Especie.genes, Especie.radio(), Vector2(150, 44)))
	v.add_child(Interfaz.rotulo("%s llegó al Jardín después de %d %s." % [Especie.nombre(), Especie.generacion, "generación" if Especie.generacion == 1 else "generaciones"], Interfaz.TINTA, 8, true, 260))
	v.add_child(Interfaz.rotulo("Ahora otra especie empezará en ese mar, con tu %s." % Datos.MUTACIONES[_regalo]["nombre"].to_lower(), Interfaz.SUAVE, 8, true, 260))
	_fila(v, [_boton("Ver linaje", _ver_linaje, false, 80), _boton("Empezar el nuevo linaje", func():
		Especie.sembrar(_regalo)
		get_tree().paused = false
		get_tree().change_scene_to_file(Especie.escena()), true, 140)])


func _al_acabar(gana: bool) -> void:
	if gana:
		return
	Sonido.tocar("muerte")
	var v := _abrir("perdiste", 5)
	v.add_child(Interfaz.rotulo("Se apagó tu último mundo", Color("ff8f9c"), 16))
	v.add_child(Interfaz.rotulo("Las polillas se comieron la luz de tu estrella y de tus colonias.", Interfaz.SUAVE, 8, true, 240))
	var bs := [_boton("Salir", _al_menu, false, 50)]
	if Especie.espacio_ciclos.size() > 1:
		bs.append(_boton("Bastante antes", o.renacer.bind(3), false, 100))
	bs.append(_boton("Un poco antes" if not Especie.espacio_ciclos.is_empty() else "Empezar otra vez", o.renacer.bind(1), true, 100))
	_fila(v, bs)


# ==================== Pausa ====================
func abrir_pausa() -> void:
	var v := _abrir("pausa", 4)
	_titulo(v, "Pausa · ciclo %d" % o.g.ciclo)
	_fila(v, [_interruptor("Sonido", "sonido"), _interruptor("Música", "musica"), _interruptor("Vibrar", "vibrar"), _interruptor("Consejos", "consejos")], 3)
	_fila(v, [_boton("Guía", abrir_guias, false, 70), _boton("Recursos", abrir_recursos, false, 70), _boton("Rastros", abrir_rastros, false, 70), _boton("Ver linaje", _ver_linaje, false, 70)], 3)
	_fila(v, [_boton("Salir al menú", _al_menu, false, 90), _boton("Seguir", cerrar, true, 90)])


func _interruptor(t: String, k: String) -> Button:
	var b: Button
	b = _boton("", func():
		Especie.ajustes[k] = not Especie.ajustes.get(k, true)
		Especie.guardar_ajustes()
		Sonido.aplicar()
		b.text = "%s: %s" % [t, "sí" if Especie.ajustes.get(k, true) else "no"], false, 70)
	b.text = "%s: %s" % [t, "sí" if Especie.ajustes.get(k, true) else "no"]
	return b


func _ver_linaje() -> void:
	var l := VistaLinaje.new()
	add_child(l)
	l.cerrar.connect(l.queue_free)


func _al_menu() -> void:
	Especie.guardar()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://escenas/menu.tscn")


func _notification(que: int) -> void:
	if que == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _guia != null:
			return
		if _cual == "mundo":
			_despegar()
		elif _cual == "mini" and o.estado == "suelo":
			abrir_mundo(_mundo_k)
		elif _cual != "":
			cerrar()
		else:
			abrir_pausa()
