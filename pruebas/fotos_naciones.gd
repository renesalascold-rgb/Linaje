extends Node
## Retratos de las naciones. xvfb-run -a godot --rendering-driver opengl3 res://pruebas/fotos_naciones.tscn -- fotos=/tmp

var carpeta := "/tmp"
var o: MapaNaciones


func foto(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [carpeta, n])


func pasar(s: float) -> void:
	await get_tree().create_timer(s, true).timeout


func correr(meses: float, pensar := true) -> void:
	var fin := o.s.mes + meses
	var antes := int(o.s.mes)
	while o.s.mes < fin:
		o.s.avanzar(0.1)
		if int(o.s.mes) != antes:
			antes = int(o.s.mes)
			if pensar:
				o.s.pensar(0)
	o.s.eventos.clear()
	o.panel._noticias.clear()
	if o.panel._cual == "suceso":
		o.panel.cerrar()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("fotos="):
			carpeta = a.trim_prefix("fotos=")
	seed(5)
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
	await pasar(0.8)
	await foto("n01_inicio")
	o._en_toque_prueba(o.s.nac[0]["capital"])
	await pasar(0.4)
	await foto("n02_region")
	o.panel.abrir_construir(o.elegida)
	await pasar(0.6)
	await foto("n03_construir")
	o.acercar(true, o.c.lugares[o.elegida])
	o.panel.cerrar()
	await pasar(0.6)
	await foto("n04_cerca")
	correr(45)
	await pasar(0.5)
	await foto("n05_cerca_45")
	o.panel.abrir_economia()
	await pasar(0.4)
	await foto("n06_economia")
	o.panel.abrir_ciencia()
	await pasar(0.6)
	await foto("n07_ciencia")
	o.panel.abrir_naciones()
	await pasar(0.4)
	await foto("n08_naciones")
	o.panel.abrir_nacion(1)
	await pasar(0.4)
	await foto("n09_nacion")
	o.panel.cerrar()
	correr(60)
	o.acercar(false)
	await pasar(0.8)
	await foto("n10_lejos_105")
	# Una batalla de cerca
	var r := -1
	for k in o.s.reg.size():
		if o.s.reg[k]["dueno"] == 0 and r < 0 and o.c.vecinos[k].any(func(w): return o.s.reg[w]["dueno"] > 0):
			r = k
	var b: int = o.c.vecinos[r].filter(func(w): return o.s.reg[w]["dueno"] > 0)[0]
	o.s.nac[0]["inventos"]["acero"] = true
	for t in ["rodador", "blindado", "canon", "blindado", "dirigible", "rodador", "canon"]:
		o.s.reg[b]["tropas"].append({"n": 0, "t": t, "v": DatosNaciones.VEHICULOS[t]["vida"]})
	for t in ["blindado", "rodador", "canon", "rodador"]:
		o.s.reg[b]["tropas"].append({"n": o.s.reg[b]["dueno"], "t": t, "v": DatosNaciones.VEHICULOS[t]["vida"]})
	o.s.declarar(0, o.s.reg[b]["dueno"])
	o.acercar(true, o.c.lugares[b])
	await pasar(1.6)
	await foto("n11_batalla")
	o._en_toque_prueba(b)
	await pasar(0.5)
	await foto("n12_region_enemiga")
	o.panel.abrir_vehiculos(r)
	await pasar(0.6)
	await foto("n13_vehiculos")
	o.panel.abrir_suceso(DatosNaciones.SUCESOS[3])
	await pasar(0.3)
	await foto("n14_suceso")
	o.panel.cerrar()
	o.panel.al_inventar("polvora")
	await pasar(0.8)
	await foto("n15_invento")
	# Alianzas
	for n in [2, 4]:
		o.s.nac[0]["guerra"][n] = false
		o.s.nac[n]["guerra"][0] = false
		o.s._relacion(0, n, 200.0)
		o.s.tratar(0, n)
	o.s.nac[0]["alianza"][4] = true
	o.s.nac[4]["alianza"][0] = true
	o.s._relacion(0, 2, -55.0)
	o.s.nac[2]["guerra"][1] = true
	o.s.nac[1]["guerra"][2] = true
	o.s.nac[3]["guerra"][2] = true
	o.s.nac[2]["guerra"][3] = true
	o.s._relacion(0, 3, 40.0 - o.s.nac[0]["rel"][3])
	o.panel.abrir_naciones()
	await pasar(0.4)
	await foto("n17_aliadas")
	for n in [2, 4, 5]:
		o.panel.abrir_nacion(n)
		await pasar(0.4)
		await foto("n18_nacion%d" % n)
	o.panel.cerrar()
	o.s._llamar(3, 4)
	await pasar(0.4)
	await foto("n19_llamado")
	o.panel._sucesos.clear()
	o.panel.cerrar()
	o.s._ganar(0, "alianza")
	await pasar(0.8)
	await foto("n20_ganar")
	o.panel.cerrar()
	o.s.terminado = false
	o.viva = true
	o.s._ganar(2, "caiste")
	await pasar(0.5)
	await foto("n16_perder")
	get_tree().quit()
