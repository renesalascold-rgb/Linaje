extends Node
## Autoload "Especie": la especie del jugador, sus costumbres, su linaje y el guardado.

const RUTA := "user://linaje.json"
const RUTA_AJUSTES := "user://ajustes.json"
const VERSION := 1

var semilla := 1
var generacion := 1
var genes := {}
var costumbres := {}          ## De esta generación: cuenta de cada acción
var totales := {}             ## De toda la especie
var historia: Array = []      ## Un retrato por generación: {genes, radio, mutacion, porque}
var fuentes: Array = [false, false, false, false]
var don := ""
var avance := 0.0
var vida := 100.0
var lugar := Vector2.ZERO     ## Donde reaparece (inicio o última fuente)
var muertes := 0
var terminada := false            ## Completó el mar
var etapa := "mar"                ## "mar", "tierra", "tribu", "ciudad" o "espacio"
var gen_tierra := 0               ## Generaciones vividas en tierra (0 si sigue en el mar)
var humedad := 1.0                ## 1 empapada, 0 seca
var arboles: Array = [false, false, false, false]
var manada: Array = []            ## Aliados: {zona, idx, radio}
var tierra_completa := false
var tribu := {}                   ## Estado de la aldea; lo arma Aldea.empacar()
var tribu_completa := false
var tribu_dias: Array = []         ## Los últimos amaneceres, para poder regresar si pierdes
var nacion := {}                   ## Estado de la etapa de la ciudad; lo arma MapaNaciones.empacar()
var nacion_anos: Array = []        ## Los últimos años, para poder regresar si pierdes
var nacion_completa := false
var espacio := {}                  ## Estado de la etapa del espacio; lo arma Espacio.empacar()
var espacio_ciclos: Array = []     ## Momentos guardados, para poder regresar si pierdes
var espacio_completa := false
var ancestros: Array = []          ## Las especies que sembraron a esta: {nombre, genes, radio}
var empacar := Callable()         ## Se llama antes de guardar, si hay una aldea abierta
var hay_especie := false
var ajustes := {"sonido": true, "musica": true, "vibrar": true, "consejos": true}


