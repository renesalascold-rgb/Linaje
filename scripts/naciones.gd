class_name Naciones
extends RefCounted
## La simulación de las naciones, sin nada de dibujo: economía, mercado, ciencia, ejércitos, diplomacia y rivales.
## La nación 0 es la tuya. Todas siguen las mismas reglas; los rivales deciden en la sección "Rivales".

signal aviso(texto: String, region: int)
signal suceso(s: Dictionary)
signal fin(quien: int, como: String)

const LIBRE := -1
const ASEDIO := 1.5                   ## Meses que tarda en caer una región ya sin defensa: da tiempo de ir a salvarla
const EN_CASA := 1.6                  ## Las tropas van más rápido por tierra propia
const GRACIA := 32.0                  ## Nadie te declara la guerra antes de este mes
const D := preload("res://scripts/datos_naciones.gd")

var c: Continente
var nac: Array = []                   ## Naciones (Dictionary)
var reg: Array = []                   ## Regiones (Dictionary)
var marchas: Array = []               ## Ejércitos en camino: {n, ruta, i, t, tropas}
var precios := {}
var historia := {}                    ## Precios de los últimos meses, para la gráfica
var _base := {}                       ## Empujones de los sucesos: se van borrando
var _flujo := {}                      ## Lo vendido menos lo comprado este mes en todo el mundo
var mes := 0.0
var terminado := false
var ganador := -1
var libre := false                    ## Ya ganaste y sigues jugando sin final
var como := ""
var eventos: Array = []               ## Batallas y cambios recientes, para la vista: {tipo, r, ...}
var guardia := true                   ## Tus tropas de junto van solas a defender y luego regresan
var practica := false                 ## Mapa para practicar: los rivales no deciden nada
var _prox_suceso := 9.0
var _pelea := 0.0
var _avisado := {}


# ==================== Comienzo ====================
func _init(mapa: Continente) -> void:
	c = mapa


func fundar(nombre: String, color: Color, genes: Dictionary, trato: Array) -> void:
	nac = [_nacion(nombre, "Tú", color, [-1, -1], {"guerra": 0.5, "dinero": 0.6, "ciencia": 0.6})]
	nac[0]["genes"] = genes
	for x in D.RIVALES:
		nac.append(_nacion(x["nombre"], x["corto"], x["color"], x["ser"], x))
	for n in nac.size():
		nac[n]["rel"] = []
		nac[n]["trato"] = []
		nac[n]["alianza"] = []
		nac[n]["guerra"] = []
		nac[n]["tregua"] = []
		for m in nac.size():
			nac[n]["rel"].append(12.0 + randf_range(-10, 10))
			nac[n]["trato"].append(false)
			nac[n]["alianza"].append(false)
			nac[n]["guerra"].append(false)
			nac[n]["tregua"].append(0.0)
	for k in D.RIVALES.size():                # Se acuerdan de cómo los trataste en la tribu
		var e: String = trato[D.RIVALES[k]["clan"]] if D.RIVALES[k]["clan"] < trato.size() else ""
		_relacion(0, k + 1, {"aliado": 28.0, "dominado": -30.0}.get(e, 0.0))
	for g in D.BIENES:
		precios[g] = D.PRECIO[g]
		historia[g] = [precios[g]]
		_base[g] = 1.0
		_flujo[g] = 0.0
	for r in c.lugares.size():
		reg.append({"dueno": LIBRE, "gente": randf_range(2.5, 5.0), "nivel": 1, "edif": {}, "obras": [], "lealtad": 34.0, "animo": 60.0, "inf": {}, "tropas": [],
			"mil": 0.0, "capital": -1, "quemada": 0.0})
	# Capitales lo más separadas posible; la tuya en una llanura
	var caps := []
	var mejor := 0
	for r in reg.size():
		if c.terreno[r] == "llanura" and c.vecinos[r].size() >= 3 and (c.terreno[mejor] != "llanura" or c.vecinos[r].size() > c.vecinos[mejor].size()):
			mejor = r
	caps.append(mejor)
	while caps.size() < nac.size():
		var x := -1
		var d := -1.0
		for r in reg.size():
			if c.vecinos[r].size() < 2:
				continue
			var t := 1e9
			for q in caps:
				t = minf(t, c.lugares[r].distance_to(c.lugares[q]))
			if t > d:
				d = t
				x = r
		caps.append(x)
	for n in nac.size():
		var r: int = caps[n]
		_tomar(r, n)
		reg[r]["capital"] = n
		reg[r]["nivel"] = 2
		reg[r]["gente"] = 9.0
		reg[r]["edif"] = {"granja": 1, "aserradero": 1, "academia": 1}
		reg[r]["lealtad"] = 90.0
		nac[n]["capital"] = r
		var v: Array = c.vecinos[r].filter(func(q): return reg[q]["dueno"] == LIBRE)
		if not v.is_empty():
			var q: int = v.pick_random()
			_tomar(q, n)
			reg[q]["lealtad"] = 65.0
	for r in reg.size():
		reg[r]["mil"] = milicia_max(r)


func _nacion(nombre: String, corto: String, color: Color, ser: Array, p: Dictionary) -> Dictionary:
	return {"nombre": nombre, "corto": corto, "color": color, "ser": ser, "dinero": 170.0, "bienes": {"comida": 35.0, "madera": 60.0, "hierro": 20.0, "cristal": 5.0, "bienes": 5.0},
		"inventos": {}, "estudia": "", "ciencia": 0.0, "impuesto": 1, "vivo": true, "capital": -1, "gusto": {"guerra": p["guerra"], "dinero": p["dinero"], "ciencia": p["ciencia"]},
		"auto": {"comida": 0, "madera": 0, "hierro": 0, "cristal": 0, "bienes": 0}, "cambio": {}, "pib": 1.0, "ingreso": 0.0, "da_ciencia": 0.0, "animo": 60.0, "det": {"impuestos": 0.0, "regiones": 0.0, "edificios": 0.0, "tropas": 0.0, "rutas": 0.0}}


## Lo que traes de la tribu: aliados que ayudan, clanes dominados que pelean y tradiciones.
func heredar(trato: Array, tradiciones: Dictionary) -> void:
	var r: int = nac[0]["capital"]
	nac[0]["dinero"] += 14.0 * trato.count("aliado")
	for m in range(1, nac.size()):
		_relacion(0, m, 2.5 * trato.count("aliado") - 2.0 * trato.count("dominado"))
	for k in trato.count("dominado"):
		reg[r]["tropas"].append({"n": 0, "t": "rodador", "v": D.VEHICULOS["rodador"]["vida"]})
	nac[0]["ciencia"] += 3.0 * tradiciones.size()


# ==================== Cuentas ====================
func tiene(n: int, inv: String) -> bool:
	return nac[n]["inventos"].has(inv)

func tropas_todas(n: int) -> Array:
	var l := []
	for r in reg.size():
		l.append_array(tropas_de(r, n))
	for m in marchas:
		if m["n"] == n:
			l.append_array(m["tropas"])
	return l

func unidades(n: int) -> int:
	var t := 0
	for r in reg:
		for u in r["tropas"]:
			t += int(u["n"] == n)
	for m in marchas:
		t += m["tropas"].size() if m["n"] == n else 0
	return t

func regiones_de(n: int) -> Array:
	return range(reg.size()).filter(func(r): return reg[r]["dueno"] == n)

func cupo_obras(r: int) -> int:
	return reg[r]["nivel"] + 2

func usados(r: int) -> int:
	var t: int = reg[r]["obras"].filter(func(o): return o["tipo"] != "ampliar").size()
	for e in reg[r]["edif"]:
		t += reg[r]["edif"][e]
	return t

func gente_max(r: int) -> float:
	return 4.0 + 4.0 * reg[r]["nivel"] + (3.0 if reg[r]["dueno"] >= 0 and tiene(reg[r]["dueno"], "medicina") else 0.0)

func milicia_max(r: int) -> float:
	var x: Dictionary = reg[r]
	var f: float = 1.0 + 0.7 * x["edif"].get("muralla", 0)
	if x["dueno"] >= 0 and tiene(x["dueno"], "fuertes"):
		f *= 1.5
	return (6.0 + x["gente"] * 3.6) * f * D.TERRENOS[c.terreno[r]]["defensa"] * (1.6 if x["capital"] >= 0 and x["capital"] == x["dueno"] else 1.0)

func ventaja(n: int) -> float:
	return 1.0 if n == 0 else D.VENTAJA_RIVAL + D.VENTAJA_POR_ANO * mes / 12.0

## Lo que da un edificio al mes en esa región, para esa nación.
func rinde(r: int, tipo: String, n: int) -> float:
	var da: Dictionary = D.EDIFICIOS[tipo]["da"]
	if da.is_empty():
		return 0.0
	var g: String = da.keys()[0]
	var t: float = da[g] * D.TERRENOS[c.terreno[r]].get(g, 1.0) * (0.55 + 0.055 * reg[r]["gente"]) * lerpf(0.65, 1.15, reg[r]["animo"] / 100.0)
	match tipo:
		"granja": t *= 1.35 if tiene(n, "riego") else 1.0
		"aserradero", "mina", "pozo": t *= 1.3 if tiene(n, "engranes") else 1.0
		"fabrica": t *= 1.5 if tiene(n, "vapor") else 1.0
	return t * (1.18 if tiene(n, "luz") else 1.0) * ventaja(n)

func ciencia_de(r: int, n: int) -> float:
	return pow(reg[r]["edif"].get("academia", 0), 0.75) * 1.5 * (0.6 + 0.05 * reg[r]["gente"]) * (1.35 if tiene(n, "imprenta") else 1.0) * (1.35 if tiene(n, "optica") else 1.0) * (1.18 if tiene(n, "luz") else 1.0) * ventaja(n)

func fuerza_tropas(l: Array, n: int) -> float:
	var f := 0.0
	for u in l:
		f += sqrt(u["v"] * D.VEHICULOS[u["t"]]["dano"])
	return f * (1.25 if n >= 0 and tiene(n, "radio") else 1.0)

