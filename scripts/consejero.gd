class_name Consejero
extends RefCounted
## Mira la partida y dice qué conviene hacer. Cada tarjeta es {clave, icono, texto, botones: [[texto, acción]], urgente}.
## `peligro` es lo que no puede esperar; `consejos`, todo lo demás, de lo más a lo menos importante.

const D := preload("res://scripts/datos_naciones.gd")


## Grupos que conviene mandar para que esa región aguante.
static func ayuda(s: Naciones, p: Dictionary) -> Array:
	return s.bastantes(0, p["r"], maxf(p["contra"] * 1.4 - p["mia"] - p["viene"], 1.0))


static func suma(l: Array) -> float:
	var f := 0.0
	for g in l:
		f += g["f"]
	return f


static func peligro(o: MapaNaciones) -> Dictionary:
	var s := o.s
	var l := s.peligros(0)
	if l.is_empty():
		return {}
	var p: Dictionary = l[0]
	var r: int = p["r"]
	var quien: String = s.nac[p["n"]]["corto"]
	var aguanta: bool = p["mia"] + p["viene"] > p["contra"] * 1.25
	var t := "¡%s ataca %s!" % [quien, o.c.nombres[r]] if p["llega"] <= 0.0 else ("%s está por llegar a %s" % [quien, o.c.nombres[r]] if p["llega"] < 0.6 else "%s va a %s: %s" % [quien, o.c.nombres[r], MapaNaciones.meses(p["llega"])])
	var cae := s.aguante(r)
	if s.reg[r].get("toma", 0.0) > 0.0:
		t = "¡%s está tomando %s!" % [quien, o.c.nombres[r]]
	var t2 := "Aguantas, no hace falta más"
	var bs := []
	var g := ayuda(s, p)
	if not aguanta:
		t2 = "No alcanza. Cae en " + MapaNaciones.meses(cae)
	elif p["viene"] > 0.0 and p["mia"] < p["contra"] * 1.25:
		t2 = "La ayuda llega en %s" % MapaNaciones.meses(p["ayuda"]) if p["ayuda"] < cae else "La ayuda llega tarde, pero puede recuperarla"
	var sobra: bool = p["mia"] + p["viene"] + suma(g) > p["contra"]
	if not aguanta:
		if not g.is_empty():
			bs.append(["Defender +%d" % suma(g), func():
				var q := s.peligros(0).filter(func(x): return x["r"] == r)
				if not q.is_empty():
					s.mandar(0, ayuda(s, q[0]), r, false)
					o.hechos["mover"] = true
					Sonido.tocar("motor")])
		if g.is_empty() or not sobra:            # Ni con todas: queda negociar o hacer más
			t2 = ("Ni con todas alcanza. " if not g.is_empty() else "No hay más tropas. ") + "Cae en " + MapaNaciones.meses(cae)
			var paz := s.precio_paz(0, p["n"])
			var c := _taller(s)
			if paz >= 0.0 and paz <= s.nac[0]["dinero"]:
				bs.append(["Paz $%d" % paz if paz > 0.0 else "Firmar paz", func(): s.paz(0, p["n"])])
			elif c >= 0:
				bs.append(["Fabricar", o.panel.abrir_vehiculos.bind(c)])
	if bs.size() < 2:
		bs.append(["Ver", o.ver.bind(r)])
	return {"clave": "peligro%d:%s" % [r, ",".join(bs.map(func(x): return x[0].left(4)))], "icono": "escudo", "texto": t, "texto2": t2, "botones": bs, "urgente": true, "r": r, "mas": l.size() - 1,
		"barra": [p["mia"], p["viene"], p["contra"], s.nac[p["n"]]["color"]]}


static func _taller(s: Naciones) -> int:
	var mejor := -1
	for r in s.regiones_de(0):
		if s.reg[r]["edif"].has("cuartel") and not s.hay_pelea(r) and (mejor < 0 or not s.tropas_de(r, 0).is_empty()):
			mejor = r
	return mejor


## Región tuya con lugar para construir, de preferencia donde `tipo` rinde más.
static func _lugar(s: Naciones, tipo: String) -> int:
	var mejor := -1
	var v := -1.0
	for r in s.regiones_de(0):
		if s.usados(r) < s.cupo_obras(r) and not s.hay_pelea(r):
			var p: float = s.rinde(r, tipo, 0) + s.reg[r]["gente"] * 0.01
			if p > v:
				v = p
				mejor = r
	return mejor


