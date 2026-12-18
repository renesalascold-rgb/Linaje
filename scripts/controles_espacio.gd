class_name ControlesEspacio
extends Control
## Palanca a la izquierda; disparo, impulso y don a la derecha. Atiende varios dedos a la vez.

signal pausa
signal mapa

const R_PALANCA := 26.0
const R_TIRO := 20.0
const R_IMPULSO := 14.0
const R_DON := 14.0

var o: Espacio
var margen := Vector2.ZERO
var _dedo_palanca := -1
var _centro := Vector2.ZERO
var _punta := Vector2.ZERO
var _dedo_tiro := -1
var _dedo_impulso := -1


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func p_tiro() -> Vector2:
	return Vector2(size.x - 32 - margen.y, size.y - 32)

func p_impulso() -> Vector2:
	return Vector2(size.x - 74 - margen.y, size.y - 20)

func p_don() -> Vector2:
	return Vector2(size.x - 70 - margen.y, size.y - 55)

func r_pausa() -> Rect2:
	return Rect2(size.x - 26 - margen.y, 4, 22, 22)

func r_mapa() -> Rect2:
	return Rect2(size.x - 76 - margen.y, 4, 47, 22)

func r_bajar() -> Rect2:
	var w := maxf(Interfaz.fuente.get_string_size(_texto_bajar(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 18.0, 64.0)
	return Rect2(roundf(size.x * 0.5 - w * 0.5), size.y - 30, w, 24)


func _texto_bajar() -> String:
	if o.cerca < 0:
		return ""
	var p: Dictionary = o.g.estrellas[o.g.aqui]["planetas"][o.cerca]
	if p["pueblo"] >= 0:
		return "BAJAR CON " + DatosEspacio.PUEBLOS[p["pueblo"]]["corto"].to_upper()
	return "BAJAR A TU MUNDO" if not p["colonia"].is_empty() else "BAJAR"


func soltar_todo() -> void:
	_dedo_palanca = -1
	_dedo_tiro = -1
	_dedo_impulso = -1
	o.v.entrada = Vector2.ZERO
	o.v.fuego = false
	o.v.impulso = false


func _activo() -> bool:
	return not get_tree().paused and o.estado == "vuelo" and o.viva and not o.congelado


func _input(ev: InputEvent) -> void:
	if not _activo():
		return
	if ev is InputEventScreenTouch:
		if ev.pressed:
			_tocar(ev.index, ev.position)
		else:
			if ev.index == _dedo_palanca:
				_dedo_palanca = -1
			if ev.index == _dedo_tiro:
				_dedo_tiro = -1
			if ev.index == _dedo_impulso:
				_dedo_impulso = -1
	elif ev is InputEventScreenDrag and ev.index == _dedo_palanca:
		_punta = ev.position
		if _punta.distance_to(_centro) > R_PALANCA:
			_centro = _punta - (_punta - _centro).limit_length(R_PALANCA)


func _tocar(i: int, p: Vector2) -> void:
	if r_pausa().grow(3).has_point(p):
		pausa.emit()
	elif r_mapa().grow(3).has_point(p):
		mapa.emit()
	elif o.panel.toca_recursos(p):
		o.panel.abrir_recursos()
	elif o.panel.toca_tarjeta(p):
		return
	elif o.cerca >= 0 and r_bajar().grow(4).has_point(p):
		o.bajar(o.cerca)
	elif p.distance_to(p_tiro()) < R_TIRO + 8.0:
		_dedo_tiro = i
	elif Especie.don != "" and p.distance_to(p_don()) < R_DON + 6.0:
		o.usar_don()
	elif p.distance_to(p_impulso()) < R_IMPULSO + 7.0:
		_dedo_impulso = i
	elif p.x < size.x * 0.55 and _dedo_palanca < 0:
		_dedo_palanca = i
		_centro = p
		_punta = p


func _process(_d: float) -> void:
	if _activo() and not o.has_meta("bot"):
		var m := Vector2.ZERO
		if _dedo_palanca >= 0:
			m = (_punta - _centro) / (R_PALANCA * 0.75)
			if m.length() < 0.18:
				m = Vector2.ZERO
		var t := Vector2(
			float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
			float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
		if t != Vector2.ZERO:
			m = t
		o.v.entrada = m.limit_length(1.0)
		o.v.fuego = _dedo_tiro >= 0 or Input.is_physical_key_pressed(KEY_SPACE)
		o.v.impulso = _dedo_impulso >= 0 or Input.is_physical_key_pressed(KEY_SHIFT)
	queue_redraw()


func _unhandled_key_input(ev: InputEvent) -> void:
	if not ev.pressed or ev.echo or not _activo():
		return
	match ev.physical_keycode:
		KEY_E: o.usar_don()
		KEY_Q, KEY_ENTER: o.bajar(o.cerca)
		KEY_M, KEY_TAB: mapa.emit()
		KEY_ESCAPE, KEY_P: pausa.emit()


func _draw() -> void:
	if o.estado != "vuelo" or not o.viva or o.congelado:
		return
	if _dedo_palanca >= 0:
		_arco(_centro, R_PALANCA, 1.0, Color(Interfaz.TINTA, 0.35))
		Cuerpo.disco(self, _centro + (_punta - _centro).limit_length(R_PALANCA), 9.0, Color(Interfaz.TINTA, 0.55))
	elif o.v.tiempo < 12.0:
		var c := Vector2(52 + margen.x, size.y - 46)
		_arco(c, R_PALANCA, 1.0, Color(Interfaz.TINTA, 0.22))
		Cuerpo.disco(self, c, 9.0, Color(Interfaz.TINTA, 0.25))
	# Disparo
	var p := p_tiro()
	Cuerpo.disco(self, p, R_TIRO, Color(Interfaz.NOCHE, 0.55))
	_arco(p, R_TIRO, 1.0, Color("ff8f9c") if o.v.pelea else Interfaz.LINEA)
	if o.v.fuego:
		Cuerpo.disco(self, p, R_TIRO - 4, Color("ff8f9c"))
	Interfaz.icono(self, p - Vector2(8, 8), "mira", 2.0)
	# Impulso, con la luz que queda alrededor
	p = p_impulso()
	Cuerpo.disco(self, p, R_IMPULSO, Color(Interfaz.NOCHE, 0.55))
	_arco(p, R_IMPULSO, 1.0, Color(Interfaz.LINEA, 0.9))
	if o.v.impulso:
		Cuerpo.disco(self, p, R_IMPULSO - 3, Interfaz.ACENTO)
	for k in 2:
		for y in 4:
			var c1 := Interfaz.NOCHE if o.v.impulso else Interfaz.TINTA
			draw_rect(Rect2(p.x - 5 + k * 5 + y, roundf(p.y - 4 + y), 2, 1), c1)
			draw_rect(Rect2(p.x - 5 + k * 5 + y, roundf(p.y + 3 - y), 2, 1), c1)
	# Don
	if Especie.don != "":
		var d := p_don()
		var dt: Dictionary = Datos.DONES[Especie.don]
		var listo: bool = o.v.espera_don <= 0.0
		Cuerpo.disco(self, d, R_DON, Color(Interfaz.NOCHE, 0.55))
		_arco(d, R_DON, 1.0, Color(Interfaz.LINEA, 0.9))
		_arco(d, R_DON, 1.0 if listo else 1.0 - o.v.espera_don / dt["espera"], dt["color"])
		Controles.dibujar_don(self, d, Especie.don, Color(dt["color"], 1.0 if listo else 0.35))
	# Pausa y mapa
	var r := r_pausa()
	draw_rect(r, Color(Interfaz.NOCHE, 0.6))
	draw_rect(Rect2(r.position + Vector2(7, 6), Vector2(3, 10)), Interfaz.TINTA)
	draw_rect(Rect2(r.position + Vector2(12, 6), Vector2(3, 10)), Interfaz.TINTA)
	r = r_mapa()
	var llama: bool = o.objetivo().has("s") and not o.v.pelea and int(o.tiempo * 2.0) % 2 == 0
	draw_rect(r, Color("c9a8ff") if llama else Interfaz.LINEA)
	draw_rect(r.grow(-1), Color(Interfaz.PANEL, 1.0))
	Interfaz.icono(self, r.position + Vector2(6, 7), "mapa")
	Interfaz.texto(self, r.position + Vector2(18, 14), "Mapa")
	if o.cerca >= 0:
		r = r_bajar()
		draw_rect(r.grow(1 + int(o.tiempo * 3.0) % 2), Color(Interfaz.ACENTO, 0.45))
		draw_rect(r, Interfaz.ACENTO)
		var t := _texto_bajar()
		var w := Interfaz.fuente.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		draw_string(Interfaz.fuente, (r.get_center() + Vector2(-w * 0.5, 3)).round(), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Interfaz.NOCHE)


func _arco(c: Vector2, r: float, parte: float, col: Color) -> void:
	var n := int(r * 4.5)
	for i in int(n * clampf(parte, 0.0, 1.0)):
		draw_rect(Rect2((c + Vector2.from_angle(-PI * 0.5 + TAU * i / n) * r).floor(), Vector2(2, 2)), col)