func fuerza(n: int) -> float:
	var f := 0.0
	for r in reg:
		if r["dueno"] == n:
			f += fuerza_tropas(r["tropas"], n)
	for m in marchas:
		if m["n"] == n:
			f += fuerza_tropas(m["tropas"], n)
	return f

## Lo que cuesta vencer a una región: milicia más las tropas que la cuidan.
func defensa(r: int) -> float:
	return sqrt(maxf(reg[r]["mil"], 1.0) * (1.5 + reg[r]["mil"] * 0.07)) * 1.3 + fuerza_tropas(tropas_de(r, reg[r]["dueno"]), reg[r]["dueno"])

func parte_mundo(n: int) -> float:
	var t := 0.0
	for x in nac:
		t += x["pib"]
	return nac[n]["pib"] / maxf(t, 1.0)

func dominio(n: int) -> float:
	return float(regiones_de(n).size()) / reg.size()

func ano() -> int:
	return int(mes / 12.0) + 1

func animo_de(n: int) -> float:
	return nac[n]["animo"]


# ==================== El tiempo ====================
## Avanza `d` meses (puede ser una fracción).
func avanzar(d: float) -> void:
	if terminado:
		return
	var antes := int(mes)
	mes += d
	_marchar(d)
	_pelea += d
	while _pelea >= 0.2:
		_pelea -= 0.2
		_batallas()
		if guardia:
			_cuidar()
	if int(mes) != antes:
		_mes()


func _mes() -> void:
	for g in D.BIENES:
		_flujo[g] = 0.0
	for n in nac.size():
		if nac[n]["vivo"]:
			_economia(n)
	for r in reg.size():
		_region(r)
	for n in nac.size():
		if nac[n]["vivo"]:
			_rutas(n)
			_comercio_auto(n)
			_estudiar(n)
	_mercado()
	if practica:
		return
	for n in range(1, nac.size()):
		if nac[n]["vivo"]:
			pensar(n)
	_diplomacia()
	_comprobar()
	_prox_suceso -= 1.0
	if _prox_suceso <= 0.0 and not terminado and nac[0]["vivo"]:
		_prox_suceso = randf_range(11.0, 17.0)
		var s: Dictionary = D.SUCESOS.pick_random()
		for g in s["mundo"]:
			_base[g] *= s["mundo"][g]
		suceso.emit(s)


func _economia(n: int) -> void:
	var x: Dictionary = nac[n]
	var antes: Dictionary = x["bienes"].duplicate()
	var dinero0: float = x["dinero"]
	var b: Dictionary = x["bienes"]
	var pib := 0.0
	var ciencia := 0.5
	var gente := 0.0
	var det := {"impuestos": 0.0, "regiones": 0.0, "edificios": 0.0, "tropas": 0.0, "rutas": 0.0}
	var animo := 0.0
	var mias := regiones_de(n)
	var tasa: float = D.IMPUESTOS[x["impuesto"]]["tasa"] * (1.25 if tiene(n, "banca") else 1.0)
	for r in mias:
		var q: Dictionary = reg[r]
		gente += q["gente"]
		animo += q["animo"]
		b["comida"] += 0.55 * D.TERRENOS[c.terreno[r]]["comida"] * ventaja(n)
		b["madera"] += 0.25 * ventaja(n)
		x["dinero"] += 1.2 * ventaja(n)
		det["regiones"] += 1.2 * ventaja(n)
		pib += 3.0
		for e in q["edif"]:
			var k: int = q["edif"][e]
			x["dinero"] -= D.EDIFICIOS[e]["mant"] * k
			det["edificios"] -= D.EDIFICIOS[e]["mant"] * k
			if D.EDIFICIOS[e]["da"].is_empty():
				continue
			var parte := 1.0
			for g in D.EDIFICIOS[e].get("gasta", {}):
				parte = minf(parte, b[g] / (D.EDIFICIOS[e]["gasta"][g] * k))
			parte = clampf(parte, 0.0, 1.0)
			for g in D.EDIFICIOS[e].get("gasta", {}):
				b[g] -= D.EDIFICIOS[e]["gasta"][g] * k * parte
			var g0: String = D.EDIFICIOS[e]["da"].keys()[0]
			var da := rinde(r, e, n) * k * parte
			b[g0] += da
			pib += da * D.PRECIO[g0]
		var imp: float = q["gente"] * tasa * (1.0 + 0.35 * q["edif"].get("mercado", 0)) * lerpf(0.6, 1.1, q["animo"] / 100.0) * ventaja(n)
		x["dinero"] += imp
		det["impuestos"] += imp
		pib += q["gente"] * 0.5 + imp
		ciencia += ciencia_de(r, n)
		for u in q["tropas"]:
			if u["n"] == n:
				det["tropas"] -= D.VEHICULOS[u["t"]]["mant"]
	for m in marchas:
		if m["n"] == n:
			for u in m["tropas"]:
				det["tropas"] -= D.VEHICULOS[u["t"]]["mant"]
	x["dinero"] += det["tropas"]
	x["det"] = det
	# Comer y vestir
	b["comida"] -= gente * 0.125
	x["hambre"] = b["comida"] < 0.0
	b["comida"] = maxf(b["comida"], 0.0)
	var pide := gente * 0.028
	x["surtido"] = b["bienes"] >= pide
	b["bienes"] = maxf(b["bienes"] - pide, 0.0)
	x["pib"] = pib + ciencia * 2.5
	x["da_ciencia"] = ciencia
	x["gente"] = gente
	x["animo"] = animo / maxf(mias.size(), 1.0)
	x["ingreso"] = x["dinero"] - dinero0
	x["cambio"] = {}
	for g in D.BIENES:
		x["cambio"][g] = b[g] - antes[g]
	if x["dinero"] < -60.0:                    # En quiebra, las tropas se van
		for r in mias:
			if not reg[r]["tropas"].is_empty():
				reg[r]["tropas"].pop_back()
				break


func _region(r: int) -> void:
	var q: Dictionary = reg[r]
	var n: int = q["dueno"]
	q["quemada"] = maxf(q["quemada"] - 1.0, 0.0)
	for o in q["obras"].duplicate():
		o["falta"] -= 1.0
		if o["falta"] <= 0.0:
			q["obras"].erase(o)
			if o["tipo"] == "ampliar":
				q["nivel"] += 1
			else:
				q["edif"][o["tipo"]] = q["edif"].get(o["tipo"], 0) + 1
			eventos.append({"tipo": "obra", "r": r, "que": o["tipo"]})
	var peleando := hay_pelea(r)
	if n == LIBRE:
		q["gente"] = minf(q["gente"] + 0.02, 8.0)
		q["animo"] = 60.0
	else:
		var x: Dictionary = nac[n]
		var meta: float = 58.0 + D.IMPUESTOS[x["impuesto"]]["animo"] + (9.0 if x["surtido"] else -7.0) - (22.0 if x["hambre"] else 0.0) - (14.0 if peleando else 0.0)
		meta -= maxf(0.0, regiones_de(n).size() - 5) * 1.1      # Un país enorme cuesta más de contentar
		meta += 4.0 * mini(q["edif"].get("mercado", 0), 1) + (6.0 if q["capital"] == n else 0.0)
		q["animo"] = clampf(move_toward(q["animo"], meta, 2.2), 0.0, 100.0)
		q["lealtad"] = clampf(move_toward(q["lealtad"], q["animo"] + (25.0 if q["capital"] == n else 4.0), 1.1), 0.0, 100.0)
		var crece := 0.10 * (1.45 if tiene(n, "medicina") else 1.0) * lerpf(0.3, 1.3, q["animo"] / 100.0)
		if x["hambre"]:
			q["gente"] = maxf(q["gente"] - 0.22, 1.0)
		elif q["gente"] < gente_max(r):
			q["gente"] = minf(q["gente"] + crece, gente_max(r))
		if q["lealtad"] < 14.0 and q["capital"] != n and q["tropas"].is_empty() and randf() < 0.18:
			_perder(r)
			_tomar(r, LIBRE)
			aviso.emit("%s se independizó de %s" % [c.nombres[r], x["corto"]], r)
	if not peleando:
		q.erase("toma")
		q["mil"] = minf(q["mil"] + milicia_max(r) * 0.07, milicia_max(r))
	for k in q["inf"].keys():
		q["inf"][k] = maxf(q["inf"][k] - 0.5, 0.0)
	# Un mercado influye solo en las regiones libres de junto
	if n != LIBRE and q["edif"].has("mercado"):
		for v in c.vecinos[r]:
			if reg[v]["dueno"] == LIBRE:
				sumar_influencia(v, n, 1.1 * q["edif"]["mercado"])


## Rutas comerciales con quien tienes tratado: más gente y mercados, más dinero para los dos.
func _rutas(n: int) -> void:
	for m in range(n + 1, nac.size()):
		if nac[m]["vivo"] and nac[n]["trato"][m]:
			var v := valor_ruta(n, m) * (1.4 if nac[n]["alianza"][m] else 1.0)
			nac[n]["dinero"] += v * (1.6 if tiene(n, "riel") else 1.0)
			nac[m]["dinero"] += v * (1.6 if tiene(m, "riel") else 1.0)
			for a in [n, m]:
				nac[a]["ingreso"] += v * (1.6 if tiene(a, "riel") else 1.0)
				nac[a]["det"]["rutas"] += v * (1.6 if tiene(a, "riel") else 1.0)
			_relacion(n, m, 0.25)


func mercados_de(n: int) -> int:
	var t := 0
	for r in regiones_de(n):
		t += reg[r]["edif"].get("mercado", 0)
	return t


func valor_ruta(n: int, m: int) -> float:
	return 1.2 + 1.5 * sqrt(float(mercados_de(n) * mercados_de(m)))


