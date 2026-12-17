class_name Hud
extends CanvasLayer
## Barras, avisos y ventanas de la partida.

var o: Partida
var controles: Controles
var _barras := Control.new()
var _ventana: Control
var _velo: ColorRect
var _aviso := ""
var _aviso_t := 0.0
var _zona := ""
var _zona_t := 0.0
var _vistos := {}
var _vida_v := 100.0


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	_barras.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_barras.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_barras.draw.connect(_dibujar)
	add_child(_barras)
	controles = _crear_controles()
	controles.o = o
	add_child(controles)
	controles.pausa.connect(abrir_pausa)
	controles.evoluciona.connect(abrir_evolucion)
	_velo = ColorRect.new()
	_velo.color = Color(Interfaz.NOCHE, 0.72)
	_velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_velo.visible = false
	add_child(_velo)
	o.zona_nueva.connect(_en_zona)
	o.generacion_lista.connect(func(): avisar("Estás listo para evolucionar"))
	o.fuente_tocada.connect(_en_fuente)
	o.murio.connect(_al_morir)
	o.primera_vez.connect(_primera)
	controles.margen = Interfaz.margenes(o.get_viewport_rect().size)
	_al_empezar()


# --- Lo que cambia en la tierra (ver hud_tierra.gd) ---
func _crear_controles() -> Controles:
	return Controles.new()


func _al_empezar() -> void:
	if Especie.terminada and Especie.etapa == "mar":
		avisar("Tu especie ya puede salir a la tierra: ábrelo en la pausa", 7.0)
	if Especie.generacion == 1 and Especie.avance < 1.0:
		avisar("Come lo que brilla y a los más chicos que tú", 6.0)


func _nombre_zona(z: int) -> String:
	return Datos.ZONAS[z]["nombre"]


## Lo que va debajo de las barras. `x` es el margen izquierdo.
func _extras(x: float) -> void:
	Interfaz.texto(_barras, Vector2(x, 36), "Gen %d" % Especie.generacion, Interfaz.SUAVE)
	for z in 4:
		_cuadrito(Vector2(x + 32 + z * 9, 30), Datos.DONES[Datos.ZONAS[z]["don"]]["color"], Especie.fuentes[z])


func _cuadrito(p: Vector2, c: Color, lleno: bool) -> void:
	_barras.draw_rect(Rect2(p - Vector2(1, 1), Vector2(7, 7)), Interfaz.NOCHE)
	_barras.draw_rect(Rect2(p, Vector2(5, 5)), c if lleno else Color("26304f"))


func _process(delta: float) -> void:
	_vida_v = lerpf(_vida_v, Especie.vida, 1.0 - exp(-delta * 8.0))
	if not get_tree().paused:
		_aviso_t -= delta
		_zona_t -= delta
	_barras.visible = not _velo.visible
	controles.visible = not _velo.visible
	_barras.queue_redraw()


func avisar(t: String, dura := 3.5) -> void:
	_aviso = t
	_aviso_t = dura


func _primera(clave: String) -> void:
	if _vistos.has(clave) or (Especie.generacion > 2 and not clave in ["antiguo", "alfa"]):
		return
	_vistos[clave] = true
	match clave:
		"peligro": avisar("¡Te persiguen! Impúlsate para escapar", 4.5)
		"presa": avisar("Punto verde: te lo puedes comer", 4.0)
		"alfa": avisar("Hay un alfa cerca: ojos rojos, siempre más grande que tú", 5.0)
		"antiguo": avisar("Algo enorme se mueve en lo profundo", 5.0)


func _en_zona(z: int) -> void:
	_zona = _nombre_zona(z)
	_zona_t = 3.6


func _al_morir() -> void:
	await get_tree().create_timer(1.3).timeout
	abrir_muerte()


# --- Barras ---
func _dibujar() -> void:
	var v := _barras.size
	var x := 8.0 + controles.margen.x
	var ancho := 74.0
	_barra(Vector2(x, 7), ancho, _vida_v / Especie.vida_max(), Color("ff6b7d") if _vida_v < Especie.vida_max() * 0.3 else Color("ffe08a"), "LUZ")
	_barra(Vector2(x, 18), ancho, Especie.avance / Especie.meta(), Interfaz.ACENTO, "CRECER")
	_extras(x)
	if o.viva:
		_flecha(v)
	if _zona_t > 0.0:
		var a := minf(minf(_zona_t, 3.6 - _zona_t) * 2.0, 1.0)
		Interfaz.texto(_barras, Vector2(v.x * 0.5, 44), _zona, Color(Interfaz.TINTA, a), HORIZONTAL_ALIGNMENT_CENTER, 16)
	elif _aviso_t > 0.0:
		Interfaz.texto(_barras, Vector2(v.x * 0.5, 44), _aviso, Color(Interfaz.TINTA, minf(_aviso_t * 2.0, 1.0)), HORIZONTAL_ALIGNMENT_CENTER)
	if Especie.vida < Especie.vida_max() * 0.3 and o.viva and int(o.tiempo * 3.0) % 2 == 0:
		for k in 2:
			_barras.draw_rect(Rect2(Vector2(k, k), v - Vector2(k, k) * 2.0), Color(1.0, 0.35, 0.4, 0.5), false, 1.0)


