class_name HudAldea
extends CanvasLayer
## Interfaz de la tribu: recursos, oficios, construcción, clanes, consejo y avisos.

const ALTO_BOTON := 24.0

var o: Aldea
var margen := Vector2.ZERO
var _arriba := Control.new()
var _abajo := HBoxContainer.new()
var _mapa := Control.new()
var _velo := ColorRect.new()
var _ventana: Control
var _cual := ""                       ## Panel abierto: oficios, construir, clanes, clan, edificio, hogar
var _refrescos: Array[Callable] = []
var _b := {}
var _aviso := ""
var _aviso_t := 0.0
var _img_mapa := Image.create(56, 42, false, Image.FORMAT_RGB8)
var _tex_mapa: ImageTexture
var _t_mapa := 0.0
var _t := 0.0
var _barra_obra: Control
var _consejo_b: Button
var _mision_t := 0.0


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	margen = Interfaz.margenes(o.get_viewport_rect().size)
	_arriba.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_arriba.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arriba.draw.connect(_dibujar)
	add_child(_arriba)
	# Botones de abajo
	_abajo.add_theme_constant_override("separation", 3)
	add_child(_abajo)
	for x in [["oficios", "Oficios", "gente"], ["construir", "Construir", "martillo"], ["clanes", "Clanes", "corazon"], ["enviar", "Enviar", "bandera"]]:
		var b := _boton_icono(x[1], x[2], _menu.bind(x[0]))
		_b[x[0]] = b
		_abajo.add_child(b)
	# Pausa y velocidad
	_b["pausa"] = Interfaz.boton("II", abrir_pausa, false, 22)
	_b["vel"] = Interfaz.boton(">", _velocidad, false, 26)
	add_child(_b["vel"])
	add_child(_b["pausa"])
	_consejo_b = Interfaz.boton("CONSEJO", abrir_consejo, true, 76)
	_consejo_b.visible = false
	add_child(_consejo_b)
	# Mapa chico
	_mapa.custom_minimum_size = Vector2(60, 46)
	_mapa.draw.connect(_dibujar_mapa)
	_mapa.gui_input.connect(_tocar_mapa)
	add_child(_mapa)
	_velo.color = Color(Interfaz.NOCHE, 0.72)
	_velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_velo.visible = false
	add_child(_velo)
	o.toque.connect(_en_toque)
	o.consejo_listo.connect(func(): avisar("El consejo está listo para decidir", 4.0))
	o.mision_nueva.connect(_en_mision)
	o.llegada_coro.connect(_en_coro)
	o.murio.connect(_al_perder)
	_tex_mapa = ImageTexture.create_from_image(_img_mapa)
	if o.mision == 0:
		avisar("Tu manada se juntó alrededor del fuego", 4.0)


func _boton_icono(t: String, ic: String, f: Callable) -> Button:
	var b := Interfaz.boton("", f, false, 0)
	b.custom_minimum_size = Vector2(58, ALTO_BOTON)
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 3)
	h.add_child(Interfaz.con_icono(ic))
	var l := Interfaz.rotulo(t, Interfaz.TINTA, 8)
	h.add_child(l)
	b.add_child(h)
	b.set_meta("rotulo", l)
	return b


func _process(delta: float) -> void:
	var v := o.get_viewport_rect().size
	_aviso_t -= delta
	_t -= delta
	_mision_t -= delta
	_abajo.position = Vector2(4 + margen.x, v.y - ALTO_BOTON - 4)
	_b["pausa"].position = Vector2(v.x - 26 - margen.y, 4)
	_b["vel"].position = Vector2(v.x - 55 - margen.y, 4)
	_b["vel"].text = ">".repeat(o.velocidad_juego)
	_mapa.position = Vector2(v.x - 62 - margen.y, v.y - 48)
	_mapa.size = Vector2(60, 46)
	var listo := o.saber >= o.meta_saber() and not o.opciones().is_empty()
	_consejo_b.visible = listo and _cual == "" and not _velo.visible and o.modo == "" and not o.congelado
	_consejo_b.position = Vector2(v.x - 78 - margen.y, v.y - 74)
	var afuera := o.envio != Vector2.INF or o.visita >= 0
	_b["enviar"].get_meta("rotulo").text = "Regresar" if afuera else ("¿Dónde?" if o.modo == "enviar" else "Enviar")
	var libres := o.con_oficio("libre").size()
	_b["oficios"].get_meta("rotulo").text = "Oficios" if libres == 0 else "Oficios %d" % libres
	_abajo.visible = not _velo.visible and o.modo != "construir" and not o.congelado
	_mapa.visible = _abajo.visible and (_cual == "" or _cual == "oficios")
	_arriba.visible = not _velo.visible
	for k in ["pausa", "vel"]:
		_b[k].visible = not _velo.visible and not o.congelado
	if _t <= 0.0:
		_t = 0.2
		for f in _refrescos:
			f.call()
	_t_mapa -= delta
	if _t_mapa <= 0.0 and _mapa.visible:
		_t_mapa = 0.8
		_pintar_mapa()
	_arriba.queue_redraw()
	_mapa.queue_redraw()


