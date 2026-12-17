extends Node
## Simula la etapa del espacio completa, con combates incluidos, para medir duración y dificultad.
## godot --headless res://pruebas/bot_espacio.tscn -- partidas=4 estilo=habil|torpe|quieto ver=1

const PASO := 1.0 / 20.0
var g: Galaxia
var v: Vuelo
var estilo := "habil"
var seg := 0.0                        ## Segundos de juego
var ver := false
var cuenta := {}
var ganada := false
var perdida := false
var haciendo := ""
var atascos := {}
var _compras := {}                    ## bien -> dónde se compró, para no vender ahí mismo


func _ready() -> void:
	var partidas := 4
	var minutos := 75.0
	for a in OS.get_cmdline_user_args():
		var p := a.split("=")
		match p[0]:
			"partidas": partidas = int(p[1])
			"estilo": estilo = p[1]
			"minutos": minutos = float(p[1])
			"ver": ver = p[1] == "1"
	var t0 := Time.get_ticks_msec()
	var res := {}
	var total := 0.0
	for k in partidas:
		seed(70 + k)
		Especie.nueva(500 + k)
		Especie.don = ["destello", "esporas", "remolino", "descarga"][k % 4]
		for m in ["coraza", "mandibula", "ojos", "aletas"]:
			Especie.genes[m] = 1 + k % 2
		g = Galaxia.new()
		g.formar(900 + k * 13)
		v = Vuelo.new(g)
		ganada = false
		perdida = false
		g.fin.connect(func(_x): perdida = true)
		if ver:
			g.aviso.connect(func(t, s, urge): if urge: print("      %4.1f min (c%d): %s [estoy a %d] %s" % [seg / 60.0, g.ciclo, t, g.distancia(g.aqui, s), haciendo]))
		seg = 0.0
		cuenta = {"saltos": 0, "peleas": 0, "ventas": 0, "colonias": 0, "partes": 0, "rastros": 0, "cuidados": 0, "dormida": 0}
		_compras = {}
		atascos = {}
		v.entrar()
		var n := 0
		while seg < minutos * 60.0 and not ganada and not perdida and n < 3000:
			n += 1
			var antes := seg
			haciendo = ""
			_decidir()
			if seg - antes < 1.0:
				atascos[haciendo] = atascos.get(haciendo, 0) + 1
				_esperar(4.0)
		var q := "GANA" if ganada else ("pierde" if perdida else "sin acabar")
		res[q] = res.get(q, 0) + 1
		total += seg
		if ver:
			print("%2d %-8s %-10s %4.1f min ciclo %d rastros %d muertes %d lumen %d partes %s colonias %d vida %d apagadas %d pueblos %s  %s" % [k + 1, g.forma, q, seg / 60.0, g.ciclo, g.rastros.filter(func(r): return r["hallado"]).size(), g.muertes, g.nave["lumen"], str(g.nave["partes"].values()),
				g.colonias().size(), g.vida_max(), g.estrellas.filter(func(e): return e["luz"] <= 0.0).size(), str(g.pueblos.map(func(p): return int(p["rel"]) if p["vivo"] else -999)), str(cuenta)])
			print("      trabas ", atascos)
			if not ganada:
				var r3: Dictionary = g.rastros[3]
				var p3: Dictionary = g.estrellas[r3["estrella"]]["planetas"][r3["planeta"]]
				print("      falta: ", range(6).filter(func(i): return not g.rastros[i]["hallado"]), " tejedoras ", g.pueblos[4], " camino3 ", g.camino(g.aqui, r3["estrella"]), " hab3 %d" % g.habitable(p3), " viva3 ", g.viva(r3["estrella"]), " carga ", g.nave["carga"], " aqui ", g.estrellas[g.aqui]["luz"], " haciendo ", haciendo)
	print(estilo, " ", res, " | media %.1f min | %d ms por partida" % [total / partidas / 60.0, (Time.get_ticks_msec() - t0) / partidas])
	get_tree().quit()


# ==================== Pilotar ====================
func _cuadro() -> void:
	v.avanzar(PASO)
	g.pasar(PASO / DatosEspacio.SEG_CICLO)
	seg += PASO
	v.eventos.clear()


func _esquivar() -> Vector2:
	var u := Vector2.ZERO
	if estilo == "torpe":
		return u
	for t in v.tiros:
		if not t["mio"] and t["p"].distance_to(v.pos) < 46.0:
			var w: Vector2 = t["v"].normalized().orthogonal()
			u += w * (1.0 if w.dot(v.pos - t["p"]) > 0.0 else -1.0) * 0.9
	for e in v.enemigos:
		var l: float = e["p"].distance_to(v.pos)
		if l < e["radio"] + 26.0:
			u += (v.pos - e["p"]).normalized() * 1.2
	return u