static func consejos(o: MapaNaciones) -> Array:
	var s := o.s
	var yo: Dictionary = s.nac[0]
	var mias := s.regiones_de(0)
	var l := []
	var add := func(clave: String, icono: String, texto: String, bot: String, f: Callable) -> void:
		l.append({"clave": clave, "icono": icono, "texto": texto, "botones": [[bot, f]], "urgente": false})
	var rivales := range(1, s.nac.size()).filter(func(n): return s.nac[n]["vivo"])
	var enemigos := rivales.filter(func(n): return yo["guerra"][n])

	if not o.hechos.has("practica") and (o.mision >= 3 or s.mes > 8.0 or not enemigos.is_empty()):
		add.call("practica", "escudo", "Aprende a mover y defender con tus tropas. Dura un minuto", "Practicar", o.ir_a_practica)

	# Batallas tuyas que van mal
	for r in s.reg.size():
		if s.reg[r]["dueno"] != 0 and s.hay_pelea(r):
			var f := s.fuerza_tropas(s.tropas_de(r, 0), 0)
			if f > 0.0 and f < s.defensa(r) * 0.75:
				add.call("retirar%d" % r, "escudo", "Vas perdiendo en %s. Retírate antes de quedarte sin tropas" % o.c.nombres[r], "Retirar", func(): s.retirar(0, r))

	# Alguien está por tener a todas
	for n in rivales:
		var x: Dictionary = s.nac[n]
		if s.cuenta(n) >= s.nac.size() - 2:
			add.call("gana%d" % n, "mundo", "A %s solo le falta una nación para ganar. Rompe sus alianzas o atácala" % x["corto"], "Ver", o.panel.abrir_nacion.bind(n))

	# Alianzas: lo que de verdad hace ganar
	for n in rivales:
		var x: Dictionary = s.nac[n]
		if s.puede_aliarse(0, n):
			add.call("alianza%d" % n, "trato", "%s aceptaría ser tu aliada. Es una menos para ganar" % x["corto"], "Aliarse", func(): s.aliar(0, n))

	# Comida
	var com: float = yo["cambio"].get("comida", 0.0)
	if com < -0.2 and yo["bienes"]["comida"] < -com * 9.0:
		var r := _lugar(s, "granja")
		var t := "Te estás quedando sin comida. Otra granja lo arregla" if yo["bienes"]["comida"] > 1.0 else "¡No hay comida! La gente se va a enojar"
		if r >= 0 and yo["dinero"] >= 30.0:
			add.call("comida", "comida", t, "Construir", o.panel.abrir_construir.bind(r, "granja"))
		else:
			add.call("comida", "comida", t.replace("Otra granja lo arregla", "Cómprala en el mercado"), "Mercado", o.panel.abrir_economia)

	# Guerra
	var taller := _taller(s)
	if taller < 0 and (s.mes > 10.0 or not enemigos.is_empty()):
		var r := _lugar(s, "cuartel")
		if r >= 0:
			add.call("taller", "martillo", "Sin un taller de guerra no puedes hacer vehículos para defenderte", "Construir", o.panel.abrir_construir.bind(r, "cuartel"))
	for n in enemigos:
		var x: Dictionary = s.nac[n]
		# Una frontera sola junto a tropas enemigas
		for r in mias:
			if s.hay_pelea(r):
				continue
			var junto := 0.0
			for v in o.c.vecinos[r]:
				if s.reg[v]["dueno"] == n:
					junto += s.fuerza_tropas(s.tropas_de(v, n), n)
			var viene := 0.0
			for m in s.marchas:
				if m["n"] == 0 and m["ruta"][-1] == r:
					viene += s.fuerza_tropas(m["tropas"], 0)
			if junto > (s.defensa(r) + viene) * 1.1:
				var g := s.bastantes(0, r, junto * 1.2 - s.defensa(r)).filter(func(h): return not _frontera(s, h["r"]))
				if not g.is_empty():
					add.call("frontera%d" % r, "escudo", "%s está débil y %s tiene %d de fuerza junto" % [o.c.nombres[r], x["corto"], junto], "Reforzar +%d" % suma(g), o.traer.bind(r, g))
					break
		# Un blanco fácil
		for r in s.regiones_de(n):
			if s.hay_pelea(r) or s.marchas.any(func(m): return m["n"] == 0 and m["ruta"][-1] == r):
				continue
			var g := s.grupos(0, r).filter(func(h): return h["k"] == 1)
			if suma(g) > s.defensa(r) * 1.6:
				add.call("blanco%d" % r, "lanza", "%s de %s está débil: tus %d ganarían fácil" % [o.c.nombres[r], x["corto"], suma(g)], "Atacar", o.traer.bind(r, g))
				break
		# Qué vehículo le gana
		var tipos := {}
		var total := 0
		for u in s.tropas_todas(n):
			tipos[u["t"]] = tipos.get(u["t"], 0) + 1
			total += 1
		for t in tipos:
			if total >= 4 and tipos[t] > total * 0.45 and taller >= 0:
				for v in D.VEHICULOS:
					var e: Dictionary = D.VEHICULOS[v]
					if e["gana"] == t and (e["pide"] == "" or s.tiene(0, e["pide"])):
						add.call("contra%d%s" % [n, t], "martillo", "%s usa mucho el %s: el %s le gana" % [x["corto"], D.VEHICULOS[t]["nombre"].to_lower(), e["nombre"].to_lower()], "Fabricar", o.panel.abrir_vehiculos.bind(taller, v))
						break
		var paz := s.precio_paz(0, n)
		if s.mes - yo.get("desde%d" % n, s.mes) > 6.0 and paz >= 0.0 and paz <= yo["dinero"] * 0.6 and s.fuerza(0) < s.fuerza(n) * 1.1:
			add.call("paz%d" % n, "trato", "%s aceptaría la paz%s" % [x["corto"], " por $%d" % paz if paz > 0.0 else ""], "Firmar", func(): s.paz(0, n))
	if not enemigos.is_empty():
		var g: Array = mias.filter(func(r): return not s.tropas_de(r, 0).is_empty() and not s.hay_pelea(r))
		if g.size() >= 4:
			g.sort_custom(func(a, b): return float(_frontera(s, a)) * 999.0 + s.fuerza_tropas(s.tropas_de(a, 0), 0) > float(_frontera(s, b)) * 999.0 + s.fuerza_tropas(s.tropas_de(b, 0), 0))
			add.call("juntar", "escudo", "Tus tropas están repartidas en %d lugares. Juntas pegan más" % g.size(), "Juntar", func(): o.traer(g[0], s.grupos(0, g[0])))
	elif s.mes > 14.0:
		for n in rivales:
			if yo["rel"][n] < -8.0 and s.fuerza(n) > s.fuerza(0) * 1.6 + 10.0 and mias.any(func(r): return o.c.vecinos[r].any(func(v): return s.reg[v]["dueno"] == n)):
				var t := "%s te tiene coraje y su ejército es más fuerte" % s.nac[n]["corto"]
				if taller >= 0 and yo["dinero"] > 60.0:
					add.call("debil", "escudo", t + ". Haz vehículos", "Fabricar", o.panel.abrir_vehiculos.bind(taller))
				elif yo["dinero"] >= s.costo_regalo():
					add.call("debil", "trato", t + ". Un regalo lo calma", "Regalar $%d" % s.costo_regalo(), func(): s.regalar(0, n))
				break

	# Dinero y acuerdos
	for n in rivales:
		if not yo["trato"][n] and not yo["guerra"][n] and s.duda_tratado(0, n) <= 0.0:
			add.call("trato%d" % n, "trato", "%s ya confía en ti: un tratado deja dinero cada mes" % s.nac[n]["corto"], "Firmar", func():
				if s.tratar(0, n):
					Sonido.tocar("unirse"))
			break
	for a in rivales:
		for b in rivales:
			var k := s.costo_mediar(0, a, b)
			if a < b and k > 0.0 and k <= yo["dinero"] * 0.5 and (yo["alianza"][a] or yo["alianza"][b]):
				add.call("mediar%d%d" % [a, b], "trato", "%s y %s pelean y las dos te escuchan. Si haces la paz, te lo agradecen" % [s.nac[a]["corto"], s.nac[b]["corto"]], "Mediar $%d" % k, func(): s.mediar(0, a, b))
	if s.mes > 24.0 and yo["dinero"] > s.costo_regalo() * 1.6:
		var cerca := -1
		for n in rivales:
			if yo["trato"][n] and not yo["alianza"][n] and s.cumple(0, n) and yo["rel"][n] < s.confianza(0) and s.espera_regalo(0, n) <= 0.0 and (cerca < 0 or yo["rel"][n] > yo["rel"][cerca]):
				cerca = n
		if cerca > 0:
			add.call("acercar%d" % cerca, "corazon", "A %s le falta poco para aliarse contigo: %d de %d de confianza" % [s.nac[cerca]["corto"], yo["rel"][cerca], s.confianza(0)], "Regalar $%d" % s.costo_regalo(), func(): s.regalar(0, cerca))
	if yo["animo"] < 40.0 and s.mes > 4.0:
		add.call("animo", "triste", "La gente está triste. Baja los impuestos o consigue bienes", "Economía", o.panel.abrir_economia)
	if yo["dinero"] > 150.0 + s.mes * 1.2:
		var libre := -1
		for r in s.reg.size():
			if s.reg[r]["dueno"] == Naciones.LIBRE and s.puede_invertir(0, r) and (libre < 0 or s.reg[r]["gente"] > s.reg[libre]["gente"]):
				libre = r
		var r2 := _lugar(s, "mercado")
		if r2 >= 0:
			add.call("lugar", "martillo", "Tienes dinero guardado y lugares vacíos en %s" % o.c.nombres[r2], "Construir", o.panel.abrir_construir.bind(r2))
		elif libre >= 0:
			add.call("invertir", "dinero", "Tienes dinero guardado. Invierte en %s y se unirá a ti" % o.c.nombres[libre], "Ver", o.ver.bind(libre))
	for g in D.BIENES:
		if g != "comida" and yo["bienes"][g] > 35.0 and s.precios[g] > D.PRECIO[g] * 1.25:
			add.call("caro" + g, g, "%s está a buen precio. Vende lo que te sobra" % D.NOMBRE_BIEN[g], "Vender 10", func():
				s.vender(0, g, 10.0)
				Sonido.tocar("moneda", 0.9))
			break
	return l


## ¿Toca tierra de alguien con quien estás en guerra?
static func _frontera(s: Naciones, r: int) -> bool:
	return s.c.vecinos[r].any(func(v): return s.reg[v]["dueno"] > 0 and s.nac[0]["guerra"][s.reg[v]["dueno"]])