func _ready() -> void:
	var f := FileAccess.open(RUTA_AJUSTES, FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			for k in ajustes:
				if d.get(k) is bool:
					ajustes[k] = d[k]
	cargar()


func nueva(s := 0) -> void:
	semilla = s if s != 0 else randi_range(1, 999999)
	generacion = 1
	genes = {"seg": 6, "perfil": 0, "tono": 0.49, "tono2": 0.15, "ojos": 0}
	costumbres = _ceros()
	totales = _ceros()
	historia = []
	fuentes = [false, false, false, false]
	don = ""
	avance = 0.0
	lugar = Vector2.ZERO
	muertes = 0
	terminada = false
	etapa = "mar"
	gen_tierra = 0
	humedad = 1.0
	arboles = [false, false, false, false]
	manada = []
	tierra_completa = false
	tribu = {}
	tribu_dias = []
	tribu_completa = false
	nacion = {}
	nacion_anos = []
	nacion_completa = false
	espacio = {}
	espacio_ciclos = []
	espacio_completa = false
	ancestros = []
	empacar = Callable()
	hay_especie = true
	vida = vida_max()
	_retratar("", "")


func _ceros() -> Dictionary:
	var d := {}
	for k in Datos.COSTUMBRES:
		d[k] = 0
	return d


func nivel(m: String) -> int:
	return int(genes.get(m, 0))


# --- Lo que las mutaciones cambian ---
func radio() -> float:
	if etapa != "mar":
		return minf(Datos.RADIO_TIERRA + (gen_tierra - 1 + minf(avance / meta(), 1.0) * 0.8) * Datos.RADIO_TIERRA_GEN, Datos.RADIO_TIERRA_MAX)
	var r := Datos.RADIO_INICIAL + (generacion - 1 + minf(avance / meta(), 1.0) * 0.8) * Datos.RADIO_POR_GENERACION
	return minf(r, Datos.RADIO_MAX)

func meta() -> float:
	if etapa == "tierra":
		return Datos.META_TIERRA * pow(Datos.META_TIERRA_FACTOR, gen_tierra - 1)
	return Datos.META_INICIAL * pow(Datos.META_FACTOR, generacion - 1)

func vida_max() -> float:
	return Datos.VIDA_BASE + 30.0 * nivel("corazon") + 4.0 * (generacion - 1)

func velocidad() -> float:
	return Datos.VELOCIDAD_BASE * (1.0 + 0.12 * nivel("aletas")) + generacion * 0.8

func aliento_max() -> float:
	return Datos.ALIENTO_BASE * (1.0 + 0.35 * nivel("cola"))

func puede_comer(r_presa: float, r_propio := radio()) -> bool:
	return r_presa < r_propio * (0.86 + 0.11 * nivel("mandibula"))

func alcance() -> float:
	return 2.0 + 5.0 * nivel("tentaculos")

func dano_recibido(d: float) -> float:
	return d * (1.0 - 0.22 * nivel("coraza"))

func hambre() -> float:
	if etapa == "tierra":
		return 0.38 + 0.055 * gen_tierra
	return Datos.HAMBRE + Datos.HAMBRE_POR_GENERACION * (generacion - 1)

func prob_alfa() -> float:
	var g := gen_tierra + 1 if etapa == "tierra" else generacion
	if g < Datos.ALFA_DESDE:
		return 0.0
	return minf(Datos.ALFA_PROB + Datos.ALFA_PROB_POR_GENERACION * (g - Datos.ALFA_DESDE), Datos.ALFA_PROB_MAX)

func factor_deteccion() -> float:
	return 1.0 - 0.2 * nivel("sombra")

func vision() -> float:
	return 74.0 + 26.0 * nivel("ojos") + 12.0 * nivel("linterna") + generacion * 2.0


# --- Tierra ---
func paso_tierra() -> float:
	return Datos.PASO_TIERRA * (1.0 + 0.11 * nivel("patas") + 0.03 * nivel("aletas"))

func salto() -> float:
	return Datos.SALTO_TIERRA * (1.0 + 0.11 * nivel("muelle"))

func fuerza() -> float:
	return 10.0 + radio() * 0.7 + 5.0 * nivel("garras") + 4.0 * nivel("mandibula")

func secado() -> float:
	return (1.0 - 0.22 * nivel("escamas")) / (1.0 + 0.35 * nivel("joroba"))

func voz() -> float:
	return 1.0 + 0.45 * nivel("cresta")

func cupo_manada() -> int:
	return 1 + arboles.count(true) + nivel("lazo")

## Fama entre los seres de tierra: 0 los espanta, 1 confían.
func fama() -> float:
	var c := peso("caza", totales_tierra())
	var k := peso("canto", totales_tierra())
	return 0.6 if c + k < 3.0 else k / (c + k)

func totales_tierra() -> Dictionary:
	var d := _ceros()
	for h in historia:
		if h.get("etapa", "mar") == "tierra" and h.has("costumbres"):
			for k in d:
				d[k] += int(h["costumbres"].get(k, 0))
	if etapa == "tierra":
		for k in d:
			d[k] += costumbres[k]
	return d

func salir_a_tierra() -> void:
	etapa = "tierra"
	gen_tierra = 1
	generacion += 1
	avance = 0.0
	costumbres = _ceros()
	humedad = 1.0
	lugar = Vector2.ZERO
	genes = genes.duplicate()
	genes["pares"] = 2
	vida = vida_max()
	_retratar("", "Salió del mar y le crecieron patas")
	guardar()


func fundar_tribu() -> void:
	if gen_tierra == 0:                # Si se saltó la tierra
		gen_tierra = 1
		genes = genes.duplicate()
		genes["pares"] = 2
	if not historia.is_empty():
		historia[-1]["costumbres"] = costumbres
	etapa = "tribu"
	generacion += 1
	avance = 0.0
	costumbres = _ceros()
	tribu = {}
	_retratar("", "Se juntó alrededor del fuego")
	guardar()


func respaldar_tribu() -> void:
	if empacar.is_valid():
		empacar.call()
	tribu_dias.append(tribu.duplicate(true))
	if tribu_dias.size() > 4:
		tribu_dias.pop_front()


## Cómo quedó cada clan de la tribu: "aliado", "dominado" o "libre".
func trato_clanes() -> Array:
	return tribu.get("clanes", []).map(func(c): return c["estado"])


func fundar_ciudad() -> void:
	empacar = Callable()
	etapa = "ciudad"
	nacion = {}
	nacion_anos = []
	nacion_completa = false
	_retratar("", "Levantó su primera ciudad")
	guardar()


func respaldar_nacion() -> void:
	if empacar.is_valid():
		empacar.call()
	nacion_anos.append(nacion.duplicate(true))
	if nacion_anos.size() > 4:
		nacion_anos.pop_front()


func despegar() -> void:
	if empacar.is_valid():                   # Que la ciudad se guarde como quedó: de ahí se hereda
		empacar.call()
	empacar = Callable()
	etapa = "espacio"
	espacio = {}
	espacio_ciclos = []
	espacio_completa = false
	_retratar("", "Su mundo aprendió a volar")
	guardar()


func respaldar_espacio() -> void:
	if empacar.is_valid():
		empacar.call()
	espacio_ciclos.append(espacio.duplicate(true))
	if espacio_ciclos.size() > 3:
		espacio_ciclos.pop_front()


## Termina el linaje sembrando otro mar: la especie nueva empieza con un regalo de esta.
func sembrar(regalo: String) -> void:
	empacar = Callable()
	var l := ancestros.duplicate(true)
	l.append({"nombre": nombre(), "genes": genes.duplicate(true), "radio": radio(), "regalo": regalo})
	nueva()
	ancestros = l
	if regalo != "":
		genes[regalo] = 1
	genes["tono"] = fposmod(genes["tono"] + randf_range(0.18, 0.82), 1.0)
	historia = []
	vida = vida_max()
	_retratar("", "")
	guardar()


## Pasa a la etapa que sigue sin completarla. Solo para probar el prototipo.
func saltar_etapa() -> void:
	if etapa == "mar":
		terminada = true
		salir_a_tierra()
	elif etapa == "tierra":
		tierra_completa = true
		fundar_tribu()
	elif etapa == "tribu":
		tribu_completa = true
		fundar_ciudad()
	elif etapa == "ciudad":
		nacion_completa = true
		despegar()


func escena() -> String:
	return "res://escenas/%s.tscn" % {"mar": "oceano", "tierra": "tierra", "tribu": "aldea", "ciudad": "naciones", "espacio": "espacio"}[etapa]


# --- Costumbres ---
func anotar(c: String, n := 1) -> void:
	costumbres[c] += n
	totales[c] += n

func peso(c: String, d := costumbres) -> float:
	return d[c] * Datos.PESOS[c]

## Costumbres de esta generación, de la más fuerte a la más débil. Solo las que sí ocurrieron.
func orden_costumbres(d := costumbres) -> Array:
	var l := []
	for c in d:
		if d[c] > 0:
			l.append(c)
	l.sort_custom(func(a, b): return peso(a, d) > peso(b, d))
	return l

## Qué tan cazadora es la especie: 0 solo brotes, 1 solo presas.
func fiereza() -> float:
	var c := peso("caza", totales)
	var p := peso("pasto", totales)
	return 0.5 if c + p < 4.0 else c / (c + p)


# --- Evolución ---
func mutaciones_de_etapa() -> Array:
	return Datos.MUTACIONES.keys().filter(func(m): return Datos.MUTACIONES[m].get("etapa", "mar") in [etapa, "ambas"])


## Tres opciones: las dos primeras salen de tus costumbres más fuertes; la tercera es al azar.
func opciones() -> Array:
	var res := []
	var usadas := {}
	for c in orden_costumbres():
		if res.size() >= 2:
			break
		var posibles := []
		for m in mutaciones_de_etapa():
			if c in Datos.MUTACIONES[m]["de"] and nivel(m) < Datos.NIVEL_MAX and not usadas.has(m):
				posibles.append(m)
		if posibles.is_empty():
			continue
		var m: String = posibles.pick_random()
		usadas[m] = true
		res.append({"mutacion": m, "costumbre": c})
	var resto := []
	for m in mutaciones_de_etapa():
		if nivel(m) < Datos.NIVEL_MAX and not usadas.has(m):
			resto.append(m)
	resto.shuffle()
	while res.size() < 3 and not resto.is_empty():
		res.append({"mutacion": resto.pop_back(), "costumbre": ""})
	return res


func porque(costumbre: String) -> String:
	if costumbre == "":
		return "Azar: una mutación espontánea"
	return "Porque " + (Datos.COSTUMBRES[costumbre]["frase"] % costumbres[costumbre])


## Genes que quedarían con esa opción. El color se mueve hacia la costumbre que la trajo.
func genes_con(op: Dictionary) -> Dictionary:
	var g := genes.duplicate()
	var m: String = op["mutacion"]
	if m == "":                        # Ya no quedan mutaciones: solo crece
		return g
	g[m] = int(g.get(m, 0)) + 1
	if m == "cola":
		g["seg"] = int(g["seg"]) + 2
	if op["costumbre"] != "":
		var meta_tono: float = Datos.COSTUMBRES[op["costumbre"]]["tono"]
		g["tono"] = fposmod(lerp_angle(g["tono"] * TAU, meta_tono * TAU, 0.38) / TAU, 1.0)
	return g


func evolucionar(op: Dictionary) -> void:
	var razon := porque(op["costumbre"])
	genes = genes_con(op)
	historia[-1]["costumbres"] = costumbres
	generacion += 1
	if etapa == "tierra":
		gen_tierra += 1
	avance = 0.0
	costumbres = _ceros()
	vida = vida_max() if etapa == "mar" else minf(vida + vida_max() * Datos.CURA_EVOLUCION, vida_max())
	_retratar(op["mutacion"], razon)
	guardar()


func _retratar(mutacion: String, razon: String) -> void:
	historia.append({"genes": genes.duplicate(), "radio": radio(), "mutacion": mutacion, "porque": razon, "etapa": etapa})


## El nombre cambia con la especie: género por su costumbre dominante, epíteto por su mutación más fuerte.
func nombre(g := genes) -> String:
	var l := orden_costumbres(totales)
	var genero: String = "Protolux" if generacion == 1 or l.is_empty() else Datos.COSTUMBRES[l[0]]["genero"]
	var epiteto := "primigenia"
	var mejor := 0
	for m in Datos.MUTACIONES:
		if int(g.get(m, 0)) > mejor:
			mejor = int(g.get(m, 0))
			epiteto = Datos.MUTACIONES[m]["epiteto"]
	return genero + " " + epiteto


func etapa_completa() -> bool:
	if etapa == "tierra":
		return not tierra_completa and not (false in arboles) and gen_tierra >= Datos.GENERACION_FINAL_TIERRA
	return not terminada and not (false in fuentes) and generacion >= Datos.GENERACION_FINAL


func completar_etapa() -> void:
	if etapa == "tierra":
		tierra_completa = true
	else:
		terminada = true
	guardar()


# --- Guardado ---
func guardar() -> void:
	if not hay_especie:
		return
	if empacar.is_valid():
		empacar.call()
	var f := FileAccess.open(RUTA, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({
			"version": VERSION, "semilla": semilla, "generacion": generacion, "genes": genes,
			"costumbres": costumbres, "totales": totales, "historia": historia, "fuentes": fuentes,
			"don": don, "avance": avance, "vida": vida, "lugar": [lugar.x, lugar.y],
			"muertes": muertes, "terminada": terminada,
			"etapa": etapa, "gen_tierra": gen_tierra, "humedad": humedad, "arboles": arboles,
			"manada": manada, "tierra_completa": tierra_completa, "tribu": tribu, "tribu_dias": tribu_dias, "tribu_completa": tribu_completa,
			"nacion": nacion, "nacion_anos": nacion_anos, "nacion_completa": nacion_completa,
			"espacio": espacio, "espacio_ciclos": espacio_ciclos, "espacio_completa": espacio_completa, "ancestros": ancestros,
		}))


func cargar() -> bool:
	hay_especie = false
	var f := FileAccess.open(RUTA, FileAccess.READ)
	if not f:
		return false
	var d = JSON.parse_string(f.get_as_text())
	if not (d is Dictionary) or int(d.get("version", 0)) != VERSION:
		return false
	semilla = int(d["semilla"])
	generacion = int(d["generacion"])
	genes = d["genes"]
	costumbres = _ceros()
	totales = _ceros()
	for k in costumbres:
		costumbres[k] = int(d["costumbres"].get(k, 0))
		totales[k] = int(d["totales"].get(k, 0))
	historia = d["historia"]
	fuentes = d["fuentes"]
	don = d["don"]
	avance = d["avance"]
	vida = d["vida"]
	lugar = Vector2(d["lugar"][0], d["lugar"][1])
	muertes = int(d["muertes"])
	terminada = d["terminada"]
	# Lo que se agregó después se lee con un valor de respaldo: así sirven las partidas viejas.
	etapa = d.get("etapa", "mar")
	gen_tierra = int(d.get("gen_tierra", 0))
	humedad = d.get("humedad", 1.0)
	arboles = d.get("arboles", [false, false, false, false])
	manada = d.get("manada", [])
	tierra_completa = d.get("tierra_completa", false)
	tribu = d.get("tribu", {})
	tribu_dias = d.get("tribu_dias", [])
	tribu_completa = d.get("tribu_completa", false)
	nacion = d.get("nacion", {})
	nacion_anos = d.get("nacion_anos", [])
	nacion_completa = d.get("nacion_completa", false)
	espacio = d.get("espacio", {})
	espacio_ciclos = d.get("espacio_ciclos", [])
	espacio_completa = d.get("espacio_completa", false)
	ancestros = d.get("ancestros", [])
	hay_especie = true
	return true


func borrar() -> void:
	hay_especie = false
	if FileAccess.file_exists(RUTA):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(RUTA))


func guardar_ajustes() -> void:
	var f := FileAccess.open(RUTA_AJUSTES, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(ajustes))


func vibrar(ms: int) -> void:
	if ajustes["vibrar"]:
		Input.vibrate_handheld(ms)