## Pelea hasta limpiar, caer o huir. Regresa si limpió.
func _pelear(tope := 150.0) -> bool:
	if not v.pelea:
		return true
	cuenta["peleas"] += 1
	var t := 0.0
	while v.pelea and not v.caida and t < tope:
		t += PASO
		var presa := {}
		var l := 1e9
		for e in v.enemigos:
			if e["t"] != "roca":
				var q: float = e["p"].distance_to(v.pos) - (60.0 if e["t"] == "capullo" else 0.0)
				if q < l:
					l = q
					presa = e
		if presa.is_empty():
			if v.oleada < 0.0:
				break
			v.entrada = ((v.brote - v.pos) / 40.0).limit_length(1.0)
			_cuadro()
			continue
		if v.oleada >= 0.0:                          # Quedarse junto al brote y matar lo que lo muerde
			l = 1e9
			for e in v.enemigos:
				if e["t"] != "roca" and e["p"].distance_to(v.brote) < l:
					l = e["p"].distance_to(v.brote)
					presa = e
		var d: float = presa["p"].distance_to(v.pos)
		var u: Vector2 = (presa["p"] - v.pos).normalized()
		var lejos := 78.0 if estilo != "torpe" else 34.0
		v.entrada = (u * clampf((d - lejos) / 24.0, -1.0, 1.0) + u.orthogonal() * 0.55 * (1.0 if int(t / 4.0) % 2 == 0 else -1.0) + _esquivar()).limit_length(1.0)
		if v.pos.length() < 52.0:
			v.entrada = (v.entrada + v.pos.normalized() * 1.5).limit_length(1.0)
		v.fuego = d < 124.0
		if v.vivos() > 3 and d < 70.0:
			v.usar_don()
		_cuadro()
		if g.nave["vida"] < g.vida_max() * 0.25 and estilo == "habil" and v.oleada < 0.0:
			if _huir():
				return false
	v.fuego = false
	if v.caida:
		g.caer()
		seg += 4.0
		v.entrar()
		return false
	if not v.pelea:
		g.cumplir()
	_juntar()
	return not v.pelea


func _huir() -> bool:
	for s in g._cercanas(g.aqui):
		if g.puede_saltar(s) and g.viva(s) and g.estrellas[s]["plaga"] <= 0.0 and g.estrellas[s]["piratas"] <= 0.0 and (g.estrellas[s]["dueno"] < 0 or not g.pueblos[g.estrellas[s]["dueno"]]["guerra"]):
			_esperar(1.5)
			if v.caida:
				return false
			_saltar(s)
			_curar()
			return true
	return false


func _esperar(t: float) -> void:
	while t > 0.0 and not v.caida:
		t -= PASO
		v.entrada = (_esquivar() + v.vel.normalized() * 0.4).limit_length(1.0)
		_cuadro()


func _juntar() -> void:
	var t := 0.0
	while not v.sueltos.is_empty() and t < 9.0:
		t += PASO
		var m: Dictionary = v.sueltos[0]
		for s in v.sueltos:
			if s["p"].distance_to(v.pos) < m["p"].distance_to(v.pos):
				m = s
		v.entrada = (m["p"] - v.pos).normalized()
		_cuadro()


func _ir_a(p: Dictionary) -> bool:
	if p.is_empty():
		return false
	var t := 0.0
	while t < 60.0 and not v.caida:
		t += PASO
		var m := Vuelo.lugar(p)
		if v.pos.distance_to(m) < p["r"] + 12.0:
			return true
		var u := (m - v.pos).normalized()
		if v.pos.length() < 60.0:                   # Rodear la estrella
			u = (u + v.pos.normalized() * 1.4).normalized()
		v.entrada = u
		_cuadro()
	return not v.caida


## Junto a la estrella se recarga la luz y, despacio, la vida.
func _curar(minimo := 0.85) -> void:
	var t := 0.0
	while t < 60.0 and g.viva(g.aqui) and not v.caida and (g.nave["energia"] < g.energia_max() * 0.95 or g.nave["vida"] < g.vida_max() * minimo):
		t += PASO
		var r := v.pos.length()
		v.entrada = (-v.pos.normalized() * clampf((r - 66.0) / 14.0, -1.0, 1.0) + v.pos.normalized().orthogonal() * 0.5).limit_length(1.0)
		_cuadro()
		if v.pelea:
			_pelear()
			return