# ==================== Mercado mundial ====================
func vender(n: int, g: String, cuanto: float) -> float:
	cuanto = minf(cuanto, nac[n]["bienes"][g])
	if cuanto <= 0.0:
		return 0.0
	var pago: float = cuanto * precios[g] * 0.92
	nac[n]["bienes"][g] -= cuanto
	nac[n]["dinero"] += pago
	_flujo[g] += cuanto
	precios[g] *= 1.0 - minf(cuanto * 0.0022, 0.2)
	return pago


func comprar(n: int, g: String, cuanto: float) -> float:
	var costo: float = precios[g] * 1.08
	cuanto = minf(cuanto, nac[n]["dinero"] / costo)
	if cuanto <= 0.0:
		return 0.0
	nac[n]["bienes"][g] += cuanto
	nac[n]["dinero"] -= cuanto * costo
	_flujo[g] -= cuanto
	precios[g] *= 1.0 + minf(cuanto * 0.0022, 0.2)
	return cuanto * costo


## Órdenes automáticas: -1 vende lo que pase de 40; 1 compra si baja de 15.
func _comercio_auto(n: int) -> void:
	for g in D.BIENES:
		var a: int = nac[n]["auto"][g]
		var t: float = nac[n]["bienes"][g]
		if a < 0 and t > 40.0:
			nac[n]["ingreso"] += vender(n, g, t - 40.0)
		elif a > 0 and t < 15.0:
			nac[n]["ingreso"] -= comprar(n, g, 15.0 - t)


func _mercado() -> void:
	for g in D.BIENES:
		_base[g] = lerpf(_base[g], 1.0, 0.05)
		var meta: float = D.PRECIO[g] * _base[g]
		precios[g] = clampf(lerpf(precios[g], meta, 0.07) * randf_range(0.985, 1.016), D.PRECIO[g] * 0.3, D.PRECIO[g] * 3.5)
		historia[g].append(precios[g])
		if historia[g].size() > 36:
			historia[g].pop_front()


# ==================== Construir e invertir ====================
func costo_obra(tipo: String, r := -1) -> Dictionary:
	if tipo == "ampliar":
		var k: int = reg[r]["nivel"]
		return {"dinero": 45 + 40 * k, "madera": 14 + 14 * k, "hierro": 6 * (k - 1), "meses": 2 + k}
	var d: Dictionary = D.EDIFICIOS[tipo]
	return {"dinero": d["dinero"], "madera": d["madera"], "hierro": d["hierro"], "meses": d["meses"]}


func puede_construir(n: int, r: int, tipo: String) -> bool:
	var q: Dictionary = reg[r]
	if q["dueno"] != n or hay_pelea(r):
		return false
	if tipo == "ampliar":
		if q["nivel"] >= 5 or q["obras"].any(func(o): return o["tipo"] == "ampliar"):
			return false
	elif usados(r) >= cupo_obras(r):
		return false
	var k := costo_obra(tipo, r)
	return nac[n]["dinero"] >= k["dinero"] and nac[n]["bienes"]["madera"] >= k["madera"] and nac[n]["bienes"]["hierro"] >= k["hierro"]


func construir(n: int, r: int, tipo: String) -> bool:
	if not puede_construir(n, r, tipo):
		return false
	var k := costo_obra(tipo, r)
	nac[n]["dinero"] -= k["dinero"]
	nac[n]["bienes"]["madera"] -= k["madera"]
	nac[n]["bienes"]["hierro"] -= k["hierro"]
	reg[r]["obras"].append({"tipo": tipo, "falta": float(k["meses"]), "total": float(k["meses"])})
	return true


func demoler(r: int, tipo: String) -> void:
	var e: Dictionary = reg[r]["edif"]
	if e.has(tipo):
		e[tipo] -= 1
		if e[tipo] <= 0:
			e.erase(tipo)


## ¿Esa nación puede meter dinero en esa región? Tiene que estar junto, o tener tratado con el dueño.
func puede_invertir(n: int, r: int) -> bool:
	var d: int = reg[r]["dueno"]
	if d == n or reg[r]["capital"] >= 0 and reg[r]["capital"] == d or (d >= 0 and nac[n]["guerra"][d]):
		return false
	var junto: bool = c.vecinos[r].any(func(v): return reg[v]["dueno"] == n)
	return junto or (d >= 0 and nac[n]["trato"][d])


func costo_inversion(n: int, r: int) -> int:
	var q: Dictionary = reg[r]
	var f := 1.0 if q["dueno"] == LIBRE else 1.7
	return roundi((22.0 + 3.4 * q["gente"] + 9.0 * q["nivel"]) * f * (0.75 if tiene(n, "banca") else 1.0) * (1.0 + 0.035 * regiones_de(n).size()))


func invertir(n: int, r: int) -> bool:
	var k := costo_inversion(n, r)
	if not puede_invertir(n, r) or nac[n]["dinero"] < k:
		return false
	nac[n]["dinero"] -= k
	var d: int = reg[r]["dueno"]
	if d >= 0:
		_relacion(n, d, -4.0)
	sumar_influencia(r, n, 27.0 * (1.35 - reg[r]["lealtad"] / 100.0 if d >= 0 else 1.0))
	return true


func sumar_influencia(r: int, n: int, cuanto: float) -> void:
	var q: Dictionary = reg[r]
	q["inf"][n] = q["inf"].get(n, 0.0) + cuanto
	for m in q["inf"].keys():
		if m != n:
			q["inf"][m] = maxf(q["inf"][m] - cuanto * 0.5, 0.0)
	if q["inf"][n] >= 100.0 and not hay_pelea(r):
		var d: int = q["dueno"]
		_perder(r)
		_tomar(r, n)
		q["lealtad"] = 62.0
		if d >= 0:
			_relacion(n, d, -22.0)
			aviso.emit("%s se pasó a %s por su comercio" % [c.nombres[r], nac[n]["corto"]], r)
		elif n == 0:
			aviso.emit("%s se unió a tu nación" % c.nombres[r], r)
		eventos.append({"tipo": "unida", "r": r, "n": n})


func _tomar(r: int, n: int) -> void:
	reg[r].erase("toma")
	reg[r]["dueno"] = n
	reg[r]["inf"] = {}
	reg[r]["mil"] = milicia_max(r) * 0.4


## Lo que pasa al dejar de ser de alguien: se van sus tropas y su capital se muda.
func _perder(r: int) -> void:
	var d: int = reg[r]["dueno"]
	if d < 0:
		return
	reg[r]["tropas"] = reg[r]["tropas"].filter(func(u): return u["n"] != d)
	reg[r]["obras"] = []
	reg[r]["dueno"] = LIBRE
	if reg[r]["capital"] == d:
		reg[r]["capital"] = -1
		var l := regiones_de(d)
		if not l.is_empty():
			l.sort_custom(func(a, b): return reg[a]["gente"] > reg[b]["gente"])
			reg[l[0]]["capital"] = d
			nac[d]["capital"] = l[0]
	if regiones_de(d).is_empty():
		nac[d]["vivo"] = false
		for m in nac.size():
			nac[m]["guerra"][d] = false
			nac[m]["trato"][d] = false
			nac[m]["alianza"][d] = false
			nac[d]["guerra"][m] = false
			nac[d]["trato"][m] = false
			nac[d]["alianza"][m] = false
		marchas = marchas.filter(func(x): return x["n"] != d)
		aviso.emit("%s dejó de existir" % nac[d]["nombre"], r)


# ==================== Ciencia ====================
func disponibles(n: int) -> Array:
	return D.INVENTOS.keys().filter(func(i): return not tiene(n, i) and D.INVENTOS[i]["pide"].all(func(p): return tiene(n, p)))


func _estudiar(n: int) -> void:
	var x: Dictionary = nac[n]
	if x["estudia"] == "":
		x["ciencia"] = minf(x["ciencia"] + x["da_ciencia"] * 0.5, 60.0)   # Sin rumbo se pierde la mitad
		return
	x["ciencia"] += x["da_ciencia"]
	var i: String = x["estudia"]
	if x["ciencia"] >= D.INVENTOS[i]["costo"]:
		x["ciencia"] -= D.INVENTOS[i]["costo"]
		x["inventos"][i] = true
		x["estudia"] = ""
		eventos.append({"tipo": "invento", "n": n, "i": i})
		if n == 0:
			aviso.emit("Inventaste: " + D.INVENTOS[i]["nombre"], x["capital"])


# ==================== Ejércitos ====================
func puede_fabricar(n: int, r: int, t: String) -> bool:
	var d: Dictionary = D.VEHICULOS[t]
	return reg[r]["dueno"] == n and reg[r]["edif"].has("cuartel") and (d["pide"] == "" or tiene(n, d["pide"])) and not hay_pelea(r) \
		and nac[n]["dinero"] >= d["dinero"] and nac[n]["bienes"]["hierro"] >= d["hierro"] and nac[n]["bienes"]["cristal"] >= d["cristal"]


func fabricar(n: int, r: int, t: String) -> bool:
	if not puede_fabricar(n, r, t):
		return false
	var d: Dictionary = D.VEHICULOS[t]
	nac[n]["dinero"] -= d["dinero"]
	nac[n]["bienes"]["hierro"] -= d["hierro"]
	nac[n]["bienes"]["cristal"] -= d["cristal"]
	reg[r]["tropas"].append({"n": n, "t": t, "v": d["vida"]})
	return true


func tropas_de(r: int, n: int) -> Array:
	return reg[r]["tropas"].filter(func(u): return u["n"] == n)


## ¿Puede entrar n en la región r con sus tropas?
func puede_entrar(n: int, r: int) -> bool:
	var d: int = reg[r]["dueno"]
	return d == n or d == LIBRE or nac[n]["guerra"][d]


## Ruta por tierra propia hasta el destino. Vacía si no hay por dónde.
func ruta(n: int, de: int, a: int) -> Array:
	var ant := {de: -1}
	var cola := [de]
	while not cola.is_empty():
		var r: int = cola.pop_front()
		if r == a:
			var l := []
			while r != -1:
				l.push_front(r)
				r = ant[r]
			return l
		if r != de and reg[r]["dueno"] != n:
			continue                              # Por tierra ajena no se pasa de largo
		for v in c.vecinos[r]:
			if not ant.has(v) and puede_entrar(n, v):
				ant[v] = r
				cola.append(v)
	return []


