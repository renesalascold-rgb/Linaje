extends Node
## Simula partidas completas de las naciones, sin dibujar, para medir el equilibrio.
## godot --headless res://pruebas/bot_naciones.tscn -- partidas=20 anos=40 estilo=general|banquero|cientifico|mixto|quieto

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
		s.nac[0]["gusto"] = {"general": {"guerra": 1.0, "dinero": 0.4, "ciencia": 0.35}, "banquero": {"guerra": 0.35, "dinero": 1.0, "ciencia": 0.45}, "cientifico": {"guerra": 0.4, "dinero": 0.45, "ciencia": 1.1}, "mixto": {"guerra": 0.6, "dinero": 0.8, "ciencia": 0.7}, "habil": {"guerra": 0.5, "dinero": 1.0, "ciencia": 0.7}, "guerrero": {"guerra": 1.0, "dinero": 0.7, "ciencia": 0.5}, "mercader": {"guerra": 0.35, "dinero": 1.2, "ciencia": 0.5}, "quieto": {"guerra": 0.0, "dinero": 0.0, "ciencia": 0.0}}[estilo]
		var antes := 0
		var linea := PackedStringArray()
		while not s.terminado and s.mes < anos * 12:
			s.avanzar(0.1)
			if int(s.mes) != antes:
				antes = int(s.mes)
				if estilo in ["habil", "guerrero", "mercader"]:
					_habil(s, estilo)
				elif estilo != "quieto":
					s.pensar(0)
				if detalle and antes % 12 == 0:
					for n in (6 if detalle > 1 else 1):
						var x: Dictionary = s.nac[n]
						var ed := {}
						for r in s.regiones_de(n):
							for e in s.reg[r]["edif"]:
								ed[e] = ed.get(e, 0) + s.reg[r]["edif"][e]
						print("   m%d %s reg %d gente %.0f animo %.0f $%d (%+.1f) c %.1f com %d mad %d hie %d cri %d bie %d f %.0f inv %d rel %s %s" % [antes, x["corto"], s.regiones_de(n).size(), x.get("gente", 0), x["animo"], x["dinero"], x["ingreso"], x["da_ciencia"],
							x["bienes"]["comida"], x["bienes"]["madera"], x["bienes"]["hierro"], x["bienes"]["cristal"], x["bienes"]["bienes"], s.fuerza(n), x["inventos"].size(), x["rel"].map(func(v): return int(v)), ed])
				if antes % 60 == 0:
					linea.append("a%d %s" % [antes / 12, "/".join(range(6).map(func(n): return "%d:%d%%" % [s.regiones_de(n).size(), s.parte_mundo(n) * 100.0] if s.nac[n]["vivo"] else "-"))])
		var q: String = ("nadie" if s.ganador < 0 else ("YO" if s.ganador == 0 else s.nac[s.ganador]["corto"])) + " " + s.como
		gana[q] = gana.get(q, 0) + 1
		meses += s.mes
		if ver:
			print("%2d  %-20s mes %d | %s | $%d inv %d f %d" % [k + 1, q, s.mes, "  ".join(linea), s.nac[0]["dinero"], s.nac[0]["inventos"].size(), s.fuerza(0)])
	print(estilo, " ", gana, " | duración media %.0f meses (%.0f min a velocidad 1) | %d ms por partida" % [meses / partidas, meses / partidas * DatosNaciones.SEG_MES / 60.0, (Time.get_ticks_msec() - t0) / partidas])
	get_tree().quit()


## Juega como alguien atento: hace tratados, calma a los peligrosos, gasta según el momento y frena al que va ganando.
func _habil(s: Naciones, estilo: String) -> void:
	var yo: Dictionary = s.nac[0]
	var guerra: bool = yo["guerra"].has(true)
	var lider := 1
	for n in range(1, 6):
		if s.nac[n]["vivo"]:
			if not yo["trato"][n]:
				s.tratar(0, n)
			if yo["guerra"][n]:
				var p := s.precio_paz(0, n)
				if p >= 0.0 and p < yo["dinero"] * 0.6 and s.fuerza(0) < s.fuerza(n) * 1.3:
					s.paz(0, n)
			elif yo["rel"][n] < -2.0 and yo["dinero"] > 90.0 and s.fuerza(n) > s.fuerza(0) * 0.8 and int(s.mes) % 2 == 0:
				s.regalar(0, n)
			if s.parte_mundo(n) > s.parte_mundo(lider):
				lider = n
	yo["gusto"] = {"guerra": 0.35, "dinero": 1.0, "ciencia": 0.8} if s.mes < 70 else {"guerra": 0.5, "dinero": 0.8, "ciencia": 1.1}
	yo["pesos"] = {"obra": 0.5, "inf": 0.38, "tropa": 0.12} if s.mes < 60 else {"obra": 0.6, "inf": 0.22, "tropa": 0.18}
	match estilo:
		"guerrero":
			yo["gusto"] = {"guerra": 1.1, "dinero": 0.7, "ciencia": 0.55}
			yo["pesos"] = {"obra": 0.5, "inf": 0.3, "tropa": 0.2} if s.mes < 50 else {"obra": 0.42, "inf": 0.12, "tropa": 0.46}
			if not guerra and s.mes > 40:
				var mejor := -1
				var v := 0.0
				for n in range(1, 6):
					var k := s.fuerza(0) / maxf(s.fuerza(n), 10.0)
					if s.nac[n]["vivo"] and k > 1.15 and yo["tregua"][n] <= s.mes and s.regiones_de(0).any(func(r): return s.c.vecinos[r].any(func(w): return s.reg[w]["dueno"] == n)):
						if k * (0.5 + s.avance_ciencia(n)) > v:
							v = k * (0.5 + s.avance_ciencia(n))
							mejor = n
				if mejor > 0:
					s.declarar(0, mejor)
		"mercader":
			yo["gusto"] = {"guerra": 0.35, "dinero": 1.3, "ciencia": 0.5}
			yo["pesos"] = {"obra": 0.48, "inf": 0.38, "tropa": 0.14}
	if guerra:
		yo["gusto"]["guerra"] = 0.9
		yo["pesos"] = {"obra": 0.3, "inf": 0.1, "tropa": 0.6}
	# El que va a ganar es el problema de todos
	var l: Dictionary = s.nac[lider]
	if l["vivo"] and ((l["estudia"] == "estrella" and l["ciencia"] > 400.0) or l["meses_eco"] > 2 or s.dominio(lider) > 0.36):
		for n in range(1, 6):
			var k := s.costo_incitar(0, n, lider)
			if k > 0.0 and k < yo["dinero"] * 0.7:
				s.incitar(0, n, lider)
				break
		if not yo["guerra"][lider] and s.fuerza(0) > s.fuerza(lider) * 0.8:
			s.declarar(0, lider)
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
