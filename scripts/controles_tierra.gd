class_name ControlesTierra
extends Controles
## Palanca y cuatro botones: saltar, morder, cantar y el don.

const R_SALTO := 20.0
const R_MORDER := 16.0
const R_CANTAR := 15.0
const R_DON_T := 12.0

var _dedo_salto := -1


func p_salto() -> Vector2:
	return Vector2(size.x - 32 - margen.y, size.y - 30)

func p_morder() -> Vector2:
	return Vector2(size.x - 74 - margen.y, size.y - 22)

func p_cantar() -> Vector2:
	return Vector2(size.x - 24 - margen.y, size.y - 71)

func p_don() -> Vector2:
	return Vector2(size.x - 62 - margen.y, size.y - 58)


func soltar_todo() -> void:
	_dedo_palanca = -1
	_dedo_salto = -1
	o.entrada = Vector2.ZERO
	o.boton_salto = false


func _input(ev: InputEvent) -> void:
	super._input(ev)
	if ev is InputEventScreenTouch and not ev.pressed and ev.index == _dedo_salto:
		_dedo_salto = -1


func _tocar(i: int, p: Vector2) -> void:
	if r_pausa().grow(5).has_point(p):
		pausa.emit()
		return
	if o.lista and r_evoluciona().grow(4).has_point(p):
		evoluciona.emit()
		return
	if p.x < size.x * 0.5:
		if _dedo_palanca < 0:
			_dedo_palanca = i
			_centro = p
			_punta = p
		return
	# El botón más cercano, para que un dedo impreciso no falle
	var l := [[p_salto(), R_SALTO + 8.0, 0], [p_morder(), R_MORDER + 7.0, 1], [p_cantar(), R_CANTAR + 7.0, 2]]
	if Especie.don != "":
		l.append([p_don(), R_DON_T + 5.0, 3])
	var mejor := -1
	var d := 1.0
	for b in l:
		var t: float = p.distance_to(b[0]) / b[1]
		if t < d:
			d = t
			mejor = b[2]
	match mejor:
		0: _dedo_salto = i
		1: o.morder()
		2: o.cantar()
		3: o.usar_don()


func _process(_d: float) -> void:
	if not get_tree().paused and o.viva and not o.has_meta("bot"):
		var v := Vector2.ZERO
		if _dedo_palanca >= 0:
			v = (_punta - _centro) / (R_PALANCA * 0.7)
			if absf(v.x) < 0.2:
				v.x = 0.0
		var t := Vector2(
			float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
			float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)))
		if t != Vector2.ZERO:
			v = t
		o.entrada = v.limit_length(1.0)
		o.boton_salto = _dedo_salto >= 0 or Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)
	queue_redraw()


func _unhandled_key_input(ev: InputEvent) -> void:
	if not ev.pressed or ev.echo or get_tree().paused or not o.viva:
		return
	match ev.physical_keycode:
		KEY_J, KEY_K: o.morder()
		KEY_L: o.cantar()
		_: super._unhandled_key_input(ev)


func _boton(p: Vector2, r: float, parte: float, c: Color, oprimido := false) -> void:
	Cuerpo.disco(self, p, r, Color(c, 0.75) if oprimido else Color(Interfaz.NOCHE, 0.55))
	_aro(p, r, Color(Interfaz.LINEA, 0.9))
	_arco(p, r, parte, c)


func _draw() -> void:
	if not o.viva:
		return
	if _dedo_palanca >= 0:
		_aro(_centro, R_PALANCA, Color(Interfaz.TINTA, 0.35))
		Cuerpo.disco(self, _centro + (_punta - _centro).limit_length(R_PALANCA), 9.0, Color(Interfaz.TINTA, 0.55))
	elif o.tiempo < 12.0:
		var c := Vector2(52 + margen.x, size.y - 46)
		_aro(c, R_PALANCA, Color(Interfaz.TINTA, 0.22))
		Cuerpo.disco(self, c, 9.0, Color(Interfaz.TINTA, 0.25))
	# Saltar
	var p := p_salto()
	_boton(p, R_SALTO, 1.0, Interfaz.ACENTO, o.boton_salto)
	var c1 := Interfaz.NOCHE if o.boton_salto else Interfaz.TINTA
	for k in 2:
		for x in 7:
			for s in [-1.0, 1.0]:
				draw_rect(Rect2((p + Vector2(x * s - (1.0 if s < 0.0 else 0.0), x - 7 + k * 7)).round(), Vector2(1, 3)), c1)
	# Morder: dos filas de dientes
	p = p_morder()
	_boton(p, R_MORDER, 1.0 - maxf(o._espera_morder, 0.0) / 0.4, Color("ff9c8a"))
	var abre := 2.0 if o._espera_morder <= 0.0 else 0.0
	for s in [-1.0, 1.0]:
		draw_rect(Rect2((p + Vector2(-9, -8 - abre if s < 0.0 else 6 + abre)).round(), Vector2(18, 2)), Interfaz.TINTA)
		for k in 3:
			for y in 5:                      # Cada diente se angosta hacia la punta
				var m := 3 - int(y * 0.6)
				draw_rect(Rect2((p + Vector2(-6 + k * 6 - m, (-6 - abre + y) if s < 0.0 else (5 + abre - y))).round(), Vector2(m * 2, 1)), Interfaz.TINTA)
	# Cantar: se enciende cuando es buen momento
	p = p_cantar()
	var e: Bestia = o.por_convencer(105.0)
	var bien: bool = (e != null and e.brilla()) or o.arbol_dormido() >= 0
	_boton(p, R_CANTAR, 1.0, Color("ffa8e0") if e or bien else Color("8a6f9c"), bien)
	var cn := Interfaz.NOCHE if bien else Interfaz.TINTA
	draw_rect(Rect2((p + Vector2(0, -8)).round(), Vector2(2, 12)), cn)
	draw_rect(Rect2((p + Vector2(0, -8)).round(), Vector2(6, 2)), cn)
	draw_rect(Rect2((p + Vector2(4, -7)).round(), Vector2(2, 4)), cn)
	Cuerpo.disco(self, p + Vector2(-1.5, 4.5), 3.0, cn)
	# Don
	if Especie.don != "":
		p = p_don()
		var dt: Dictionary = Datos.DONES[Especie.don]
		var listo: bool = o.espera_don <= 0.0
		_boton(p, R_DON_T, 1.0 if listo else 1.0 - o.espera_don / dt["espera"], dt["color"])
		dibujar_don(self, p, Especie.don, Color(dt["color"], 1.0 if listo else 0.35))
	_dibujar_fijos()
