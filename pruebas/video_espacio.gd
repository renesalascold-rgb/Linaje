extends Node
## Juega un rato en el espacio con toques de verdad (varios dedos), para grabar el video.
## xvfb-run -a godot --fixed-fps 30 --resolution 1280x720 --write-movie /tmp/x.avi res://pruebas/video_espacio.tscn

var o: Espacio
var dedos := {}                       ## índice -> posición en pantalla
var _mano: Node2D
var _pulso := 0.0
var malos := 0


func esperar(s: float) -> void:
	for k in int(s * 30.0):
		await get_tree().process_frame


func _ev(i: int, p: Vector2, ap: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.pressed = ap
	e.position = get_viewport().get_final_transform() * p
	Input.parse_input_event(e)
	if ap:
		dedos[i] = p
	else:
		dedos.erase(i)


func _mover(i: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = get_viewport().get_final_transform() * p
	e.relative = e.position - get_viewport().get_final_transform() * dedos.get(i, p)
	Input.parse_input_event(e)
	dedos[i] = p


func tocar(p: Vector2) -> void:
	_pulso = 1.0
	_ev(0, p, true)
	await esperar(0.12)
	_ev(0, p, false)
	await esperar(0.35)


func boton(t: String) -> void:
	var b: Button = o.panel.buscar_boton(t)
	if not b:
		malos += 1
		print("No encontré el botón ", t)
		return
	await tocar(b.get_global_rect().get_center())


## Vuela con la palanca hacia un punto del mundo, hasta llegar o hasta que pase el tiempo.
func volar_a(meta: Vector2, cerca := 30.0, tope := 12.0, fuego := false) -> void:
	var c := Vector2(58, o.vista.y - 48)
	_ev(1, c, true)
	if fuego:
		_ev(2, o.panel.controles.p_tiro(), true)
	var t := 0.0
	while t < tope and o.v.pos.distance_to(meta) > cerca and o.estado == "vuelo":
		var u := (meta - o.v.pos).normalized()
		if o.v.pos.length() < 60.0:
			u = (u + o.v.pos.normalized() * 1.3).normalized()
		_mover(1, c + u * 22.0)
		await get_tree().process_frame
		t += 1.0 / 30.0
	_ev(1, dedos.get(1, c), false)
	if fuego:
		_ev(2, o.panel.controles.p_tiro(), false)


func _ready() -> void:
	seed(9)
	Especie.nueva(91)
	Especie.etapa = "ciudad"
	Especie.don = "descarga"
	for m in ["coraza", "aletas", "ojos", "mandibula", "linterna"]:
		Especie.genes[m] = 1
	Especie.genes["pares"] = 2
	Especie.despegar()
	o = load("res://escenas/espacio.tscn").instantiate()
	get_tree().root.add_child.call_deferred(o)
	await get_tree().process_frame
	await get_tree().process_frame
	var capa := CanvasLayer.new()
	capa.layer = 50
	add_child(capa)
	_mano = Node2D.new()
	capa.add_child(_mano)
	_mano.draw.connect(func():
		for i in dedos:
			Cuerpo.disco(_mano, dedos[i], 7.0, Color(1, 1, 1, 0.25))
			Cuerpo.disco(_mano, dedos[i], 2.5, Color(1, 1, 1, 0.85))
		if _pulso > 0.0 and dedos.is_empty():
			pass)
	get_tree().process_frame.connect(func():
		_pulso = maxf(_pulso - 0.05, 0.0)
		_mano.queue_redraw())
	var g := o.g
	await esperar(2.0)
	# La cápsula, en tu propio sistema
	var p2: Dictionary = g.estrellas[g.casa]["planetas"][2]
	await volar_a(Vuelo.lugar(p2), p2["r"] + 8.0, 14.0)
	await esperar(0.5)
	await tocar(o.panel.controles.r_bajar().get_center())
	await esperar(1.2)
	await boton("Entrar")
	for k in 3:
		await esperar(0.8)
		var b: Button = o.panel.buscar_boton("Usar")
		if b:
			await tocar(b.get_global_rect().get_center())
		else:
			for t in ["Buscar otra", "Esperar a", "Dar toda", "Apuntalarlo", "Probar sonidos", "Quitarlas"]:
				if o.panel.buscar_boton(t):
					await boton(t)
					break
	await esperar(2.5)
	await boton("Seguir")
	await esperar(0.8)
	await boton("Despegar")
	await esperar(0.8)
	# Saltar a una estrella con polillas
	var s := -1
	for q in g._cercanas(g.casa):
		if g.puede_saltar(q) and g.estrellas[q]["dueno"] == Galaxia.NADIE and q != g.jardin and not g.estrellas[q]["nido"]:
			s = q
			break
	g.estrellas[s]["plaga"] = 3.5
	g.estrellas[s]["vista"] = true
	await tocar(o.panel.controles.r_mapa().get_center())
	await esperar(1.0)
	await tocar(o.panel._mapa.a_pantalla(g.estrellas[s]["pos"]))
	await esperar(1.5)
	await boton("Saltar")
	await esperar(3.0)
	# Pelear: palanca y disparo a la vez; el don cuando se juntan
	var don := false
	for vuelta in 70:
		var l: Array = o.v.enemigos.filter(func(e): return e["t"] != "roca")
		if l.is_empty():
			break
		l.sort_custom(func(a, b): return a["p"].distance_to(o.v.pos) < b["p"].distance_to(o.v.pos))
		var m: Vector2 = l[0]["p"]
		await volar_a(m + (o.v.pos - m).normalized() * 60.0, 12.0, 1.2, true)
		if not don and o.v.vivos() > 4 and m.distance_to(o.v.pos) < 90.0:
			don = true
			await tocar(o.panel.controles.p_don())
		g.nave["vida"] = maxf(g.nave["vida"], g.vida_max() * 0.5)
	await esperar(3.0)
	# Juntar lo que soltaron
	for vuelta in 8:
		if o.v.sueltos.is_empty():
			break
		await volar_a(o.v.sueltos[0]["p"], 6.0, 1.5)
	await esperar(1.0)
	# A un pueblo: comprar y hacer crecer la nave
	var z: int = g.pueblos[0]["casa"]
	g.estrellas[z]["vista"] = true
	g.nave["lumen"] = maxf(g.nave["lumen"], 260.0)
	g.nave["carga"]["metal"] = 6
	g.nave["energia"] = g.energia_max()
	await tocar(o.panel.controles.r_mapa().get_center())
	await esperar(0.8)
	await tocar(o.panel._mapa.a_pantalla(g.estrellas[z]["pos"]))
	await esperar(1.2)
	if o.panel.buscar_boton("Saltar"):
		await boton("Saltar")
	else:
		await boton("Primer salto")
	await esperar(3.0)
	while o.estado != "vuelo":
		await esperar(0.2)
	if g.aqui != z and g.puede_saltar(z) and not o.v.pelea:
		await tocar(o.panel.controles.r_mapa().get_center())
		await esperar(0.6)
		if o.panel._mapa:
			await tocar(o.panel._mapa.a_pantalla(g.estrellas[z]["pos"]))
			await esperar(0.8)
			await boton("Saltar")
		await esperar(3.0)
	if g.aqui == z:
		var k := 0
		for i in g.estrellas[z]["planetas"].size():
			if g.estrellas[z]["planetas"][i]["pueblo"] == 0:
				k = i
		var pk: Dictionary = g.estrellas[z]["planetas"][k]
		await volar_a(Vuelo.lugar(pk), pk["r"] + 8.0, 14.0)
		await esperar(0.4)
		await tocar(o.panel.controles.r_bajar().get_center())
		await esperar(1.5)
		await boton("Comprar")
		await esperar(0.8)
		await boton("Nave")
		await esperar(1.5)
		await boton("Crecer")
		await esperar(2.0)
		await boton("Despegar")
		await esperar(1.5)
	print("Malos: %d · rastro: %s · limpia: %s · pueblo: %s · partes %s" % [malos, g.rastros[0]["hallado"], g.estrellas[s]["plaga"] <= 0.0, g.aqui == g.pueblos[0]["casa"], g.nave["partes"].values()])
	get_tree().quit()
