class_name VistaLinaje
extends PanelContainer
## La historia de la especie: un retrato por generación, del primero al actual.

signal cerrar


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_theme_stylebox_override("panel", Interfaz.caja(Interfaz.FONDO, Interfaz.FONDO, 8))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	add_child(v)
	var arriba := HBoxContainer.new()
	v.add_child(arriba)
	var t := Interfaz.rotulo("Linaje de " + Especie.nombre(), Interfaz.ACENTO, 8, false)
	t.size_flags_horizontal = SIZE_EXPAND_FILL
	arriba.add_child(t)
	arriba.add_child(Interfaz.boton("Cerrar", func(): cerrar.emit(), false, 48))
	var s := ScrollContainer.new()
	s.size_flags_vertical = SIZE_EXPAND_FILL
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	v.add_child(s)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	s.add_child(h)
	for a in Especie.ancestros:
		var c := VBoxContainer.new()
		c.custom_minimum_size.x = 92
		c.add_theme_constant_override("separation", 3)
		h.add_child(c)
		c.add_child(Interfaz.rotulo("Quien te sembró", Color("c9a8ff")))
		c.add_child(Retrato.crear(a["genes"], a["radio"], Vector2(92, 58)))
		c.add_child(Interfaz.rotulo(a["nombre"], Interfaz.TINTA, 8, true, 92))
		if a.get("regalo", "") != "":
			c.add_child(Interfaz.rotulo("Su regalo: " + Datos.MUTACIONES[a["regalo"]]["nombre"], Interfaz.SUAVE, 8, true, 92))
	for i in Especie.historia.size():
		var e: Dictionary = Especie.historia[i]
		var c := VBoxContainer.new()
		c.custom_minimum_size.x = 92
		c.add_theme_constant_override("separation", 3)
		h.add_child(c)
		c.add_child(Interfaz.rotulo("Generación %d" % (i + 1), Interfaz.SUAVE))
		c.add_child(Retrato.crear(e["genes"], e["radio"], Vector2(92, 58)))
		var m: String = e["mutacion"]
		c.add_child(Interfaz.rotulo(Datos.MUTACIONES[m]["nombre"] if m != "" else ("El origen" if i == 0 else ("Primeras patas" if e["porque"].begins_with("Salió") else ("La tribu" if e["porque"].begins_with("Se juntó") else ("La ciudad" if e["porque"].begins_with("Levantó") else ("El vuelo" if e["porque"].begins_with("Su mundo") else "Más grande"))))), Interfaz.TINTA, 8, true, 92))
		if e["porque"] != "":
			c.add_child(Interfaz.rotulo(e["porque"], Interfaz.SUAVE, 8, true, 92))
