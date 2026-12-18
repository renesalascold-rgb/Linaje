class_name HudNaciones
extends CanvasLayer
## Interfaz de las naciones: recursos, región elegida, economía, ciencia, diplomacia y avisos.

const D := preload("res://scripts/datos_naciones.gd")
const ALTO_BOTON := 24.0
const ANCHO_LADO := 150.0

var o: MapaNaciones
var margen := Vector2.ZERO
var _arriba := Control.new()
var _abajo := HBoxContainer.new()
var _velo := ColorRect.new()
var _ventana: Control
var _cual := ""
var _refrescos: Array[Callable] = []
var _b := {}
var _aviso := ""
var _aviso_t := 0.0
var _sucesos: Array = []              ## Los que esperan a que se cierre el que está abierto
var _noticias: Array = []             ## {t, r, urgente}
var _noticia_t := 0.0
var _t := 0.0
var _mision_t := 0.0
var _ciencia_b: Button
var _tarjeta: PanelContainer          ## Alerta de ataque o consejo, a la izquierda
var _tarjeta_d := {}                  ## Lo que dice: ver Consejero
var _tarjeta_l: Array = []            ## Sus letreros, para cambiar los números sin rehacerla
var _esquina := 0
var _tarjeta_t := 0.0                 ## Cuánto lleva a la vista
var _revisa := 0.0
var _descanso := 0.0                  ## Segundos sin consejos después de cerrar uno
var _callados := {}                   ## Consejos cerrados: clave -> mes en que pueden volver
var _modo_b := HBoxContainer.new()    ## Botones mientras se escoge a dónde van las tropas
var _salir_b: Button
var _tapa := false                    ## El panel de la derecha llega hasta arriba


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	margen = Interfaz.margenes(o.get_viewport_rect().size)
	_arriba.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_arriba.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arriba.draw.connect(_dibujar)
	add_child(_arriba)
	_abajo.add_theme_constant_override("separation", 2)
	add_child(_abajo)
	for x in [["economia", "Economía", "dinero"], ["ciencia", "Ciencia", "ciencia"], ["naciones", "Naciones", "mundo"], ["ejercito", "Ejército", "tanque"]]:
		var b := _boton_icono(x[1], x[2], _menu.bind(x[0]))
		b.custom_minimum_size.x = 59 if x[0] == "economia" else 57
		_b[x[0]] = b
		_abajo.add_child(b)
	_b["lupa"] = _boton_icono("+", "lupa", _acercar)
	_b["lupa"].custom_minimum_size.x = 29
	add_child(_b["lupa"])
	_b["alejar"] = _boton_icono("-", "lupa", _alejar)
	_b["alejar"].custom_minimum_size.x = 29
	add_child(_b["alejar"])
	_b["pausa"] = Interfaz.boton("II", abrir_pausa, false, 22)
	_b["vel"] = Interfaz.boton(">", _velocidad, false, 30)
	add_child(_b["vel"])
	add_child(_b["pausa"])
	_ciencia_b = Interfaz.boton("ELIGE QUÉ INVENTAR", abrir_ciencia, true, 92)
	_ciencia_b.visible = false
	add_child(_ciencia_b)
	_modo_b.add_theme_constant_override("separation", 3)
	_b["mitad"] = Interfaz.boton("", func(): o.mitad = not o.mitad, false, 74)
	_b["cancelar"] = Interfaz.boton("Cancelar", func(): o.modo = "", false, 60)
	_modo_b.add_child(_b["mitad"])
	_modo_b.add_child(_b["cancelar"])
	add_child(_modo_b)
	_salir_b = Interfaz.boton("Salir", o.salir_de_practica, false, 44)
	_salir_b.visible = false
	add_child(_salir_b)
	_velo.color = Color(Interfaz.NOCHE, 0.72)
	_velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_velo.visible = false
	add_child(_velo)
	o.toque.connect(_en_toque)
	o.mision_nueva.connect(func(): _mision_t = 4.0)
	o.acabo.connect(_al_acabar)
	if o.s.mes < 0.5 and o.practica == null:
		avisar("Tu aldea ya es una ciudad. Afuera hay otras cinco naciones", 6.0)
	if o.practica == null and not o.hechos.has("guia_tropas") and not o.has_meta("bot"):
		await get_tree().create_timer(1.5, false).timeout
		if not o.hechos.has("guia_tropas") and not o.has_meta("bot") and _cual == "":
			guia_tropas()


## La guía corta de tropas y zoom: sale una vez, y desde la pausa se puede volver a ver.
func guia_tropas() -> void:
	o.hechos["guia_tropas"] = true
	o.modo = ""
	add_child(Guia.crear(D.GUIA_TROPAS))


func _boton_icono(t: String, ic: String, f: Callable) -> Button:
	var b := Interfaz.boton("", f, false, 0)
	b.custom_minimum_size = Vector2(60, ALTO_BOTON)
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 3)
	h.add_child(Interfaz.con_icono(ic))
	var l := Interfaz.rotulo(t)
	h.add_child(l)
	b.add_child(h)
	b.set_meta("rotulo", l)
	return b


func _process(delta: float) -> void:
	var v := o.get_viewport_rect().size
	_aviso_t -= delta
	_t -= delta
	_mision_t -= delta
	_noticia_t -= delta
	if _noticia_t <= 0.0 and not _noticias.is_empty():
		_noticias.pop_front()
		_noticia_t = 3.2
	_abajo.position = Vector2(4 + margen.x, v.y - ALTO_BOTON - 4)
	_b["pausa"].position = Vector2(v.x - 26 - margen.y, 4)
	_b["vel"].position = Vector2(v.x - 59 - margen.y, 4)
	_b["vel"].text = ">".repeat(o.ritmo) if o.ritmo > 0 else "ALTO"
	_b["lupa"].position = Vector2(v.x - 33 - margen.y, v.y - ALTO_BOTON - 4)
	_b["alejar"].position = Vector2(v.x - 64 - margen.y, v.y - ALTO_BOTON - 4)
	_b["lupa"].disabled = o.esc <= 1.0
	_b["alejar"].disabled = o.esc >= MapaNaciones.LEJOS
	var lado := _cual in ["region", "construir", "vehiculos"]
	var limpio: bool = not _velo.visible and not o.congelado
	var normal: bool = limpio and o.practica == null
	_abajo.visible = normal and not (lado and v.x < 400.0) and o.modo == ""
	_b["lupa"].visible = normal and not lado and o.modo != "arrastrar"
	_b["alejar"].visible = _b["lupa"].visible
	_b["pausa"].visible = normal and not (lado and _tapa) and o.modo != "arrastrar"
	_b["vel"].visible = _b["pausa"].visible
	_salir_b.visible = limpio and o.practica != null
	_salir_b.position = Vector2(5 + margen.x, 4)
	_modo_b.visible = limpio and o.modo in ["mover", "juntar"]
	_modo_b.position = Vector2(5 + margen.x, v.y - ALTO_BOTON - 4)
	if _modo_b.visible:
		var l := o.s.tropas_de(o.de, 0) if o.modo == "mover" else []
		_b["mitad"].visible = l.size() > 1
		_b["mitad"].text = "Va la mitad" if o.mitad else "Van todas"
	_ver_tarjeta(delta, limpio, v)
	_arriba.visible = not _velo.visible
	_ciencia_b.visible = normal and _cual == "" and o.modo == "" and o.s.nac[0]["estudia"] == "" and o.mision > 0 and not o.s.disponibles(0).is_empty()
	_ciencia_b.position = Vector2(v.x - 96 - margen.y, v.y - 56)
	if _t <= 0.0:
		_t = 0.2
		for f in _refrescos:
			f.call()
	_arriba.queue_redraw()


func avisar(t: String, dura := 3.5) -> void:
	_aviso = t
	_aviso_t = dura


## Lo que pasa en el mundo. Lo urgente va primero.
func noticia(t: String, r := -1, urgente := false) -> void:
	var n := {"t": t, "r": r, "urgente": urgente or t.contains("¡")}
	if n["urgente"]:
		_noticias.push_front(n)
		_noticia_t = 4.5
	else:
		if _noticias.is_empty():
			_noticia_t = 3.2
		_noticias.append(n)
		if _noticias.size() > 5:
			_noticias.remove_at(1)