func avisar(t: String, dura := 3.5) -> void:
	_aviso = t
	_aviso_t = dura


# ==================== Lo de arriba ====================
func _dibujar() -> void:
	var c := _arriba
	var v := c.size
	var x := 5.0 + margen.x
	var tope := o.bodega()
	for r in ["comida", "madera", "piedra"]:
		var n := int(o.recursos[r])
		_ficha(Vector2(x, 4), 38, r, str(n), Color("ff8f9c") if r == "comida" and n < 8 else (Color("ffd98a") if n >= tope else Interfaz.TINTA))
		x += 41
	_ficha(Vector2(x, 4), 42, "gente", "%d/%d" % [o.poblacion(), o.cupo()], Interfaz.TINTA if o.poblacion() <= o.cupo() else Color("ffd98a"))
	x = 5.0 + margen.x
	_medida(Vector2(x, 19), "fuego", o.fuego / 100.0, Color("ff9a4a") if o.fuego > 25.0 or int(o.tiempo * 3.0) % 2 == 0 else Color("ff4a4a"))
	_medida(Vector2(x + 54, 19), "cara" if o.animo > 40.0 else "triste", o.animo / 100.0, Color("ffd166") if o.animo > 40.0 else Color("8f9ac4"))
	_medida(Vector2(x + 108, 19), "libro", o.saber / o.meta_saber(), Color("a98bff"))
	# Sol y luna recorren una barrita
	var w := 34.0
	var p := Vector2(v.x - 95 - margen.y, 8)
	c.draw_rect(Rect2(p - Vector2(1, 1), Vector2(w + 2, 5)), Interfaz.NOCHE)
	c.draw_rect(Rect2(p, Vector2(roundf(w * DatosTribu.NOCHE_DESDE), 3)), Color("ffd98a"))
	c.draw_rect(Rect2(p + Vector2(roundf(w * DatosTribu.NOCHE_DESDE), 0), Vector2(w - roundf(w * DatosTribu.NOCHE_DESDE), 3)), Color("4a5a9c"))
	Interfaz.icono(c, p + Vector2(roundf(w * o.hora()) - 4, -3), "luna" if o.es_noche() else "sol")
	Interfaz.texto(c, p + Vector2(w * 0.5, 14), "Día %d" % o.dia, Interfaz.SUAVE, HORIZONTAL_ALIGNMENT_CENTER)
	# Misión
	if o.mision < DatosTribu.MISIONES.size() and not o.congelado and _cual == "":
		var t: String = DatosTribu.MISIONES[o.mision][1]
		Interfaz.icono(c, Vector2(5 + margen.x, 31), "bandera")
		Interfaz.texto(c, Vector2(16 + margen.x, 38), t, Color("fff3b0") if _mision_t > 0.0 and int(_mision_t * 5.0) % 2 == 0 else Interfaz.SUAVE)
	if _aviso_t > 0.0 and not o.congelado:
		Interfaz.texto(c, Vector2(v.x * 0.5, 54), _aviso, Color(Interfaz.TINTA, minf(_aviso_t * 2.0, 1.0)), HORIZONTAL_ALIGNMENT_CENTER)
	if o.modo == "enviar":
		Interfaz.texto(c, Vector2(v.x * 0.5, v.y - 36), "Toca a dónde van los que cuidan", Color("fff3b0"), HORIZONTAL_ALIGNMENT_CENTER)
	if not o.congelado and o.modo == "":
		_flechas(c, v)


func _ficha(p: Vector2, w: float, ic: String, t: String, col: Color) -> void:
	_arriba.draw_rect(Rect2(p, Vector2(w, 12)), Color(Interfaz.NOCHE, 0.72))
	Interfaz.icono(_arriba, p + Vector2(2, 2), ic)
	Interfaz.texto(_arriba, p + Vector2(12, 9), t, col)


