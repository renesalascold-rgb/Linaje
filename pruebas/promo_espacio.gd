extends Node
## Escenas del espacio para el video promocional. Imprime MARCA nombre segundo para saber dónde cortar.
## xvfb-run -a godot --fixed-fps 30 --write-movie /tmp/x.avi res://pruebas/promo_espacio.tscn

var o: Espacio
var t := 0.0


func _process(d: float) -> void:
	t += d


func marca(n: String) -> void:
	print("MARCA %s %.2f" % [n, t])


func esperar(s: float) -> void:
	for k in int(s * 30.0):
		await get_tree().process_frame


## Pilotea solo: se acerca al enemigo más cercano, le da vueltas, dispara y usa el don si lo rodean.
func pelear(tope: float, cuidar := false) -> void:
	var g := o.g
	var vuelta := 1.0
	var s := 0.0
	while s < tope and (o.v.pelea or cuidar and o.v.oleada >= 0.0):
		var l: Array = o.v.enemigos.filter(func(e): return e["t"] != "roca")
		var ref := o.v.brote if cuidar and o.v.brote != Vector2.INF else o.v.pos
		if l.is_empty():
			o.v.entrada = ((ref + Vector2(0, 40) - o.v.pos) / 40.0).limit_length(1.0)
			o.v.fuego = false
		else:
			l.sort_custom(func(a, b): return a["p"].distance_to(ref) < b["p"].distance_to(ref))
			var m: Vector2 = l[0]["p"]
			var u := (m - o.v.pos)
			var dd := u.length()
			u /= maxf(dd, 0.1)
			var lejos := 58.0 if l[0]["t"] == "madre" else 64.0
			if int(s / 3.5) % 2 == 1:
				vuelta = -1.0
			else:
				vuelta = 1.0
			o.v.entrada = (u * clampf((dd - lejos) / 25.0, -1.0, 1.0) + u.orthogonal() * 0.6 * vuelta).limit_length(1.0)
			if o.v.pos.length() < 55.0:
				o.v.entrada = (o.v.entrada + o.v.pos.normalized() * 1.5).limit_length(1.0)
			o.v.fuego = dd < 130.0
			var cerca := l.filter(func(e): return e["p"].distance_to(o.v.pos) < 85.0).size()
			if cerca >= 4 and o.v.espera_don <= 0.0:
				o.v.usar_don()
		g.nave["vida"] = maxf(g.nave["vida"], g.vida_max() * 0.4)
		await get_tree().process_frame
		s += 1.0 / 30.0
	o.v.fuego = false
	o.v.entrada = Vector2.ZERO


