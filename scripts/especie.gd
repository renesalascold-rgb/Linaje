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
var terminada := false
var hay_especie := false
var ajustes := {"sonido": true, "musica": true, "vibrar": true}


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
	var r := Datos.RADIO_INICIAL + (generacion - 1 + minf(avance / meta(), 1.0) * 0.8) * Datos.RADIO_POR_GENERACION
	return minf(r, Datos.RADIO_MAX)

func meta() -> float:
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
	return Datos.HAMBRE + Datos.HAMBRE_POR_GENERACION * (generacion - 1)

func prob_alfa() -> float:
	if generacion < Datos.ALFA_DESDE:
		return 0.0
	return minf(Datos.ALFA_PROB + Datos.ALFA_PROB_POR_GENERACION * (generacion - Datos.ALFA_DESDE), Datos.ALFA_PROB_MAX)

func factor_deteccion() -> float:
	return 1.0 - 0.2 * nivel("sombra")

func vision() -> float:
	return 74.0 + 26.0 * nivel("ojos") + 12.0 * nivel("linterna") + generacion * 2.0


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
## Tres opciones: las dos primeras salen de tus costumbres más fuertes; la tercera es al azar.
func opciones() -> Array:
	var res := []
	var usadas := {}
	for c in orden_costumbres():
		if res.size() >= 2:
			break
		var posibles := []
		for m in Datos.MUTACIONES:
			if c in Datos.MUTACIONES[m]["de"] and nivel(m) < Datos.NIVEL_MAX and not usadas.has(m):
				posibles.append(m)
		if posibles.is_empty():
			continue
		var m: String = posibles.pick_random()
		usadas[m] = true
		res.append({"mutacion": m, "costumbre": c})
	var resto := []
	for m in Datos.MUTACIONES:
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
	generacion += 1
	avance = 0.0
	costumbres = _ceros()
	vida = vida_max()
	_retratar(op["mutacion"], razon)
	guardar()


func _retratar(mutacion: String, razon: String) -> void:
	historia.append({"genes": genes.duplicate(), "radio": radio(), "mutacion": mutacion, "porque": razon})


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
	return not (false in fuentes) and generacion >= Datos.GENERACION_FINAL


# --- Guardado ---
func guardar() -> void:
	if not hay_especie:
		return
	var f := FileAccess.open(RUTA, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({
			"version": VERSION, "semilla": semilla, "generacion": generacion, "genes": genes,
			"costumbres": costumbres, "totales": totales, "historia": historia, "fuentes": fuentes,
			"don": don, "avance": avance, "vida": vida, "lugar": [lugar.x, lugar.y],
			"muertes": muertes, "terminada": terminada,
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