func _medida(p: Vector2, ic: String, k: float, col: Color) -> void:
	_arriba.draw_rect(Rect2(p, Vector2(51, 9)), Color(Interfaz.NOCHE, 0.72))
	Interfaz.icono(_arriba, p + Vector2(1, 1), ic)
	_arriba.draw_rect(Rect2(p + Vector2(11, 3), Vector2(38, 4)), Color("1b2546"))
	_arriba.draw_rect(Rect2(p + Vector2(11, 3), Vector2(roundf(38.0 * clampf(k, 0.0, 1.0)), 4)), col)


## Señala en la orilla por dónde vienen los enemigos.
func _flechas(c: Control, v: Vector2) -> void:
	for a in o.otros:
		if a.oficio == "saqueador" and a.botin <= 0.0 or (a.oficio == "fiera" and a.tarea == "pelea"):
			if not o.en_vista(a.pos, -6.0):
				var p := (a.pos - o.cam).clamp(Vector2(10 + margen.x, 46), v - Vector2(10, 34))
				var u := (a.pos - o.cam - p).normalized()
				if u == Vector2.ZERO:
					continue
				var l := u.orthogonal()
				Cuerpo.tri(c, p + u * 7.0, p - u * 4.0 + l * 6.0, p - u * 4.0 - l * 6.0, Interfaz.NOCHE)
				Cuerpo.tri(c, p + u * 5.0, p - u * 2.5 + l * 4.0, p - u * 2.5 - l * 4.0, Color("ff5a5a"))


# --- Mapa chico ---
func _pintar_mapa() -> void:
	var m := o.comarca
	for j in 42:
		for i in 56:
			var k := int(j * Comarca.FILAS / 42.0) * Comarca.COLS + int(i * Comarca.COLS / 56.0)
			var c := Color("0b1226")
			if m.vistas[k] > 130:
				if m.agua[k] > 0.47:
					c = Color("2c6f8a")
				elif m.roca[k] > 0.47:
					c = Color("7482a4")
				else:
					c = Color("24584a") if m.bosque[k] > 0.52 else Color("3d8a5e")
			_img_mapa.set_pixel(i, j, c)
	_tex_mapa.update(_img_mapa)


func _dibujar_mapa() -> void:
	_mapa.draw_rect(Rect2(0, 0, 60, 46), Interfaz.LINEA)
	_mapa.draw_rect(Rect2(1, 1, 58, 44), Interfaz.NOCHE)
	_mapa.draw_texture(_tex_mapa, Vector2(2, 2))
	var f := Vector2(56.0 / Comarca.ANCHO, 42.0 / Comarca.ALTO)
	for a in o.otros:
		if a.oficio == "saqueador":
			Cuerpo.px(_mapa, Vector2(2, 2) + a.pos * f, Color("ff5a5a"), 2.0)
	for k in Aldea.N:
		if o.clanes[k]["visto"]:
			var p := Vector2(2, 2) + o.comarca.clanes[k] * f
			Cuerpo.px(_mapa, p - Vector2(2, 2), Interfaz.NOCHE, 4.0)
			Cuerpo.px(_mapa, p - Vector2(1, 1), DatosTribu.CLANES[k]["color"], 2.0)
	Cuerpo.px(_mapa, Vector2(1, 1) + o.comarca.hogar * f, Color("ffb35a"), 3.0)
	if o.envio != Vector2.INF:
		for a in o.con_oficio("guerrero"):
			Cuerpo.px(_mapa, Vector2(2, 2) + a.pos * f, Color.WHITE)
	var r := Rect2(Vector2(2, 2) + o.cam * f, o.vista * f)
	_mapa.draw_rect(Rect2(r.position.round(), r.size.round()), Color(1, 1, 1, 0.8), false, 1.0)


func _tocar_mapa(ev: InputEvent) -> void:
	if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventMouseMotion and ev.button_mask & MOUSE_BUTTON_MASK_LEFT):
		o.centrar((ev.position - Vector2(2, 2)) / Vector2(56.0, 42.0) * Vector2(Comarca.ANCHO, Comarca.ALTO))
		_mapa.accept_event()


# ==================== Ventanas ====================
func cerrar() -> void:
	if _ventana:
		_ventana.queue_free()
		_ventana = null
	_cual = ""
	_refrescos.clear()
	_velo.visible = false
	get_tree().paused = false


## Panel sobre la aldea: el tiempo sigue corriendo. Con `pausa`, se detiene todo.
func _abrir(cual: String, pausa := false, sep := 4) -> VBoxContainer:
	cerrar()
	_cual = cual
	var fondo := CenterContainer.new()
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP if pausa else Control.MOUSE_FILTER_IGNORE
	add_child(fondo)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	if pausa:
		_velo.visible = true
		get_tree().paused = true
		fondo.add_child(v)
	else:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", Interfaz.caja(Color(Interfaz.FONDO, 0.94), Interfaz.LINEA, 5))
		p.add_child(v)
		fondo.add_child(p)
	_ventana = fondo
	return v