func _saltar(s: int) -> bool:
	var de: Vector2 = g.estrellas[g.aqui]["pos"]
	if not g.saltar(s):
		return false
	cuenta["saltos"] += 1
	seg += 5.0                                   # Abrir el mapa, escoger y la animación
	v.entrar(de - g.estrellas[s]["pos"])
	g.cumplir()
	return true


func _viajar(s: int) -> bool:
	for intento in 14:
		if g.aqui == s:
			return true
		var c := g.camino(g.aqui, s)
		if c.size() < 2:
			return false
		if g.nave["energia"] < g.gasto(g.aqui, c[1]):
			_curar(0.5)
			while g.nave["energia"] < g.gasto(g.aqui, c[1]) and not v.caida:
				_esperar(2.0)
		if not _saltar(c[1]):
			return false
		if g.aqui != s and g.nave["energia"] < g.energia_max() * 0.5:
			_curar(0.6)
		if v.caida:
			g.caer()
			v.entrar()
			return false
	return false


# ==================== Decidir ====================
func _mundo_de(d: int) -> Dictionary:
	for p in g.estrellas[g.aqui]["planetas"]:
		if p["pueblo"] == d:
			return p
	return {}


func _decidir() -> void:
	if estilo == "quieto":
		for k in 200:
			_cuadro()
		return
	if v.pelea and g.estrellas[g.aqui]["nido"] and not _lista_para_madre():
		_huir()
	if v.pelea and not _pelear():
		return
	if g.nave["vida"] < g.vida_max() * 0.6 or g.nave["energia"] < g.energia_max() * 0.4:
		_curar()
	_mercado_aqui()
	_puerto_aqui()
	_colonia_aqui()
	# Lo mío está en peligro
	for c in g.colonias():
		if g.estrellas[c[0]]["plaga"] > 0.0 and (not g.hay_faro(c[0]) or g.estrellas[c[0]]["luz"] < 50.0):
			_viajar(c[0])
			return
	# Mejorar la nave es lo primero que haría cualquiera con dinero
	haciendo = "parte"
	if _comprar_parte():
		return
	haciendo = "rastro"
	var r := g.rastro_actual()
	for k in g.rastros.size():
		if g.rastros[k]["visto"] and not g.rastros[k]["hallado"] and _puedo(k):
			_rastro(k)
			return
	# Encargos
	haciendo = "encargo"
	for q in g.encargos:
		if q["tipo"] != "entrega" or g.nave["carga"][q["bien"]] >= q["n"]:
			if _viajar(q["estrella"]):
				g.cumplir()
				_pelear()
			return
	haciendo = "dinero"
	_ganar_dinero(r)


func _lista_para_madre() -> bool:
	var p: Dictionary = g.nave["partes"]
	return p["casco"] >= 2 and p["canon"] >= 2 and p["escudo"] >= 1 and g.nave["vida"] > g.vida_max() * 0.8


func _puedo(k: int) -> bool:
	match k:
		2: return g.pueblos[4]["vivo"] and g.pueblos[4]["rel"] >= DatosEspacio.REL_CANCION and g.nave["lumen"] >= DatosEspacio.PRECIO_CANCION or not g.pueblos[4]["vivo"]
		3: return g.nave["lumen"] > 330.0 and g.nave["partes"]["casco"] > 0
		4: return _lista_para_madre()
		5: return g.nave["partes"]["vela"] > 0 and g.nave["vida"] > g.vida_max() * 0.8
	return true


func _rastro(k: int) -> void:
	var r: Dictionary = g.rastros[k]
	if not _viajar(r["estrella"]):
		if k == 5:
			_mejorar_para(["vela"])
		return
	if v.pelea and not _pelear():
		return
	var p: Dictionary = g.estrellas[g.aqui]["planetas"][r["planeta"]]
	if not _ir_a(p):
		return
	seg += 12.0
	match k:
		2:
			if g.pueblos[4]["vivo"]:
				g.comprar_cancion()
			else:
				g.hallar(2)
		3:
			_cuidar(p, DatosEspacio.HAB_DORMIDA)
			if not g.puede_despertar():
				return
			g.hallar(3)
		5:
			v.empezar_final(Vuelo.lugar(p))
			_pelear(90.0)
			if ver:
				print("      final: brote %.0f vida %.0f caida %s" % [v.brote_vida, g.nave["vida"], v.caida])
			if v.brote_vida > 0.0 and v.oleada < 0.0 and not v.caida and v.brote == Vector2.INF and not v.pelea:
				g.hallar(5)
				ganada = true
			return
		_: g.hallar(k)
	cuenta["rastros"] += 1
	if ver:
		print("      %4.1f min: rastro %d  partes %s lumen %d muertes %d" % [seg / 60.0, k, str(g.nave["partes"].values()), g.nave["lumen"], g.muertes])


