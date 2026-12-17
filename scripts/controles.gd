class_name Controles
extends Control
## Palanca flotante y botones con varios dedos a la vez. `Button` solo atiende un dedo, por eso no se usa aquí.

signal pausa
signal evoluciona

const R_PALANCA := 26.0
const R_IMPULSO := 19.0
const R_DON := 15.0

var o                                 ## La Partida: Oceano o Tierra
var margen := Vector2.ZERO
var _dedo_palanca := -1
var _centro := Vector2.ZERO
var _punta := Vector2.ZERO
var _dedo_impulso := -1


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func p_impulso() -> Vector2:
	return Vector2(size.x - 34 - margen.y, size.y - 32)

func p_don() -> Vector2:
	return Vector2(size.x - 76 - margen.y, size.y - 22)

func r_pausa() -> Rect2:
	return Rect2(size.x - 26 - margen.y, 4, 22, 20)

func r_evoluciona() -> Rect2:
	return Rect2(size.x * 0.5 - 48, size.y - 30, 96, 24)


func soltar_todo() -> void:
	_dedo_palanca = -1
	_dedo_impulso = -1
	o.entrada = Vector2.ZERO
	o.boton_impulso = false


func _input(ev: InputEvent) -> void:
	if get_tree().paused or not o.viva:
		return
	if ev is InputEventScreenTouch:
		if ev.pressed:
			_tocar(ev.index, ev.position)
		else:
			if ev.index == _dedo_palanca:
				_dedo_palanca = -1
			if ev.index == _dedo_impulso:
				_dedo_impulso = -1
	elif ev is InputEventScreenDrag and ev.index == _dedo_palanca:
		_punta = ev.position
		if _punta.distance_to(_centro) > R_PALANCA:      # La base sigue al dedo
			_centro = _punta - (_punta - _centro).limit_length(R_PALANCA)


func _tocar(i: int, p: Vector2) -> void:
	if r_pausa().grow(5).has_point(p):
		pausa.emit()
	elif o.lista and r_evoluciona().grow(4).has_point(p):
		evoluciona.emit()
	elif p.distance_to(p_impulso()) < R_IMPULSO + 9.0:
		_dedo_impulso = i
	elif Especie.don != "" and p.distance_to(p_don()) < R_DON + 7.0:
		o.usar_don()
	elif p.x < size.x * 0.55 and _dedo_palanca < 0:
		_dedo_palanca = i
		_centro = p
		_punta = p