func _titulo(v: VBoxContainer, t: String, c := Interfaz.ACENTO) -> Label:
	var h := HBoxContainer.new()
	var l := Interfaz.rotulo(t, c, 8, false)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var b := Interfaz.boton("X", cerrar, false, 22)
	b.custom_minimum_size.y = 18
	h.add_child(b)
	v.add_child(h)
	return l


func _fila(v: Container, botones: Array) -> void:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 6)
	for b in botones:
		h.add_child(b)
	v.add_child(h)


func _menu(cual: String) -> void:
	if cual == "enviar":
		cerrar()
		if o.envio != Vector2.INF or o.visita >= 0:
			o.regresar()
			avisar("Ya vienen de regreso", 2.0)
		elif o.modo == "enviar":
			o.modo = ""
		elif o.con_oficio("guerrero").is_empty():
			avisar("Primero pon a alguien a cuidar", 3.0)
		else:
			o.modo = "enviar"
		return
	o.modo = ""
	if _cual == cual:
		cerrar()
		return
	match cual:
		"oficios": abrir_oficios()
		"construir": abrir_construir()
		"clanes": abrir_clanes()


func _velocidad() -> void:
	o.velocidad_juego = o.velocidad_juego % 3 + 1


# --- Oficios ---
func abrir_oficios() -> void:
	var v := _abrir("oficios", false, 2)
	var t := _titulo(v, "")
	_refrescos.append(func(): t.text = "Oficios · %d libres" % o.con_oficio("libre").size())
	for of in DatosTribu.OFICIOS:
		var d: Dictionary = DatosTribu.OFICIOS[of]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 4)
		h.add_child(Interfaz.con_icono(d["icono"]))
		var c := VBoxContainer.new()
		c.add_theme_constant_override("separation", -1)
		c.custom_minimum_size.x = 150
		c.add_child(Interfaz.rotulo(d["nombre"], Interfaz.TINTA, 8, false))
		c.add_child(Interfaz.rotulo(d["que"], Interfaz.SUAVE, 8, false))
		h.add_child(c)
		var menos := Interfaz.boton("-", o.repartir.bind(of, -1), false, 24)
		var n := Interfaz.rotulo("0", Interfaz.TINTA, 8, true)
		n.custom_minimum_size.x = 16
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var mas := Interfaz.boton("+", o.repartir.bind(of, 1), true, 24)
		for b in [menos, mas]:
			b.custom_minimum_size.y = 20
			b.pressed.connect(func(): _t = 0.0)
			h.add_child(b)
		h.move_child(menos, 2)
		h.add_child(n)
		h.move_child(n, 3)
		v.add_child(h)
		_refrescos.append(func():
			var k := o.con_oficio(of).size()
			n.text = str(k)
			menos.disabled = k == 0
			mas.disabled = o.con_oficio("libre").is_empty())
	var noche_b: Button
	noche_b = Interfaz.boton("", func():
		o.trabajar_noche = not o.trabajar_noche
		_t = 0.0, false, 0)
	noche_b.custom_minimum_size.y = 18
	v.add_child(noche_b)
	_refrescos.append(func(): noche_b.text = "De noche: trabajan (es peligroso)" if o.trabajar_noche else "De noche: descansan junto al fuego")
	_t = 0.0
	v.get_parent().get_parent().set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ventana.offset_top = 16
	_ventana.offset_bottom = -14


# --- Construir ---
func abrir_construir() -> void:
	var v := _abrir("construir", false, 3)
	_titulo(v, "Construir")
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 3)
	g.add_theme_constant_override("v_separation", 3)
	v.add_child(g)
	for t in DatosTribu.EDIFICIOS:
		g.add_child(_carta(t))
	_t = 0.0