# ==================== Lo de arriba ====================
func _dibujar() -> void:
	var c := _arriba
	var v := c.size
	var yo: Dictionary = o.s.nac[0]
	var x := 5.0 + margen.x
	if o.practica:
		_dibujar_practica(c, v)
		return
	var ing: float = yo["ingreso"]
	_ficha(Vector2(x, 4), 57, "dinero", "%d" % yo["dinero"], Interfaz.TINTA if yo["dinero"] >= 0.0 else Color("ff8f9c"))
	Interfaz.texto(c, Vector2(x + 55, 13), "%+d" % roundi(ing), Color("8fe0a8") if ing >= 0.0 else Color("ff8f9c"), HORIZONTAL_ALIGNMENT_RIGHT)
	x += 59
	for g in D.BIENES:
		var n: float = yo["bienes"][g]
		var cam: float = yo["cambio"].get(g, 0.0)
		_ficha(Vector2(x, 4), 29, g, _corto(n), Color("ff8f9c") if n < 5.0 and cam < 0.0 else (Color("ffd98a") if cam < -0.2 else Interfaz.TINTA))
		x += 31
	x = 5.0 + margen.x
	_medida(Vector2(x, 18), "cara" if yo["animo"] > 42.0 else "triste", yo["animo"] / 100.0, Color("ffd166") if yo["animo"] > 42.0 else Color("8f9ac4"))
	var meta: float = D.INVENTOS[yo["estudia"]]["costo"] if yo["estudia"] != "" else 60.0
	_medida(Vector2(x + 54, 18), "ciencia", yo["ciencia"] / meta, Color("a98bff"))
	_medida(Vector2(x + 108, 18), "mundo", o.s.cuenta(0) / float(o.s.nac.size() - 1), Color("7df3e1"))
	if not (_cual in ["region", "construir", "vehiculos"]):
		Interfaz.texto(c, Vector2(v.x - 5 - margen.y, 37), "Año %d · mes %d" % [o.s.ano(), int(o.s.mes) % 12 + 1], Interfaz.SUAVE, HORIZONTAL_ALIGNMENT_RIGHT)
	if o.mision < D.MISIONES.size() and not o.congelado and o.modo == "":
		_tira(Vector2(5 + margen.x, 29), D.MISIONES[o.mision][1], 12.0)
		Interfaz.icono(c, Vector2(6 + margen.x, 30), "bandera")
		Interfaz.texto(c, Vector2(16 + margen.x, 37), D.MISIONES[o.mision][1], Color("fff3b0") if _mision_t > 0.0 and int(_mision_t * 5.0) % 2 == 0 else Interfaz.SUAVE)
	if o.modo in ["mover", "juntar"]:
		var t := "Toca a dónde van las tropas de " + o.c.nombres[o.de] if o.modo == "mover" else "Toca la región donde se juntan todas"
		_tira(Vector2(5 + margen.x, v.y - 43), t)
		Interfaz.texto(c, Vector2(7 + margen.x, v.y - 35), t, Color("fff3b0"))
	_dibujar_aviso(c, v)
	if not _noticias.is_empty() and o.modo == "" and not (_tarjeta and _tarjeta.visible and _tarjeta_d.has("r") and _esquina == 1):
		var n: Dictionary = _noticias[0]
		var ancho := Interfaz.fuente.get_string_size(n["t"], HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		var p := Vector2(5 + margen.x, v.y - 42)
		c.draw_rect(Rect2(p, Vector2(ancho + 8, 11)), Color(Color("5a1c2c") if n["urgente"] else Interfaz.NOCHE, 0.8))
		c.draw_rect(Rect2(p, Vector2(2, 11)), Color("ff7a6b") if n["urgente"] else Interfaz.ACENTO)
		Interfaz.texto(c, p + Vector2(5, 8), n["t"], Color("ffd0c8") if n["urgente"] else Interfaz.TINTA)


func _dibujar_aviso(c: Control, v: Vector2) -> void:
	if _aviso_t <= 0.0 or o.congelado or o.modo != "":
		return
	var aw := Interfaz.fuente.get_string_size(_aviso, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	var y := 43.0
	var x := roundf(v.x * 0.5 - aw * 0.5)
	if _tarjeta and _tarjeta.visible:            # Debajo de la tarjeta, para no taparse
		y = _tarjeta.position.y + _tarjeta.size.y + 3.0
		x = 9.0 + margen.x
	c.draw_rect(Rect2(x - 4, y, aw + 8, 12), Color(Interfaz.NOCHE, 0.8 * minf(_aviso_t * 2.0, 1.0)))
	Interfaz.texto(c, Vector2(x, y + 9), _aviso, Color(Interfaz.TINTA, minf(_aviso_t * 2.0, 1.0)))


# ==================== Alertas y consejos ====================
func _ver_tarjeta(delta: float, limpio: bool, v: Vector2) -> void:
	_tarjeta_t += delta
	_revisa -= delta
	_descanso -= delta
	if _revisa <= 0.0:
		_revisa = 0.4
		_poner_tarjeta(_elegir_tarjeta())
	if _tarjeta:
		_tarjeta.visible = limpio and o.modo == ""
		_tarjeta.position = _sitio_tarjeta(v)


## A la izquierda, o en otra esquina si taparía la región en peligro.
func _sitio_tarjeta(v: Vector2) -> Vector2:
	var z := _tarjeta.size
	var alto := 42.0 if o.practica == null else 30.0
	var l := [Vector2(5 + margen.x, alto), Vector2(5 + margen.x, v.y - z.y - ALTO_BOTON - 8), Vector2(v.x - z.x - 5 - margen.y, alto)]
	if not _tarjeta_d.has("r"):
		return l[0]
	var p := o.a_pantalla(o.c.lugares[_tarjeta_d["r"]])
	if not Rect2(l[_esquina], z).grow(10.0).has_point(p):
		return l[_esquina]
	for k in 3:
		if not Rect2(l[k], z).grow(14.0).has_point(p) and not (k == 2 and _cual != ""):
			_esquina = k
			break
	return l[_esquina]


func _elegir_tarjeta() -> Dictionary:
	if o.s.terminado or o.congelado:
		return {}
	var p := Consejero.peligro(o)
	if not p.is_empty() or o.practica != null or not Especie.ajustes.get("consejos", true):
		return p
	var l := Consejero.consejos(o).filter(func(x): return _callados.get(x["clave"], -1.0) < o.s.mes)
	if l.is_empty() or _descanso > 0.0:
		return {}
	# El que ya se ve se queda un rato, para dar tiempo de leerlo; si nadie le hace caso, descansa
	for x in l:
		if x["clave"] == _tarjeta_d.get("clave", "") and _tarjeta_t < 12.0:
			return x
	if _tarjeta_t > 26.0 and l[0]["clave"] == _tarjeta_d.get("clave", "") and l[0]["clave"] != "practica":
		_callados[l[0]["clave"]] = o.s.mes + 7.0
		_descanso = 12.0
		return {}
	return l[0]


func _poner_tarjeta(d: Dictionary) -> void:
	if d.is_empty():
		if _tarjeta:
			_tarjeta.queue_free()
			_tarjeta = null
		_tarjeta_d = {}
		return
	if d["clave"] == _tarjeta_d.get("clave", ""):
		_tarjeta_d = d
		_tarjeta_l[0].text = d["texto"]
		if d.has("texto2"):
			_tarjeta_l[1].text = d["texto2"]
		for k in d["botones"].size():
			_tarjeta_l[2][k].text = d["botones"][k][0]
		_tarjeta.reset_size()
		return
	if _tarjeta:
		_tarjeta.queue_free()
	var nueva: bool = d["urgente"] and not _tarjeta_d.get("urgente", false)
	_tarjeta_d = d
	_tarjeta_t = 0.0
	_esquina = 0
	var urge: bool = d["urgente"]
	_tarjeta = PanelContainer.new()
	_tarjeta.add_theme_stylebox_override("panel", Interfaz.caja(Color(Color("2c1020") if urge else Interfaz.FONDO, 0.94), Color("ff7a6b") if urge else Color("ffd166"), 4))
	add_child(_tarjeta)
	move_child(_tarjeta, _velo.get_index())
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	_tarjeta.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	h.add_child(Interfaz.con_icono(d["icono"] if urge else "idea"))
	var l1 := Interfaz.rotulo(d["texto"], Color("ffd0c8") if urge else Interfaz.TINTA, 8, false, 132)
	h.add_child(l1)
	v.add_child(h)
	var l2: Label = null
	if urge:
		v.add_child(_dibujo_fijo(Vector2(144, 7), _barra_peligro))
		l2 = Interfaz.rotulo(d["texto2"], Interfaz.SUAVE, 8, false, 144)
		v.add_child(l2)
	var bs := []
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 3)
	for k in d["botones"].size():
		var b := Interfaz.boton(d["botones"][k][0], func():
			var f: Callable = _tarjeta_d["botones"][k][1] if k < _tarjeta_d.get("botones", []).size() else Callable()
			_revisa = 0.0
			if not urge:
				_callados[d["clave"]] = o.s.mes + 2.0
				_descanso = 8.0
				_poner_tarjeta({})
			if f.is_valid():
				f.call(), k == 0 and d["botones"][k][0] != "Ver", 0)
		b.custom_minimum_size = Vector2(0, 21)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bs.append(b)
		fila.add_child(b)
	if not urge:
		var x := Interfaz.boton("X", func():
			if d["clave"] == "practica":
				o.hechos["practica"] = true
			_callados[d["clave"]] = o.s.mes + 14.0
			_descanso = 12.0
			_poner_tarjeta({}), false, 22)
		x.custom_minimum_size.y = 21
		fila.add_child(x)
	v.add_child(fila)
	_tarjeta_l = [l1, l2, bs]
	if nueva and o.practica == null:
		_noticias = _noticias.filter(func(n): return not n["urgente"])


func _dibujo_fijo(tam: Vector2, f: Callable) -> Control:
	var c := Control.new()
	c.custom_minimum_size = tam
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(f.bind(c))
	get_tree().process_frame.connect(c.queue_redraw)
	return c


## Tu defensa, la ayuda en camino y la fuerza de ellos.
func _barra_peligro(c: Control) -> void:
	if not _tarjeta_d.has("barra"):
		return
	var b: Array = _tarjeta_d["barra"]
	var t: float = maxf(b[0] + b[1] + b[2], 1.0)
	var w := c.size.x - 44.0
	var a := roundf(w * b[0] / t)
	var m := roundf(w * b[1] / t)
	Interfaz.texto(c, Vector2(0, 7), "%d" % (b[0] + b[1]), Interfaz.ACENTO)
	Interfaz.texto(c, Vector2(c.size.x, 7), "%d" % b[2], b[3].lightened(0.2), HORIZONTAL_ALIGNMENT_RIGHT)
	c.draw_rect(Rect2(22, 0, w, 7), b[3])
	c.draw_rect(Rect2(22, 0, a, 7), Interfaz.ACENTO)
	for k in int(m):
		if int(k + o.tiempo * 8.0) % 4 < 2:
			c.draw_rect(Rect2(22 + a + k, 0, 1, 7), Interfaz.ACENTO)
	c.draw_rect(Rect2(22 + a + m - 1, -1, 2, 9), Color.WHITE)


## El botón principal de la tarjeta, para que la práctica lo señale.
func boton_tarjeta() -> Button:
	return _tarjeta_l[2][0] if _tarjeta and _tarjeta.visible and not _tarjeta_l.is_empty() else null


func buscar_boton(t: String, n: Node = self) -> Button:
	for h in n.get_children():
		if h is Button and h.is_visible_in_tree() and h.text.begins_with(t):
			return h
		var b := buscar_boton(t, h)
		if b:
			return b
	return null


# ==================== Práctica ====================
func _dibujar_practica(c: Control, v: Vector2) -> void:
	var p := o.practica
	if p.paso < 3:
		_tira(Vector2(53 + margen.x, 10), "Práctica · %d de 3" % (p.paso + 1))
		Interfaz.texto(c, Vector2(55 + margen.x, 18), "Práctica · %d de 3" % (p.paso + 1), Interfaz.SUAVE)
	var t := p.texto()
	if t != "" and o.modo == "":
		var w := minf(Interfaz.fuente.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 1, 190.0 if _cual == "" else 146.0)
		var alto := Interfaz.fuente.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, w, 8).y
		var q := Vector2(roundf((v.x - w) * 0.5) if _cual == "" else 9.0 + margen.x, v.y - alto - 12)
		c.draw_rect(Rect2(q - Vector2(5, 4), Vector2(w + 10, alto + 8)), Interfaz.ACENTO if not p.hecho else Interfaz.LINEA)
		c.draw_rect(Rect2(q - Vector2(4, 3), Vector2(w + 8, alto + 6)), Interfaz.FONDO)
		c.draw_multiline_string(Interfaz.fuente, q + Vector2(0, Interfaz.fuente.get_ascent(8)), t, HORIZONTAL_ALIGNMENT_LEFT, w, 8, -1, Interfaz.TINTA)
	var l := p.mano()
	if l.is_empty():
		return
	var k := fposmod(o.tiempo, 2.2) / 2.2
	var a: Vector2 = l[0]
	var b: Vector2 = l[-1]
	var dedo := a.lerp(b, smoothstep(0.15, 0.75, k)) if l.size() > 1 else a
	var aprieta := (k > 0.1 and k < 0.85) if l.size() > 1 else fposmod(o.tiempo, 1.0) < 0.5
	if l.size() > 1:
		for i in int(a.distance_to(dedo) / 5.0):
			Cuerpo.px(c, a.move_toward(b, i * 5.0).round(), Color("eafff8"), 2.0)
	c.draw_arc(a, 10.0 + sin(o.tiempo * 5.0) * 1.5, 0, TAU, 20, Color("fff3b0"), 1.0)
	_mano(c, dedo, aprieta)


