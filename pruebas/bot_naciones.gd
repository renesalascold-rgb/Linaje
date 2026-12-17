extends Node
## Simula partidas completas de las naciones, sin dibujar, para medir el equilibrio.
## godot --headless res://pruebas/bot_naciones.tscn -- partidas=20 anos=40 estilo=habil|diplomatico|guerrero|mixto|quieto

func _ready() -> void:
	var partidas := 12
	var anos := 45
	var estilo := "mixto"
	var ver := false
	var detalle := 0
	var guardia := true
	var herencia := []                     # Como quedan los clanes en una partida normal de la tribu
	for a in OS.get_cmdline_user_args():
		var p := a.split("=")
		match p[0]:
			"partidas": partidas = int(p[1])
			"anos": anos = int(p[1])
			"estilo": estilo = p[1]
			"tribu": herencia = {"amigos": ["aliado", "aliado", "aliado", "aliado", "libre", "aliado", "aliado"], "fuertes": ["dominado", "dominado", "dominado", "dominado", "dominado", "dominado", "libre"], "mixta": ["aliado", "dominado", "aliado", "dominado", "aliado", "aliado", "libre"]}[p[1]]
			"guardia": guardia = p[1] == "1"
			"detalle": detalle = int(p[1])
			"ver": ver = p[1] == "1"
	var gana := {}
	var meses := 0.0
	var t0 := Time.get_ticks_msec()
	for k in partidas:
		seed(400 + k)
		var mapa := Continente.new(900 + k * 37)
		var s := Naciones.new(mapa)
		s.fundar("Tu nación", Color("7df3e1"), {}, herencia)
		s.heredar(herencia, {})
		s.guardia = guardia
		s.nac[0]["gusto"] = {"general": {"guerra": 1.0, "dinero": 0.4, "ciencia": 0.35}, "banquero": {"guerra": 0.35, "dinero": 1.0, "ciencia": 0.45}, "cientifico": {"guerra": 0.4, "dinero": 0.45, "ciencia": 1.1}, "mixto": {"guerra": 0.6, "dinero": 0.8, "ciencia": 0.7}, "habil": {"guerra": 0.5, "dinero": 1.0, "ciencia": 0.7}, "guerrero": {"guerra": 1.0, "dinero": 0.7, "ciencia": 0.5}, "diplomatico": {"guerra": 0.4, "dinero": 1.0, "ciencia": 0.8}, "quieto": {"guerra": 0.0, "dinero": 0.0, "ciencia": 0.0}}[estilo]
		s.suceso.connect(_responder.bind(s, estilo))
		var antes := 0
		var linea := PackedStringArray()
		while not s.terminado and s.mes < anos * 12:
			s.avanzar(0.1)
			if int(s.mes) != antes:
				antes = int(s.mes)
				if estilo in ["habil", "guerrero", "diplomatico"]:
					_habil(s, estilo)
				elif estilo != "quieto":
					s.pensar(0)
					for n in range(1, 6):
						s.aliar(0, n)
				if detalle and antes % 12 == 0:
					for n in (6 if detalle > 1 else 1):
						var x: Dictionary = s.nac[n]
						var ed := {}
						for r in s.regiones_de(n):
							for e in s.reg[r]["edif"]:
								ed[e] = ed.get(e, 0) + s.reg[r]["edif"][e]
						print("   m%d %s reg %d gente %.0f animo %.0f $%d (%+.1f) c %.1f com %d mad %d hie %d cri %d bie %d f %.0f inv %d rel %s %s" % [antes, x["corto"], s.regiones_de(n).size(), x.get("gente", 0), x["animo"], x["dinero"], x["ingreso"], x["da_ciencia"],
							x["bienes"]["comida"], x["bienes"]["madera"], x["bienes"]["hierro"], x["bienes"]["cristal"], x["bienes"]["bienes"], s.fuerza(n), x["inventos"].size(), x["rel"].map(func(v): return int(v)), "G%s" % [range(6).filter(func(m): return x["guerra"][m])] + " A%s" % [range(6).filter(func(m): return x["alianza"][m])] + " c%d" % s.confianza(n) + (" " + str(ed) if detalle > 2 else "")])
				if antes % 60 == 0:
					linea.append("a%d %s" % [antes / 12, "/".join(range(6).map(func(n): return "%d·%d" % [s.regiones_de(n).size(), s.cuenta(n)] if s.nac[n]["vivo"] else "-"))])
		var q: String = ("nadie" if s.ganador < 0 else ("YO" if s.ganador == 0 else s.nac[s.ganador]["corto"])) + " " + s.como
		gana[q] = gana.get(q, 0) + 1
		meses += s.mes
		if ver:
			print("%2d  %-20s mes %d | %s | $%d inv %d f %d" % [k + 1, q, s.mes, "  ".join(linea), s.nac[0]["dinero"], s.nac[0]["inventos"].size(), s.fuerza(0)])
	print(estilo, " ", gana, " | duración media %.0f meses (%.0f min a velocidad 1) | %d ms por partida" % [meses / partidas, meses / partidas * DatosNaciones.SEG_MES / 60.0, (Time.get_ticks_msec() - t0) / partidas])
	get_tree().quit()