func _carta(t: String) -> Control:
	var d: Dictionary = DatosTribu.EDIFICIOS[t]
	var b := Interfaz.boton("", _elegir_edificio.bind(t))
	b.custom_minimum_size = Vector2(58, 64)
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(c)
	c.draw.connect(func():
		var bien := o.alcanza(t) and not o.lleno(t)
		var tinte := Color.WHITE if bien else Color(0.45, 0.48, 0.62)
		if t == "hoguera":
			Interfaz.icono(c, Vector2(17, 12), "fuego", 3.0)
		else:
			var x: Texture2D = o._tex[t if t != "huerto" else "huerto_2"]
			var s := x.get_size()
			if t == "torre":
				c.draw_texture_rect_region(x, Rect2(17, 3, 24, 37), Rect2(0, 0, 24, 37), tinte)
			else:
				c.draw_texture(x, Vector2(29 - s.x * 0.5, 40 - s.y).round(), tinte)
		Interfaz.texto(c, Vector2(29, 49), d["nombre"] if t != "circulo" else "Círculo", Interfaz.TINTA if bien else Interfaz.SUAVE, HORIZONTAL_ALIGNMENT_CENTER)
		if o.lleno(t):
			Interfaz.texto(c, Vector2(29, 60), "Completo", Interfaz.SUAVE, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			var q := o.costo(t)
			var x0 := 4.0 if q["piedra"] > 0 else 18.0
			Interfaz.icono(c, Vector2(x0, 53), "madera")
			Interfaz.texto(c, Vector2(x0 + 10, 60), str(q["madera"]), Interfaz.TINTA if o.recursos["madera"] >= q["madera"] else Color("ff8f9c"))
			if q["piedra"] > 0:
				Interfaz.icono(c, Vector2(30, 53), "piedra")
				Interfaz.texto(c, Vector2(40, 60), str(q["piedra"]), Interfaz.TINTA if o.recursos["piedra"] >= q["piedra"] else Color("ff8f9c")))
	_refrescos.append(c.queue_redraw)
	return b


func _elegir_edificio(t: String) -> void:
	if o.lleno(t):
		avisar("Ya tienes todos los que se pueden", 3.0)
		return
	if not o.alcanza(t):
		avisar("Faltan materiales", 2.5)
		return
	cerrar()
	o.por_construir = t
	if t == "hoguera":
		o.construir(t, Vector2.ZERO)
		o.centrar(o.comarca.hogar)
		avisar("El fuego creció: más luz y más territorio", 4.0)
		return
	o.modo = "construir"
	o.fantasma = (o.cam + o.vista * 0.5).round()
	if not o.se_puede(t, o.fantasma):                # Propone un lugar donde sí cabe
		for k in 60:
			var q := o.comarca.hogar + Vector2.from_angle(k * 0.7) * (52.0 + k * 1.5)
			if o.se_puede(t, q):
				o.fantasma = q.round()
				o.centrar(q)
				break
	var d: Dictionary = DatosTribu.EDIFICIOS[t]
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Interfaz.caja(Color(Interfaz.FONDO, 0.94), Interfaz.LINEA, 4))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	p.add_child(v)
	v.add_child(Interfaz.rotulo(d["nombre"] + ": " + d["que"], Interfaz.TINTA))
	var poner := Interfaz.boton("Poner aquí", _poner, true, 84)
	_fila(v, [Interfaz.boton("Cancelar", _dejar_obra, false, 70), poner])
	add_child(p)
	_barra_obra = p
	_refrescos.append(func():
		poner.disabled = not o.se_puede(t, o.fantasma)
		poner.text = "Poner aquí" if not poner.disabled else "No cabe"
		p.reset_size()
		var s := o.get_viewport_rect().size
		p.position = Vector2(roundf((s.x - p.size.x) * 0.5), s.y - p.size.y - 4))
	_t = 0.0
	avisar("Toca dónde ponerlo. Arrastra para mover el mapa", 4.0)


func _poner() -> void:
	if o.construir(o.por_construir, o.fantasma):
		_dejar_obra()


func _dejar_obra() -> void:
	o.modo = ""
	_refrescos.clear()
	if _barra_obra:
		_barra_obra.queue_free()
		_barra_obra = null


