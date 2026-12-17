extends Node
## Retratos del juego. xvfb-run -a godot --rendering-driver opengl3 res://pruebas/fotos.tscn -- fotos=/tmp
## Con "icono=1" vuelve a generar arte/icono*.png con el propio dibujo del juego.

var carpeta := "/tmp"
var o: Oceano


func foto(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [carpeta, n])


func pasar(s: float) -> void:
	await get_tree().create_timer(s, true).timeout


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var icono := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("fotos="):
			carpeta = a.trim_prefix("fotos=")
		icono = icono or a == "icono=1"
	if icono:
		await _icono()
		get_tree().quit()
		return
	seed(5)
	Especie.ajustes = {"sonido": false, "musica": false, "vibrar": false}
	Especie.borrar()
	var menu: Node = load("res://escenas/menu.tscn").instantiate()
	add_child(menu)
	await pasar(1.0)
	await foto("01_menu")
	menu.queue_free()
	Especie.nueva(77)
	Especie.terminada = true
	menu = load("res://escenas/menu.tscn").instantiate()
	add_child(menu)
	await pasar(0.5)
	await foto("01b_menu_tierra")
	menu.queue_free()
	Especie.nueva(77)
	o = load("res://escenas/oceano.tscn").instantiate()
	add_child(o)
	await pasar(0.5)
	var dedo := InputEventScreenTouch.new()
	dedo.index = 0
	dedo.position = Vector2(60, 130)
	dedo.pressed = true
	o.hud.controles._input(dedo)
	var arr := InputEventScreenDrag.new()
	arr.index = 0
	arr.position = Vector2(80, 134)
	o.hud.controles._input(arr)
	await pasar(1.0)
	await foto("02a_tactil")
	o.hud.controles.soltar_todo()
	o.set_meta("bot", true)
	o.entrada = Vector2(1, 0.2)
	await pasar(1.6)
	await foto("02_inicio")
	await pasar(2.5)
	await foto("03_bajio")
	Especie.costumbres = {"caza": 9, "pasto": 4, "huida": 2, "golpe": 0, "viaje": 3, "nado": 5}
	Especie.totales = Especie.costumbres.duplicate()
	Especie.avance = Especie.meta()
	o._alimentar(1.0)
	await pasar(0.3)
	await foto("04_lista")
	o.hud.abrir_evolucion()
	await pasar(0.5)
	await foto("05_evolucion")
	o.hud.cerrar()
	var pasos := [["mandibula", "caza"], ["aletas", "nado"], ["tentaculos", "caza"], ["linterna", "viaje"], ["espinas", "golpe"], ["aletas", "nado"], ["filtros", "pasto"], ["ojos", "viaje"]]
	for i in pasos.size():
		Especie.costumbres = {"caza": 9 + i, "pasto": 4, "huida": 3, "golpe": 2, "viaje": 3, "nado": 5}
		o.evolucionar({"mutacion": pasos[i][0], "costumbre": pasos[i][1]})
		if i in [1, 4, 7]:
			var z: int = {1: 1, 4: 2, 7: 3}[i]
			Especie.don = Datos.ZONAS[z - 1]["don"]
			Especie.fuentes[z - 1] = true
			o.pos = o.mundo.fuentes[z] + Vector2(22, -22)
			o.cuerpo.colocar(o.pos)
			o.cam = o.pos - o.vista * 0.5
			o.seres.clear()
			o.invul = 60.0
			o.entrada = Vector2(-0.3, -0.2)
			for k in 22:
				o._poblar(60.0, 260.0)
			await pasar(2.2)
			if o.hud.abierta():
				await foto("06_fuente_%d" % z)
				o.hud.cerrar()
			await foto("07_zona_%d" % z)
			o.entrada = Vector2(1, -0.5)
			await pasar(3.0)
			await foto("08_zona_%d" % z)
	o.seres.clear()
	for k in 3:
		var al := Ser.new(Datos.FAUNA[3][2 + (k % 2) * 2], o.pos + Vector2(70 - k * 60, 45 - k * 40))
		al.volver_alfa(o.radio)
		o.seres.append(al)
	await pasar(0.4)
	await foto("08b_alfas")
	Especie.costumbres = {"caza": 31, "pasto": 12, "huida": 3, "golpe": 6, "viaje": 3, "nado": 5}
	o.lista = true
	o.hud.abrir_evolucion()
	for k in 3:
		await pasar(0.8)
		await foto("08c_evolucion10_%d" % k)
	o.hud.cerrar()
	o.lista = false
	o.hud.abrir_pausa()
	await pasar(0.4)
	await foto("09_pausa")
	o.hud._ver_linaje()
	await pasar(0.6)
	await foto("10_linaje")
	o.hud.get_child(-1).queue_free()
	o.hud.abrir_final()
	await pasar(0.4)
	await foto("11_final")
	o.hud.cerrar()
	o.hud.abrir_muerte()
	await pasar(0.3)
	await foto("12_muerte")
	get_tree().quit()


func _icono() -> void:
	var v := SubViewport.new()
	v.size = Vector2i(48, 48)
	v.transparent_bg = true
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(v)
	var g := {"seg": 6, "perfil": 0, "tono": 0.49, "tono2": 0.15, "aletas": 2, "linterna": 2, "filtros": 1}
	for modo in ["fondo", "frente", "todo"]:
		for c in v.get_children():
			c.free()
		var n := Node2D.new()
		v.add_child(n)
		var cu := Cuerpo.new(g, 7.0, Vector2(30, 26))
		cu.fase = 1.2
		n.draw.connect(func():
			if modo != "frente":
				for y in 48:
					for x in 48:
						var t := clampf(1.15 - Vector2(x - 26, y - 22).length() / 30.0, 0.0, 1.0)
						var e := floorf(t * 5.0 + ((x + y) % 2) * 0.5) / 5.0
						n.draw_rect(Rect2(x, y, 1, 1), Color("0b1a3a").lerp(Color("1f7f97"), e))
			if modo != "fondo":
				cu.dibujar(n))
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := v.get_texture().get_image()
		if modo == "todo":
			img.resize(192, 192, Image.INTERPOLATE_NEAREST)
			img.save_png("res://arte/icono.png")
		else:
			# El ícono adaptable recorta las orillas: el dibujo va en el centro.
			var f := Image.create(432, 432, false, Image.FORMAT_RGBA8)
			if modo == "fondo":
				img.resize(432, 432, Image.INTERPOLATE_NEAREST)
				img.save_png("res://arte/icono_fondo.png")
			else:
				img.resize(288, 288, Image.INTERPOLATE_NEAREST)
				f.blit_rect(img, Rect2i(0, 0, 288, 288), Vector2i(72, 72))
				f.save_png("res://arte/icono_frente.png")