## Una manita que apunta con el dedo.
func _mano(c: Control, p: Vector2, aprieta: bool) -> void:
	p = p.round() + (Vector2.ZERO if aprieta else Vector2(2, 3))
	if aprieta:
		c.draw_arc(p, 4.0, 0, TAU, 12, Color(1, 1, 1, 0.9), 1.0)
	var f := ["..n.....", ".nwn....", ".nwn....", ".nwnnn..", ".nwnwnn.", "nnwwwwwn", "nwwwwwwn", "nwwwwwwn", ".nwwwwn.", ".nwwwwn."]
	for y in f.size():
		for x in 8:
			if f[y][x] != ".":
				c.draw_rect(Rect2(p + Vector2(x - 2, y), Vector2.ONE), Interfaz.NOCHE if f[y][x] == "n" else Color("fffdf0"))


func fin_practica() -> void:
	Sonido.tocar("evolucion")
	var v := _abrir("practica", 4)
	v.add_child(Interfaz.rotulo("Ya sabes mover tus tropas", Interfaz.ACENTO, 16))
	for x in [["tanque", "Arrastra tu ejército a donde quieras. Antes de soltar te dice si ganaría."], ["escudo", "Cuando te ataquen, toca Defender. Las regiones de junto ayudan solas."],
			["lanza", "Antes de atacar, junta fuerza: en Ejército puedes reunir a todas."], ["martillo", "Cada vehículo le gana a otro. Revisa cuáles usa tu rival."]]:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		h.add_child(Interfaz.con_icono(x[0]))
		h.add_child(Interfaz.rotulo(x[1], Interfaz.TINTA, 8, false, 240))
		v.add_child(h)
	_fila(v, [Interfaz.boton("Otra vez", o.ir_a_practica, false, 70), Interfaz.boton("Volver a mi partida", o.salir_de_practica, true, 120)])


# ==================== Ejército ====================
func abrir_ejercito() -> void:
	var s := o.s
	var v := _abrir("ejercito", 3)
	var det: Dictionary = s.nac[0]["det"]
	_titulo(v, "Ejército · fuerza %d · cuesta $%d al mes" % [s.fuerza(0), -det["tropas"]])
	var lista := VBoxContainer.new()
	lista.add_theme_constant_override("separation", 2)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(296, 96)
	sc.add_child(lista)
	v.add_child(sc)
	var hay := false
	for r in s.reg.size():
		var l := s.tropas_de(r, 0)
		if l.is_empty():
			continue
		hay = true
		var mia: bool = s.reg[r]["dueno"] == 0
		var pelea := s.hay_pelea(r)
		var estado := "Peleando" if pelea and mia else ("Atacando" if pelea else "Lista")
		var b := Interfaz.boton("Mover" if mia else "Retirar", func():
			if mia:
				mover_desde(r)
			else:
				s.retirar(0, r)
				abrir_ejercito(), mia, 56)
		_renglon(lista, o.c.nombres[r], estado, Color("ff9a8a") if pelea else Interfaz.SUAVE, l, r, b)
	for m in s.marchas:
		if m["n"] != 0:
			continue
		hay = true
		var a: int = m["ruta"][-1]
		_renglon(lista, "A " + o.c.nombres[a], "Llegan en " + MapaNaciones.meses(s.falta(m)), Color("fff3b0"), m["tropas"], a, Interfaz.boton("Regresar", func():
			if not s.regresar(m):
				avisar("Ya no tienen a dónde regresar")
			abrir_ejercito(), false, 56))
	if not hay:
		lista.add_child(Interfaz.rotulo("Todavía no tienes vehículos. Construye un taller de guerra y fabrícalos ahí.", Interfaz.SUAVE, 8, true, 290))
	var g: Button
	g = Interfaz.boton("", func():
		s.guardia = not s.guardia
		g.text = "Defensa sola: " + ("sí" if s.guardia else "no"), false, 100)
	g.text = "Defensa sola: " + ("sí" if s.guardia else "no")
	var j := Interfaz.boton("Juntar todas", func():
		cerrar()
		o.modo = "juntar"
		if o.esc < 1.5:
			o.acercar(false), false, 84)
	j.disabled = s.unidades(0) < 2
	_fila(v, [j, g, Interfaz.boton("Practicar", o.ir_a_practica, false, 74)])
	v.add_child(Interfaz.rotulo("Con la defensa sola, las regiones de junto ayudan cuando te atacan y luego regresan", Interfaz.SUAVE, 8, true, 290))


func _renglon(lista: VBoxContainer, nombre: String, estado: String, col: Color, tropas: Array, r: int, b: Button) -> void:
	var s := o.s
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	var cuenta := {}
	for u in tropas:
		cuenta[u["t"]] = cuenta.get(u["t"], 0) + 1
	var f := s.fuerza_tropas(tropas, 0)
	var ir := Interfaz.boton("", func():
		cerrar()
		o.centrar(o.c.lugares[r]), false, 226)
	ir.custom_minimum_size.y = 22
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		Interfaz.texto(c, Vector2(5, 10), nombre)
		Interfaz.texto(c, Vector2(5, 19), estado, col)
		Interfaz.icono(c, Vector2(96, 7), "escudo")
		Interfaz.texto(c, Vector2(107, 14), "%d" % f, Interfaz.ACENTO)
		var x := 140.0
		for t in cuenta:
			sprite(c, t, Vector2(x, 19), s.nac[0]["color"])
			Interfaz.texto(c, Vector2(x + 8, 20), str(cuenta[t]), Color("fff3b0"))
			x += 27.0)
	ir.add_child(c)
	h.add_child(ir)
	b.custom_minimum_size.y = 22
	h.add_child(b)
	lista.add_child(h)


## Empieza a escoger el destino de las tropas de una región.
func mover_desde(r: int) -> void:
	cerrar()
	o.de = r
	o.mitad = false
	o.modo = "mover"
	o.elegida = -1
	if o.esc < 1.5:                               # Desde media altura se ven los destinos cercanos
		o.esc = 2.0
		o._cambio = 0.6
		o.centrar(o.c.lugares[r])
	Sonido.tocar("toque", 1.2)


func preguntar_guerra(n: int, despues: Callable) -> void:
	_confirmar_guerra(n, despues)


## Antes de mandar tropas a perder.
func preguntar_ataque(a: int, b: int, parte: float, f: float) -> void:
	var s := o.s
	var v := _abrir("ataque", 6)
	v.add_child(Interfaz.rotulo("Esas tropas no alcanzan", Color("ff9a8a"), 16))
	v.add_child(Interfaz.rotulo("Llevas %d contra %d en %s. Lo más probable es que las pierdas." % [f, s.defensa(b), o.c.nombres[b]], Interfaz.SUAVE, 8, true, 240))
	var l := s.bastantes(0, b, s.defensa(b) * 1.6)
	var t := Consejero.suma(l)
	var bs := [Interfaz.boton("Mejor no", cerrar, false, 66)]
	if t > s.defensa(b) * 1.05:
		bs.append(Interfaz.boton("Atacar con %d" % t, func():
			cerrar()
			o.traer(b, l), true, 92))
	bs.append(Interfaz.boton("Mandarlas igual", func():
		cerrar()
		o.ordenar(a, b, parte, true), false, 92))
	_fila(v, bs)
	if bs.size() == 3:
		v.add_child(Interfaz.rotulo("El botón de en medio junta más tropas y hace que lleguen al mismo tiempo.", Interfaz.SUAVE, 8, true, 240))


func _tira(p: Vector2, t: String, extra := 0.0) -> void:
	_arriba.draw_rect(Rect2(p, Vector2(Interfaz.fuente.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + extra + 4, 11)), Color(Interfaz.NOCHE, 0.7))


