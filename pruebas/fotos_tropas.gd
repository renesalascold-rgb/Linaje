extends Node
## Retratos del manejo de tropas: arrastrar, alertas, consejos, ejército y práctica.

var carpeta := "/tmp"
var o: MapaNaciones


func foto(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [carpeta, n])


func pasar(s: float) -> void:
	await get_tree().create_timer(s, true).timeout


func correr(meses: float) -> void:
	var fin := o.s.mes + meses
	var antes := int(o.s.mes)
	while o.s.mes < fin:
		o.s.avanzar(0.1)
		if int(o.s.mes) != antes:
			antes = int(o.s.mes)
			o.s.pensar(0)
			if o.panel._cual != "":
				o.panel.cerrar()
	o.s.eventos.clear()
	o.panel._noticias.clear()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("fotos="):
			carpeta = a.trim_prefix("fotos=")
	seed(5)
	Especie.ajustes = {"sonido": false, "musica": false, "vibrar": false, "consejos": true}
	Especie.nueva(77)
	Especie.genes["pares"] = 2
	Especie.etapa = "tribu"
	Especie.tribu = {"clanes": ["aliado", "aliado", "dominado", "libre", "aliado", "aliado", "dominado"].map(func(e): return {"estado": e}), "tradiciones": {"canto": 2}}
	Especie.fundar_ciudad()
	o = load("res://escenas/naciones.tscn").instantiate()
	o.hechos["guia_tropas"] = true
	add_child(o)
	o.s._prox_suceso = 999.0
	o.s.libre = true
	correr(50)
	o.mision = 8
	await pasar(0.8)
	await foto("t01_consejo_practica")
	o.hechos["practica"] = true
	await pasar(0.6)
	await foto("t02_consejo")
	# Guerra con un vecino
	var a := -1
	var b := -1
	for r in o.s.regiones_de(0):
		for w in o.c.vecinos[r]:
			if o.s.reg[w]["dueno"] > 0 and b < 0:
				a = r
				b = w
	var e: int = o.s.reg[b]["dueno"]
	for t in ["blindado", "canon", "blindado", "rodador"]:
		o.s.reg[a]["tropas"].append({"n": 0, "t": t, "v": DatosNaciones.VEHICULOS[t]["vida"]})
	var lejos: int = o.s.regiones_de(0).filter(func(r): return r != a)[-1]
	for t in ["blindado", "dirigible"]:
		o.s.reg[lejos]["tropas"].append({"n": 0, "t": t, "v": DatosNaciones.VEHICULOS[t]["vida"]})
	o.panel.avisar("Esa región es de otra nación y no hay guerra con ellos", 3.0)
	await pasar(0.3)
	if not o.s.nac[0]["guerra"][e]:
		o.s.nac[0]["tregua"][e] = 0.0
		o.s.declarar(0, e)
	await pasar(0.6)
	await foto("t03_guerra")
	o.modo = "arrastrar"
	o.de = a
	o.dedo = o.a_pantalla(o.c.lugares[b]) + Vector2(3, 2)
	o._apretado = true
	await pasar(0.5)
	await foto("t04_arrastrar_ataque")
	o.dedo = o.a_pantalla(o.c.lugares[lejos]) + Vector2(3, 2)
	await pasar(0.3)
	await foto("t05_arrastrar_propia")
	o.soltar()
	o.panel.preguntar_ataque(lejos, b, 1.0, 20.0)
	await pasar(0.3)
	await foto("t06_no_alcanza")
	o.panel.cerrar()
	o.s.guardia = false
	o.s.reg[a]["tropas"] = []
	for t in ["rodador", "blindado", "canon", "rodador", "canon", "rodador"]:
		o.s.reg[b]["tropas"].append({"n": e, "t": t, "v": DatosNaciones.VEHICULOS[t]["vida"]})
	o.s.mover(e, b, a)
	await pasar(1.0)
	await foto("t07_vienen")
	o.panel.abrir_ejercito()
	await pasar(0.3)
	await foto("t08_ejercito")
	o.panel.cerrar()
	o.ver(a)
	o.acercar(true, o.c.lugares[a])
	await pasar(0.6)
	await foto("t09_region_en_peligro")
	o.panel.mover_desde(lejos)
	await pasar(0.4)
	await foto("t10_modo_mover")
	o.modo = ""
	o.ver(b)
	await pasar(0.4)
	await foto("t11_region_enemiga")
	o.panel.abrir_pausa()
	await pasar(0.3)
	await foto("t12_pausa")
	o.panel.cerrar()
	o.esc = 2.0
	o._cam_f = o.c.lugares[a]
	await pasar(0.8)
	await foto("t13_media_altura")
	o.panel.mover_desde(a)
	await pasar(0.5)
	await foto("t14_escoger_tocando")
	o.modo = ""
	o.panel.guia_tropas()
	await pasar(0.6)
	await foto("t15_guia_tropas")
	for g in o.panel.get_children():
		if g is Guia:
			g._siguiente()
	await pasar(0.6)
	await foto("t16_guia_zoom")
	for g in o.panel.get_children():
		if g is Guia:
			g.cerrar()
	o.queue_free()
	await get_tree().process_frame
	MapaNaciones.practicar = true
	o = load("res://escenas/naciones.tscn").instantiate()
	o.hechos["guia_tropas"] = true
	add_child(o)
	await pasar(1.3)
	await foto("p01")
	o.ordenar(o.practica.cap, o.practica.junto)
	await pasar(1.0)
	await foto("p02")
	for k in 200:
		if o.practica.paso == 1:
			break
		await pasar(0.1)
	await pasar(0.8)
	await foto("p03")
	if o.panel.boton_tarjeta():
		o.panel.boton_tarjeta().pressed.emit()
	await pasar(1.0)
	await foto("p04")
	for k in 300:
		if o.practica.paso == 2:
			break
		await pasar(0.1)
	await pasar(0.6)
	await foto("p05")
	o.ver(o.practica.rival)
	await pasar(0.6)
	await foto("p06")
	var bot: Button = o.panel.buscar_boton("Atacar")
	print("Atacar: ", bot.text if bot else "no hay", " ", bot.disabled if bot else true)
	if bot:
		bot.pressed.emit()
	for k in 300:
		if o.practica.paso == 3:
			break
		await pasar(0.1)
	await pasar(0.4)
	await foto("p07")
	print("paso final ", o.practica.paso)
	get_tree().quit()