# --- Clanes ---
static func cara_clan(k: int, r := 6.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(26, 26)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s: Array = DatosTribu.CLANES[k]["ser"]
	var g := CuerpoArriba.simple(Datos.FAUNA_TIERRA[s[0]][s[1]]["genes"])
	g["seg"] = 3
	var b := CuerpoArriba.new(g, r)
	b.poner(Vector2(13, 12), Vector2.DOWN)
	c.draw.connect(func(): b.dibujar(c))
	return c


func _estado_clan(k: int) -> String:
	var c: Dictionary = o.clanes[k]
	match c["estado"]:
		"aliado": return "Aliado: te trae %s cada día" % DatosTribu.CLANES[k]["da"]
		"dominado": return "Bajo tu mando"
		"vasallo": return "Sometido por el " + DatosTribu.CLANES[c["amo"]]["nombre"].trim_prefix("Clan ")
	if c["guerra"]:
		return "En guerra"
	if o.vasallos(k).size() >= 2:
		return "Domina a %d: te quiere a ti" % o.vasallos(k).size()
	return "Hostil: te atacará" if c["amistad"] < DatosTribu.HOSTIL else ("Desconfía de ti" if c["amistad"] < 60.0 else "Te tiene cariño")


func abrir_clanes() -> void:
	var v := _abrir("clanes", false, 3)
	_titulo(v, "Clanes · %d de %d en tu fuego" % [o.ganados(), DatosTribu.META_CLANES])
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 3)
	g.add_theme_constant_override("v_separation", 2)
	v.add_child(g)
	for k in Aldea.N:
		var visto: bool = o.clanes[k]["visto"]
		var b := Interfaz.boton("" if visto else "Sin encontrar: explora", (abrir_clan.bind(k)) if visto else (func(): pass))
		b.custom_minimum_size = Vector2(150, 32)
		g.add_child(b)
		if not visto:
			b.disabled = true
			continue
		var h := HBoxContainer.new()
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 4
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_theme_constant_override("separation", 5)
		b.add_child(h)
		var cara := cara_clan(k)
		cara.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(cara)
		var c := VBoxContainer.new()
		c.alignment = BoxContainer.ALIGNMENT_CENTER
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_theme_constant_override("separation", 1)
		h.add_child(c)
		c.add_child(Interfaz.rotulo("%s · nv %d" % [DatosTribu.CLANES[k]["nombre"], o.clanes[k]["nivel"]], DatosTribu.CLANES[k]["color"], 8, false))
		c.add_child(Interfaz.rotulo(_estado_clan(k), Interfaz.SUAVE, 8, false))
		if not o.mio(k):
			c.add_child(_barra_amistad(k, 96))


func _barra_amistad(k: int, w: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, 6)
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var a: float = o.clanes[k]["amistad"]
		c.draw_rect(Rect2(0, 0, w, 6), Interfaz.NOCHE)
		c.draw_rect(Rect2(1, 1, roundf((w - 2) * a / 100.0), 4), Color("ff6b6b") if a < DatosTribu.HOSTIL else Color("ffa8e0"))
		c.draw_rect(Rect2(roundf(w * DatosTribu.HOSTIL / 100.0), 0, 1, 6), Color(1, 1, 1, 0.5)))
	_refrescos.append(c.queue_redraw)
	return c


func abrir_clan(k: int) -> void:
	var d: Dictionary = DatosTribu.CLANES[k]
	var v := _abrir("clan", false, 4)
	_titulo(v, d["nombre"], d["color"])
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	v.add_child(h)
	h.add_child(cara_clan(k))
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 0)
	h.add_child(c)
	c.add_child(Interfaz.rotulo("\"%s\"" % d["saludo"], Interfaz.TINTA, 8, false))
	var l := Interfaz.rotulo("", Interfaz.SUAVE, 8, false)
	c.add_child(l)
	_refrescos.append(func(): l.text = _estado_clan(k) + (" · son %d" % o.clanes[k]["gente"] if o.clanes[k]["estado"] != "dominado" else ""))
	if not o.mio(k):
		v.add_child(_barra_amistad(k, 190))
		var fz := Interfaz.rotulo("", Interfaz.SUAVE)
		v.add_child(fz)
		_refrescos.append(func(): fz.text = "Su fuerza: %d · la tuya: %d" % [roundi(o.fuerza_clan(k)), roundi(o.fuerza_tuya())])
		v.add_child(Interfaz.rotulo({"regalo": "Les gustan más los regalos", "canto": "Les gusta más el canto", "fuerza": "Respetan a quien resiste sus ataques"}[d["gusta"]], Interfaz.SUAVE))
		var re := Interfaz.boton("Regalar %d" % DatosTribu.REGALO, func(): o.regalar(k), true, 84)
		var ca := Interfaz.boton("Ir a cantar", func():
			if o.visitar(k):
				cerrar()
				avisar("Tus cantores van al " + d["nombre"], 3.5), true, 84)
		_fila(v, [re, ca])
		var at := Interfaz.boton("Atacar", Callable(), false, 84)
		for x in at.pressed.get_connections():
			at.pressed.disconnect(x["callable"])
		at.pressed.connect(func():
			Sonido.tocar("toque")
			if not at.has_meta("seguro"):
				at.set_meta("seguro", true)
				at.text = "¿Seguro?"
			elif o.atacar(k):
				cerrar()
				avisar("¡A la carga contra el %s!" % d["nombre"], 3.5))
		_fila(v, [at, Interfaz.boton("Verlos", func():
			o.centrar(o.comarca.clanes[k])
			cerrar(), false, 84)])
		_refrescos.append(func():
			var x: Dictionary = o.clanes[k]
			re.disabled = x["regalo"] > 0.0 or o.recursos["comida"] < DatosTribu.REGALO
			re.text = "Regalar %d comida" % DatosTribu.REGALO if x["regalo"] <= 0.0 else "Regalo en %d s" % ceili(x["regalo"])
			var n := o.con_oficio("cantor").size()
			ca.disabled = n == 0 or x["coro"] > 0.0
			ca.text = "Faltan cantores" if n == 0 else ("Cantar en %d s" % ceili(x["coro"]) if x["coro"] > 0.0 else "Ir a cantar")
			var g := o.con_oficio("guerrero").size()
			at.disabled = g == 0
			if g == 0:
				at.text = "Sin guerreros"
			if o.mio(k):
				cerrar())
	else:
		_fila(v, [Interfaz.boton("Verlos", func():
			o.centrar(o.comarca.clanes[k])
			cerrar(), false, 84)])
	_t = 0.0