## Todas las regiones a las que pueden ir las tropas de n que están en `de`.
func alcanzables(n: int, de: int) -> Dictionary:
	var ya := {de: true}
	var cola := [de]
	while not cola.is_empty():
		var r: int = cola.pop_front()
		if r != de and reg[r]["dueno"] != n:
			continue
		for v in c.vecinos[r]:
			if not ya.has(v) and puede_entrar(n, v):
				ya[v] = true
				cola.append(v)
	return ya


func mover(n: int, de: int, a: int, parte := 1.0) -> bool:
	var l := tropas_de(de, n)
	if l.is_empty() or de == a:
		return false
	var q := ruta(n, de, a)
	if q.size() < 2:
		return false
	l = l.slice(0, maxi(ceili(l.size() * parte), 1))
	for u in l:
		reg[de]["tropas"].erase(u)
		u.erase("casa")
	marchas.append({"n": n, "ruta": q, "i": 0, "t": 0.0, "tropas": l, "espera": 0.0})
	if n != 0 and reg[a]["dueno"] == 0:
		eventos.append({"tipo": "vienen", "r": a, "n": n})
	if reg[a]["dueno"] == LIBRE and n == 0 and not _avisado.has("libre%d" % a):
		_avisado["libre%d" % a] = true
		for m in range(1, nac.size()):
			_relacion(0, m, -3.0)
	return true


## Van al paso del más lento, y más rápido por sus propios caminos.
func _paso(n: int, l: Array, a: int, b: int) -> float:
	var v := 1e9
	for u in l:
		v = minf(v, D.VEHICULOS[u["t"]]["vel"])
	return v * (1.5 if tiene(n, "riel") else 1.0) * (EN_CASA if reg[a]["dueno"] == n and reg[b]["dueno"] == n else 1.0)


## Meses que tardan esas tropas en recorrer una ruta.
func tarda(n: int, q: Array, l: Array) -> float:
	var t := 0.0
	for k in q.size() - 1:
		t += c.lugares[q[k]].distance_to(c.lugares[q[k + 1]]) / _paso(n, l, q[k], q[k + 1])
	return t


## Meses que le faltan a una marcha para llegar.
func falta(m: Dictionary) -> float:
	var q: Array = m["ruta"].slice(m["i"])
	return m.get("espera", 0.0) + tarda(m["n"], q, m["tropas"]) - m["t"] * tarda(m["n"], q.slice(0, 2), m["tropas"])


## Meses que aguantaría una región si no llega ayuda.
func aguante(r: int) -> float:
	var q: Dictionary = reg[r]
	var golpe := 0.0
	var llega := 1e9
	var quienes: Array = q["tropas"].filter(func(u): return u["n"] != q["dueno"])
	if not quienes.is_empty():
		llega = 0.0
	for m in marchas:
		if m["ruta"][-1] == r and m["n"] != q["dueno"] and q["dueno"] >= 0 and nac[q["dueno"]]["guerra"][m["n"]]:
			quienes.append_array(m["tropas"])
			llega = minf(llega, falta(m))
	for u in quienes:
		golpe += D.VEHICULOS[u["t"]]["dano"] * 1.25
	var cuerpo: float = maxf(q["mil"], 0.0)
	for u in tropas_de(r, q["dueno"]):
		cuerpo += u["v"]
	return llega + cuerpo / maxf(golpe, 0.1) + maxf(asedio(r) - q.get("toma", 0.0), 0.0)


func asedio(r: int) -> float:
	return (0.6 if reg[r]["dueno"] == LIBRE else ASEDIO) * (1.6 if reg[r]["edif"].has("muralla") else 1.0)


## Tropas de n que podrían ir a r, de la que llega antes a la que llega después: [{r, f, t, k}].
func grupos(n: int, r: int) -> Array:
	var l := []
	for de in reg.size():
		if de == r or hay_pelea(de):
			continue
		var u := tropas_de(de, n)
		if u.is_empty():
			continue
		var q := ruta(n, de, r)
		if q.size() > 1:
			l.append({"r": de, "f": fuerza_tropas(u, n), "t": tarda(n, q, u), "k": q.size() - 1})
	l.sort_custom(func(a, b): return a["t"] < b["t"])
	return l


## Los grupos más cercanos que hacen falta para juntar `meta` de fuerza.
func bastantes(n: int, r: int, meta: float) -> Array:
	var l := []
	var f := 0.0
	for g in grupos(n, r):
		if f >= meta:
			break
		l.append(g)
		f += g["f"]
	return l


## Manda varios grupos a la vez. Con `juntos`, los de cerca esperan para que todos lleguen al mismo tiempo.
func mandar(n: int, desde: Array, a: int, juntos := true) -> int:
	var tope := 0.0
	var cuantas := 0
	if juntos:
		for g in desde:
			tope = maxf(tope, g["t"])
	for g in desde:
		if mover(n, g["r"], a):
			var m: Dictionary = marchas[-1]
			cuantas += m["tropas"].size()
			if juntos:
				m["espera"] = tope - g["t"]
				continue
			# Con prisa, los rápidos no esperan a los lentos
			var lentos: Array = m["tropas"].filter(func(u): return D.VEHICULOS[u["t"]]["vel"] < 50.0)
			if not lentos.is_empty() and lentos.size() < m["tropas"].size():
				m["tropas"] = m["tropas"].filter(func(u): return D.VEHICULOS[u["t"]]["vel"] >= 50.0)
				marchas.append({"n": n, "ruta": m["ruta"].duplicate(), "i": 0, "t": 0.0, "tropas": lentos, "espera": 0.0})
	return cuantas


## Da media vuelta: la marcha regresa a la región de la que salió.
func regresar(m: Dictionary) -> bool:
	var a: int = m["ruta"][m["i"]]
	if reg[a]["dueno"] != m["n"]:
		return false
	marchas.erase(m)
	if m["t"] < 0.05:
		reg[a]["tropas"].append_array(m["tropas"])
		return true
	marchas.append({"n": m["n"], "ruta": [m["ruta"][m["i"] + 1], a], "i": 0, "t": 1.0 - m["t"], "tropas": m["tropas"], "espera": 0.0})
	return true


## Saca a las tropas de n de una batalla hacia la región propia más cercana.
func retirar(n: int, r: int) -> bool:
	var mejor := -1
	var d := 1e9
	for v in c.vecinos[r]:
		if reg[v]["dueno"] == n and not hay_pelea(v) and c.lugares[v].distance_to(c.lugares[r]) < d:
			d = c.lugares[v].distance_to(c.lugares[r])
			mejor = v
	return mejor >= 0 and mover(n, r, mejor)


## Lo que amenaza a las regiones de n, lo más grave primero:
## {r, contra, mia, viene (refuerzos en camino), ayuda (cuándo llegan), llega (meses, 0 si ya están ahí), n (quién)}.
func peligros(n: int) -> Array:
	var l := []
	for r in regiones_de(n):
		var contra := 0.0
		var quien := -1
		var llega := 1e9
		for u in reg[r]["tropas"]:
			if u["n"] != n:
				quien = u["n"]
				llega = 0.0
		if quien >= 0:
			contra = fuerza_tropas(reg[r]["tropas"].filter(func(u): return u["n"] != n), quien)
		var viene := 0.0
		var ayuda := 1e9
		for m in marchas:
			if m["ruta"][-1] != r:
				continue
			if m["n"] == n:
				viene += fuerza_tropas(m["tropas"], n)
				ayuda = minf(ayuda, falta(m))
			elif nac[n]["guerra"][m["n"]]:
				contra += fuerza_tropas(m["tropas"], m["n"])
				llega = minf(llega, falta(m))
				quien = m["n"] if quien < 0 else quien
		if quien >= 0:
			l.append({"r": r, "contra": contra, "mia": defensa(r), "viene": viene, "ayuda": ayuda, "llega": llega, "n": quien})
	l.sort_custom(func(a, b): return a["contra"] - a["mia"] - a["viene"] > b["contra"] - b["mia"] - b["viene"])
	return l


## La defensa automática: ayudan las regiones de junto que no estén en peligro y, al terminar, vuelven a su lugar.
func _cuidar() -> void:
	var mal := peligros(0)
	var ocupadas := {}
	for p in mal:
		ocupadas[p["r"]] = true
	for p in mal:
		var falta_f: float = p["contra"] * 1.25 - p["mia"] - p["viene"]
		if falta_f <= 0.0:
			continue
		for g in grupos(0, p["r"]):
			if falta_f <= 0.0:
				break
			if g["k"] > 1 or ocupadas.has(g["r"]):
				continue
			if mover(0, g["r"], p["r"]):
				for u in marchas[-1]["tropas"]:
					u["casa"] = g["r"]
				falta_f -= g["f"]
	for r in regiones_de(0):
		if ocupadas.has(r):
			continue
		var casas := {}
		for u in reg[r]["tropas"]:
			if u.has("casa"):
				casas[u["casa"]] = true
		for k in casas:
			var l: Array = reg[r]["tropas"].filter(func(u): return u.get("casa", -1) == k)
			var q := ruta(0, r, k)
			if k != r and reg[k]["dueno"] == 0 and q.size() > 1:
				for u in l:
					reg[r]["tropas"].erase(u)
				marchas.append({"n": 0, "ruta": q, "i": 0, "t": 0.0, "tropas": l, "espera": 0.0})
			for u in l:
				u.erase("casa")