func _responder(x: Dictionary, s: Naciones, estilo: String) -> void:
	if estilo == "quieto" or not s.alcanza(x["b"][1]):
		s.efecto(x["a"][1])
	elif x["clave"] == "llamado":
		s.efecto(x["a" if s.fuerza(0) > s.fuerza(int(x["a"][1]["guerra"])) * 0.7 else "b"][1])
	elif x["clave"] == "ultimatum":
		s.efecto(x["b"][1])
	else:
		s.efecto(x["a" if s.alcanza(x["a"][1]) else "b"][1])


func _junto(s: Naciones, n: int) -> bool:
	return s.regiones_de(0).any(func(r): return s.c.vecinos[r].any(func(w): return s.reg[w]["dueno"] == n))


## Juega como alguien atento. habil: se alía con quien puede y conquista a quien no. diplomatico: casi nunca empieza guerras. guerrero: va por todas.
func _habil(s: Naciones, estilo: String) -> void:
	var yo: Dictionary = s.nac[0]
	var guerra: bool = yo["guerra"].has(true)
	var vivas := range(1, 6).filter(func(n): return s.nac[n]["vivo"])
	for n in vivas:
		if not yo["trato"][n] and not yo["guerra"][n]:
			s.tratar(0, n)
		if estilo != "guerrero" or yo["rel"][n] > 60.0:
			s.aliar(0, n)
		if yo["guerra"][n]:
			var p := s.precio_paz(0, n)
			if p >= 0.0 and p < yo["dinero"] * 0.6 and (s.fuerza(0) < s.fuerza(n) * 1.2 or estilo == "diplomatico"):
				s.paz(0, n)
	yo["gusto"] = {"guerra": 0.35, "dinero": 1.0, "ciencia": 0.8} if s.mes < 70 else {"guerra": 0.6, "dinero": 0.8, "ciencia": 0.9}
	yo["pesos"] = {"obra": 0.5, "inf": 0.38, "tropa": 0.12} if s.mes < 60 else {"obra": 0.52, "inf": 0.14, "tropa": 0.34}
	if estilo == "guerrero":
		yo["gusto"] = {"guerra": 1.1, "dinero": 0.7, "ciencia": 0.55}
		yo["pesos"] = {"obra": 0.5, "inf": 0.3, "tropa": 0.2} if s.mes < 50 else {"obra": 0.42, "inf": 0.12, "tropa": 0.46}
	if s.mes > 110.0 and not s.faltan(0).all(func(n): return s.cumple(0, n)):   # Lo que falta no se arregla hablando
		yo["gusto"] = {"guerra": 0.9, "dinero": 0.8, "ciencia": 0.6}
		yo["pesos"] = {"obra": 0.35, "inf": 0.25, "tropa": 0.4}
	if guerra:
		yo["gusto"]["guerra"] = 0.9
		yo["pesos"] = {"obra": 0.3, "inf": 0.1, "tropa": 0.6}
	# Regalos a la que esté más cerca de aliarse, y primero calmar a la más peligrosa
	if estilo != "guerrero" and yo["dinero"] > s.costo_regalo() * (1.6 if s.mes > 40.0 else 2.6):
		var mejor := -1
		var v := -1e9
		for n in vivas:
			if yo["guerra"][n] or yo["alianza"][n] or s.espera_regalo(0, n) > 0.0:
				continue
			var p: float = yo["rel"][n] + (40.0 if s.cumple(0, n) else 0.0)
			if yo["rel"][n] < 0.0 and s.fuerza(n) > s.fuerza(0):
				p += 70.0
			if p > v:
				v = p
				mejor = n
		if mejor > 0:
			s.regalar(0, mejor)
		for a in vivas:
			for b in vivas:
				var k := s.costo_mediar(0, a, b)
				if k > 0.0 and k < yo["dinero"] * 0.5:
					s.mediar(0, a, b)
	# Conquistar: a la más débil que se tenga junto
	if not guerra and (estilo != "diplomatico" or s.mes > 170.0) and s.mes > (40.0 if estilo == "guerrero" else 80.0):
		var mejor := -1
		var v := (1.2 if estilo == "guerrero" else 1.5) - clampf((s.mes - 130.0) / 200.0, 0.0, 0.5) - (0.35 if s.cuenta(0) >= 3 else 0.0)
		for n in vivas:
			if yo["alianza"][n] or yo["tregua"][n] > s.mes or not _junto(s, n) or (estilo == "habil" and yo["rel"][n] > 30.0):
				continue
			var aliadas := 0.0
			for m in vivas:
				if m != n and s.nac[m]["alianza"][n]:
					aliadas += s.fuerza(m) * 0.4
			var k := s.fuerza(0) / maxf(s.fuerza(n) + aliadas, 10.0)
			if k > v:
				v = k
				mejor = n
		if mejor > 0:
			s.declarar(0, mejor)
	yo["manual"] = estilo == "guerrero"
	_atacar_junto(s)
	s.pensar(0)
	yo["impuesto"] = 1 if yo["animo"] > 45.0 else 0


