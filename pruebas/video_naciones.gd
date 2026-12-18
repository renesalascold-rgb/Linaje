extends Node
## Juega un rato con toques de verdad, para grabar el video y comprobar que todo se alcanza con el dedo.
## xvfb-run -a godot --fixed-fps 30 --resolution 1280x720 --write-movie /tmp/x.avi res://pruebas/video_naciones.tscn

var o: MapaNaciones
var dedo := Vector2(-20, -20)
var _mano: Node2D
var _pulso := 0.0
var malos := 0


func esperar(s: float) -> void:
	for k in int(s * 30.0):
		await get_tree().process_frame


func ir(p: Vector2) -> void:
	var de := dedo
	for k in 9:
		dedo = de.lerp(p, smoothstep(0.0, 1.0, (k + 1) / 9.0))
		await get_tree().process_frame


func tocar(p: Vector2) -> void:
	await ir(p)
	_pulso = 1.0
	for ap in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = ap
		e.position = get_viewport().get_final_transform() * p
		e.global_position = e.position
		Input.parse_input_event(e)
		await esperar(0.1)


func buscar(t: String, n: Node = o) -> Button:
	for h in n.get_children():
		if h is Button and h.is_visible_in_tree() and not h.disabled:
			if h.text.begins_with(t) or (h.has_meta("rotulo") and h.get_meta("rotulo").text.begins_with(t)):
				return h
		var b := buscar(t, h)
		if b:
			return b
	return null


func boton(t: String) -> void:
	var b := buscar(t)
	if not b:
		malos += 1
		print("No encontré el botón ", t)
		return
	var p: Vector2 = b.get_global_rect().get_center()
	if not Rect2(Vector2.ZERO, o.vista).has_point(p):
		malos += 1
		print("Fuera de la pantalla: ", t, " ", p)
	await tocar(p)


func region(r: int) -> void:
	await tocar(o.a_pantalla(o.c.lugares[r]))


func correr(meses: float, yo := true) -> void:
	var fin := o.s.mes + meses
	var antes := int(o.s.mes)
	while o.s.mes < fin:
		o.s.avanzar(0.1)
		if int(o.s.mes) != antes:
			antes = int(o.s.mes)
			if yo:
				o.s.pensar(0)
			if o.panel._cual != "":
				o.panel.cerrar()
	o.s.eventos.clear()
	o.panel._noticias.clear()
	o.panel._aviso_t = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(9)
	Especie.ajustes = {"sonido": false, "musica": false, "vibrar": false}
	Especie.nueva(77)
	for m in ["aletas", "linterna", "mandibula", "cresta", "espinas"]:
		Especie.genes[m] = 1
	Especie.genes["pares"] = 2
	Especie.etapa = "tribu"
	Especie.tribu = {"clanes": [{"estado": "aliado"}, {"estado": "aliado"}, {"estado": "dominado"}, {"estado": "libre"}, {"estado": "aliado"}, {"estado": "aliado"}, {"estado": "dominado"}], "tradiciones": {"canto": 2}}
	Especie.fundar_ciudad()
	o = load("res://escenas/naciones.tscn").instantiate()
	o.hechos["guia_tropas"] = true
	add_child(o)
	var capa := CanvasLayer.new()
	capa.layer = 50
	add_child(capa)
	_mano = Node2D.new()
	capa.add_child(_mano)
	_mano.draw.connect(func():
		Cuerpo.disco(_mano, dedo, 5.0 + _pulso * 4.0, Color(1, 1, 1, 0.25 + 0.3 * _pulso))
		Cuerpo.disco(_mano, dedo, 2.0, Color(1, 1, 1, 0.8)))
	o.s._prox_suceso = 900.0
	o.s.libre = true                           # Que nadie gane a media grabación
	var cap: int = o.s.nac[0]["capital"]
	await esperar(1.6)
	await region(cap)
	await esperar(0.7)
	await boton("Construir")
	await esperar(1.6)
	await boton("Granja")
	await esperar(0.8)
	await boton("X")
	await boton("Ciencia")
	await esperar(1.2)
	await boton("Inventar")
	await esperar(0.5)
	var libre := -1
	for r in o.c.vecinos[cap]:
		if o.s.reg[r]["dueno"] < 0:
			libre = r
	await region(libre)
	await esperar(0.6)
	for k in 2:
		await boton("Invertir")
		await esperar(0.4)
	await boton("X")
	await boton("+")
	await esperar(0.3)
	await boton("+")
	await esperar(2.5)
	correr(44)
	o.centrar(o.c.lugares[cap])
	await esperar(3.5)
	await boton("Economía")
	await esperar(1.2)
	await boton("Vender 10")
	await esperar(0.4)
	await boton("Vender 10")
	await esperar(1.0)
	await boton("X")
	await boton("Naciones")
	await esperar(1.8)
	await tocar(Vector2(o.vista.x * 0.5 - 122, o.vista.y * 0.66))
	await esperar(1.6)
	o.panel.cerrar()
	await esperar(0.4)
	await boton("-")
	await esperar(0.3)
	await boton("-")
	await esperar(0.8)
	correr(50)
	await esperar(3.0)
	# Una guerra con tropas listas
	var a := -1
	var b := -1
	for r in o.s.regiones_de(0):
		for w in o.c.vecinos[r]:
			if o.s.reg[w]["dueno"] > 0 and not o.s.hay_pelea(r) and not o.s.hay_pelea(w) and b < 0:
				a = r
				b = w
	if b >= 0:
		o.s.nac[0]["inventos"]["acero"] = true
		for t in ["blindado", "canon", "blindado", "dirigible", "rodador", "blindado", "canon", "dirigible", "blindado"]:
			o.s.reg[a]["tropas"].append({"n": 0, "t": t, "v": DatosNaciones.VEHICULOS[t]["vida"]})
		for t in ["blindado", "rodador", "canon", "rodador"]:
			o.s.reg[b]["tropas"].append({"n": o.s.reg[b]["dueno"], "t": t, "v": DatosNaciones.VEHICULOS[t]["vida"]})
		if not o.s.nac[0]["guerra"][o.s.reg[b]["dueno"]]:
			o.s.nac[0]["tregua"][o.s.reg[b]["dueno"]] = 0.0
			o.s.declarar(0, o.s.reg[b]["dueno"])
		o._cam_f = (o.c.lugares[a] + o.c.lugares[b]) * 0.5
		await esperar(0.5)
		await region(a)
		await esperar(0.5)
		await boton("Mover")
		await esperar(0.9)
		await region(b)
		await esperar(0.6)
		o.acercar(true, (o.c.lugares[a] + o.c.lugares[b]) * 0.5)
		o.ritmo = 2
		await esperar(3.0)
		o.centrar(o.c.lugares[b])
		await esperar(5.5)
		print("La región quedó de ", o.s.reg[b]["dueno"])
	o.ritmo = 1
	o.panel.cerrar()
	o.panel.al_inventar("luz")
	await esperar(2.4)
	o.panel.cerrar()
	o.s.libre = false
	o.s._ganar(0, "alianza")
	await esperar(3.5)
	print("Botones que no se pudieron tocar: ", malos)
	get_tree().quit()


func _process(delta: float) -> void:
	_pulso = maxf(_pulso - delta * 3.0, 0.0)
	if _mano:
		_mano.queue_redraw()