func _marchar(d: float) -> void:
	for m in marchas.duplicate():
		if m.get("espera", 0.0) > 0.0:
			m["espera"] -= d
			var s: int = m["ruta"][0]
			if reg[s]["dueno"] == m["n"] and hay_pelea(s):    # Atacaron mientras esperaban: se quedan a pelear
				marchas.erase(m)
				reg[s]["tropas"].append_array(m["tropas"])
			continue
		var a: int = m["ruta"][m["i"]]
		var b: int = m["ruta"][m["i"] + 1]
		m["t"] += d * _paso(m["n"], m["tropas"], a, b) / maxf(c.lugares[a].distance_to(c.lugares[b]), 1.0)
		if m["t"] >= 1.0:
			m["i"] += 1
			m["t"] = 0.0
			var ajena: bool = reg[b]["dueno"] != m["n"]
			if m["i"] >= m["ruta"].size() - 1 or ajena:
				marchas.erase(m)
				if ajena and not puede_entrar(m["n"], b):   # Hubo paz en el camino: regresan
					b = a if reg[a]["dueno"] == m["n"] else nac[m["n"]]["capital"]
				for u in m["tropas"]:
					reg[b]["tropas"].append(u)
				if reg[b]["dueno"] == 0 and m["n"] != 0 or (m["n"] == 0 and reg[b]["dueno"] != 0):
					eventos.append({"tipo": "batalla", "r": b})


func hay_pelea(r: int) -> bool:
	var d: int = reg[r]["dueno"]
	for u in reg[r]["tropas"]:
		if u["n"] != d:
			return true
	return false


func _batallas() -> void:
	for r in reg.size():
		var q: Dictionary = reg[r]
		if q["tropas"].is_empty() or not hay_pelea(r):
			continue
		var d: int = q["dueno"]
		var ataca: Array = q["tropas"].filter(func(u): return u["n"] != d)
		var cuida: Array = q["tropas"].filter(func(u): return u["n"] == d)
		var n: int = ataca[0]["n"]
		if d >= 0 and not nac[n]["guerra"][d]:        # Se firmó la paz: se van a casa
			for u in ataca:
				q["tropas"].erase(u)
				if nac[u["n"]]["vivo"]:
					reg[nac[u["n"]]["capital"]]["tropas"].append(u)
			continue
		for u in ataca:
			_disparo(u, cuida, q)
		for u in cuida:
			_disparo(u, ataca, q)
		# La milicia también pelea, repartida entre los atacantes
		if q["mil"] > 0.0:
			var x: Dictionary = ataca.pick_random()
			x["v"] -= (1.2 + q["mil"] * 0.030) * randf_range(0.7, 1.3) * (0.6 if x["t"] == "dirigible" else 1.0)
		q["tropas"] = q["tropas"].filter(func(u): return u["v"] > 0.0)
		if not q["tropas"].any(func(u): return u["n"] == d) and q["mil"] <= 0.0 and q["tropas"].any(func(u): return u["n"] == n):
			q["toma"] = q.get("toma", 0.0) + 0.2
			if q["toma"] >= asedio(r):
				_conquistar(r, n)


func _disparo(u: Dictionary, contra: Array, q: Dictionary) -> void:
	var d: Dictionary = D.VEHICULOS[u["t"]]
	var f: float = d["dano"] * 0.25 * randf_range(0.7, 1.3) * (1.25 if tiene(u["n"], "radio") else 1.0)
	var vivos := contra.filter(func(x): return x["v"] > 0.0)
	var milicia: bool = u["n"] != q["dueno"] and q["mil"] > 0.0
	if milicia and (vivos.is_empty() or randf() < 0.4):
		q["mil"] -= f * (1.5 if u["t"] in ["canon", "dirigible"] else 1.0)
	elif not vivos.is_empty():
		var x: Dictionary = vivos.pick_random()
		if d["gana"] == x["t"] or (u["t"] == "rodador" and x["t"] == "dirigible"):
			f *= 1.8
		x["v"] -= f


func _conquistar(r: int, n: int) -> void:
	var q: Dictionary = reg[r]
	var d: int = q["dueno"]
	var capital: bool = d >= 0 and q["capital"] == d
	_perder(r)
	_tomar(r, n)
	if capital and nac[d]["vivo"]:               # Sin capital, lo que no les era leal se suelta
		var botin: float = maxf(nac[d]["dinero"], 0.0) * 0.4
		nac[d]["dinero"] -= botin
		nac[n]["dinero"] += botin
		for x in regiones_de(d):
			reg[x]["lealtad"] -= 18.0
			if reg[x]["lealtad"] < 46.0 and reg[x]["capital"] != d and regiones_de(d).size() > 1:
				_perder(x)
				_tomar(x, LIBRE)
				reg[x]["inf"] = {n: 35.0}
	q["lealtad"] = 30.0
	q["animo"] = 34.0
	q["gente"] = maxf(q["gente"] * 0.78, 1.0)
	q["quemada"] = 6.0
	for e in q["edif"].keys():
		if randf() < 0.28:
			demoler(r, e)
	eventos.append({"tipo": "conquista", "r": r, "n": n})
	if n >= 0 and d >= 0:
		nac[n]["dinero"] += 20.0 + 12.0 * usados(r)          # Botín
		aviso.emit("%s conquistó %s" % [nac[n]["corto"] if n > 0 else "Tu ejército", c.nombres[r]], r)
		for m in nac.size():                      # A nadie le gustan los conquistadores, salvo a quien pelea contra lo mismo
			if m != n and m != d and nac[m]["vivo"]:
				_relacion(n, m, 3.0 if nac[m]["guerra"][d] else (-5.0 if nac[m]["trato"][d] else -2.0))
	elif n == 0:
		aviso.emit("Tomaste %s" % c.nombres[r], r)


# ==================== Diplomacia ====================
func _relacion(a: int, b: int, cuanto: float) -> void:
	nac[a]["rel"][b] = clampf(nac[a]["rel"][b] + cuanto, -100.0, 100.0)
	nac[b]["rel"][a] = nac[a]["rel"][b]


## Los regalos suben con el tiempo: lo que ayer impresionaba hoy es poco.
func costo_regalo() -> float:
	return roundf((40.0 + mes * 0.7) / 5.0) * 5.0


## Meses que faltan para que otro regalo a esa nación sirva de algo.
func espera_regalo(n: int, m: int) -> float:
	return maxf(nac[n].get("regalo%d" % m, -99.0) + D.MESES_REGALO - mes, 0.0)


func regalar(n: int, m: int) -> bool:
	var k := costo_regalo()
	if nac[n]["dinero"] < k or espera_regalo(n, m) > 0.0:
		return false
	nac[n]["regalo%d" % m] = mes
	nac[n]["dinero"] -= k
	nac[m]["dinero"] += k
	_relacion(n, m, maxf(11.0 * (1.0 - nac[n]["rel"][m] / 130.0), 3.0))
	return true


## Lo que le falta para aceptar un tratado (0 o menos: acepta).
func duda_tratado(n: int, m: int) -> float:
	return 12.0 + 14.0 * nac[m]["gusto"]["guerra"] - 8.0 * nac[m]["gusto"]["dinero"] + maxf(dominio(n) - 0.3, 0.0) * 90.0 - nac[n]["rel"][m]


func tratar(n: int, m: int) -> bool:
	if nac[n]["guerra"][m] or nac[n]["trato"][m] or duda_tratado(n, m) > 0.0:
		return false
	nac[n]["trato"][m] = true
	nac[m]["trato"][n] = true
	_relacion(n, m, 6.0)
	return true


# --- Alianzas: gana quien tenga a todas las demás, aliadas o conquistadas ---
## Lo que m pide para aliarse con n, según su forma de ser: [lo que tienes, lo que pide].
## Con los años se conforman con menos.
func requisito(n: int, m: int) -> Array:
	var q := _pide(n, m)
	q[1] *= 1.0 - clampf((mes - 100.0) / 240.0, 0.0, 0.6)
	return q


func _pide(n: int, m: int) -> Array:
	match D.RIVALES[m - 1]["pide"] if m > 0 else "nada":
		"fuerza": return [fuerza(n), fuerza(m)]
		"fuerza2": return [fuerza(n), fuerza(m) * 1.3]
		"ciencia": return [float(nac[n]["inventos"].size()), float(mini(nac[m]["inventos"].size(), D.INVENTOS.size()))]
		"dinero": return [nac[n]["pib"], nac[m]["pib"]]
		"regiones": return [float(regiones_de(n).size()), float(regiones_de(m).size())]
	return [1.0, 1.0]


## La confianza que piden: sube con cada nación que ya tienes y baja con los años, cuando todas se cansan de pelear.
func confianza(n: int) -> float:
	return D.REL_ALIANZA + D.REL_SUBE * cuenta(n) - clampf((mes - 130.0) / 4.0, 0.0, 34.0)


func cumple(n: int, m: int) -> bool:
	var q := requisito(n, m)
	return q[0] >= q[1]


func puede_aliarse(n: int, m: int) -> bool:
	return n != m and nac[m]["vivo"] and nac[n]["trato"][m] and not nac[n]["alianza"][m] and not nac[n]["guerra"][m] and nac[n]["rel"][m] >= confianza(n) and cumple(n, m)


func aliar(n: int, m: int) -> bool:
	if not puede_aliarse(n, m):
		return false
	nac[n]["alianza"][m] = true
	nac[m]["alianza"][n] = true
	_relacion(n, m, 10.0)
	for x in nac.size():                         # A los enemigos de tu nueva aliada no les gusta
		if x != n and x != m and nac[x]["vivo"] and nac[x]["guerra"][m]:
			_relacion(n, x, -12.0)
	eventos.append({"tipo": "alianza", "n": n, "m": m, "r": nac[m]["capital"]})
	aviso.emit("%s y %s se aliaron" % [nac[n]["corto"] if n > 0 else "Tú", nac[m]["corto"] if m > 0 else "tú"], nac[m]["capital"])
	_comprobar()
	return true


func _romper(n: int, m: int) -> void:
	nac[n]["alianza"][m] = false
	nac[m]["alianza"][n] = false


## Cuántas de las demás naciones tiene n, aliadas o fuera del mapa.
func cuenta(n: int) -> int:
	var t := 0
	for m in nac.size():
		t += int(m != n and (not nac[m]["vivo"] or nac[n]["alianza"][m]))
	return t


