extends Node
## Retratos de la tierra. xvfb-run -a godot --rendering-driver opengl3 res://pruebas/fotos_tierra.tscn -- fotos=/tmp

var carpeta := "/tmp"
var o: Tierra


func foto(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [carpeta, n])


func pasar(s: float) -> void:
	await get_tree().create_timer(s, true).timeout


func ir(x: float) -> void:
	o.andante.pie = Vector2(x, o.terreno.suelo(x))
	o.andante.v = Vector2.ZERO
	o.andante.en_suelo = true
	o.andante.en_repisa = false
	o.cuerpo.parar(o.andante, o.terreno)
	o.pos = o.andante.pie - Vector2(0, 12)
	o.cam = o.pos - o.vista * 0.5
	o.seres = o.seres.filter(func(e): return e.aliado)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("fotos="):
			carpeta = a.trim_prefix("fotos=")
	seed(5)
	Especie.ajustes = {"sonido": false, "musica": false, "vibrar": false}
	Especie.nueva(77)
	for m in ["aletas", "linterna", "mandibula"]:
		Especie.genes[m] = 1
	Especie.generacion = 9
	Especie.don = "destello"
	Especie.totales["caza"] = 40
	Especie.salir_a_tierra()
	o = load("res://escenas/tierra.tscn").instantiate()
	add_child(o)
	await pasar(0.6)
	await foto("t01_salida")
	o.set_meta("bot", true)
	o.entrada = Vector2(1, 0)
	await pasar(1.6)
	await foto("t02_andar")
	o.boton_salto = true
	await pasar(0.2)
	await foto("t03_salto")
	o.boton_salto = false
	o.invul = 900.0
	for z in 4:
		o.entrada = Vector2.ZERO
		ir((z + 0.3) * 3200.0)
		for i in 5:
			var e := Bestia.new(z, i, o.andante.pie.x + [-70, 62, 105, -40, 130][i], o.terreno, 50 + i)
			o.seres.append(e)
		o.tiempo = [10.0, 75.0, 20.0, 80.0][z]
		o.invul = 1.1
		await pasar(0.5)
		o.cantar()
		await pasar(0.25)
		await foto("t1%d_zona" % z)
		o.entrada = Vector2(1, 0)
		await pasar(1.3)
		o.morder()
		await pasar(0.08)
		await foto("t2%d_zona" % z)
		o.entrada = Vector2.ZERO
		ir(o.terreno.arboles[z].x - 60.0)
		await pasar(0.4)
		await foto("t3%d_arbol" % z)
		o.entrada = Vector2(1, 0)
		await pasar(0.5)
		o.entrada = Vector2.ZERO
		for k in 30:
			o._espera_cantar = 0.0
			o.cantar()
			if k == 3:
				await pasar(0.3)
				await foto("t35_canto%d" % z)
			if Especie.arboles[z]:
				break
		if o.hud.abierta():
			if z == 0:
				await foto("t40_ventana")
			o.hud.cerrar()
		await pasar(0.5)
		await foto("t4%d_encendido" % z)
		var pasos := [["patas", "viaje"], ["cresta", "canto"], ["cuernos", "golpe"], ["planeo", "salto"], ["lazo", "canto"], ["escamas", "viaje"], ["joroba", "pasto"], ["garras", "caza"]]
		for k in 2:
			Especie.costumbres = {"caza": 9, "pasto": 4, "huida": 3, "golpe": 2, "viaje": 5, "nado": 0, "salto": 30, "canto": 8}
			o.evolucionar({"mutacion": pasos[z * 2 + k][0], "costumbre": pasos[z * 2 + k][1]})
	ir(3200 * 1.42)
	for r in o.terreno.repisas:
		if r["alta"] and r["zona"] == 1:
			ir(r["x"] - 30)
			o.andante.pie.y = r["y"] - 30
			break
	o.tiempo = 5.0
	for k in 3:
		o._sumar(1, 1 + k % 3, 5.0, o.andante.pie.x - 30 * k)
	await pasar(1.0)
	await foto("t50_repisas")
	Especie.costumbres = {"caza": 3, "pasto": 4, "huida": 3, "golpe": 2, "viaje": 5, "nado": 0, "salto": 60, "canto": 18}
	o.lista = true
	o.hud.abrir_evolucion()
	await pasar(1.4)
	await foto("t51_evolucion")
	o.hud.cerrar()
	o.lista = false
	o.hud.abrir_pausa()
	await pasar(0.3)
	await foto("t52_pausa")
	o.hud._ver_linaje()
	await pasar(0.3)
	await foto("t53_linaje")
	o.hud.get_child(-1).queue_free()
	o.hud.abrir_final()
	await pasar(0.3)
	await foto("t54_final")
	Especie.borrar()
	get_tree().quit()