static func _corto(n: float) -> String:
	return str(int(n)) if n < 1000.0 else "%.1fk" % (n / 1000.0)


func _ficha(p: Vector2, w: float, ic: String, t: String, col: Color) -> void:
	_arriba.draw_rect(Rect2(p, Vector2(w, 12)), Color(Interfaz.NOCHE, 0.78))
	Interfaz.icono(_arriba, p + Vector2(2, 2), ic)
	Interfaz.texto(_arriba, p + Vector2(12, 9), t, col)


func _medida(p: Vector2, ic: String, k: float, col: Color) -> void:
	_arriba.draw_rect(Rect2(p, Vector2(51, 9)), Color(Interfaz.NOCHE, 0.78))
	Interfaz.icono(_arriba, p + Vector2(1, 1), ic)
	_arriba.draw_rect(Rect2(p + Vector2(11, 3), Vector2(38, 4)), Color("1b2546"))
	_arriba.draw_rect(Rect2(p + Vector2(11, 3), Vector2(roundf(38.0 * clampf(k, 0.0, 1.0)), 4)), col)


# ==================== Ventanas ====================
func cerrar() -> void:
	if _ventana:
		_ventana.queue_free()
		_ventana = null
	_cual = ""
	_t = 0.0                                     # Lo que se abra se llena en el siguiente cuadro
	_refrescos.clear()
	_velo.visible = false
	get_tree().paused = false


## Ventana al centro. Detiene el tiempo: aquí se piensa con calma.
func _abrir(cual: String, sep := 4, con_caja := true) -> VBoxContainer:
	cerrar()
	_cual = cual
	var fondo := CenterContainer.new()
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(fondo)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	_velo.visible = true
	get_tree().paused = true
	if con_caja:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", Interfaz.caja(Color(Interfaz.FONDO, 0.96), Interfaz.LINEA, 4))
		p.add_child(v)
		fondo.add_child(p)
	else:
		fondo.add_child(v)
	_ventana = fondo
	return v


## Panel a la derecha: el mapa sigue a la vista y el tiempo corre.
func _lado(cual: String, sep := 3) -> VBoxContainer:
	cerrar()
	_cual = cual
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Interfaz.caja(Color(Interfaz.FONDO, 0.94), Interfaz.LINEA, 4))
	p.custom_minimum_size.x = ANCHO_LADO
	add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	p.add_child(v)
	_ventana = p
	var poner := func():
		p.reset_size()
		p.position = Vector2(o.vista.x - ANCHO_LADO - 3 - margen.y, clampf(o.vista.y - p.size.y - 4, 2.0, 31.0)).round()
		_tapa = p.position.y < 28.0
	poner.call()
	_refrescos.append(poner)
	return v


func _titulo(v: VBoxContainer, t: String, c := Interfaz.ACENTO, atras := Callable()) -> Label:
	var h := HBoxContainer.new()
	var l := Interfaz.rotulo(t, c, 8, false)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var b := Interfaz.boton("<" if atras.is_valid() else "X", atras if atras.is_valid() else cerrar, false, 22)
	b.custom_minimum_size.y = 18
	h.add_child(b)
	v.add_child(h)
	return l


func _fila(v: Container, botones: Array, sep := 4) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", sep)
	for b in botones:
		h.add_child(b)
	v.add_child(h)
	return h


## Un control que se dibuja con una función.
func _dibujo(tam: Vector2, f: Callable) -> Control:
	var c := Control.new()
	c.custom_minimum_size = tam
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(f.bind(c))
	_refrescos.append(c.queue_redraw)
	return c


func _menu(cual: String) -> void:
	o.modo = ""
	match cual:
		"economia": abrir_economia()
		"ciencia": abrir_ciencia()
		"naciones": abrir_naciones()
		"ejercito": abrir_ejercito()


func _velocidad() -> void:
	o.ritmo = (o.ritmo + 1) % 4


func _acercar() -> void:
	o.zoom_paso(true, o.a_pantalla(o.c.lugares[o.elegida]) if o.elegida >= 0 and o.en_vista(o.c.lugares[o.elegida], -10.0) else Vector2.INF)


func _alejar() -> void:
	o.zoom_paso(false)


func sprite(c: Control, n: String, p: Vector2, col: Color) -> void:
	o.sprite(c, n, p, col)