## Las que le faltan a n para ganar.
func faltan(n: int) -> Array:
	return range(nac.size()).filter(func(m): return m != n and nac[m]["vivo"] and not nac[n]["alianza"][m])


## Lo que cuesta que dos naciones en guerra firmen la paz gracias a ti. Negativo: no te escuchan.
func costo_mediar(n: int, a: int, b: int) -> float:
	if a == b or a == n or b == n or not nac[a]["guerra"][b] or nac[n]["guerra"][a] or nac[n]["guerra"][b] or nac[n]["rel"][a] < 15.0 or nac[n]["rel"][b] < 15.0:
		return -1.0
	return roundf(50.0 + mes * 0.5 + absf(nac[a]["rel"][b]) * 0.7)


func mediar(n: int, a: int, b: int) -> bool:
	var k := costo_mediar(n, a, b)
	if k < 0.0 or nac[n]["dinero"] < k:
		return false
	nac[n]["dinero"] -= k
	_firmar_paz(a, b)
	_relacion(n, a, 9.0)
	_relacion(n, b, 9.0)
	return true


## Las aliadas de cada lado pueden entrar a la guerra. A ti se te pregunta.
func _llamar(ataca: int, defiende: int) -> void:
	for x in range(1, nac.size()):
		if x == ataca or x == defiende or not nac[x]["vivo"]:
			continue
		if nac[x]["alianza"][defiende] and not nac[x]["alianza"][ataca] and not nac[x]["guerra"][ataca] and randf() < 0.55:
			declarar(x, ataca, false)
		elif nac[x]["alianza"][ataca] and not nac[x]["alianza"][defiende] and not nac[x]["guerra"][defiende] and nac[x]["rel"][defiende] < 30.0 and randf() < 0.65:
			declarar(x, defiende, false)
	if ataca != 0 and defiende != 0 and nac[0]["vivo"] and nac[0]["alianza"][defiende] and not nac[0]["guerra"][ataca]:
		suceso.emit({"clave": "llamado", "texto": "%s atacó a %s, tu aliada, y te piden ayuda.%s" % [nac[ataca]["nombre"], nac[defiende]["corto"], " También es tu aliada." if nac[0]["alianza"][ataca] else ""],
			"a": ["Ayudar a %s" % nac[defiende]["corto"], {"guerra": ataca}], "b": ["No meterme", {"rel": [defiende, -16.0]}], "mundo": {}})


func declarar(n: int, m: int, llamar := true) -> void:
	if nac[n]["guerra"][m] or nac[n]["tregua"][m] > mes:
		return
	if nac[n]["alianza"][m]:                      # Traicionar a una aliada sale carísimo
		_romper(n, m)
		for x in nac.size():
			if x != n and x != m:
				_relacion(n, x, -20.0)
	if nac[n]["trato"][m]:
		nac[n]["trato"][m] = false
		nac[m]["trato"][n] = false
		for x in nac.size():
			if x != n and x != m:
				_relacion(n, x, -8.0)            # Romper un tratado se recuerda
	nac[n]["guerra"][m] = true
	nac[m]["guerra"][n] = true
	_relacion(n, m, -40.0)
	nac[n]["desde%d" % m] = mes
	nac[m]["desde%d" % n] = mes
	if n == 0 or m == 0:
		aviso.emit("¡%s te declaró la guerra!" % nac[n]["nombre"] if m == 0 else "Declaraste la guerra a " + nac[m]["corto"], nac[n]["capital"])
	else:
		aviso.emit("%s y %s están en guerra" % [nac[n]["corto"], nac[m]["corto"]], nac[m]["capital"])
	if llamar:
		_llamar(n, m)


## ¿Cuánto pide m por la paz? Negativo: no quiere. 0: acepta sin nada.
func precio_paz(n: int, m: int) -> float:
	var f := fuerza(m) / maxf(fuerza(n), 4.0)
	var cansancio: float = (mes - nac[n].get("desde%d" % m, mes)) * 0.05
	var v: float = f * (0.6 + nac[m]["gusto"]["guerra"]) - cansancio
	if v > 2.6:
		return -1.0
	return maxf(0.0, roundf((v - 0.9) * 130.0))


func paz(n: int, m: int) -> bool:
	var p := precio_paz(n, m)
	if p < 0.0 or nac[n]["dinero"] < p:
		return false
	nac[n]["dinero"] -= p
	nac[m]["dinero"] += p
	_firmar_paz(n, m)
	return true


func _firmar_paz(n: int, m: int) -> void:
	for x in [[n, m], [m, n]]:
		nac[x[0]]["guerra"][x[1]] = false
		nac[x[0]]["tregua"][x[1]] = mes + 14.0
	_relacion(n, m, 22.0)
	aviso.emit("Paz entre %s y %s" % [nac[n]["corto"] if n > 0 else "ti", nac[m]["corto"] if m > 0 else "ti"], nac[m]["capital"])


## Lo que cuesta convencer a `quien` de atacar a `contra`. Negativo: ni pagando.
func costo_incitar(n: int, quien: int, contra: int) -> float:
	if quien == contra or quien == n or contra == n or not nac[quien]["vivo"] or not nac[contra]["vivo"] or nac[quien]["guerra"][contra] or nac[quien]["tregua"][contra] > mes \
			or nac[n]["guerra"][quien] or nac[n]["rel"][quien] < 5.0 or nac[quien]["rel"][contra] > 30.0 or nac[quien]["alianza"][contra]:
		return -1.0
	var junto: bool = regiones_de(quien).any(func(r): return c.vecinos[r].any(func(w): return reg[w]["dueno"] == contra))
	if not junto:
		return -1.0
	return roundf(80.0 + mes * 0.5 + 90.0 * clampf(fuerza(contra) / maxf(fuerza(quien), 10.0), 0.3, 3.0) + nac[quien]["rel"][contra] * 1.5 - nac[n]["rel"][quien] * 0.8)


func incitar(n: int, quien: int, contra: int) -> bool:
	var k := costo_incitar(n, quien, contra)
	if k < 0.0 or nac[n]["dinero"] < k:
		return false
	nac[n]["dinero"] -= k
	nac[quien]["dinero"] += k
	declarar(quien, contra)
	if randf() < 0.35:                         # A veces se sabe quién pagó
		_relacion(n, contra, -18.0)
		if n == 0:
			aviso.emit("%s se enteró de que pagaste esa guerra" % nac[contra]["corto"], nac[contra]["capital"])
	return true


## De 0 a 1: qué tan cerca está de ganar. A las que faltan les da miedo.
func amenaza(n: int) -> float:
	return maxf(clampf((dominio(n) - 0.28) / 0.35, 0.0, 1.0), clampf((cuenta(n) - 2) / 3.0, 0.0, 1.0))


func _diplomacia() -> void:
	for n in nac.size():
		for m in range(n + 1, nac.size()):
			if not nac[n]["vivo"] or not nac[m]["vivo"]:
				continue
			var junta: bool = nac[n]["alianza"][m]
			var base := 8.0 + (20.0 if nac[n]["trato"][m] else 0.0) + (30.0 if junta else 0.0)
			for x in nac.size():                   # Los enemigos en común unen; las guerras contra una aliada separan
				if x == n or x == m or not nac[x]["vivo"]:
					continue
				if nac[n]["guerra"][x] and nac[m]["guerra"][x]:
					base += 14.0
				elif (nac[n]["guerra"][x] and nac[m]["alianza"][x]) or (nac[m]["guerra"][x] and nac[n]["alianza"][x]):
					base -= 22.0
			if tiene(n, "cohetes") or tiene(m, "cohetes"):
				base += 12.0
			# Las que no están de su lado temen a la que va ganando
			var miedo := 0.0 if junta else maxf(amenaza(n), amenaza(m))
			base -= miedo * 26.0
			_relacion(n, m, clampf(base - nac[n]["rel"][m], -0.5 - miedo * 0.3, 0.5))
			if nac[n]["trato"][m] and nac[n]["rel"][m] < -20.0:
				nac[n]["trato"][m] = false
				nac[m]["trato"][n] = false
				if n == 0:
					aviso.emit("%s rompió el tratado contigo" % nac[m]["corto"], nac[m]["capital"])
			if junta and nac[n]["rel"][m] < minf(D.REL_ROMPE, confianza(n) - 22.0):
				_romper(n, m)
				aviso.emit("Se rompió la alianza entre %s y %s" % [nac[n]["corto"] if n > 0 else "ti", nac[m]["corto"]], nac[m]["capital"])
	for n in range(1, nac.size()):
		if not nac[n]["vivo"] or not nac[0]["vivo"] or cuenta(n) < nac.size() - 2 or nac[n]["alianza"][0] or nac[n]["guerra"][0]:
			continue
		if not _avisado.has("ultimatum%d" % n):
			_avisado["ultimatum%d" % n] = true
			suceso.emit({"clave": "ultimatum", "texto": "%s ya tiene a todas las demás naciones. Solo faltas tú. Si te unes, ganan ellas; si no, será la guerra." % nac[n]["nombre"],
				"a": ["Nunca", {"guerra_de": n}], "b": ["Ganar tiempo (-%d)" % costo_regalo(), {"dinero": -costo_regalo(), "rel": [n, 20.0], "olvida": "ultimatum%d" % n}], "mundo": {}})


## ¿Tienes con qué pagar esa salida?
func alcanza(e: Dictionary) -> bool:
	for k in e:
		if not (e[k] is float or e[k] is int):
			continue
		if e[k] < 0 and (k == "dinero" and nac[0]["dinero"] < -e[k] or (k in D.BIENES and nac[0]["bienes"][k] < -e[k])):
			return false
	return true


