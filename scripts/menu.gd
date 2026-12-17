extends Control
## Portada: continuar, empezar otra especie y ver el linaje.

var _mat: ShaderMaterial
var _t := 0.0
var _p := Vector2(1600, 420)
var _ser: Retrato


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var mundo := Mundo.new(Especie.semilla if Especie.hay_especie else 4)
	var f := ColorRect.new()
	f.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	f.mouse_filter = MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://sombreadores/mar.gdshader")
	_mat.set_shader_parameter("mapa", mundo.textura)
	_mat.set_shader_parameter("ruido", Oceano.ruido_fondo())
	Oceano.poner_paleta(_mat)
	f.material = _mat
	add_child(f)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 5)
	add_child(v)
	var t := Interfaz.rotulo("LINAJE", Interfaz.TINTA, 32)
	t.add_theme_constant_override("outline_size", 8)
	t.add_theme_color_override("font_outline_color", Interfaz.NOCHE)
	v.add_child(t)
	var g: Dictionary = Especie.genes if Especie.hay_especie else {"seg": 8, "perfil": 0, "tono": 0.49, "tono2": 0.15, "aletas": 2, "linterna": 1, "filtros": 1}
	_ser = Retrato.crear(g, 8.0, Vector2(130, 46), false)
	_ser.size_flags_horizontal = SIZE_SHRINK_CENTER
	v.add_child(_ser)
	var s := Interfaz.rotulo("%s · generación %d" % [Especie.nombre(), Especie.generacion] if Especie.hay_especie else "Lo que haces decide en qué te conviertes")
	s.add_theme_constant_override("outline_size", 4)
	s.add_theme_color_override("font_outline_color", Interfaz.NOCHE)
	v.add_child(s)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	if Especie.hay_especie:
		h.add_child(Interfaz.boton("Ver linaje", _linaje, false, 74))
		h.add_child(Interfaz.boton("Continuar", _jugar, true, 84))
		var b := Interfaz.boton("Otra especie", Callable(), false, 74)
		for c in b.pressed.get_connections():
			b.pressed.disconnect(c["callable"])
		b.pressed.connect(_otra.bind(b))
		h.add_child(b)
		if Especie.etapa == "mar" and Especie.terminada:
			var t2 := Interfaz.boton("Salir a la tierra", func():
				Especie.salir_a_tierra()
				_jugar(), true, 120)
			t2.size_flags_horizontal = SIZE_SHRINK_CENTER
			v.add_child(t2)
		elif Especie.etapa == "tierra" and Especie.tierra_completa:
			var t3 := Interfaz.boton("Fundar la tribu", func():
				Especie.fundar_tribu()
				_jugar(), true, 120)
			t3.size_flags_horizontal = SIZE_SHRINK_CENTER
			v.add_child(t3)
		elif Especie.etapa == "tribu" and Especie.tribu_completa:
			var t5 := Interfaz.boton("Levantar la ciudad", func():
				Especie.fundar_ciudad()
				_jugar(), true, 120)
			t5.size_flags_horizontal = SIZE_SHRINK_CENTER
			v.add_child(t5)
		elif Especie.etapa == "ciudad" and Especie.nacion_completa:
			var t6 := Interfaz.boton("Despegar al espacio", func():
				Especie.despegar()
				_jugar(), true, 120)
			t6.size_flags_horizontal = SIZE_SHRINK_CENTER
			v.add_child(t6)
		if Especie.etapa != "espacio" and not (Especie.etapa == "ciudad" and Especie.nacion_completa) and not (Especie.etapa == "mar" and Especie.terminada) and not (Especie.etapa == "tierra" and Especie.tierra_completa) and not (Especie.etapa == "tribu" and Especie.tribu_completa):
			# Solo mientras es prototipo: quitar antes de publicar
			var t4 := Interfaz.boton({"mar": "Saltar a la tierra", "tierra": "Saltar a la tribu", "tribu": "Saltar a la ciudad", "ciudad": "Saltar al espacio"}[Especie.etapa], Callable(), false, 120)
			for c in t4.pressed.get_connections():
				t4.pressed.disconnect(c["callable"])
			t4.pressed.connect(_saltar.bind(t4))
			t4.size_flags_horizontal = SIZE_SHRINK_CENTER
			v.add_child(t4)
	else:
		h.add_child(Interfaz.boton("Empezar", _nueva, true, 96))
	Sonido.musica("mar")


func _process(delta: float) -> void:
	_t += delta
	var v := size
	_p = Vector2(1600 + sin(_t * 0.05) * 700.0, 470 + sin(_t * 0.07) * 230.0)
	_mat.set_shader_parameter("tam", v)
	_mat.set_shader_parameter("cam", (_p - v * 0.5).round())
	_mat.set_shader_parameter("jugador", _p - Vector2(0, 12))
	_mat.set_shader_parameter("vision", 130.0)
	_mat.set_shader_parameter("tiempo", _t)


func _jugar() -> void:
	get_tree().change_scene_to_file(Especie.escena())


func _nueva() -> void:
	Especie.nueva()
	_jugar()


## Pide un segundo toque antes de borrar a la especie actual.
func _otra(b: Button) -> void:
	Sonido.tocar("toque")
	if b.has_meta("seguro"):
		_nueva()
		return
	b.set_meta("seguro", true)
	b.text = "¿Borrar esta?"
	b.add_theme_color_override("font_color", Color("ff8f9c"))
	b.add_theme_color_override("font_hover_color", Color("ff8f9c"))
	await get_tree().create_timer(3.0).timeout
	if is_instance_valid(b):
		b.remove_meta("seguro")
		b.text = "Otra especie"
		b.add_theme_color_override("font_color", Interfaz.TINTA)
		b.add_theme_color_override("font_hover_color", Interfaz.TINTA)


func _saltar(b: Button) -> void:
	Sonido.tocar("toque")
	if b.has_meta("seguro"):
		Especie.saltar_etapa()
		_jugar()
		return
	b.set_meta("seguro", true)
	b.text = "¿Seguro? No se regresa"


func _linaje() -> void:
	var l := VistaLinaje.new()
	add_child(l)
	l.cerrar.connect(l.queue_free)


func _notification(que: int) -> void:
	if que == NOTIFICATION_WM_GO_BACK_REQUEST:
		get_tree().quit()