func _process(_d: float) -> void:
	if not get_tree().paused and o.viva and not o.has_meta("bot"):
		var v := Vector2.ZERO
		if _dedo_palanca >= 0:
			v = (_punta - _centro) / (R_PALANCA * 0.75)
			if v.length() < 0.18:
				v = Vector2.ZERO
		var t := Vector2(
			float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
			float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
		if t != Vector2.ZERO:
			v = t
		o.entrada = v.limit_length(1.0)
		o.boton_impulso = _dedo_impulso >= 0 or Input.is_physical_key_pressed(KEY_SPACE)
	queue_redraw()


func _unhandled_key_input(ev: InputEvent) -> void:
	if not ev.pressed or ev.echo or get_tree().paused or not o.viva:
		return
	match ev.physical_keycode:
		KEY_E: o.usar_don()
		KEY_Q, KEY_ENTER:
			if o.lista:
				evoluciona.emit()
		KEY_ESCAPE, KEY_P: pausa.emit()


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
	# Impulso, con su aliento alrededor
	var p := p_impulso()
	Cuerpo.disco(self, p, R_IMPULSO, Color(Interfaz.NOCHE, 0.55))
	_aro(p, R_IMPULSO, Color(Interfaz.LINEA, 0.9))
	_arco(p, R_IMPULSO, o.aliento, Color("ff8f6b") if o.agotado else Interfaz.ACENTO)
	var c1 := Interfaz.NOCHE if o.impulsando else Interfaz.TINTA
	if o.impulsando:
		Cuerpo.disco(self, p, R_IMPULSO - 4, Interfaz.ACENTO)
	for k in 3:
		var x := p.x - 9 + k * 6
		for y in 5:
			draw_rect(Rect2(roundf(x + y), roundf(p.y - 5 + y), 2, 1), c1)
			draw_rect(Rect2(roundf(x + y), roundf(p.y + 4 - y), 2, 1), c1)
	# Don
	if Especie.don != "":
		var d := p_don()
		var dt: Dictionary = Datos.DONES[Especie.don]
		var listo: bool = o.espera_don <= 0.0
		Cuerpo.disco(self, d, R_DON, Color(Interfaz.NOCHE, 0.55))
		_aro(d, R_DON, Color(Interfaz.LINEA, 0.9))
		_arco(d, R_DON, 1.0 if listo else 1.0 - o.espera_don / dt["espera"], dt["color"])
		dibujar_don(self, d, Especie.don, Color(dt["color"], 1.0 if listo else 0.35))
	_dibujar_fijos()


## Pausa y el aviso para evolucionar: iguales en las dos etapas.
func _dibujar_fijos() -> void:
	var r := r_pausa()
	draw_rect(r, Color(Interfaz.NOCHE, 0.5))
	draw_rect(Rect2(r.position + Vector2(7, 5), Vector2(3, 10)), Interfaz.TINTA)
	draw_rect(Rect2(r.position + Vector2(12, 5), Vector2(3, 10)), Interfaz.TINTA)
	# Evolucionar
	if o.lista:
		var e := r_evoluciona()
		var a := int(o.tiempo * 3.0) % 2
		draw_rect(e.grow(1 + a), Color(Interfaz.ACENTO, 0.45))
		draw_rect(e, Interfaz.ACENTO)
		var t := "EVOLUCIONAR"
		var w := Interfaz.fuente.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		draw_string(Interfaz.fuente, (e.get_center() + Vector2(-w * 0.5, 3)).round(), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Interfaz.NOCHE)


func _aro(c: Vector2, r: float, col: Color) -> void:
	_arco(c, r, 1.0, col)


## Arco de pixeles, desde arriba en el sentido del reloj.
func _arco(c: Vector2, r: float, parte: float, col: Color) -> void:
	var n := int(r * 4.5)
	for i in int(n * clampf(parte, 0.0, 1.0)):
		draw_rect(Rect2((c + Vector2.from_angle(-PI * 0.5 + TAU * i / n) * r).floor(), Vector2(2, 2)), col)


static func dibujar_don(ci: CanvasItem, p: Vector2, d: String, c: Color) -> void:
	p = p.round()
	match d:
		"destello":
			for k in 8:
				var u := Vector2.from_angle(k * TAU / 8.0)
				ci.draw_line((p + u * 4.0).round(), (p + u * (9.0 if k % 2 == 0 else 7.0)).round(), c, 1.0)
			Cuerpo.disco(ci, p, 2.5, c)
		"esporas":
			for q in [Vector2(-4, 2), Vector2(4, 1), Vector2(0, -3)]:
				Cuerpo.disco(ci, p + q, 3.5, c)
			for q in [Vector2(-7, -5), Vector2(6, -6), Vector2(0, 7)]:
				Cuerpo.px(ci, p + q, c, 2.0)
		"remolino":
			for i in 26:
				var t := i / 26.0
				Cuerpo.px(ci, p + Vector2.from_angle(t * TAU * 1.8) * (1.0 + t * 8.0), c, 2.0 if t > 0.5 else 1.0)
		"descarga":
			var l := [Vector2(2, -8), Vector2(-3, 0), Vector2(1, 0), Vector2(-2, 8)]
			for i in 3:
				ci.draw_line(p + l[i], p + l[i + 1], c, 2.0)