## La cara de una nación.
func cara(n: int, tam := Vector2(26, 24), r := 6.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = tam
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var x: Dictionary = o.s.nac[n]
	var g: Dictionary = x["genes"] if n == 0 else CuerpoArriba.simple(Datos.FAUNA_TIERRA[x["ser"][0]][x["ser"][1]]["genes"])
	g = g.duplicate()
	g["seg"] = 3
	var b := CuerpoArriba.new(g, r)
	b.poner(Vector2(tam.x * 0.5, tam.y * 0.5 - 1), Vector2.DOWN)
	c.draw.connect(func():
		c.draw_rect(Rect2(Vector2.ZERO, tam), Color(x["color"], 0.28))
		c.draw_rect(Rect2(0, tam.y - 2, tam.x, 2), x["color"])
		b.dibujar(c))
	return c


# ==================== Región ====================
func _en_toque(r: int) -> void:
	if r < 0:
		cerrar()
	else:
		abrir_region(r)


func abrir_region(r: int) -> void:
	var s := o.s
	var q: Dictionary = s.reg[r]
	var d: int = q["dueno"]
	var v := _lado("region")
	_titulo(v, o.c.nombres[r], s.nac[d]["color"].lightened(0.2) if d >= 0 else Color("e8e0d0"))
	var pelea := s.hay_pelea(r)
	_refrescos.append(func():
		if s.reg[r]["dueno"] != d or s.hay_pelea(r) != pelea:
			abrir_region.call_deferred(r))
	var tierra: String = D.TERRENOS[o.c.terreno[r]]["nombre"]
	v.add_child(Interfaz.rotulo("%s · %s" % [tierra, "Tierra libre" if d < 0 else s.nac[d]["nombre"]], Interfaz.SUAVE, 8, false))
	v.add_child(_dibujo(Vector2(140, 21 if d >= 0 else 9), func(c: Control):
		Interfaz.icono(c, Vector2(0, 0), "gente")
		Interfaz.texto(c, Vector2(11, 7), "%d/%d" % [q["gente"], s.gente_max(r)])
		Interfaz.icono(c, Vector2(46, 0), "escudo")
		Interfaz.texto(c, Vector2(57, 7), "%d" % s.defensa(r))
		Interfaz.icono(c, Vector2(84, 0), "casa")
		Interfaz.texto(c, Vector2(95, 7), "nivel %d" % q["nivel"])
		if d >= 0:
			_barra(c, Vector2(0, 11), "cara" if q["animo"] > 42.0 else "triste", q["animo"] / 100.0, Color("ffd166"))
			_barra(c, Vector2(72, 11), "corazon", q["lealtad"] / 100.0, Color("ffa8e0"))))
	if not q["edif"].is_empty() or not q["obras"].is_empty():
		v.add_child(_dibujo(Vector2(140, 22), _dibujar_edificios.bind(r)))
	if pelea:
		v.add_child(Interfaz.rotulo("¡Se está peleando aquí!", Color("ff9a8a"), 8, false))
		v.add_child(_dibujo(Vector2(140, 10), func(c: Control):
			var a := 0.0
			var n := 0
			for u in q["tropas"]:
				if u["n"] != d:
					n = u["n"]
			a = s.fuerza_tropas(q["tropas"].filter(func(u): return u["n"] != d), n)
			var k := a / maxf(a + s.defensa(r), 1.0)
			c.draw_rect(Rect2(0, 1, 140, 7), s.nac[d]["color"] if d >= 0 else Color("cbbfa8"))
			c.draw_rect(Rect2(0, 1, roundf(140 * k), 7), s.nac[n]["color"])
			c.draw_rect(Rect2(roundf(140 * k) - 1, 0, 2, 9), Color.WHITE)))
	if d == 0:
		_region_mia(v, r)
	else:
		_region_ajena(v, r)


func _barra(c: Control, p: Vector2, ic: String, k: float, col: Color, w := 54.0) -> void:
	Interfaz.icono(c, p, ic)
	c.draw_rect(Rect2(p + Vector2(11, 2), Vector2(w, 4)), Color("1b2546"))
	c.draw_rect(Rect2(p + Vector2(11, 2), Vector2(roundf(w * clampf(k, 0.0, 1.0)), 4)), col)


func _dibujar_edificios(c: Control, r: int) -> void:
	var q: Dictionary = o.s.reg[r]
	var col: Color = o.s.nac[q["dueno"]]["color"] if q["dueno"] >= 0 else Color("cbbfa8")
	var tipos: Array = q["edif"].keys()
	var n: int = tipos.size() + q["obras"].size()
	var w := minf(24.0, 140.0 / n)
	var x := w * 0.5
	for t in tipos:
		if t == "muralla":
			c.draw_rect(Rect2(x - 8, 8, 16, 10), Color("7884a8"))
			for k in 4:
				c.draw_rect(Rect2(x - 8 + k * 4, 5, 2, 3), Color("a3b0d2"))
		else:
			sprite(c, t, Vector2(x, 20), col)
		if q["edif"][t] > 1:
			Interfaz.texto(c, Vector2(x + 5, 22), str(q["edif"][t]), Color("fff3b0"))
		x += w
	for b in q["obras"]:
		sprite(c, "obra", Vector2(x, 19), col)
		_barra_chica(c, Vector2(x - 8, 20), 1.0 - b["falta"] / b["total"])
		x += w


func _barra_chica(c: Control, p: Vector2, k: float, w := 16.0, col := Color("ffd166")) -> void:
	c.draw_rect(Rect2(p.round(), Vector2(w, 2)), Color("1b2546"))
	c.draw_rect(Rect2(p.round(), Vector2(roundf(w * clampf(k, 0.0, 1.0)), 2)), col)


func _region_mia(v: VBoxContainer, r: int) -> void:
	var s := o.s
	var q: Dictionary = s.reg[r]
	var b1 := Interfaz.boton("Construir", abrir_construir.bind(r), true, 69)
	var b2 := Interfaz.boton("Ampliar", func():
		if s.construir(0, r, "ampliar"):
			Sonido.tocar("construir")
			abrir_region(r), false, 69)
	_refrescos.append(func():
		b1.text = "Construir %d/%d" % [s.usados(r), s.cupo_obras(r)]
		b1.disabled = s.usados(r) >= s.cupo_obras(r) or s.hay_pelea(r)
		b2.text = "Ampliar $%d" % s.costo_obra("ampliar", r)["dinero"] if q["nivel"] < 5 else "Nivel máximo"
		b2.disabled = not s.puede_construir(0, r, "ampliar"))
	_fila(v, [b1, b2], 2)
	var cuartel: bool = q["edif"].has("cuartel")
	var b3 := Interfaz.boton("Vehículos", abrir_vehiculos.bind(r), false, 69)
	b3.disabled = not cuartel
	var b4 := Interfaz.boton("Mover", mover_desde.bind(r), false, 69)
	var b5 := Interfaz.boton("", func():
		var l := s.grupos(0, r)
		var p := s.peligros(0).filter(func(x): return x["r"] == r)
		o.traer(r, Consejero.ayuda(s, p[0]) if not p.is_empty() else l.slice(0, 1)), false, 140)
	_refrescos.append(func():
		b4.text = "Mover %d" % s.fuerza_tropas(s.tropas_de(r, 0), 0) if not s.tropas_de(r, 0).is_empty() else "Sin tropas"
		b4.disabled = s.tropas_de(r, 0).is_empty()
		var l := s.grupos(0, r)
		b5.disabled = l.is_empty()
		var p := s.peligros(0).filter(func(x): return x["r"] == r)
		if l.is_empty():
			b5.text = "No hay más tropas cerca"
		elif p.is_empty():
			b5.text = "Traer %d de %s" % [l[0]["f"], o.c.nombres[l[0]["r"]]]
		else:
			b5.text = "Defender +%d" % Consejero.suma(Consejero.ayuda(s, p[0])))
	_fila(v, [b3, b4], 2)
	_fila(v, [b5], 2)
	if not cuartel and s.unidades(0) == 0:
		v.add_child(Interfaz.rotulo("Para hacer vehículos construye un taller de guerra", Interfaz.SUAVE, 8, false, 140))


## Qué tan fácil sería ganar: compara tus tropas de junto con su defensa.
func _pronostico(r: int, l: Array) -> Array:
	var f := Consejero.suma(l)
	if f <= 0.0:
		return ["No tienes tropas que lleguen", Interfaz.SUAVE, f]
	return [["Tus %d no alcanzan", "Tus %d ganarían con bajas", "Tus %d ganarían fácil"][MapaNaciones.suerte(f, o.s.defensa(r))] % f, [Color("ff9a8a"), Color("fff3b0"), Color("8fe0a8")][MapaNaciones.suerte(f, o.s.defensa(r))], f]


func _region_ajena(v: VBoxContainer, r: int) -> void:
	var s := o.s
	var q: Dictionary = s.reg[r]
	var d: int = q["dueno"]
	if s.puede_invertir(0, r) or not q["inf"].is_empty():
		v.add_child(_dibujo(Vector2(140, 12), func(c: Control):
			Interfaz.texto(c, Vector2(0, 8), "Influencia", Interfaz.SUAVE)
			c.draw_rect(Rect2(48, 2, 92, 6), Color("1b2546"))
			var l: Array = q["inf"].keys()
			l.sort_custom(func(a, b): return q["inf"][a] > q["inf"][b])
			for k in l:
				c.draw_rect(Rect2(48, 2, roundf(92 * minf(q["inf"][k] / 100.0, 1.0)), 6), s.nac[k]["color"])))
		var b1 := Interfaz.boton("", func():
			if s.invertir(0, r):
				o.hechos["invertir"] = true
				Sonido.tocar("moneda"), true, 140)
		_refrescos.append(func():
			b1.text = "Invertir $%d" % s.costo_inversion(0, r) if s.puede_invertir(0, r) else ("La capital no se compra" if q["capital"] == d and d >= 0 else "Queda muy lejos de ti")
			b1.disabled = not s.puede_invertir(0, r) or s.nac[0]["dinero"] < s.costo_inversion(0, r))
		_fila(v, [b1])
	var l := Interfaz.rotulo("", Interfaz.SUAVE, 8, false)
	v.add_child(l)
	var en_guerra: bool = d < 0 or s.nac[0]["guerra"][d]
	if not en_guerra:
		l.text = "No hay guerra con ellos"
		_fila(v, [Interfaz.boton("Hablar", abrir_nacion.bind(d), false, 69), Interfaz.boton("Guerra", _confirmar_guerra.bind(d), false, 69)], 2)
		return
	# Primero lo que esté a un paso; si no alcanza, se ofrece juntar lo que haga falta
	var b2 := Interfaz.boton("Atacar", func():
		var g := s.grupos(0, r).filter(func(h): return h["k"] == 1)
		o.traer(r, g if not g.is_empty() else s.grupos(0, r).slice(0, 1)), true, 69)
	var b3 := Interfaz.boton("", func(): o.traer(r, s.bastantes(0, r, s.defensa(r) * 1.6)), false, 69)
	_refrescos.append(func():
		var todas := s.grupos(0, r)
		var g := todas.filter(func(h): return h["k"] == 1)
		if g.is_empty():
			g = todas.slice(0, 1)
		var p := _pronostico(r, g)
		l.text = p[0]
		l.add_theme_color_override("font_color", p[1])
		b2.text = "Atacar %d" % p[2] if p[2] > 0.0 else "Atacar"
		b2.disabled = p[2] <= 0.0
		var t := Consejero.suma(s.bastantes(0, r, s.defensa(r) * 1.6))
		b3.text = "Con más: %d" % t if t > p[2] + 1.0 else "Son todas"
		b3.disabled = t <= p[2] + 1.0)
	_fila(v, [b2, b3], 2)
	var fila := []
	if not s.tropas_de(r, 0).is_empty():
		fila.append(Interfaz.boton("Retirar", func():
			s.retirar(0, r)
			abrir_region(r), false, 69))
	if d >= 0:
		fila.append(Interfaz.boton("Hablar", abrir_nacion.bind(d), false, 69))
	if not fila.is_empty():
		_fila(v, fila, 2)


func _precio(k: Dictionary) -> String:
	var t := "$%d" % k["dinero"]
	if k.get("madera", 0) > 0:
		t += " · %d madera" % k["madera"]
	if k.get("hierro", 0) > 0:
		t += " · %d hierro" % k["hierro"]
	if k.get("cristal", 0) > 0:
		t += " · %d cristal" % k["cristal"]
	return t


func abrir_construir(r: int, primero := "granja") -> void:
	var s := o.s
	var v := _lado("construir", 2)
	_titulo(v, "Construir en " + o.c.nombres[r], Interfaz.ACENTO, abrir_region.bind(r))
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 1)
	g.add_theme_constant_override("v_separation", 1)
	v.add_child(g)
	var pie := VBoxContainer.new()
	pie.add_theme_constant_override("separation", 1)
	var elegir := func(t: String) -> void:
		for h in pie.get_children():
			h.queue_free()
		var e: Dictionary = D.EDIFICIOS[t]
		pie.add_child(DemoNaciones.crear(t, Vector2(140, 32)))
		var da := s.rinde(r, t, 0)
		var que: String = e["que"]
		if da > 0.0:
			que = "Aquí daría %.1f de %s al mes" % [da, e["da"].keys()[0]]
		elif t == "academia":
			que = "Aquí daría %.1f de ciencia al mes" % (s.ciencia_de(r, 0) + 1.5 * (0.6 + 0.05 * s.reg[r]["gente"]) if s.reg[r]["edif"].get("academia", 0) == 0 else 1.0)
		pie.add_child(Interfaz.rotulo(que, Interfaz.TINTA, 8, false, 140))
		pie.add_child(Interfaz.rotulo(_precio(e), Interfaz.SUAVE, 8, false, 140))
		var b := Interfaz.boton(e["nombre"], func():
			if s.construir(0, r, t):
				o.hechos[t] = true
				Sonido.tocar("construir")
				abrir_region(r), true, 140)
		b.disabled = not s.puede_construir(0, r, t)
		b.set_meta("tipo", t)
		pie.add_child(b)
	for t in D.EDIFICIOS.keys():
		var b := Interfaz.boton("", elegir.bind(t), false, 27)
		b.custom_minimum_size = Vector2(27, 25)
		b.add_child(_miniatura(t))
		_refrescos.append(func(): b.modulate.a = 1.0 if s.puede_construir(0, r, t) else 0.5)
		g.add_child(b)
	v.add_child(pie)
	_refrescos.append(func():
		for h in pie.get_children():
			if h is Button and not h.is_queued_for_deletion():
				h.disabled = not s.puede_construir(0, r, h.get_meta("tipo")))
	elegir.call(primero)


func _miniatura(t: String) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var m := Vector2(c.size.x * 0.5, c.size.y - 3)
		if t == "muralla":
			c.draw_rect(Rect2(m + Vector2(-9, -10), Vector2(18, 9)), Color("7884a8"))
			for k in 5:
				c.draw_rect(Rect2(m + Vector2(-9 + k * 4, -13), Vector2(2, 3)), Color("a3b0d2"))
		else:
			sprite(c, t, m, o.s.nac[0]["color"]))
	return c