func _barra(p: Vector2, w: float, t: float, c: Color, nombre: String) -> void:
	_barras.draw_rect(Rect2(p - Vector2(1, 1), Vector2(w + 2, 9)), Interfaz.NOCHE)
	_barras.draw_rect(Rect2(p, Vector2(w, 7)), Color("1b2546"))
	var l := roundf(w * clampf(t, 0.0, 1.0))
	if l > 0:
		_barras.draw_rect(Rect2(p, Vector2(l, 7)), c)
		_barras.draw_rect(Rect2(p + Vector2(0, 5), Vector2(l, 2)), c.darkened(0.22))
		_barras.draw_rect(Rect2(p, Vector2(l, 1)), c.lightened(0.4))
	Interfaz.texto(_barras, p + Vector2(w + 4, 7), nombre, Interfaz.SUAVE)


func _flecha(v: Vector2) -> void:
	var f := o.flecha()
	if not f.is_empty():
		_punta(v, f["u"], f["c"])


func _punta(v: Vector2, u: Vector2, c: Color, lejos := 34.0) -> void:
	if u == Vector2.ZERO:
		return
	var p := o.pos - o.cam + u * (lejos + o.radio + sin(o.tiempo * 4.0) * 1.5)
	p = p.clamp(Vector2(12, 12), v - Vector2(12, 12))
	var l := u.orthogonal()
	Cuerpo.tri(_barras, p + u * 7.0, p - u * 3.5 + l * 5.5, p - u * 3.5 - l * 5.5, Color(Interfaz.NOCHE, 0.9))
	Cuerpo.tri(_barras, p + u * 5.0, p - u * 2.0 + l * 3.5, p - u * 2.0 - l * 3.5, c)


# --- Ventanas ---
func abierta() -> bool:
	return _ventana != null


func cerrar() -> void:
	if _ventana:
		_ventana.queue_free()
		_ventana = null
	_velo.visible = false
	get_tree().paused = false


func _abrir(separacion := 6) -> VBoxContainer:
	if _ventana:
		_ventana.queue_free()
	controles.soltar_todo()
	get_tree().paused = true
	_velo.visible = true
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", separacion)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_child(v)
	_ventana = c
	return v


func _fila(v: Container, botones: Array) -> void:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 8)
	for b in botones:
		h.add_child(b)
	v.add_child(h)


func abrir_evolucion() -> void:
	if not o.lista or abierta():
		return
	var ops := Especie.opciones()
	if ops.is_empty():                       # Ya tiene todo: solo crece
		o.evolucionar({"mutacion": "", "costumbre": ""})
		return
	var v := _abrir(3)
	v.add_child(Interfaz.rotulo("Nace la generación %d" % (Especie.generacion + 1), Interfaz.ACENTO, 16))
	v.add_child(Interfaz.rotulo("Tu forma de vivir decidió qué puede cambiar. Elige una:", Interfaz.SUAVE))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)
	for op in ops:
		h.add_child(_tarjeta(op))


func _tarjeta(op: Dictionary) -> Control:
	var m: Dictionary = Datos.MUTACIONES[op["mutacion"]]
	var niv := Especie.nivel(op["mutacion"])
	var b := Interfaz.boton("", func(): _elegir(op))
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
	c.add_child(Demostracion.crear(op["mutacion"], Especie.genes, Especie.genes_con(op), Vector2(92, 54)))
	c.add_child(Interfaz.rotulo(m["nombre"] + ("" if niv == 0 else " " + "I".repeat(niv + 1)), Interfaz.TINTA))
	c.add_child(Interfaz.rotulo(m["efecto"], Interfaz.ACENTO, 8, true, 90))
	var r := Interfaz.rotulo(Especie.porque(op["costumbre"]), Interfaz.SUAVE, 8, true, 90)
	r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	c.add_child(r)
	for n in c.get_children():
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _elegir(op: Dictionary) -> void:
	cerrar()
	o.evolucionar(op)
	if Especie.etapa_completa():
		Especie.completar_etapa()
		await get_tree().create_timer(1.6).timeout
		abrir_final()
	else:
		avisar("Ahora eres " + Especie.nombre(), 4.0)