func efecto(e: Dictionary) -> void:
	var x: Dictionary = nac[0]
	for k in e:
		match k:
			"dinero": x["dinero"] += e[k]
			"ciencia": x["ciencia"] += e[k]
			"animo":
				for r in regiones_de(0):
					reg[r]["animo"] = clampf(reg[r]["animo"] + e[k], 0.0, 100.0)
			"gente":
				if x["capital"] >= 0:
					reg[x["capital"]]["gente"] += e[k]
			"fama":
				for m in range(1, nac.size()):
					_relacion(0, m, e[k])
			"rel": _relacion(0, int(e[k][0]), e[k][1])
			"guerra": declarar(0, int(e[k]), false)
			"guerra_de":
				nac[int(e[k])]["tregua"][0] = 0.0
				declarar(int(e[k]), 0)
			"olvida": _avisado.erase(e[k])
			_: x["bienes"][k] = maxf(x["bienes"][k] + e[k], 0.0)


# ==================== Victoria ====================
## Gana quien tenga a todas las demás: aliadas, conquistadas o de las dos formas.
func _comprobar() -> void:
	for n in nac.size():
		if not nac[n]["vivo"]:
			continue
		var t := cuenta(n)
		if t == nac.size() - 1:
			var caidas := nac.filter(func(x): return not x["vivo"]).size()
			_ganar(n, "alianza" if caidas == 0 else ("conquista" if caidas == t else "mixta"))
			return
		if n != 0 and t >= nac.size() - 3 and not _avisado.has("cerca%d%d" % [n, t]):
			_avisado["cerca%d%d" % [n, t]] = true
			aviso.emit("¡%s ya tiene a %d de las %d naciones!" % [nac[n]["nombre"], t, nac.size() - 1], nac[n]["capital"])
	if not nac[0]["vivo"]:
		_ganar(_mas_fuerte(), "caiste")


func _mas_fuerte() -> int:
	var l := range(1, nac.size())
	l.sort_custom(func(a, b): return nac[a]["pib"] > nac[b]["pib"])
	return l[0]


func _ganar(n: int, de: String) -> void:
	if terminado or libre:
		return
	terminado = true
	ganador = n
	como = de
	fin.emit(n, de)


# ==================== Rivales ====================
## Lo que decide una nación cada mes. También la usan los bots de prueba para la tuya.
func pensar(n: int) -> void:
	var x: Dictionary = nac[n]
	_ia_mercado(n)
	_ia_ciencia(n)
	_ia_bolsas(n)
	_ia_construir(n)
	_ia_invertir(n)
	_ia_tropas(n)
	if not x.get("manual", false):           # Los bots que mueven sus tropas por su cuenta
		_ia_guerra(n)
	if int(mes) % 6 == n % 6:
		_ia_tratos(n)
	x["impuesto"] = 2 if x["dinero"] < 20.0 and x["animo"] > 48.0 else (0 if x["animo"] < 38.0 else 1)


## Reparte el dinero en tres bolsas (obras, influencia y tropas) para no gastarlo todo en una sola cosa.
func _ia_bolsas(n: int) -> void:
	var x: Dictionary = nac[n]
	var g: Dictionary = x["gusto"]
	var b: Dictionary = x.get("bolsa", {"obra": 0.0, "inf": 0.0, "tropa": 0.0})
	var peso := {"obra": 0.60, "inf": 0.10 + 0.22 * g["dinero"], "tropa": 0.10 + 0.22 * g["guerra"] + (0.55 if x["guerra"].has(true) else 0.0)}
	peso = x.get("pesos", peso)
	var suma: float = peso["obra"] + peso["inf"] + peso["tropa"]
	var resto: float = x["dinero"] - b["obra"] - b["inf"] - b["tropa"]
	for k in b:
		b[k] = maxf(b[k] + resto * peso[k] / suma, 0.0)
	# Lo que no se está usando en influencia u obras pasa a donde sí hace falta
	var tope: float = 220.0 + mes * 1.5
	for k in ["inf", "obra"]:
		if b[k] > tope:
			b["tropa" if k == "obra" else "obra"] += b[k] - tope
			b[k] = tope
	x["bolsa"] = b


## Gasta de una bolsa lo que haya costado algo.
func _ia_pago(n: int, bolsa: String, antes: float) -> void:
	nac[n]["bolsa"][bolsa] -= antes - nac[n]["dinero"]


func _ia_mercado(n: int) -> void:
	var x: Dictionary = nac[n]
	var guarda := {"comida": 22.0, "madera": 42.0, "hierro": 34.0, "cristal": 16.0, "bienes": 12.0}
	for g in D.BIENES:
		var t: float = x["bienes"][g]
		if t > guarda[g] * 1.3 and precios[g] > D.PRECIO[g] * 0.55:
			vender(n, g, t - guarda[g])
		elif t < guarda[g] * 0.4 and x["dinero"] > 50.0 and precios[g] < D.PRECIO[g] * 1.8:
			comprar(n, g, guarda[g] * 0.4 - t)


func _ia_ciencia(n: int) -> void:
	var x: Dictionary = nac[n]
	if x["estudia"] != "":
		return
	var mejor := ""
	var v := -1e9
	for i in disponibles(n):
		var d: Dictionary = D.INVENTOS[i]
		var gusto: float = {"economia": x["gusto"]["dinero"], "guerra": x["gusto"]["guerra"], "ciencia": x["gusto"]["ciencia"]}[d["rama"]]
		var p: float = (0.55 + gusto) * 100.0 / d["costo"] * randf_range(0.9, 1.1)
		if p > v:
			v = p
			mejor = i
	x["estudia"] = mejor


## Cuánto de cada edificio quiere una nación, según su carácter. Se reparte sobre todos sus lugares.
func _ia_plan(n: int) -> Dictionary:
	var g: Dictionary = nac[n]["gusto"]
	var x: Dictionary = nac[n]
	var k := {"aserradero": 0.55, "mina": 0.7, "pozo": 0.45, "fabrica": 0.45 + 0.5 * g["dinero"], "mercado": 0.5 + 1.0 * g["dinero"], "academia": 0.35 + 1.35 * g["ciencia"], "granja": 0.6, "cuartel": 0.0, "muralla": 0.0}
	if x["bienes"]["hierro"] < 14.0:
		k["mina"] *= 1.7
		k["fabrica"] *= 0.4
	if x["bienes"]["madera"] < 18.0:
		k["aserradero"] *= 2.0
	elif x["bienes"]["madera"] > 80.0:
		k["aserradero"] *= 0.4
	if x["bienes"]["cristal"] < 10.0 and (tiene(n, "vuelo") or tiene(n, "cohetes")):
		k["pozo"] *= 2.0
	if x["cambio"].get("comida", 1.0) < 0.5 and x["bienes"]["comida"] < 70.0:
		k["granja"] = 9.0
	elif x["bienes"]["comida"] > 60.0:
		k["granja"] = 0.2
	return k


func _ia_construir(n: int) -> void:
	var x: Dictionary = nac[n]
	var mias := regiones_de(n)
	var hay := {}
	var total := 1.0
	for r in mias:
		for e in reg[r]["edif"]:
			hay[e] = hay.get(e, 0) + reg[r]["edif"][e]
			total += reg[r]["edif"][e]
		for o in reg[r]["obras"]:
			hay[o["tipo"]] = hay.get(o["tipo"], 0) + 1
	var plan := _ia_plan(n)
	var suma := 0.0
	for t in plan:
		suma += plan[t]
	for vez in 3:
		var mejor := []
		var v := 0.0
		for r in mias:
			if hay_pelea(r) or reg[r]["obras"].size() >= 2:
				continue
			var q: Dictionary = reg[r]
			if usados(r) >= cupo_obras(r):
				var p: float = (0.62 + q["gente"] * 0.02) * (1.0 - 0.10 * q["nivel"])
				if q["nivel"] < 5 and q["gente"] > gente_max(r) * 0.6 and p > v and not q["obras"].any(func(o): return o["tipo"] == "ampliar"):
					v = p
					mejor = [r, "ampliar"]
				continue
			for t in D.EDIFICIOS:
				var p := 0.0
				match t:
					"cuartel":
						p = 1.6 if hay.get(t, 0) == 0 and (mes > 8.0 or _ia_peligro(n, r)) else (0.8 if hay.get(t, 0) < mias.size() / 4.0 else 0.0)
						p *= 1.3 if _ia_peligro(n, r) else 1.0
					"muralla":
						p = (1.1 if x["guerra"].has(true) else 0.45) if _ia_peligro(n, r) and not q["edif"].has(t) else 0.0
					_:
						var falta: float = plan[t] / suma - hay.get(t, 0) / total
						p = maxf(0.2 + falta * 5.0, 0.05)
						var da: Dictionary = D.EDIFICIOS[t]["da"]
						if not da.is_empty():
							p *= 0.45 + 0.55 * D.TERRENOS[c.terreno[r]].get(da.keys()[0], 1.0)
						else:
							p *= 0.5 + q["gente"] * 0.05
				if p > v:
					v = p
					mejor = [r, t]
		if mejor.is_empty():
			return
		var k := costo_obra(mejor[1], mejor[0])
		for g in ["madera", "hierro"]:               # Lo que falte se compra
			var falta: float = k[g] - x["bienes"][g]
			if falta > 0.0 and x["bolsa"]["obra"] > k["dinero"] * 0.7:
				var a := float(x["dinero"])
				comprar(n, g, falta + 0.5)
				_ia_pago(n, "obra", a)
		var antes := float(x["dinero"])
		if x["bolsa"]["obra"] < k["dinero"] or not construir(n, mejor[0], mejor[1]):
			return                                   # Ahorra para lo que más le conviene
		_ia_pago(n, "obra", antes)
		hay[mejor[1]] = hay.get(mejor[1], 0) + 1


func _ia_peligro(n: int, r: int) -> bool:
	return c.vecinos[r].any(func(w): return reg[w]["dueno"] >= 0 and reg[w]["dueno"] != n and (nac[n]["guerra"][reg[w]["dueno"]] or nac[n]["rel"][reg[w]["dueno"]] < -8.0))