func _en_toque(q: Dictionary) -> void:
	if q.has("clan"):
		abrir_clan(q["clan"])
	elif q.has("edificio"):
		_abrir_edificio(q["edificio"])
	elif q.has("hogar"):
		_menu("oficios")
	elif _cual != "" and not _velo.visible:
		cerrar()


func _abrir_edificio(e: Dictionary) -> void:
	var d: Dictionary = DatosTribu.EDIFICIOS[e["tipo"]]
	var v := _abrir("edificio")
	_titulo(v, d["nombre"])
	var l := Interfaz.rotulo("", Interfaz.SUAVE)
	v.add_child(l)
	_refrescos.append(func():
		if e["hecho"] < 1.0:
			l.text = "En obra: %d%%" % int(e["hecho"] * 100.0)
		elif e["tipo"] == "huerto":
			l.text = "Cosecha: %d%%" % int(e["crece"] * 100.0)
		else:
			l.text = d["que"])
	_fila(v, [Interfaz.boton("Derribar", func():
		o.derribar(e)
		cerrar(), false, 70)])
	_t = 0.0


# --- Consejo ---
func abrir_consejo() -> void:
	var ops := o.opciones()
	if ops.is_empty():
		return
	var v := _abrir("consejo", true, 3)
	v.add_child(Interfaz.rotulo("Consejo del fuego", Interfaz.ACENTO, 16))
	v.add_child(Interfaz.rotulo("Lo que hace tu tribu se vuelve tradición. Elige una:", Interfaz.SUAVE))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)
	for op in ops:
		var t: String = op["tradicion"]
		var d: Dictionary = DatosTribu.TRADICIONES[t]
		var b := Interfaz.boton("", func():
			cerrar()
			o.adoptar(t)
			avisar("Nueva tradición: " + d["nombre"], 4.0))
		b.custom_minimum_size = Vector2(100, 128)
		var c := VBoxContainer.new()
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		c.offset_left = 4
		c.offset_right = -4
		c.offset_top = 4
		c.offset_bottom = -3
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_theme_constant_override("separation", 1)
		b.add_child(c)
		c.add_child(DemoTribu.crear(t, Vector2(92, 54)))
		c.add_child(Interfaz.rotulo(d["nombre"] + (" " + "I".repeat(o.trad(t) + 1) if o.trad(t) > 0 else "")))
		c.add_child(Interfaz.rotulo(d["efecto"], Interfaz.ACENTO, 8, true, 90))
		var r := Interfaz.rotulo(op["porque"], Interfaz.SUAVE, 8, true, 90)
		r.size_flags_vertical = Control.SIZE_EXPAND_FILL
		r.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		c.add_child(r)
		for n in c.get_children():
			n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(b)


# --- Coro ---
func _en_coro(k: int) -> void:
	cerrar()
	var c := Coro.new()
	c.clan = k
	add_child(c)
	c.termino.connect(func(p: float):
		c.queue_free()
		var n := o.fin_coro(p)
		avisar(("¡Los conmoviste! " if p > 0.75 else ("Les gustó. " if p > 0.45 else "Desafinaron un poco. ")) + "%+d de amistad" % roundi(n), 4.5))