func abrir_vehiculos(r: int, primero := "rodador") -> void:
	var s := o.s
	var v := _lado("vehiculos", 2)
	var tit := _titulo(v, "", Interfaz.ACENTO, abrir_region.bind(r))
	_refrescos.append(func(): tit.text = "Vehículos aquí: %d" % s.tropas_de(r, 0).size())
	var pie := VBoxContainer.new()
	pie.add_theme_constant_override("separation", 1)
	var elegir := func(t: String) -> void:
		for h in pie.get_children():
			h.queue_free()
		var e: Dictionary = D.VEHICULOS[t]
		pie.add_child(DemoNaciones.crear(t, Vector2(140, 38)))
		pie.add_child(Interfaz.rotulo(e["que"], Interfaz.TINTA, 8, false, 140))
		var falta: bool = e["pide"] != "" and not s.tiene(0, e["pide"])
		pie.add_child(Interfaz.rotulo("Primero inventa: " + D.INVENTOS[e["pide"]]["nombre"] if falta else _precio(e), Color("ff9a8a") if falta else Interfaz.SUAVE, 8, false, 140))
		var b := Interfaz.boton("Fabricar " + e["nombre"].to_lower(), func():
			if s.fabricar(0, r, t):
				Sonido.tocar("motor"), true, 140)
		b.disabled = not s.puede_fabricar(0, r, t)
		b.set_meta("tipo", t)
		pie.add_child(b)
	var bs := []
	for t in D.VEHICULOS.keys():
		var b := Interfaz.boton("", elegir.bind(t), false, 34)
		b.custom_minimum_size = Vector2(34, 25)
		b.add_child(_miniatura(t))
		_refrescos.append(func(): b.modulate.a = 1.0 if s.puede_fabricar(0, r, t) else 0.5)
		bs.append(b)
	_fila(v, bs, 1)
	v.add_child(pie)
	_refrescos.append(func():
		for h in pie.get_children():
			if h is Button and not h.is_queued_for_deletion():
				h.disabled = not s.puede_fabricar(0, r, h.get_meta("tipo")))
	elegir.call(primero)


# ==================== Economía ====================
func abrir_economia() -> void:
	var s := o.s
	var yo: Dictionary = s.nac[0]
	var v := _abrir("economia", 2)
	var tit := _titulo(v, "")
	_refrescos.append(func(): tit.text = "Mercado mundial · tienes $%d" % yo["dinero"])
	for g in D.BIENES:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 4)
		h.add_child(Interfaz.con_icono(g))
		h.add_child(_dibujo(Vector2(62, 20), func(c: Control):
			Interfaz.texto(c, Vector2(0, 9), D.NOMBRE_BIEN[g])
			Interfaz.texto(c, Vector2(0, 18), "%d" % yo["bienes"][g], Color("fff3b0"))
			var k: float = yo["cambio"].get(g, 0.0)
			Interfaz.texto(c, Vector2(60, 18), "%+.1f al mes" % k if absf(k) < 100.0 else "%+d" % k, Color("8fe0a8") if k >= 0.0 else Color("ff9a8a"), HORIZONTAL_ALIGNMENT_RIGHT)))
		h.add_child(_dibujo(Vector2(50, 20), _grafica.bind(g)))
		var b1 := Interfaz.boton("Vender 10", func():
			s.vender(0, g, 10.0)
			Sonido.tocar("moneda", 0.9), false, 46)
		var b2 := Interfaz.boton("Comprar 10", func():
			s.comprar(0, g, 10.0)
			Sonido.tocar("moneda", 1.15), false, 50)
		var b3 := Interfaz.boton("", func(): yo["auto"][g] = ([-1, 0, 1][(yo["auto"][g] + 2) % 3]), false, 50)
		for b in [b1, b2, b3]:
			b.custom_minimum_size.y = 20
			h.add_child(b)
		_refrescos.append(func():
			b1.disabled = yo["bienes"][g] < 1.0
			b2.disabled = yo["dinero"] < s.precios[g]
			b3.text = {0: "Solo: no", -1: "Vende solo", 1: "Compra solo"}[yo["auto"][g]])
		v.add_child(h)
	var fila := []
	var bot := []
	for k in 3:
		var b := Interfaz.boton(D.IMPUESTOS[k]["nombre"], func(): yo["impuesto"] = k, false, 38)
		b.custom_minimum_size.y = 18
		bot.append(b)
		fila.append(b)
	_refrescos.append(func():
		for k in 3:
			bot[k].modulate = Color(1, 1, 1, 1) if yo["impuesto"] == k else Color(1, 1, 1, 0.5))
	var f := _fila(v, [Interfaz.rotulo("Impuestos", Interfaz.SUAVE)] + fila, 3)
	f.add_child(_dibujo(Vector2(122, 18), func(c: Control):
		var e: Dictionary = yo["det"]
		Interfaz.texto(c, Vector2(4, 8), "Entra %.0f: rutas %.0f" % [e["impuestos"] + e["regiones"] + e["rutas"], e["rutas"]], Color("8fe0a8"))
		Interfaz.texto(c, Vector2(4, 17), "Sale %.0f: tropas %.0f" % [-e["edificios"] - e["tropas"], -e["tropas"]], Color("ff9a8a"))))


## Cómo ha cambiado el precio en los últimos tres años.
func _grafica(c: Control, g: String) -> void:
	var l: Array = o.s.historia[g]
	var base: float = D.PRECIO[g]
	var precio: float = o.s.precios[g]
	c.draw_rect(Rect2(0, 0, 50, 20), Color("0a1226"))
	var y := func(p: float) -> float: return clampf(14.5 - (p / base - 1.0) * 16.0, 10.0, 19.0)
	c.draw_rect(Rect2(0, y.call(base), 50, 1), Color("233457"))
	for k in l.size():
		var x := 49.0 - (l.size() - 1 - k) * 1.35
		Cuerpo.px(c, Vector2(x, y.call(l[k])), Color("8fe0a8") if l[k] >= base else Color("ffb27a"), 1.0)
	var k := precio / base
	Interfaz.texto(c, Vector2(2, 8), "$%.1f" % precio, Color("8fe0a8") if k > 1.12 else (Color("ffb27a") if k < 0.88 else Interfaz.TINTA))
	if k > 1.12 or k < 0.88:
		Interfaz.texto(c, Vector2(49, 8), "caro" if k > 1.0 else "barato", Interfaz.SUAVE, HORIZONTAL_ALIGNMENT_RIGHT)


# ==================== Ciencia ====================
func abrir_ciencia(ver := "") -> void:
	var s := o.s
	var yo: Dictionary = s.nac[0]
	var v := _abrir("ciencia", 3)
	_titulo(v, "Ciencia · %.1f al mes" % yo["da_ciencia"])
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 4)
	g.add_theme_constant_override("v_separation", 3)
	v.add_child(g)
	var pie := HBoxContainer.new()
	pie.add_theme_constant_override("separation", 5)
	pie.custom_minimum_size.y = 46
	v.add_child(pie)
	var caja_de := {}
	var elegir := func(i: String) -> void:
		for h in pie.get_children():
			h.queue_free()
		for k in caja_de:
			caja_de[k].set_meta("vista", k == i)
			caja_de[k].queue_redraw()
		var d: Dictionary = D.INVENTOS[i]
		pie.add_child(DemoNaciones.crear(i, Vector2(112, 46)))
		var t := VBoxContainer.new()
		t.add_theme_constant_override("separation", 0)
		t.add_child(Interfaz.rotulo(d["nombre"], Interfaz.ACENTO, 8, false))
		t.add_child(Interfaz.rotulo(d["que"], Interfaz.TINTA, 8, false, 178))
		var b: Button = null
		if s.tiene(0, i):
			t.add_child(Interfaz.rotulo("Ya lo inventaste", Interfaz.SUAVE, 8, false))
		elif yo["estudia"] == i:
			t.add_child(Interfaz.rotulo("Trabajando: %d de %d" % [yo["ciencia"], d["costo"]], Color("c8b4ff"), 8, false))
		elif i in s.disponibles(0):
			var falta: float = maxf(d["costo"] - yo["ciencia"], 0.0) / maxf(yo["da_ciencia"], 0.1)
			b = Interfaz.boton("Inventar · %d meses" % ceili(falta), func():
				yo["estudia"] = i
				Sonido.tocar("lista")
				cerrar(), true, 120)
			b.custom_minimum_size.y = 18
			b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			t.add_child(b)
		else:
			t.add_child(Interfaz.rotulo("Antes: " + ", ".join(d["pide"].filter(func(p): return not s.tiene(0, p)).map(func(p): return D.INVENTOS[p]["nombre"])), Color("ff9a8a"), 8, false, 178))
		pie.add_child(t)
	for rama in ["economia", "guerra", "ciencia"]:
		var l := D.INVENTOS.keys().filter(func(i): return D.INVENTOS[i]["rama"] == rama)
		while l.size() < 5:
			l.append("")
		for i in l:
			if i == "":
				g.add_child(Control.new())
				continue
			var b := Interfaz.boton("", elegir.bind(i), false, 48)
			b.custom_minimum_size = Vector2(48, 25)
			var c := Control.new()
			c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
			c.draw.connect(_dibujar_invento.bind(c, i, rama))
			b.add_child(c)
			caja_de[i] = c
			g.add_child(b)
	var libre := s.disponibles(0)
	elegir.call(ver if ver != "" else (yo["estudia"] if yo["estudia"] != "" else (libre[0] if not libre.is_empty() else "cohetes")))


func _dibujar_invento(c: Control, i: String, rama: String) -> void:
	var s := o.s
	var yo: Dictionary = s.nac[0]
	var col: Color = {"economia": Color("ffd166"), "guerra": Color("ff9a8a"), "ciencia": Color("b49cff")}[rama]
	var ya := s.tiene(0, i)
	var puede: bool = i in s.disponibles(0)
	if ya:
		c.draw_rect(Rect2(1, 1, c.size.x - 2, c.size.y - 2), Color(col, 0.30))
	if c.get_meta("vista", false):
		c.draw_rect(Rect2(0, 0, c.size.x, c.size.y), Color("eafff8"), false, 1.0)
	Interfaz.icono(c, Vector2(c.size.x * 0.5 - 4, 3), {"economia": "dinero", "guerra": "escudo", "ciencia": "ciencia"}[rama])
	if not ya and not puede:
		c.draw_rect(Rect2(1, 1, c.size.x - 2, c.size.y - 2), Color(Interfaz.PANEL, 0.72))
	Interfaz.texto(c, Vector2(c.size.x * 0.5, 19), D.INVENTOS[i]["nombre"], col if ya else (Interfaz.TINTA if puede else Interfaz.SUAVE.darkened(0.2)), HORIZONTAL_ALIGNMENT_CENTER)
	if yo["estudia"] == i:
		_barra_chica(c, Vector2(4, c.size.y - 4), yo["ciencia"] / D.INVENTOS[i]["costo"], c.size.x - 8, Color("a98bff"))