func _ia_invertir(n: int) -> void:
	var x: Dictionary = nac[n]
	for vez in 3:
		var mejor := -1
		var v := -1.0
		for r in reg.size():
			if puede_invertir(n, r) and not hay_pelea(r):
				var q: Dictionary = reg[r]
				if q["dueno"] >= 0 and (q["lealtad"] > (62.0 if x["dinero"] < 450.0 else 84.0) or (x["gusto"]["dinero"] < 0.6 and x["dinero"] < 900.0) or x["rel"][q["dueno"]] > 45.0):
					continue
				var p: float = (q["gente"] + 2.0 * usados(r) + q["inf"].get(n, 0.0) * 0.2 + 3.0) / costo_inversion(n, r)
				if p > v:
					v = p
					mejor = r
		var antes := float(x["dinero"])
		if mejor < 0 or x["bolsa"]["inf"] < costo_inversion(n, mejor) or not invertir(n, mejor):
			return
		_ia_pago(n, "inf", antes)


func _ia_tropas(n: int) -> void:
	var x: Dictionary = nac[n]
	var mias := regiones_de(n)
	var otro := 0.0
	var guerra: bool = x["guerra"].has(true)
	for m in nac.size():
		if m != n and nac[m]["vivo"] and (x["guerra"][m] or mias.any(func(r): return c.vecinos[r].any(func(w): return reg[w]["dueno"] == m))):
			otro = maxf(otro, fuerza(m) * (1.0 if x["guerra"][m] else (0.6 if x["rel"][m] < 0.0 else 0.4)))
	var quiere: float = (8.0 + mias.size() * 3.0 + mes * 0.12) * (0.35 + 1.1 * x["gusto"]["guerra"]) + otro * (0.55 + 0.3 * x["gusto"]["guerra"]) + maxf(x["dinero"] - 500.0, 0.0) * 0.07    # Lo que sobra se vuelve ejército
	var l := mias.filter(func(r): return reg[r]["edif"].has("cuartel") and not hay_pelea(r))
	var rica: bool = x["dinero"] > 900.0
	if rica and x["bienes"]["hierro"] < 60.0:
		comprar(n, "hierro", 40.0)
	for vez in (8 if rica else 4):
		if l.is_empty() or fuerza(n) >= quiere * (1.3 if guerra else 1.0) or x["bolsa"]["tropa"] < 30.0:
			return
		var antes := float(x["dinero"])
		var r: int = l.pick_random()
		var tipos := D.VEHICULOS.keys().filter(func(t): return puede_fabricar(n, r, t))
		if tipos.is_empty():
			if x["bienes"]["hierro"] < 14.0:
				comprar(n, "hierro", 8.0)
				_ia_pago(n, "tropa", antes)
			return
		fabricar(n, r, tipos[-1] if randf() < 0.4 else tipos.pick_random())
		_ia_pago(n, "tropa", antes)


func _ia_guerra(n: int) -> void:
	var x: Dictionary = nac[n]
	var f := fuerza(n)
	# Pedir la paz si va perdiendo
	for m in nac.size():
		if x["guerra"][m] and m != n:
			var t: float = mes - x.get("desde%d" % m, mes)
			if t > 8.0 and (f < fuerza(m) * 0.45 or t > 46.0) and randf() < 0.22:
				if m != 0 or precio_paz(0, n) >= 0.0:
					_firmar_paz(n, m)
	var en_guerra := range(nac.size()).filter(func(m): return x["guerra"][m])
	# Empezar una guerra
	var prisa := clampf((mes - 130.0) / 130.0, 0.0, 1.2)        # Con los años, todas quieren acabar de una vez
	if en_guerra.is_empty() and mes > 20.0 and randf() < 0.05 + 0.12 * x["gusto"]["guerra"] + prisa * 0.05:
		for m in nac.size():
			if m == n or not nac[m]["vivo"] or x["alianza"][m] or x["tregua"][m] > mes or (m == 0 and mes < GRACIA):
				continue
			var junto: bool = regiones_de(n).any(func(r): return c.vecinos[r].any(func(w): return reg[w]["dueno"] == m))
			var ganas: float = f / maxf(fuerza(m) + 6.0, 1.0) * (0.55 + 0.75 * x["gusto"]["guerra"]) - x["rel"][m] * 0.016 + amenaza(m) * 0.9 + prisa * 0.5
			if junto and ganas > 1.45 and not (x["trato"][m] and x["rel"][m] > 25.0 - 40.0 * amenaza(m)):
				declarar(n, m)
				break
	# Defender lo propio
	for r in regiones_de(n):
		if hay_pelea(r):
			for de in regiones_de(n):
				if de != r and not tropas_de(de, n).is_empty() and not hay_pelea(de) and ruta(n, de, r).size() in [2, 3, 4]:
					mover(n, de, r)
	# Atacar lo más débil que esté junto
	var mejor := []
	var v := 0.0
	for de in regiones_de(n):
		var l := tropas_de(de, n)
		if l.is_empty() or hay_pelea(de):
			continue
		var fl := fuerza_tropas(l, n)
		for a in c.vecinos[de]:
			var d: int = reg[a]["dueno"]
			if d == n or not (d == LIBRE or x["guerra"][d]):
				continue
			if d == LIBRE and x["gusto"]["guerra"] < 0.4 and fl < 30.0:
				continue
			var p := fl / maxf(defensa(a), 1.0) * (1.35 if d >= 0 else 1.0) * (1.4 if d >= 0 and reg[a]["capital"] == d else 1.0)
			if p > v:
				v = p
				mejor = [de, a]
	if not mejor.is_empty() and v > 1.25 - 0.2 * x["gusto"]["guerra"]:
		mover(n, mejor[0], mejor[1])
	elif not en_guerra.is_empty() or randf() < 0.3:
		# Juntar las tropas sueltas con el grupo más grande
		var base := -1
		var g := 0.0
		for r in regiones_de(n):
			var k := fuerza_tropas(tropas_de(r, n), n)
			if k > g and c.vecinos[r].any(func(w): return reg[w]["dueno"] != n):
				g = k
				base = r
		if base >= 0:
			for r in regiones_de(n):
				if r != base and not tropas_de(r, n).is_empty() and not hay_pelea(r):
					mover(n, r, base)
					break


func _ia_tratos(n: int) -> void:
	var g: Dictionary = nac[n]["gusto"]
	for m in range(1, nac.size()):
		if m == n or not nac[m]["vivo"]:
			continue
		if puede_aliarse(n, m) and randf() < 0.55:
			aliar(n, m)
			return
		if not nac[n]["trato"][m] and not nac[n]["guerra"][m] and randf() < 0.3 + 0.4 * g["dinero"]:
			if tratar(n, m):
				return
	# Se acerca con regalos a la que ya casi es su aliada
	if nac[n]["dinero"] > costo_regalo() * 2.5:
		var mejor := -1
		for m in range(1, nac.size()):
			if m != n and nac[m]["vivo"] and nac[n]["trato"][m] and not nac[n]["alianza"][m] and cumple(n, m) and (mejor < 0 or nac[n]["rel"][m] > nac[n]["rel"][mejor]):
				mejor = m
		if mejor > 0 and randf() < 0.25 + 0.35 * g["dinero"]:
			regalar(n, mejor)


# ==================== Guardado ====================
func empacar() -> Dictionary:
	var ns := []
	for x in nac:
		var y: Dictionary = x.duplicate(true)
		y["color"] = x["color"].to_html(false)
		y.erase("genes")
		ns.append(y)
	var rs := []
	for q in reg:
		var y: Dictionary = q.duplicate(true)
		var inf := {}
		for k in q["inf"]:
			inf[str(k)] = q["inf"][k]
		y["inf"] = inf
		rs.append(y)
	return {"version": 1, "mes": mes, "nac": ns, "reg": rs, "marchas": marchas.duplicate(true), "precios": precios.duplicate(), "historia": historia.duplicate(true), "base": _base.duplicate(),
		"guardia": guardia, "suceso": _prox_suceso, "avisado": _avisado.duplicate(), "terminado": terminado, "ganador": ganador, "libre": libre, "como": como}


func desempacar(d: Dictionary, genes: Dictionary) -> void:
	mes = d["mes"]
	nac = []
	for y in d["nac"]:
		var x: Dictionary = y.duplicate(true)
		x["color"] = Color(x["color"])
		if not x.has("alianza"):                 # Partidas de antes de las alianzas
			x["alianza"] = x["trato"].map(func(_t): return false)
		if not D.INVENTOS.has(x["estudia"]):
			x["estudia"] = ""
		x["inventos"].erase("estrella")
		for k in ["impuesto", "capital"]:
			x[k] = int(x[k])
		for g in x["auto"]:
			x["auto"][g] = int(x["auto"][g])
		x["ser"] = [int(x["ser"][0]), int(x["ser"][1])]
		nac.append(x)
	nac[0]["genes"] = genes
	reg = []
	for y in d["reg"]:
		var q: Dictionary = y.duplicate(true)
		for k in ["dueno", "nivel", "capital"]:
			q[k] = int(q[k])
		for e in q["edif"]:
			q["edif"][e] = int(q["edif"][e])
		var inf := {}
		for k in q["inf"]:
			inf[int(k)] = q["inf"][k]
		q["inf"] = inf
		for u in q["tropas"]:
			_entero(u)
		reg.append(q)
	marchas = []
	for y in d["marchas"]:
		var m: Dictionary = y.duplicate(true)
		m["n"] = int(m["n"])
		m["i"] = int(m["i"])
		m["ruta"] = m["ruta"].map(func(r): return int(r))
		for u in m["tropas"]:
			_entero(u)
		marchas.append(m)
	precios = d["precios"].duplicate()
	historia = d["historia"].duplicate(true)
	_base = d["base"].duplicate()
	for g in D.BIENES:
		_flujo[g] = 0.0
	_prox_suceso = d["suceso"]
	_avisado = d["avisado"].duplicate()
	terminado = d["terminado"]
	ganador = int(d["ganador"])
	libre = d.get("libre", false)
	guardia = d.get("guardia", true)
	como = d["como"]


## El JSON regresa los números con decimales.
func _entero(u: Dictionary) -> void:
	u["n"] = int(u["n"])
	if u.has("casa"):
		u["casa"] = int(u["casa"])