func _cuidar(p: Dictionary, meta: float) -> void:
	var ideal := g.ideal()
	for n in 30:
		if g.habitable(p) >= meta:
			return
		var peor := ""
		var d := 6.0
		for q in ideal:
			if absf(p[q] - ideal[q]) > d:
				d = absf(p[q] - ideal[q])
				peor = q
		if peor == "":
			return
		if not g.cuidado(p, peor, 1 if ideal[peor] > p[peor] else -1):
			var b: String = DatosEspacio.CUIDADOS[peor]["bien"]
			if g.nave["lumen"] < 60.0:
				return
			_conseguir(b, 5)
			return
		cuenta["cuidados"] += 1
		seg += 1.0


## Va a comprar un bien donde lo vendan y regresa después.
func _conseguir(b: String, n: int) -> void:
	if g.bodega() - g.cargado() < n:
		for x in g.nave["carga"]:
			if x != b:
				g.nave["carga"][x] = mini(g.nave["carga"][x], 4)
	var mejor := -1
	var v0 := 1e9
	for s in g.jardin:
		if g.estrellas[s]["vista"] and g.hay_mercado(s) and g.estrellas[s]["hay"][b] >= 2.0 and s != g.aqui:
			var c := g.distancia(g.aqui, s) + g.precio_compra(s, b) * 4.0
			if c < v0:
				v0 = c
				mejor = s
	if mejor < 0:
		_explorar()
		return
	if _viajar(mejor):
		_pelear()
		if not v.pelea and _ir_a(_mundo_de(g.estrellas[mejor]["dueno"])):
			for x in DatosEspacio.BIENES:
				if x != b and x != "metal":
					g.vender(x, 99)
			g.comprar(b, n)
			_compras[b] = mejor
			seg += 8.0


func _mercado_aqui() -> void:
	if v.pelea or not g.hay_mercado(g.aqui) or _ultimo == [g.aqui, int(g.ciclo / 6.0)]:
		return
	var d: int = g.estrellas[g.aqui]["dueno"]
	if not _ir_a(_mundo_de(d)):
		return
	_ultimo = [g.aqui, int(g.ciclo / 6.0)]
	seg += 9.0
	g.cumplir()
	for b in DatosEspacio.BIENES:
		var guarda: int = g.costo_parte(_que_parte()).get(b, 0) if _que_parte() != "" else 0
		if g.precio_venta(g.aqui, b) > DatosEspacio.PRECIO[b] * 0.95 and _compras.get(b, -1) != g.aqui:
			cuenta["ventas"] += g.vender(b, maxi(g.nave["carga"][b] - guarda, 0))
	if not g.pueblos[d]["oferta"].is_empty():
		g.aceptar(d)
	if g.puede_aliarse(d):
		g.aliarse(d)
	if d == 4 and g.rastros[2]["visto"] and g.nave["lumen"] > 130.0 and g.pueblos[4]["rel"] < DatosEspacio.REL_CANCION:
		for k in 5:
			if g.nave["lumen"] > 80.0 and g.pueblos[4]["rel"] < DatosEspacio.REL_CANCION:
				g.regalar(4)
	var falta := _falta()
	for b in falta:
		g.comprar(b, falta[b])
	# Llenar el buche con lo más barato
	var l := DatosEspacio.BIENES.duplicate()
	l.sort_custom(func(a, b): return g.estrellas[g.aqui]["precio"][a] < g.estrellas[g.aqui]["precio"][b])
	for b in l.slice(0, 2):
		if g.estrellas[g.aqui]["precio"][b] < 0.9:
			while g.nave["lumen"] > 25.0 and g.comprar(b, 1) > 0:
				_compras[b] = g.aqui

var _ultimo := []


func _que_parte() -> String:
	var p: Dictionary = g.nave["partes"]
	var l := ["canon", "casco", "bodega", "escudo", "vela", "motor", "antena"]
	var orden := l.filter(func(q): return p[q] < (3 if q in ["canon", "casco", "escudo"] else 2))
	orden.sort_custom(func(a, b): return p[a] * 10 + l.find(a) < p[b] * 10 + l.find(b))
	return orden[0] if not orden.is_empty() else ""


## Lo que falta en el buche para la siguiente parte, o un poco de metal siempre.
func _falta() -> Dictionary:
	var q := _que_parte()
	var f := {}
	var k: Dictionary = g.costo_parte(q) if q != "" else {"metal": 4}
	if estilo == "torpe" and randf() < 0.5:
		return f
	for b in k:
		if b != "lumen" and g.nave["carga"][b] < k[b]:
			f[b] = k[b] - g.nave["carga"][b]
	return f