func al_inventar(i: String) -> void:
	if _cual == "" and not _velo.visible:
		var v := _abrir("invento", 4)
		v.add_child(Interfaz.rotulo("¡%s!" % D.INVENTOS[i]["nombre"], Interfaz.ACENTO, 16))
		var d := DemoNaciones.crear(i, Vector2(170, 56))
		d.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(d)
		v.add_child(Interfaz.rotulo(D.INVENTOS[i]["que"], Interfaz.TINTA, 8, true, 200))
		_fila(v, [Interfaz.boton("Elegir otro invento", abrir_ciencia, true, 110)])


# ==================== Naciones ====================
func _estado_de(n: int) -> Array:
	var yo: Dictionary = o.s.nac[0]
	if not o.s.nac[n]["vivo"]:
		return ["Cayó", Interfaz.SUAVE]
	if yo["guerra"][n]:
		return ["En guerra", Color("ff9a8a")]
	if yo["alianza"][n]:
		return ["Aliada", Color("7df3e1")]
	if yo["trato"][n]:
		return ["Tratado", Color("8fe0a8")]
	if yo["tregua"][n] > o.s.mes:
		return ["Tregua", Color("fff3b0")]
	return ["En paz" if yo["rel"][n] > -15.0 else "Enemistad", Interfaz.SUAVE if yo["rel"][n] > -15.0 else Color("ffb27a")]


func abrir_naciones() -> void:
	var s := o.s
	var v := _abrir("naciones", 3)
	_titulo(v, "Gana quien tenga a todas: aliadas o conquistadas")
	v.add_child(_dibujo(Vector2(300, 24), func(c: Control):
		var mejor := 1
		for n in range(1, s.nac.size()):
			if s.nac[n]["vivo"] and (s.cuenta(n) > s.cuenta(mejor) or not s.nac[mejor]["vivo"]):
				mejor = n
		_cuenta(c, 0, 0, "Tú")
		_cuenta(c, 12, mejor, s.nac[mejor]["corto"])))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 3)
	v.add_child(h)
	for n in range(1, s.nac.size()):
		var x: Dictionary = s.nac[n]
		var b := Interfaz.boton("", abrir_nacion.bind(n), false, 58)
		b.custom_minimum_size = Vector2(58, 84)
		b.disabled = not x["vivo"]
		var l := VBoxContainer.new()
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_constant_override("separation", 1)
		var ca := cara(n, Vector2(52, 25), 7.0)
		l.add_child(ca)
		l.add_child(Interfaz.rotulo(x["corto"], x["color"].lightened(0.25)))
		var e := _estado_de(n)
		l.add_child(Interfaz.rotulo(e[0], e[1]))
		l.add_child(_dibujo(Vector2(52, 28), func(c: Control):
			Interfaz.icono(c, Vector2(1, 1), "casa")
			Interfaz.texto(c, Vector2(12, 8), str(s.regiones_de(n).size()))
			Interfaz.icono(c, Vector2(26, 1), "escudo")
			Interfaz.texto(c, Vector2(37, 8), str(int(s.fuerza(n))), Color("ff9a8a") if s.fuerza(n) > s.fuerza(0) * 1.3 else Interfaz.TINTA)
			_relacion(c, Vector2(1, 14), 0, n, 50.0)))
		b.add_child(l)
		if not x["vivo"]:
			b.modulate.a = 0.4
		h.add_child(b)


## Una fila de cuadritos, uno por nación: con su color si es aliada, gris con cruz si cayó, vacío si falta.
func _cuenta(c: Control, y: float, n: int, nombre: String) -> void:
	var s := o.s
	Interfaz.texto(c, Vector2(0, y + 8), nombre, s.nac[n]["color"].lightened(0.2))
	var x := 52.0
	for m in s.nac.size():
		if m == n:
			continue
		c.draw_rect(Rect2(x, y + 1, 12, 8), Interfaz.NOCHE)
		c.draw_rect(Rect2(x + 1, y + 2, 10, 6), Color("1b2546"))
		if not s.nac[m]["vivo"]:
			c.draw_rect(Rect2(x + 1, y + 2, 10, 6), Color("4a5068"))
			for k in 4:
				c.draw_rect(Rect2(x + 4 + k, y + 3 + k, 1, 1), Color("c8c0b0"))
				c.draw_rect(Rect2(x + 7 - k, y + 3 + k, 1, 1), Color("c8c0b0"))
		elif s.nac[n]["alianza"][m]:
			c.draw_rect(Rect2(x + 1, y + 2, 10, 6), s.nac[m]["color"])
		else:
			c.draw_rect(Rect2(x + 1, y + 7, 10, 1), s.nac[m]["color"])
		x += 15.0
	Interfaz.texto(c, Vector2(x + 4, y + 8), "%d de %d" % [s.cuenta(n), s.nac.size() - 1] + ("" if n == 0 or s.cuenta(n) < 3 else " · ¡cuidado!"), Interfaz.SUAVE if n == 0 or s.cuenta(n) < 3 else Color("ff9a8a"))


## De rojo a verde: cómo se llevan.
func _relacion(c: Control, p: Vector2, a: int, b: int, w: float) -> void:
	var r: float = o.s.nac[a]["rel"][b]
	c.draw_rect(Rect2(p + Vector2(0, 3), Vector2(w, 4)), Color("1b2546"))
	var m := w * 0.5
	var k := roundf(m * absf(r) / 100.0)
	c.draw_rect(Rect2(p + Vector2(m - (k if r < 0.0 else 0.0), 3), Vector2(k, 4)), Color("ff7a6b") if r < 0.0 else Color("6fcf7f"))
	c.draw_rect(Rect2(p + Vector2(m, 2), Vector2(1, 6)), Color("eafff8"))


func abrir_nacion(n: int) -> void:
	var s := o.s
	var x: Dictionary = s.nac[n]
	var yo: Dictionary = s.nac[0]
	if not x["vivo"]:
		abrir_naciones()
		return
	var v := _abrir("nacion", 4)
	_titulo(v, x["nombre"], x["color"].lightened(0.25), abrir_naciones)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.add_child(cara(n, Vector2(50, 52), 11.0))
	var t := VBoxContainer.new()
	t.add_theme_constant_override("separation", 1)
	t.add_child(Interfaz.rotulo("“%s”" % D.RIVALES[n - 1]["lema"], Interfaz.SUAVE, 8, false, 220))
	var f := s.fuerza(n) / maxf(s.fuerza(0), 1.0)
	t.add_child(Interfaz.rotulo("%d regiones · %d%% del dinero del mundo · %d inventos" % [s.regiones_de(n).size(), s.parte_mundo(n) * 100.0, x["inventos"].size()], Interfaz.TINTA, 8, false, 220))
	t.add_child(Interfaz.rotulo("Ejército %d, el tuyo %d: %s" % [s.fuerza(n), s.fuerza(0), "te aplastaría" if f > 2.0 else ("es más fuerte" if f > 1.2 else ("están parejos" if f > 0.8 else "eres más fuerte"))], Color("ff9a8a") if f > 1.2 else Interfaz.TINTA, 8, false, 220))
	t.add_child(_dibujo(Vector2(220, 10), func(c: Control):
		Interfaz.texto(c, Vector2(0, 8), "Contigo:", Interfaz.SUAVE)
		_relacion(c, Vector2(40, 0), 0, n, 100.0)
		var e := _estado_de(n)
		Interfaz.texto(c, Vector2(148, 8), e[0], e[1])))
	var enemigos := range(1, s.nac.size()).filter(func(m): return x["guerra"][m])
	if not enemigos.is_empty():
		t.add_child(Interfaz.rotulo("Pelea contra: " + ", ".join(enemigos.map(func(m): return s.nac[m]["corto"])), Interfaz.SUAVE, 8, false, 220))
	h.add_child(t)
	v.add_child(h)
	# Lo que pide para aliarse, según su forma de ser
	if not yo["alianza"][n] and not yo["guerra"][n]:
		var q := s.requisito(0, n)
		var ya := s.cumple(0, n)
		var conf: bool = yo["rel"][n] >= s.confianza(0)
		v.add_child(_dibujo(Vector2(276, 19), func(c: Control):
			_marca(c, Vector2(0, 0), ya)
			Interfaz.texto(c, Vector2(12, 8), "%s (%d de %d)" % [D.RIVALES[n - 1]["porque"], q[0], ceili(q[1])], Interfaz.TINTA if ya else Color("ffb27a"))
			_marca(c, Vector2(0, 10), conf)
			Interfaz.texto(c, Vector2(12, 18), "Confianza de %d (tienes %d)" % [s.confianza(0), yo["rel"][n]] + ("" if yo["trato"][n] else " y un tratado"), Interfaz.TINTA if conf else Color("ffb27a"))))
	var b1: Button
	if yo["guerra"][n]:
		var p := s.precio_paz(0, n)
		b1 = Interfaz.boton("No quieren paz" if p < 0.0 else ("Firmar la paz" if p == 0.0 else "Paz por $%d" % p), func():
			s.paz(0, n)
			Sonido.tocar("lista")
			abrir_nacion(n), true, 92)
		b1.disabled = p < 0.0 or yo["dinero"] < p
	elif yo["alianza"][n]:
		b1 = Interfaz.boton("Aliada · +$%.1f al mes" % (s.valor_ruta(0, n) * 1.4), Callable(), false, 108)
		b1.disabled = true
	elif yo["trato"][n]:
		b1 = Interfaz.boton("Proponer alianza", func():
			var hecho := s.aliar(0, n)
			if hecho:
				Sonido.tocar("unirse")
			if not s.terminado:
				abrir_nacion(n), true, 92)
		b1.disabled = not s.puede_aliarse(0, n)
	else:
		var duda := s.duda_tratado(0, n)
		b1 = Interfaz.boton("Firmar tratado" if duda <= 0.0 else "Aún no confían", func():
			if s.tratar(0, n):
				Sonido.tocar("unirse")
			abrir_nacion(n), true, 92)
		b1.disabled = duda > 0.0
	var regalo := s.costo_regalo()
	var espera := s.espera_regalo(0, n)
	var b2 := Interfaz.boton("Regalar $%d" % regalo if espera <= 0.0 else "Regalo: en %d %s" % [ceili(espera), "mes" if ceili(espera) == 1 else "meses"], func():
		if s.regalar(0, n):
			Sonido.tocar("moneda")
		abrir_nacion(n), false, 74)
	b2.disabled = yo["dinero"] < regalo or espera > 0.0
	var b3 := Interfaz.boton("Declarar guerra", func(): _confirmar_guerra(n), false, 92)
	b3.add_theme_color_override("font_color", Color("ff9a8a"))
	b3.disabled = yo["guerra"][n] or yo["tregua"][n] > s.mes
	_fila(v, [b1, b2, b3])
	var contra := []
	for m in range(1, s.nac.size()):
		var k := s.costo_incitar(0, n, m)
		if k > 0.0:
			var b := Interfaz.boton("%s $%d" % [s.nac[m]["corto"], k], func():
				if s.incitar(0, n, m):
					Sonido.tocar("tambor_guerra")
				abrir_nacion(n), false, 66)
			b.custom_minimum_size.y = 20
			b.disabled = yo["dinero"] < k
			contra.append(b)
	for m in enemigos:                           # O hacer que firmen la paz
		var k := s.costo_mediar(0, n, m)
		if k > 0.0:
			var b := Interfaz.boton("Paz con %s $%d" % [s.nac[m]["corto"], k], func():
				if s.mediar(0, n, m):
					Sonido.tocar("unirse")
				abrir_nacion(n), false, 88)
			b.custom_minimum_size.y = 20
			b.disabled = yo["dinero"] < k
			contra.push_front(b)
	if not contra.is_empty():
		v.add_child(Interfaz.rotulo("Pagarles para que ataquen a otra" if costos_paz(n, enemigos) == 0 else "Pagar para que hagan la paz o ataquen a otra", Interfaz.SUAVE))
		_fila(v, contra.slice(0, 4), 3)


