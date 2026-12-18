extends Node
## Hace la práctica y una defensa con toques de verdad. Sirve para grabar y para comprobar que todo se alcanza con el dedo.
## xvfb-run -a godot --fixed-fps 30 --resolution 1280x720 --write-movie /tmp/x.avi res://pruebas/video_tropas.tscn

var o: MapaNaciones
var dedo := Vector2(160, 190)
var _mano: Node2D
var _pulso := 0.0
var _abajo := false
var malos := 0


func esperar(s: float) -> void:
	for k in int(s * 30.0):
		await get_tree().process_frame


func _evento(e: InputEventMouse, p: Vector2) -> void:
	e.position = get_viewport().get_final_transform() * p
	e.global_position = e.position
	Input.parse_input_event(e)


func _boton(ap: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = ap
	_abajo = ap
	_evento(e, dedo)


func ir(p: Vector2, cuadros := 10) -> void:
	var de := dedo
	for k in cuadros:
		var q := de.lerp(p, smoothstep(0.0, 1.0, (k + 1.0) / cuadros))
		var e := InputEventMouseMotion.new()
		e.relative = (q - dedo) * get_viewport().get_final_transform().get_scale()
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if _abajo else 0
		dedo = q
		if _abajo:
			_evento(e, q)
		await get_tree().process_frame


func tocar(p: Vector2) -> void:
	await ir(p)
	_pulso = 1.0
	_boton(true)
	await esperar(0.1)
	_boton(false)
	await esperar(0.1)


func arrastrar(a: Vector2, b: Vector2) -> void:
	await ir(a)
	_boton(true)
	await esperar(0.15)
	await ir(b, 34)
	await esperar(0.9)
	_boton(false)
	await esperar(0.1)


func boton(t: String) -> void:
	var b := o.panel.buscar_boton(t)
	if not b or b.disabled:
		malos += 1
		print("No encontré el botón ", t)
		return
	var p: Vector2 = b.get_global_rect().get_center()
	if not Rect2(Vector2.ZERO, o.vista).has_point(p):
		malos += 1
		print("Fuera de la pantalla: ", t)
	await tocar(p)


func hasta(f: Callable, tope := 20.0) -> void:
	for k in int(tope * 30.0):
		if f.call():
			return
		await get_tree().process_frame
	malos += 1
	print("Nunca pasó lo esperado")


func abrir() -> void:
	if o:
		o.queue_free()
		await get_tree().process_frame
	o = load("res://escenas/naciones.tscn").instantiate()
	o.hechos["guia_tropas"] = true
	add_child(o)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(5)
	Especie.ajustes = {"sonido": false, "musica": false, "vibrar": false, "consejos": true}
	Especie.nueva(77)
	Especie.genes["pares"] = 2
	Especie.etapa = "tribu"
	Especie.tribu = {"clanes": ["aliado", "aliado", "dominado", "libre", "aliado", "aliado", "dominado"].map(func(e): return {"estado": e}), "tradiciones": {"canto": 2}}
	Especie.fundar_ciudad()
	var capa := CanvasLayer.new()
	capa.layer = 50
	add_child(capa)
	_mano = Node2D.new()
	capa.add_child(_mano)
	_mano.draw.connect(func():
		Cuerpo.disco(_mano, dedo, 5.0 + _pulso * 4.0 + (2.0 if _abajo else 0.0), Color(1, 1, 1, 0.25 + 0.3 * _pulso))
		Cuerpo.disco(_mano, dedo, 2.0, Color(1, 1, 1, 0.8)))
	MapaNaciones.practicar = true
	await abrir()
	var p := o.practica
	await esperar(2.4)
	await arrastrar(o.puesto_bandera(p.cap) + Vector2(5, 0), o.a_pantalla(o.c.lugares[p.junto]))
	await hasta(func(): return p.paso == 1)
	await esperar(1.6)
	await boton("Defender")
	await hasta(func(): return p.paso == 2, 40.0)
	await esperar(1.2)
	await tocar(o.a_pantalla(o.c.lugares[p.rival]))
	await esperar(1.0)
	await boton("Atacar")
	await hasta(func(): return p.paso == 3, 40.0)
	await esperar(2.2)
	o.panel.cerrar()
	# La partida de siempre, con una guerra
	await abrir()
	var s := o.s
	s._prox_suceso = 999.0
	s.libre = true
	var antes := 0
	while s.mes < 50.0:
		s.avanzar(0.1)
		if int(s.mes) != antes:
			antes = int(s.mes)
			s.pensar(0)
			if o.panel._cual != "":
				o.panel.cerrar()
	s.eventos.clear()
	s.marchas.clear()
	o.panel._noticias.clear()
	o.panel._aviso_t = 0.0
	o.mision = 8
	o.hechos["practica"] = true
	var a := -1
	var b := -1
	for r in s.regiones_de(0):
		for w in o.c.vecinos[r]:
			if s.reg[w]["dueno"] > 0 and b < 0:
				a = r
				b = w
	var e: int = s.reg[b]["dueno"]
	s.nac[0]["estudia"] = "banca"
	s.nac[0]["ciencia"] = 0.0
	for n in range(1, 6):
		s.nac[0]["guerra"][n] = false
		s.nac[n]["guerra"][0] = false
	for r in s.reg.size():                     # Solo las tropas de esta escena
		s.reg[r]["tropas"] = []
	s.reg[a]["tropas"] = []
	s.reg[b]["tropas"] = []
	var otra: int = o.c.vecinos[a].filter(func(r): return s.reg[r]["dueno"] == 0)[0]
	for t in ["blindado", "canon", "blindado", "blindado", "dirigible"]:
		s.reg[otra]["tropas"].append({"n": 0, "t": t, "v": DatosNaciones.VEHICULOS[t]["vida"]})
	for t in ["rodador", "blindado", "canon"]:
		s.reg[b]["tropas"].append({"n": e, "t": t, "v": DatosNaciones.VEHICULOS[t]["vida"]})
	s.nac[0]["trato"][e] = false
	s.nac[e]["trato"][0] = false
	s.nac[0]["guerra"][e] = true
	s.nac[e]["guerra"][0] = true
	s.guardia = false
	s.practica = true
	await esperar(2.2)
	s.mover(e, b, a)
	await esperar(1.6)
	await boton("Defender")
	await hasta(func(): return s.peligros(0).is_empty(), 60.0)
	await esperar(0.8)
	await arrastrar(o.puesto_bandera(a) + Vector2(5, 0), o.a_pantalla(o.c.lugares[b]))
	await hasta(func(): return s.reg[b]["dueno"] == 0, 60.0)
	await esperar(1.0)
	await tocar(o.panel._b["ejercito"].get_global_rect().get_center())
	await esperar(2.2)
	print("Toques que fallaron: ", malos)
	get_tree().quit()


func _process(delta: float) -> void:
	_pulso = maxf(_pulso - delta * 3.0, 0.0)
	if _mano:
		_mano.queue_redraw()