## Como lo haría una persona con los botones del juego: junta lo que haga falta, llegan al mismo tiempo, y defiende lo que peligra.
func _atacar_junto(s: Naciones) -> void:
	var yo: Dictionary = s.nac[0]
	if not yo["guerra"].has(true):
		return
	for p in s.peligros(0):
		if p["contra"] * 1.25 > p["mia"] + p["viene"]:
			s.mandar(0, Consejero.ayuda(s, p), p["r"], false)
	for r in s.reg.size():                     # Salirse de las batallas perdidas
		if s.reg[r]["dueno"] != 0 and s.hay_pelea(r):
			var f := s.fuerza_tropas(s.tropas_de(r, 0), 0)
			if f > 0.0 and f < s.defensa(r) * 0.6:
				s.retirar(0, r)
	var mejor := -1
	var v := 0.0
	for r in s.reg.size():
		var d: int = s.reg[r]["dueno"]
		if d <= 0 or not yo["guerra"][d] or s.marchas.any(func(m): return m["n"] == 0 and m["ruta"][-1] == r):
			continue
		var l := s.bastantes(0, r, s.defensa(r) * 1.5)
		if Consejero.suma(l) < s.defensa(r) * 1.3:
			continue
		var k: float = (4.0 + s.usados(r) + s.reg[r]["gente"]) * (2.5 if s.reg[r]["capital"] == d else 1.0) / (s.defensa(r) + 8.0)
		if k > v:
			v = k
			mejor = r
	if mejor >= 0:
		s.mandar(0, s.bastantes(0, mejor, s.defensa(mejor) * 1.5), mejor)