func volar_a(p: Vector2, cerca := 20.0, tope := 8.0) -> void:
	var s := 0.0
	while s < tope and o.v.pos.distance_to(p) > cerca:
		var u := (p - o.v.pos).normalized()
		if o.v.pos.length() < 60.0:
			u = (u + o.v.pos.normalized() * 1.4).normalized()
		o.v.entrada = u
		await get_tree().process_frame
		s += 1.0 / 30.0
	o.v.entrada = Vector2.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(21)
	Especie.ajustes = {"sonido": true, "musica": true, "vibrar": false, "consejos": false}
	Especie.nueva(4242)
	Especie.etapa = "ciudad"
	Especie.don = "descarga"
	Especie.generacion = 18
	for m in ["coraza", "aletas", "linterna", "mandibula", "espinas", "ojos", "cresta"]:
		Especie.genes[m] = 2
	Especie.genes["pares"] = 2
	Especie.genes["tono"] = 0.47
	Especie.despegar()
	o = load("res://escenas/espacio.tscn").instantiate()
	o.set_meta("bot", true)
	add_child(o)
	await get_tree().process_frame
	var g := o.g
	o.mision = DatosEspacio.MISIONES.size()
	g.nave["partes"] = {"casco": 2, "canon": 2, "escudo": 1, "motor": 2, "vela": 2, "bodega": 1, "antena": 2}
	g.nave["vida"] = g.vida_max()
	g.nave["energia"] = g.energia_max()
	g.nave["lumen"] = 640.0
	for k in [0, 1]:
		g.pueblos[k]["alianza"] = true
		g.pueblos[k]["conocido"] = true
	for s in g.estrellas.size():
		g.estrellas[s]["vista"] = g.distancia(g.casa, s) < 330.0
	var casa: Dictionary = g.estrellas[g.casa]["planetas"][1]
	casa["colonia"]["edif"] = {"domo": 2, "puerto": 1, "faro": 1, "astillero": 1}
	casa["colonia"]["gente"] = 14.0
	o.v.entrar()
	o.v.pos = Vuelo.lugar(casa) + Vector2(-20, 40)
	o.v.mira = Vector2(1, 0.4).normalized()
	o.cam = o.v.pos - o.vista * 0.5
	o.panel._titulo_t = 0.0
	# A: sale de su mundo
	marca("sale")
	await volar_a(Vector2(70, -40), 20.0, 5.0)
	# B: el mapa y el salto
	var s := -1
	for q in g._cercanas(g.casa):
		if g.puede_saltar(q) and g.estrellas[q]["dueno"] == Galaxia.NADIE and not g.estrellas[q]["nido"] and q != g.jardin:
			s = q
			break
	g.estrellas[s]["plaga"] = 7.5
	g.estrellas[s]["vista"] = true
	marca("mapa")
	o.panel.abrir_mapa()
	await esperar(1.0)
	o.panel._mapa._va = g.estrellas[s]["pos"]
	await esperar(0.8)
	o.panel._mapa.sel = s
	o.panel._ver_estrella(s)
	Sonido.tocar("toque")
	await esperar(1.6)
	o.panel.cerrar()
	o.saltar_a(s)
	marca("salto")
	while o.estado == "salto":
		await get_tree().process_frame
	# C: la pelea con escoltas
	marca("pelea")
	await esperar(1.0)
	await pelear(26.0)
	marca("limpia")
	await esperar(3.5)
	# D: su colonia por dentro
	g.aqui = g.casa
	o._llegar(Vector2(-60, 30))
	o.panel._titulo_t = 0.0
	o.v.pos = Vuelo.lugar(casa) + Vector2(0, casa["r"] + 10.0)
	marca("colonia")
	o.bajar(1)
	await esperar(2.5)
	o.panel._pestana_ver("cuidar")
	await esperar(2.0)
	o.panel._pestana_ver("puerto")
	await esperar(2.0)
	o.panel._despegar()
	# E: la Madre
	var nido := -1
	for i in g.estrellas.size():
		if g.estrellas[i]["nido"]:
			nido = i
	for i in [0, 1, 2, 3]:
		g.hallar(i)
	g.aqui = nido
	o._llegar(Vector2(80, -20))
	var madre: Array = o.v.enemigos.filter(func(e): return e["t"] == "madre")
	o.v.pos = madre[0]["p"] + Vector2(-150, 60)
	o.cam = o.v.pos - o.vista * 0.5
	marca("madre")
	await pelear(22.0)
	marca("madre_fin")
	await esperar(1.0)
	o.panel.cerrar()
	# F: el Jardín
	g.aqui = g.jardin
	g.estrellas[g.jardin]["oculta"] = false
	o._llegar(Vector2(90, 0))
	o.panel._titulo_t = 0.0
	var pj: Dictionary = g.estrellas[g.jardin]["planetas"][0]
	o.v.pos = Vuelo.lugar(pj) + Vector2(-40, pj["r"] + 30.0)
	o.cam = o.v.pos - o.vista * 0.5
	o.v.empezar_final(Vuelo.lugar(pj), 16.0)
	o.panel.titulo("Cuida el brote", "¡Vienen las polillas!")
	marca("brote")
	await pelear(18.0, true)
	marca("siembra")
	await esperar(3.0)
	o.panel._regalo = "aletas"
	o.panel._final()
	marca("final")
	await esperar(4.0)
	# G: para el cierre, sin interfaz: la nave pasa junto a su mundo
	o.panel.cerrar()
	o.panel.visible = false
	o.panel.controles.visible = false
	g.aqui = g.casa
	o._llegar(Vector2(-60, 30))
	o.v.enemigos.clear()
	o.v.pelea = false
	o.panel._titulo_t = 0.0
	var pc: Dictionary = g.estrellas[g.casa]["planetas"][1]
	o.v.pos = Vuelo.lugar(pc) + Vector2(-120, -10)
	o.v.mira = Vector2.RIGHT
	o.cam = o.v.pos - o.vista * 0.5
	marca("cierre")
	for i in 240:
		o.v.entrada = Vector2(0.32, -0.04)
		o.panel.visible = false
		await get_tree().process_frame
	marca("fin")
	get_tree().quit()