func costos_paz(n: int, enemigos: Array) -> int:
	return enemigos.filter(func(m): return o.s.costo_mediar(0, n, m) > 0.0).size()


func _marca(c: Control, p: Vector2, si: bool) -> void:
	c.draw_rect(Rect2(p + Vector2(0, 1), Vector2(8, 8)), Color("1b2546"))
	var col := Color("6fcf7f") if si else Color("ff7a6b")
	for q in ([Vector2(1, 5), Vector2(2, 6), Vector2(3, 7), Vector2(4, 6), Vector2(5, 5), Vector2(6, 4), Vector2(7, 3)] if si else [Vector2(2, 3), Vector2(3, 4), Vector2(4, 5), Vector2(5, 6), Vector2(5, 3), Vector2(2, 6)]):
		c.draw_rect(Rect2(p + q, Vector2(1, 2)), col)


func _confirmar_guerra(n: int, despues := Callable()) -> void:
	var v := _abrir("guerra", 6)
	var x: Dictionary = o.s.nac[n]
	v.add_child(Interfaz.rotulo("¿Guerra contra %s?" % x["corto"], Color("ff9a8a"), 16))
	v.add_child(Interfaz.rotulo("Es tu aliada. Traicionarla hará que nadie confíe en ti por años." if o.s.nac[0]["alianza"][n] else "Rompes el tratado y a los demás no les va a gustar." if o.s.nac[0]["trato"][n] else "Podrás entrar a sus regiones, y ellos a las tuyas.", Interfaz.SUAVE, 8, true, 220))
	_fila(v, [Interfaz.boton("Mejor no", cerrar if despues.is_valid() else abrir_nacion.bind(n), false, 80), Interfaz.boton("Declarar guerra", func():
		o.s.declarar(0, n)
		Sonido.tocar("tambor_guerra")
		cerrar()
		if despues.is_valid():
			despues.call(), true, 100)])


# ==================== Sucesos, pausa y finales ====================
func abrir_suceso(x: Dictionary) -> void:
	if _cual == "suceso":                        # Uno a la vez: los demás esperan
		_sucesos.append(x)
		return
	var v := _abrir("suceso", 6)
	Sonido.tocar("noticia")
	v.add_child(Interfaz.rotulo("Noticias de tu nación", Interfaz.ACENTO))
	v.add_child(Interfaz.rotulo(x["texto"], Interfaz.TINTA, 8, true, 240))
	var bs := []
	for k in ["a", "b"]:
		var b := Interfaz.boton(x[k][0], func():
			o.s.efecto(x[k][1])
			if o.s.terminado:
				return
			cerrar()
			if not _sucesos.is_empty():
				abrir_suceso(_sucesos.pop_front()), k == "a", 116)
		b.disabled = not o.s.alcanza(x[k][1])
		bs.append(b)
	_fila(v, bs)


func abrir_pausa() -> void:
	Especie.guardar()
	o.modo = ""
	var v := _abrir("pausa", 6, false)
	v.add_child(Interfaz.rotulo(o.s.nac[0]["nombre"], Interfaz.ACENTO, 16))
	v.add_child(Interfaz.rotulo("Año %d · %d regiones · %d inventos" % [o.s.ano(), o.s.regiones_de(0).size(), o.s.nac[0]["inventos"].size()], Interfaz.SUAVE))
	_fila(v, [Interfaz.boton("Ver linaje", _ver_linaje, false, 70), Interfaz.boton("Seguir", cerrar, true, 70), Interfaz.boton("Salir", _al_menu, false, 70)], 6)
	_fila(v, [_interruptor("Sonido", "sonido"), _interruptor("Música", "musica"), _interruptor("Vibrar", "vibrar")], 6)
	_fila(v, [Interfaz.boton("Practicar con tropas", o.ir_a_practica, false, 109), _interruptor("Consejos", "consejos", 103)], 6)
	_fila(v, [Interfaz.boton("Guía: tropas y zoom", guia_tropas, false, 218)], 6)


func _interruptor(t: String, k: String, ancho := 70) -> Button:
	var b: Button
	b = Interfaz.boton("", func():
		Especie.ajustes[k] = not Especie.ajustes.get(k, true)
		Especie.guardar_ajustes()
		Sonido.aplicar()
		b.text = t + (": sí" if Especie.ajustes[k] else ": no"), false, ancho)
	b.text = t + (": sí" if Especie.ajustes.get(k, true) else ": no")
	return b


func _ver_linaje() -> void:
	var l := VistaLinaje.new()
	add_child(l)
	l.cerrar.connect(l.queue_free)


func _al_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://escenas/menu.tscn")


func _al_acabar(ganaste: bool, como: String) -> void:
	var v := _abrir("final", 5, false)
	if ganaste:
		Sonido.tocar("evolucion")
		v.add_child(Interfaz.rotulo({"alianza": "Un continente de aliados", "conquista": "Solo quedas tú", "mixta": "Nadie queda en contra"}[como], Interfaz.ACENTO, 16, true, 300))
		var d := DemoNaciones.crear({"alianza": "alianza", "conquista": "blindado", "mixta": "alianza"}[como], Vector2(200, 60))
		d.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(d)
		v.add_child(Interfaz.rotulo("%s ganó en el año %d con %d regiones y %d inventos." % [o.s.nac[0]["nombre"], o.s.ano(), o.s.regiones_de(0).size(), o.s.nac[0]["inventos"].size()]))
		v.add_child(Interfaz.rotulo("Tu mundo ya puede salir a las estrellas.", Interfaz.SUAVE))
		_fila(v, [Interfaz.boton("Ver linaje", _ver_linaje, false, 70), Interfaz.boton("Seguir gobernando", func():
			o.seguir()
			cerrar(), false, 100), Interfaz.boton("Despegar", func():
			Especie.despegar()
			get_tree().paused = false
			get_tree().change_scene_to_file(Especie.escena()), true, 80)])
		return
	Sonido.tocar("muerte")
	var g: Dictionary = o.s.nac[o.s.ganador]
	v.add_child(Interfaz.rotulo("Tu nación cayó" if not o.s.nac[0]["vivo"] else "%s ganó" % g["nombre"], Color("ff8f9c"), 16, true, 300))
	v.add_child(Interfaz.rotulo("Te quitaron tu última región." if not o.s.nac[0]["vivo"] else "Se quedaron con todas las naciones, aliadas o conquistadas.", Interfaz.SUAVE))
	v.add_child(Interfaz.rotulo("Puedes volver a un año anterior y cambiar tu plan.", Interfaz.SUAVE))
	_fila(v, [Interfaz.boton("Salir", _al_menu, false, 50), Interfaz.boton("Cuatro años antes", o.renacer.bind(4), false, 100), Interfaz.boton("Dos años antes", o.renacer.bind(2), true, 90)])


func _notification(que: int) -> void:
	if que == NOTIFICATION_WM_GO_BACK_REQUEST and o:
		if o.modo != "":
			o.modo = ""
		elif _cual in ["suceso", "final"]:
			pass
		elif _cual != "":
			cerrar()
		else:
			abrir_pausa()
	elif que == NOTIFICATION_APPLICATION_PAUSED and o and o.viva and not _velo.visible:
		abrir_pausa()