# --- Pausa, misiones, final ---
func abrir_pausa() -> void:
	if o.congelado:
		return
	Especie.guardar()
	o.modo = ""
	_dejar_obra()
	var v := _abrir("pausa", true, 6)
	v.add_child(Interfaz.rotulo("Tribu " + Especie.nombre(), Interfaz.ACENTO, 16))
	v.add_child(Interfaz.rotulo("Día %d · Nacidos: %d · Perdidos: %d · Clanes: %d" % [o.dia, o.nacidos, o.muertos, o.ganados()], Interfaz.SUAVE))
	if not o.tradiciones.is_empty():
		var l := PackedStringArray()
		for t in o.tradiciones:
			l.append(DatosTribu.TRADICIONES[t]["nombre"] + (" " + "I".repeat(o.trad(t)) if o.trad(t) > 1 else ""))
		v.add_child(Interfaz.rotulo("Tradiciones: " + ", ".join(l), Interfaz.SUAVE, 8, true, 290))
	_fila(v, [Interfaz.boton("Ver linaje", _ver_linaje, false, 70), Interfaz.boton("Seguir", cerrar, true, 70), Interfaz.boton("Salir", _al_menu, false, 70)])
	_fila(v, [_interruptor("Sonido", "sonido"), _interruptor("Música", "musica"), _interruptor("Vibrar", "vibrar")])


func _interruptor(t: String, k: String) -> Button:
	var b: Button
	b = Interfaz.boton("", func():
		Especie.ajustes[k] = not Especie.ajustes[k]
		Especie.guardar_ajustes()
		Sonido.aplicar()
		b.text = t + (": sí" if Especie.ajustes[k] else ": no"), false, 70)
	b.text = t + (": sí" if Especie.ajustes[k] else ": no")
	return b


func _ver_linaje() -> void:
	var l := VistaLinaje.new()
	add_child(l)
	l.cerrar.connect(l.queue_free)


func _al_menu() -> void:
	if o.viva:
		Especie.guardar()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://escenas/menu.tscn")


func _en_mision() -> void:
	_mision_t = 4.0
	if o.completa and o.mision == DatosTribu.MISIONES.size():
		abrir_final()


func abrir_final() -> void:
	var v := _abrir("final", true, 5)
	Sonido.tocar("evolucion")
	v.add_child(Interfaz.rotulo("Muchos fuegos, un solo pueblo", Interfaz.ACENTO, 16, true, 280))
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	for k in Aldea.N:
		h.add_child(cara_clan(k))
	v.add_child(h)
	var a := o.clanes.filter(func(c): return c["estado"] == "aliado").size()
	var f := o.ganados() - a
	v.add_child(Interfaz.rotulo("%d por amistad y %d por la fuerza, en %d días" % [a, f, o.dia]))
	v.add_child(Interfaz.rotulo("Te recuerdan como el pueblo que cantaba." if f == 0 else ("Te recuerdan como el pueblo que nadie pudo detener." if a == 0 else "Te recuerdan por tu canto y por tu fuerza."), Interfaz.SUAVE))
	v.add_child(Interfaz.rotulo("Ahora pueden levantar una ciudad. Tus aliados y vasallos cuentan en lo que sigue.", Interfaz.SUAVE, 8, true, 280))
	_fila(v, [Interfaz.boton("Ver linaje", _ver_linaje, false, 70), Interfaz.boton("Quedarme un rato", cerrar, false, 90), Interfaz.boton("Levantar la ciudad", _a_la_ciudad, true, 110)])


func _a_la_ciudad() -> void:
	Especie.guardar()
	Especie.fundar_ciudad()
	get_tree().paused = false
	get_tree().change_scene_to_file(Especie.escena())


func _al_perder() -> void:
	var v := _abrir("perdida", true, 6)
	v.add_child(Interfaz.rotulo("El fuego se quedó solo" if o.sometido_por < 0 else "El %s tomó tu fuego" % DatosTribu.CLANES[o.sometido_por]["nombre"], Color("ff8f9c"), 16))
	v.add_child(Interfaz.rotulo("Llegaste al día %d. Puedes volver a un amanecer anterior." % o.dia, Interfaz.SUAVE))
	_fila(v, [Interfaz.boton("Salir", func():
		Especie.empacar = Callable()
		Especie.cargar()
		_al_menu(), false, 60), Interfaz.boton("Dos días antes", o.renacer.bind(2), false, 90), Interfaz.boton("Último amanecer", o.renacer, true, 100)])


func _notification(que: int) -> void:
	if que == NOTIFICATION_WM_GO_BACK_REQUEST and o:
		if o.modo == "construir":
			_dejar_obra()
		elif _cual != "" and not _velo.visible:
			cerrar()
		elif not _velo.visible:
			abrir_pausa()
	elif que == NOTIFICATION_APPLICATION_PAUSED and o and o.viva and not _velo.visible:
		abrir_pausa()