func _comprar_parte() -> bool:
	var q := _que_parte()
	if q == "" or g.nave["lumen"] < g.costo_parte(q)["lumen"] + 40.0:
		return false
	var f := _falta()
	for b in f:
		if g.bodega() - g.cargado() < f[b]:
			for x in g.nave["carga"]:
				if not g.costo_parte(q).has(x):
					g.nave["carga"][x] = 0                # Lo que estorba se tira
		_conseguir(b, f[b])
		return true
	_mejorar_para([q])
	return true


func _puerto_aqui() -> void:
	if v.pelea or not g.tiene_puerto(g.aqui):
		return
	if g.nave["vida"] < g.vida_max() * 0.9:
		g.reparar()
	if _que_parte() != "":
		_mejorar_para([_que_parte()])


func _mejorar_para(l: Array) -> void:
	if not g.tiene_puerto(g.aqui):
		for s in g._cercanas(g.aqui):
			if g.tiene_puerto(s) and _viajar(s):
				break
	var p: Dictionary = g.nave["partes"]
	l.sort_custom(func(a, b): return p[a] * 10 + l.find(a) < p[b] * 10 + l.find(b))
	for q in l:
		if g.alcanza(g.costo_parte(q)) and not g.costo_parte(q).is_empty():
			if g.mejorar(q):
				cuenta["partes"] += 1
				seg += 4.0


func _colonia_aqui() -> void:
	if v.pelea:
		return
	for c in g.colonias():
		if c[0] == g.aqui:
			var p: Dictionary = g.estrellas[c[0]]["planetas"][c[1]]
			if p["colonia"]["hay"] >= 4.0 and g.cargado() < g.bodega() or g.puede_edificar(p, "faro"):
				if _ir_a(p):
					seg += 5.0
					g.recoger(p)
					for e in ["faro", "domo", "extractor", "astillero", "puerto"]:
						g.edificar(p, e)
	if g.estrellas[g.aqui]["dueno"] != Galaxia.NADIE or g.colonias().size() >= 5 or g.nave["lumen"] < 160.0:
		return
	for k in g.estrellas[g.aqui]["planetas"].size():
		var p: Dictionary = g.estrellas[g.aqui]["planetas"][k]
		if p["tipo"] in ["oceano", "selva", "rocoso", "desierto"] and g.alcanza(g.costo_colonia()) and _ir_a(p):
			_cuidar(p, DatosEspacio.HAB_COLONIA + 6)
			if g.colonizar(g.aqui, k):
				cuenta["colonias"] += 1
				g.edificar(p, "faro")
			return


func _explorar() -> void:
	var l := range(g.jardin).filter(func(s): return not g.estrellas[s]["visitada"] and g.estrellas[s]["vista"] and not g.estrellas[s]["nido"])
	if l.is_empty():
		l = range(g.jardin).filter(func(s): return g.hay_mercado(s) and s != g.aqui)
	if l.is_empty():
		_esperar(20.0)
		return
	l.sort_custom(func(a, b): return g.distancia(g.aqui, a) < g.distancia(g.aqui, b))
	if not _viajar(l[0]):
		_esperar(5.0)


func _ganar_dinero(_r: int) -> void:
	# Vender lo que se trae donde lo pidan; si no, conocer mundos
	var mejor := -1
	var v0 := 8.0
	for s in g.jardin:
		if s == g.aqui or not g.estrellas[s]["vista"] or not g.hay_mercado(s) or not g.estrellas[s]["visitada"]:
			continue
		var gana := 0.0
		for b in DatosEspacio.BIENES:
			if _compras.get(b, -1) != s:
				gana += maxf(g.precio_venta(s, b) - DatosEspacio.PRECIO[b] * 0.7, 0.0) * minf(g.nave["carga"][b], 12.0)
		gana = gana / (1.0 + g.distancia(g.aqui, s) / 90.0)
		if gana > v0:
			v0 = gana
			mejor = s
	if mejor >= 0 and v0 > 25.0:
		_viajar(mejor)
		return
	if g.nave["partes"]["canon"] > 0:              # Cazar polillas cerca
		for s in g._cercanas(g.aqui):
			if g.estrellas[s]["plaga"] > 0.0 and g.estrellas[s]["plaga"] < 3.0 + 3.0 * g.nave["partes"]["canon"] and g.estrellas[s]["vista"] and not g.estrellas[s]["nido"] and g.viva(s) and g.distancia(g.aqui, s) < 170.0:
				if _viajar(s):
					_pelear()
				return
	_explorar()