func _en_fuente(z: int) -> void:
	var d: String = Datos.ZONAS[z]["don"]
	if Especie.don == d:
		return
	var v := _abrir()
	var dt: Dictionary = Datos.DONES[d]
	v.add_child(Interfaz.rotulo("Fuente: " + Datos.ZONAS[z]["nombre"], Interfaz.SUAVE))
	v.add_child(_centrado(Demostracion.crear(d, Especie.genes, Especie.genes, Vector2(140, 56))))
	v.add_child(Interfaz.rotulo(dt["nombre"], dt["color"], 16))
	v.add_child(Interfaz.rotulo(dt["efecto"]))
	if Especie.don == "":
		_fila(v, [Interfaz.boton("Aceptar el don", func(): _tomar(d), true, 96)])
	else:
		v.add_child(Interfaz.rotulo("Tu especie solo puede tener uno. Ahora tiene: " + Datos.DONES[Especie.don]["nombre"], Interfaz.SUAVE))
		_fila(v, [Interfaz.boton("Conservar " + Datos.DONES[Especie.don]["nombre"], cerrar, false, 110), Interfaz.boton("Cambiar", func(): _tomar(d), true, 64)])


func _tomar(d: String) -> void:
	Especie.don = d
	o.espera_don = 0.0
	Especie.guardar()
	cerrar()
	avisar(Datos.DONES[d]["nombre"] + ": úsalo con el botón nuevo")


func abrir_muerte() -> void:
	var v := _abrir()
	v.add_child(Interfaz.rotulo("Tu luz se apagó", Color("ff8f9c"), 16))
	v.add_child(Interfaz.rotulo("El linaje sigue desde la última fuente. Pierdes la mitad de lo crecido.", Interfaz.SUAVE))
	_fila(v, [
		Interfaz.boton("Salir", _al_menu, false, 60),
		Interfaz.boton("Renacer", func():
			cerrar()
			o.renacer(), true, 80)])


func abrir_pausa() -> void:
	if abierta():
		return
	Especie.guardar()
	var v := _abrir()
	v.add_child(Interfaz.rotulo(Especie.nombre(), Interfaz.ACENTO, 16))
	v.add_child(_centrado(Retrato.crear(Especie.genes, maxf(Especie.radio(), 7.0), Vector2(120, 44))))
	_fila(v, [Interfaz.boton("Ver linaje", _ver_linaje, false, 70), Interfaz.boton("Seguir", cerrar, true, 70), Interfaz.boton("Salir", _al_menu, false, 70)])
	if Especie.etapa == "mar" and Especie.terminada:
		_fila(v, [Interfaz.boton("Salir a la tierra", a_tierra, true, 110)])
	if Especie.etapa == "tierra" and Especie.tierra_completa:
		_fila(v, [Interfaz.boton("Fundar la tribu", a_tribu, true, 110)])
	_fila(v, [_interruptor("Sonido", "sonido"), _interruptor("Música", "musica"), _interruptor("Vibrar", "vibrar")])


func _centrado(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return c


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


func abrir_final() -> void:
	var v := _abrir(5)
	Sonido.tocar("fuente")
	v.add_child(Interfaz.rotulo("Tu especie está lista para salir del mar", Interfaz.ACENTO, 16, true, 280))
	v.add_child(_centrado(Retrato.crear(Especie.genes, Especie.radio(), Vector2(150, 52))))
	v.add_child(Interfaz.rotulo(Especie.nombre()))
	var t := Especie.totales
	v.add_child(Interfaz.rotulo("%d generaciones · %d presas · %d brotes · %d escapes" % [Especie.generacion, t["caza"], t["pasto"], t["huida"]], Interfaz.SUAVE))
	v.add_child(Interfaz.rotulo("Le están saliendo patas. Puedes irte ahora o después, desde la pausa.", Interfaz.SUAVE))
	_fila(v, [Interfaz.boton("Seguir nadando", cerrar, false, 90), Interfaz.boton("Salir a la tierra", a_tierra, true, 100)])


func a_tribu() -> void:
	(o as Tierra)._apuntar_manada()
	Especie.fundar_tribu()
	get_tree().paused = false
	get_tree().change_scene_to_file(Especie.escena())


func a_tierra() -> void:
	Especie.salir_a_tierra()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://escenas/tierra.tscn")


func _al_menu() -> void:
	if not o.viva:
		o.renacer()
	Especie.guardar()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://escenas/menu.tscn")


func _notification(que: int) -> void:
	if que == NOTIFICATION_WM_GO_BACK_REQUEST and o and o.viva:
		if abierta():
			return
		abrir_pausa()
	elif que == NOTIFICATION_APPLICATION_PAUSED and o and o.viva and not abierta():
		abrir_pausa()
