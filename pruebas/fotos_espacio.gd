extends Node
## Capturas del espacio en varios momentos: vuelo, pelea, mapa, mundos y el final.

var carpeta := "/tmp/fe"
var o: Espacio


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var p := a.split("=")
		if p[0] == "fotos":
			carpeta = p[1]
	DirAccess.make_dir_recursive_absolute(carpeta)
	seed(5)
	Especie.nueva(77)
	Especie.etapa = "ciudad"
	Especie.don = "descarga"
	for m in ["coraza", "aletas", "ojos", "mandibula", "linterna"]:
		Especie.genes[m] = 1
	Especie.genes["pares"] = 2
	Especie.genes["espinas"] = 1
	Especie.despegar()
	Especie.ajustes["consejos"] = true
	o = load("res://escenas/espacio.tscn").instantiate()
	o.set_meta("bot", true)
	get_tree().root.add_child.call_deferred(o)
	await get_tree().process_frame
	await get_tree().process_frame
	await pasar(1.2)
	await foto("e01_inicio")
	o.v.entrada = Vector2(1, 0.3)
	await pasar(2.5)
	o.v.entrada = Vector2.ZERO
	await foto("e02_volando")
	o.panel.abrir_mapa()
	await pasar(0.5)
	await foto("e03_mapa")
	var g := o.g
	o.panel._mapa.sel = g.rastros[1]["estrella"]
	o.panel._ver_estrella(g.rastros[1]["estrella"])
	await pasar(0.4)
	await foto("e04_mapa_estrella")
	o.panel.cerrar()
	# Un mundo de un pueblo
	var d: int = 0
	g.aqui = g.pueblos[d]["casa"]
	g.pueblos[d]["oferta"] = g._encargo(d, "entrega", g.casa)
	o._llegar(Vector2(100, 0))
	await pasar(1.0)
	await foto("e05_llegar")
	var k := 0
	for i in g.estrellas[g.aqui]["planetas"].size():
		if g.estrellas[g.aqui]["planetas"][i]["pueblo"] == d:
			k = i
	o.v.pos = Vuelo.lugar(g.estrellas[g.aqui]["planetas"][k]) + Vector2(0, 26)
	await pasar(0.6)
	await foto("e06_junto")
	o.bajar(k)
	await pasar(0.6)
	await foto("e07_mercado")
	o.panel.abrir_mini("regatear", "regateo")
	o.panel._mini.empezar()
	await pasar(0.8)
	o.panel._mini._marcar(true)
	await pasar(0.6)
	o.panel._mini._marcar(true)
	await pasar(0.2)
	await foto("n10_regatear")
	o.panel._mini.resolver(2)
	await pasar(0.3)
	await foto("n11_regatear_premio")
	o.panel.buscar_boton("Seguir").pressed.emit()
	await pasar(0.4)
	await foto("n12_mercado_trato")
	o.panel._pestana_ver("hablar")
	await pasar(0.5)
	await foto("e08_hablar")
	g.nave["lumen"] = 900.0
	g.nave["carga"]["metal"] = 12
	o.panel._pestana_ver("puerto")
	await pasar(0.6)
	await foto("e09_nave")
	o.panel._despegar()
	# Tu colonia
	g.aqui = g.casa
	o._llegar(Vector2(-90, 40))
	o.bajar(1)
	o.panel._pestana_ver("colonia")
	await pasar(0.6)
	await foto("e10_colonia")
	o.panel._pestana_ver("cuidar")
	await pasar(0.6)
	await foto("e11_cuidar")
	# Lo nuevo: guías, recursos, ficha de los mundos y minijuegos
	o.panel._pestana_ver("colonia")
	o.set_meta("guia", true)
	o.panel.guia("colonia", true)
	await pasar(0.6)
	await foto("n03_guia_colonia")
	o.panel._guia.cerrar()
	o.remove_meta("guia")
	await pasar(0.1)
	o.panel.abrir_mini("ritmo", "impulso")
	await pasar(0.3)
	o.panel._mini.empezar()
	await pasar(1.0)
	o.panel._mini._marcar(true)
	await pasar(0.6)
	o.panel._mini._marcar(false)
	await pasar(0.2)
	await foto("n04_ritmo")
	o.panel._mini.resolver(4)
	await pasar(0.3)
	await foto("n05_premio")
	o.panel.cerrar()
	o.panel._despegar()
	for q in g.estrellas.size():                   # Un mundo libre con rasgo, para recoger y excavar
		var hecho := false
		for i in g.estrellas[q]["planetas"].size():
			var pl: Dictionary = g.estrellas[q]["planetas"][i]
			if not hecho and q != g.casa and pl["pueblo"] < 0 and pl["tipo"] in ["rocoso", "volcan", "desierto"] and g.rasgo_mundo(pl) != "":
				g.aqui = q
				o._llegar(Vector2(60, 0))
				o.bajar(i)
				o.panel._pestana_ver("recoger")
				hecho = true
		if hecho:
			break
	await pasar(0.6)
	await foto("n06_recoger")
	o.panel.abrir_mini("excavar", "mini")
	await pasar(0.4)
	await foto("n07_excavar_listo")
	o.panel._mini.empezar()
	await pasar(2.6)
	o.panel._mini._tocar(o.panel._mini._cosas[0]["p"] if not o.panel._mini._cosas.is_empty() else Vector2.ZERO)
	await pasar(0.15)
	await foto("n08_excavar")
	o.panel.cerrar()
	o.panel._despegar()
	for q in g.estrellas.size():
		var hecho := false
		for i in g.estrellas[q]["planetas"].size():
			if not hecho and g.estrellas[q]["planetas"][i]["tipo"] == "gas" and g.estrellas[q]["planetas"][i]["pueblo"] < 0:
				g.aqui = q
				o._llegar(Vector2(60, 0))
				o.bajar(i)
				o.panel._pestana_ver("recoger")
				hecho = true
		if hecho:
			break
	o.panel.abrir_mini("atrapar", "mini")
	o.panel._mini.empezar()
	await pasar(3.0)
	await foto("n09_atrapar")
	o.panel.cerrar()
	o.panel._despegar()
	g.aqui = g.casa
	o._llegar(Vector2(-90, 40))
	await pasar(0.5)
	o.set_meta("guia", true)
	o.hechos.erase("guia_inicio")
	o.panel.guia("inicio", true)
	await pasar(0.6)
	await foto("n01_guia_inicio")
	o.panel._guia._siguiente()
	await pasar(0.6)
	await foto("n01b_guia_recursos")
	o.panel._guia.cerrar()
	o.panel.abrir_recursos()
	await pasar(0.4)
	await foto("n02_recursos")
	o.panel.cerrar()
	o.remove_meta("guia")
	# Pelea con polillas
	var s: int = g._cercanas(g.casa)[2]
	g.estrellas[s]["plaga"] = 6.0
	g.aqui = s
	o._llegar(Vector2(80, 0))
	o.v.pos = Vector2(110, 40)
	o.v.fuego = true
	for i in 40:
		var mas: Array = o.v.enemigos.filter(func(e): return e["t"] != "roca")
		if not mas.is_empty():
			o.v.entrada = ((mas[0]["p"] - o.v.pos) / 90.0).limit_length(0.5)
		await get_tree().process_frame
	await foto("e12_pelea")
	await pasar(1.0)
	await foto("e13_pelea2")
	o.v.fuego = false
	o.v.enemigos.clear()
	# La ruina de tu casa
	g.aqui = g.casa
	o._llegar(Vector2(-90, 40))
	o.bajar(2)
	await pasar(0.6)
	await foto("e14_rastro")
	o.panel._ruina = 1
	o.panel._pestana_ver("rastro")
	await pasar(0.4)
	await foto("e15_ruina_paso")
	o.panel.abrir_hallazgo(0)
	await pasar(0.5)
	await foto("e16_hallazgo")
	o.panel.cerrar()
	o.panel._despegar()
	# La Madre
	var nido := -1
	for i in g.estrellas.size():
		if g.estrellas[i]["nido"]:
			nido = i
	g.aqui = nido
	o._llegar(Vector2(80, 0))
	o.v.pos = o.v.enemigos.filter(func(e): return e["t"] == "madre")[0]["p"] + Vector2(-80, 40)
	await pasar(1.2)
	await foto("e17_madre")
	o.v.enemigos.clear()
	o.v.pelea = false
	# El final
	g.aqui = g.jardin
	g.estrellas[g.jardin]["oculta"] = false
	o._llegar(Vector2(80, 0))
	o.v.empezar_final(Vuelo.lugar(g.estrellas[g.jardin]["planetas"][0]))
	o.v.pos = o.v.brote + Vector2(0, 40)
	await pasar(5.0)
	await foto("e18_brote")
	o.bajar(0)
	o.estado = "vuelo"
	o.panel.cerrar()
	o.panel.abrir_siembra()
	await pasar(0.4)
	await foto("e19_siembra")
	o.panel._regalo = "aletas"
	o.panel._final()
	await pasar(0.5)
	await foto("e20_final")
	o.panel.cerrar()
	o.panel.abrir_rastros()
	await pasar(0.3)
	await foto("e21_rastros")
	get_tree().quit()


func pasar(s: float) -> void:
	var t := 0.0
	while t < s:
		await get_tree().process_frame
		t += get_process_delta_time()


func foto(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [carpeta, n])
