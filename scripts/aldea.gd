class_name Aldea
extends Partida
## La etapa de la tribu, vista desde arriba: oficios, recursos, edificios, noches, clanes y tradiciones.
## El estado se guarda en Especie.tribu con empacar() y se recupera con _desempacar().

const CHOZAS := [Vector2(-34, -30), Vector2(36, -14), Vector2(-40, 22), Vector2(30, 30), Vector2(4, -44), Vector2(-70, -6), Vector2(68, 12), Vector2(-8, 50)]
const N := 7                          ## Cuántos clanes hay

signal consejo_listo
signal mision_nueva
signal llegada_coro(clan: int)
signal toque(que: Dictionary)

var comarca: Comarca
var panel: HudAldea
var gente: Array[Aldeano] = []        ## Tu bando, con guardianes
var otros: Array[Aldeano] = []        ## Clanes, presas y fieras
var recursos := {}
var edificios: Array = []             ## {tipo, p, hecho, manos, crece, espera}
var clanes: Array = []
var tradiciones := {}
var costumbres := {}
var saber := 0.0
var consejos := 0
var animo := 65.0
var fuego := 100.0
var hogueras := 0                     ## Veces que se avivó el fuego
var dia := 1
var trabajar_noche := false
var mision := 0
var completa := false
var muertos := 0
var nacidos := 0

var envio := Vector2.INF              ## A dónde fueron los guerreros
var visita := -1                      ## Clan al que van los cantores
var modo := ""                        ## "", "construir" o "enviar"
var por_construir := ""
var fantasma := Vector2.ZERO
var velocidad_juego := 1
var hambre := 0.0
var noche := 0.0
var sitio := {}                       ## Clan que se está tomando: {k, t}
var liga := false                     ## Los clanes libres se unieron contra ti
var toma := 0.0                       ## Segundos que llevan tomando tu fuego
var sometido_por := -1
var congelado := false                ## Lo pone el coro

var _cria := 10.0
var _tic := 0.0
var _cuadro := 0
var _politica := 60.0
var _hubo_noche := false
var _noche_bien := true
var _mat: ShaderMaterial
var _capa := Node2D.new()
var _capa_brillo := Node2D.new()
var _capa_frente := Node2D.new()
var _tex := {}
var _arrastre := false
var _apretado := false
var _desde := Vector2.ZERO
var _cam_f := Vector2.ZERO
var _cam_va := Vector2.INF            ## A dónde va sola la cámara
var _cam_t := 0.0
var _frio := 0.0
var _quien := {}                      ## id -> Aldeano, para dibujar en orden


func _ready() -> void:
	if not Especie.hay_especie:
		Especie.nueva()
	if Especie.etapa != "tribu":
		Especie.fundar_tribu()
	comarca = Comarca.new(Especie.semilla)
	Cuerpo.preparar()
	for n in ["arbol_0", "arbol_1", "arbol_2", "arbol_3", "tocon", "arbusto", "roca_0", "roca_1", "roca_2", "choza", "choza_0", "choza_1", "choza_2", "choza_3", "granero", "huerto_0", "huerto_1", "huerto_2", "taller", "circulo", "torre", "cuartel", "curandero", "choza_4", "choza_5", "choza_6"]:
		_tex[n] = load("res://arte/aldea/%s.png" % n)
	if Especie.tribu.is_empty():
		_fundar()
	else:
		_desempacar(Especie.tribu)
	Especie.empacar = empacar
	var capa := CanvasLayer.new()
	capa.layer = -10
	add_child(capa)
	var f := ColorRect.new()
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://sombreadores/aldea.gdshader")
	_mat.set_shader_parameter("mapa", comarca.textura)
	_mat.set_shader_parameter("vistas", comarca.tex_vista)
	_mat.set_shader_parameter("ruido", Oceano.ruido_fondo())
	_mat.set_shader_parameter("mundo", Vector2(Comarca.ANCHO, Comarca.ALTO))
	f.material = _mat
	capa.add_child(f)
	for c in [_capa, _capa_brillo, _capa_frente]:
		add_child(c)
	var suma := CanvasItemMaterial.new()
	suma.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_capa_brillo.material = suma
	_capa.draw.connect(_dibujar)
	_capa_brillo.draw.connect(_dibujar_brillo)
	_capa_frente.draw.connect(_dibujar_frente)
	vista = get_viewport_rect().size
	_cam_f = comarca.hogar - vista * 0.5
	for k in 7:
		_nueva_presa()
	panel = HudAldea.new()
	panel.o = self
	add_child(panel)
	_descubrir()
	Sonido.musica("tribu")


func _exit_tree() -> void:
	if Especie.empacar.is_valid() and Especie.empacar.get_object() == self:
		Especie.empacar = Callable()


# ==================== Estado ====================
func _fundar() -> void:
	recursos = DatosTribu.RECURSOS_INICIALES.duplicate()
	for c in DatosTribu.COSTUMBRES:
		costumbres[c] = 0
	for k in N:
		var d: Dictionary = DatosTribu.CLANES[k]
		# Tu fama de la tierra llega antes que tú
		clanes.append(_clan_nuevo(k, clampf(d["amistad"] + (Especie.fama() - 0.5) * 24.0, 8.0, 70.0)))
	for i in DatosTribu.GENTE_INICIAL:
		_aldeano(comarca.hogar + Vector2.from_angle(TAU * i / 6.0) * 28.0, "libre")
	for m in Especie.manada:
		_guardian([int(m["zona"]), int(m["idx"])], comarca.hogar + _azar(40.0))
	_poblar_clanes()
	tiempo = 4.0


func _clan_nuevo(k: int, amistad: float) -> Dictionary:
	return {"amistad": amistad, "gente": DatosTribu.CLANES[k]["gente"], "estado": "libre", "visto": false, "guerra": false, "regalo": 0.0, "coro": 0.0,
		"ataque": randf_range(30.0, 80.0), "nivel": 1, "riqueza": 0.0, "cria": 20.0, "amo": -1, "golpes": 0, "cerco": 0.0}


func empacar() -> void:
	var g := []
	for a in gente:
		if not a.muerto:
			g.append([a.oficio, roundf(a.pos.x), roundf(a.pos.y), a.vida / a.vida_max, a.ser[0], a.ser[1]])
	var e := []
	for x in edificios:
		e.append({"tipo": x["tipo"], "x": x["p"].x, "y": x["p"].y, "hecho": x["hecho"], "crece": x.get("crece", 0.0), "vida": x["vida"]})
	Especie.tribu = {"tiempo": tiempo, "dia": dia, "recursos": recursos, "edificios": e, "clanes": clanes, "gente": g, "tradiciones": tradiciones,
		"costumbres": costumbres, "saber": saber, "consejos": consejos, "animo": animo, "fuego": fuego, "hogueras": hogueras, "mision": mision,
		"noche_trabajo": trabajar_noche, "version": 2, "liga": liga, "completa": completa, "muertos": muertos, "nacidos": nacidos, "vistas": Marshalls.raw_to_base64(comarca.vistas.compress(FileAccess.COMPRESSION_DEFLATE))}


func _desempacar(d: Dictionary) -> void:
	tiempo = d["tiempo"]
	dia = int(d["dia"])
	recursos = d["recursos"].duplicate()
	tradiciones = d["tradiciones"].duplicate()
	for c in DatosTribu.COSTUMBRES:
		costumbres[c] = int(d["costumbres"].get(c, 0))
	saber = d["saber"]
	consejos = int(d["consejos"])
	animo = d["animo"]
	fuego = d["fuego"]
	hogueras = int(d["hogueras"])
	mision = int(d["mision"])
	trabajar_noche = d["noche_trabajo"]
	completa = d["completa"]
	muertos = int(d["muertos"])
	nacidos = int(d["nacidos"])
	liga = d.get("liga", false)
	clanes = []
	for k in N:
		# Las aldeas de la versión 0.4 tenían 4 clanes: los demás llegan como nuevos
		var x := _clan_nuevo(k, DatosTribu.CLANES[k]["amistad"])
		if k < d["clanes"].size():
			x.merge(d["clanes"][k], true)
		for n in ["gente", "nivel", "amo", "golpes"]:
			x[n] = int(x[n])
		x["guerra"] = false
		clanes.append(x)
	# Y un mapa más chico: todo se recorre para quedar alrededor del mismo fuego
	var mueve := Vector2.ZERO if int(d.get("version", 1)) >= 2 else comarca.hogar - Vector2(896, 672)
	for e in d["edificios"]:
		_poner_edificio(e["tipo"], Vector2(e["x"], e["y"]) + mueve, e["hecho"])
		edificios[-1]["vida"] = e.get("vida", edificios[-1]["vida"])
		edificios[-1]["crece"] = e["crece"]
	for g in d["gente"]:
		var lug := Vector2(g[1], g[2]) + mueve
		var a: Aldeano = _guardian([int(g[4]), int(g[5])], lug) if g[0] == "guardian" else _aldeano(lug, g[0], [int(g[4]), int(g[5])])
		a.vida = a.vida_max * g[3]
	var v := PackedByteArray()
	if mueve == Vector2.ZERO:
		v = Marshalls.base64_to_raw(d["vistas"]).decompress(Comarca.COLS * Comarca.FILAS, FileAccess.COMPRESSION_DEFLATE)
	else:
		for k in N:
			if mio(k):
				comarca.descubrir(comarca.clanes[k], 150.0)
	if v.size() == comarca.vistas.size():
		comarca.vistas = v
		comarca._sucia = true
	_hubo_noche = es_noche()
	_poblar_clanes()


func _genes_de(ser: Array) -> Dictionary:
	return Especie.genes if ser[0] < 0 else Datos.FAUNA_TIERRA[ser[0]][ser[1]]["genes"]


func _aldeano(p: Vector2, of: String, ser := [-1, -1]) -> Aldeano:
	var a := Aldeano.new(_genes_de(ser), 3.2 if ser[0] < 0 else 3.5, p, 0, of)
	a.ser = ser
	a.cambiar_oficio(of)
	_fuerzas(a)
	a.vida = a.vida_max
	gente.append(a)
	return a


func _guardian(ser: Array, p: Vector2) -> Aldeano:
	var a := Aldeano.new(_genes_de(ser), 4.0, p, 0, "guardian")
	a.ser = ser
	a.cambiar_oficio("guardian")
	_fuerzas(a)
	a.vida = a.vida_max
	gente.append(a)
	return a


## Vida, daño y paso según oficio, tradiciones y las mutaciones que traes de antes.
func _fuerzas(a: Aldeano) -> void:
	var n := Especie.nivel
	var parte := a.vida / a.vida_max
	var propio: bool = a.ser[0] < 0
	a.vida_max = DatosTribu.VIDA * (1.5 if a.oficio in ["guerrero", "guardian"] else 1.0) * (1.0 + 0.25 * trad("pieles")) * (1.0 + 0.25 * cuantos("cuartel") if a.oficio in ["guerrero", "guardian"] else 1.0) * (1.0 + (0.08 * (n.call("coraza") + n.call("corazon") + n.call("escamas")) if propio else 0.15))
	a.vida = a.vida_max * parte
	a.dano = DatosTribu.DANO * (1.7 if a.oficio in ["guerrero", "guardian"] else 0.7) * (1.0 + 0.35 * trad("lanzas")) * (1.0 + 0.25 * cuantos("cuartel") if a.oficio in ["guerrero", "guardian"] else 1.0) * (1.0 + (0.09 * (n.call("mandibula") + n.call("garras") + n.call("cuernos") + n.call("espinas")) if propio else 0.2))
	a.vel = DatosTribu.PASO * (1.0 + 0.12 * trad("senderos")) * (1.0 + (0.05 * (n.call("patas") + n.call("aletas")) if propio else 0.05)) * (1.1 if a.oficio == "guerrero" else 1.0)


func _poblar_clanes() -> void:
	for k in N:
		for i in clanes[k]["gente"]:
			_vecino(k)


func _vecino(k: int) -> Aldeano:
	var d: Dictionary = DatosTribu.CLANES[k]
	var s: Dictionary = Datos.FAUNA_TIERRA[d["ser"][0]][d["ser"][1]]
	var a := Aldeano.new(s["genes"], 3.2 + 0.7 * d["fuerza"], comarca.orilla(comarca.clanes[k] + _azar(60.0)), k + 1, "vecino")
	_fuerzas_clan(a)
	a.vida = a.vida_max
	a.vel = DatosTribu.PASO * 0.9
	if d["agresion"] > 0.6:
		a.cuerpo.herramienta = "lanza"
	otros.append(a)
	return a


func _fuerzas_clan(a: Aldeano) -> void:
	var k := a.bando - 1
	var f: float = DatosTribu.CLANES[k]["fuerza"]
	var n: int = clanes[k]["nivel"]
	var parte := a.vida / a.vida_max
	a.vida_max = DatosTribu.VIDA * 1.0 * f * (1.0 + 0.18 * (n - 1)) + dia * 1.0
	a.vida = a.vida_max * parte
	a.dano = DatosTribu.DANO * 1.0 * f * (1.0 + 0.12 * (n - 1))


# --- Cuentas ---
## ¿Ese clan ya es de los tuyos?
func mio(k: int) -> bool:
	return clanes[k]["estado"] in ["aliado", "dominado"]

## Los clanes que ese clan tiene sometidos.
func vasallos(k: int) -> Array:
	return range(N).filter(func(j): return clanes[j]["estado"] == "vasallo" and clanes[j]["amo"] == k)

## Cuánto pesa un clan en una pelea, con sus vasallos.
func fuerza_clan(k: int) -> float:
	var c: Dictionary = clanes[k]
	var f: float = c["gente"] * DatosTribu.CLANES[k]["fuerza"] * (1.0 + 0.22 * (c["nivel"] - 1))
	for j in vasallos(k):
		f += clanes[j]["gente"] * 0.6
	return f

## Cuánto pesas tú: sirve para compararte con los demás.
func fuerza_tuya() -> float:
	var f := 0.0
	for a in gente:
		f += (a.vida_max * a.dano) / (DatosTribu.VIDA * DatosTribu.DANO) * (0.55 if a.oficio in ["guerrero", "guardian"] else 0.15)
	return f + 2.5 * cuantos("torre")

func gente_clan_max(k: int) -> int:
	return mini(DatosTribu.CLANES[k]["gente"] + 2 * clanes[k]["nivel"] - 1, 17)

## Temporada de frío: los dos últimos días de cada ciclo.
func es_frio(d := dia) -> bool:
	return posmod(d - 1, DatosTribu.CICLO_FRIO) >= DatosTribu.CICLO_FRIO - 2

func trad(t: String) -> int:
	return int(tradiciones.get(t, 0))

func cuantos(tipo: String) -> int:
	var n := 0
	for e in edificios:
		n += int(e["tipo"] == tipo and e["hecho"] >= 1.0)
	return n

func poblacion() -> int:
	var n := 0
	for a in gente:
		n += int(a.oficio != "guardian" and not a.muerto)
	return n

func con_oficio(of: String) -> Array:
	return gente.filter(func(a): return a.oficio == of and not a.muerto)

func cupo() -> int:
	var n := DatosTribu.CUPO_INICIAL + 4 * cuantos("choza") + 3 * hogueras
	for c in clanes:
		n += {"aliado": 2, "dominado": 3}.get(c["estado"], 0)
	return n

func bodega() -> int:
	return DatosTribu.BODEGA_INICIAL + 60 * cuantos("granero")

func territorio() -> float:
	return DatosTribu.TERRITORIO + DatosTribu.TERRITORIO_NIVEL * hogueras

func radio_luz() -> float:
	return (78.0 + 20.0 * hogueras + 14.0 * trad("vigias") + 7.0 * (Especie.nivel("linterna") + Especie.nivel("ojos"))) * clampf(fuego / 60.0, 0.25, 1.0)

func en_luz(p: Vector2) -> bool:
	if fuego > 5.0 and p.distance_to(comarca.hogar) < radio_luz():
		return true
	for e in edificios:
		if e["tipo"] == "torre" and e["hecho"] >= 1.0 and p.distance_to(e["p"]) < 50.0:
			return true
	return false

func hora() -> float:
	return fposmod(tiempo / DatosTribu.DIA, 1.0)

func es_noche() -> bool:
	return hora() > DatosTribu.NOCHE_DESDE

func meta_saber() -> float:
	return DatosTribu.SABER_INICIAL * pow(DatosTribu.SABER_FACTOR, consejos)

func factor_animo() -> float:
	return lerpf(0.62, 1.22, animo / 100.0)

func ritmo(of: String) -> float:
	var r := factor_animo() * (1.0 + 0.25 * cuantos("taller"))
	if of in ["lenador", "cantero"]:
		r *= 1.0 + 0.30 * trad("hachas")
	if of == "recolector":
		r *= 1.0 + 0.07 * (Especie.nivel("filtros") + Especie.nivel("lengua") + Especie.nivel("tentaculos"))
	return r

func carga_extra() -> float:
	return (1.0 + 0.35 * trad("cestas")) * (1.0 + 0.10 * Especie.nivel("joroba"))

func costo(t: String) -> Dictionary:
	var f := pow(0.8, trad("manos"))
	var d: Dictionary = DatosTribu.EDIFICIOS[t]
	var n := 1.0 + (0.5 * hogueras if t == "hoguera" else 0.0)
	return {"madera": ceili(d["madera"] * f * n), "piedra": ceili(d["piedra"] * f * n)}

func alcanza(t: String) -> bool:
	var c := costo(t)
	return recursos["madera"] >= c["madera"] and recursos["piedra"] >= c["piedra"]

func lleno(t: String) -> bool:
	var m: int = DatosTribu.EDIFICIOS[t]["maximo"]
	if t == "hoguera":
		return hogueras >= m
	return m > 0 and edificios.filter(func(e): return e["tipo"] == t).size() >= m

func necesita_comida() -> bool:
	return recursos["comida"] < bodega() * 0.95


func anotar(c: String, saber_extra := 0.0) -> void:
	costumbres[c] += 1
	_aprender(saber_extra)


func _aprender(s: float) -> void:
	var antes := saber >= meta_saber()
	saber += s
	if saber >= meta_saber() and not antes:
		Sonido.tocar("lista")
		consejo_listo.emit()


# ==================== Consejo ====================
func opciones() -> Array:
	var res := []
	var usadas := {}
	var orden := costumbres.keys().filter(func(c): return costumbres[c] > 0)
	orden.sort_custom(func(a, b): return costumbres[a] * DatosTribu.PESOS[a] > costumbres[b] * DatosTribu.PESOS[b])
	for c in orden:
		if res.size() >= 2:
			break
		var l := DatosTribu.TRADICIONES.keys().filter(func(t): return c in DatosTribu.TRADICIONES[t]["de"] and trad(t) < DatosTribu.NIVEL_MAX and not usadas.has(t))
		if not l.is_empty():
			var t: String = l.pick_random()
			usadas[t] = true
			res.append({"tradicion": t, "porque": "Porque " + DatosTribu.COSTUMBRES[c] % costumbres[c]})
	var resto := DatosTribu.TRADICIONES.keys().filter(func(t): return trad(t) < DatosTribu.NIVEL_MAX and not usadas.has(t))
	resto.shuffle()
	while res.size() < 3 and not resto.is_empty():
		res.append({"tradicion": resto.pop_back(), "porque": "Idea de una cría curiosa"})
	return res


func adoptar(t: String) -> void:
	saber -= meta_saber()
	saber = maxf(saber, 0.0)
	consejos += 1
	tradiciones[t] = trad(t) + 1
	for c in costumbres:
		costumbres[c] = 0
	for a in gente:
		_fuerzas(a)
	animo = minf(animo + 8.0, 100.0)
	Sonido.tocar("evolucion")
	for i in 30:
		_chispa(comarca.hogar + _azar(12.0), _azar(80.0), Color("ffd98a") if i % 2 else Color("ff9a5a"), 1.2)
	Especie.guardar()


# ==================== Ciclo ====================
func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	vista = get_viewport_rect().size
	if not congelado:
		for k in velocidad_juego:
			_paso(delta)
		_separar()
	elif visita >= 0:                          # Durante el coro todos bailan
		for a in con_oficio("cantor") + otros.filter(func(x): return x.bando == visita + 1):
			a.cuerpo.baile = 1.0
			a.cuerpo.andar(a.pos, a.cuerpo.dir, delta, 0.0)
	_mover_chispas(delta)
	_camara(delta)
	for c in [_capa, _capa_brillo, _capa_frente]:
		c.queue_redraw()


func _paso(delta: float) -> void:
	tiempo += delta
	for a in gente:
		a.vivir(self, delta)
	_cuadro += 1
	var i := 0
	for a in otros:
		i += 1
		if a.oficio == "vecino" and not a.rival and not clanes[a.bando - 1]["guerra"] and not en_vista(a.pos, 30.0):
			if (i + _cuadro) % 5 == 0:                 # Lejos y en paz: se mueve de a saltitos
				a.vivir(self, delta * 5.0)
		else:
			a.vivir(self, delta)
	gente = gente.filter(_vivo)
	otros = otros.filter(_vivo)
	_tic -= delta
	if _tic <= 0.0:
		_tic = 0.5
		_medio_segundo(0.5)


func _vivo(a: Aldeano) -> bool:
	return not a.muerto


func _medio_segundo(d: float) -> void:
	noche = smoothstep(DatosTribu.NOCHE_DESDE - 0.06, DatosTribu.NOCHE_DESDE + 0.04, hora()) * (1.0 - smoothstep(0.95, 1.0, hora()))
	_descubrir()
	comarca.crecer(tiempo, es_frio())
	comarca.refrescar()
	# Día y noche
	if es_noche() and not _hubo_noche:
		_hubo_noche = true
		_noche_bien = true
		_caer_noche()
	elif not es_noche() and _hubo_noche:
		_hubo_noche = false
		_amanecer()
	# Comida
	var n := poblacion()
	recursos["comida"] -= DatosTribu.COME * n * d * (1.2 if es_frio() else 1.0)
	if recursos["comida"] < 0.0:
		recursos["comida"] = 0.0
		hambre += d
		animo -= 1.1 * d
		if hambre > 14.0:
			hambre = 4.0
			var l := gente.filter(func(a): return a.oficio != "guardian")
			if l.size() > 1:
				_morir(l.pick_random(), "Alguien murió de hambre")
	else:
		hambre = maxf(hambre - d * 2.0, 0.0)
	# Fuego
	var gasto := (DatosTribu.FUEGO_NOCHE if es_noche() else DatosTribu.FUEGO_DIA) * (1.0 + 0.25 * hogueras) * pow(0.75, trad("cuentos")) * (2.0 if es_frio() else 1.0) * d
	if recursos["madera"] >= gasto:
		recursos["madera"] -= gasto
		fuego = minf(fuego + 9.0 * d, 100.0)
	else:
		recursos["madera"] = 0.0
		fuego = maxf(fuego - 3.2 * d, 0.0)
	if fuego < 20.0:
		animo -= (0.7 if not es_frio() else 1.6) * d
		if es_noche():
			_noche_bien = false
	# Ánimo: busca un punto según cómo van las cosas
	var cantores := con_oficio("cantor").filter(func(a): return a.tarea == "canta").size()
	var meta_animo := 50.0 + 7.0 * sqrt(cantores) * (1.0 + 0.5 * cuantos("circulo")) * (1.0 + 0.1 * Especie.nivel("cresta")) + 7.0 * trad("cuentos")
	meta_animo += 8.0 if recursos["comida"] > 30.0 else (-12.0 if recursos["comida"] < 8.0 else 0.0)
	meta_animo -= 14.0 if n > cupo() else 0.0
	meta_animo -= 10.0 if trabajar_noche and es_noche() else 0.0
	for c in clanes:
		meta_animo += {"aliado": 3.0, "dominado": -2.5}.get(c["estado"], 0.0)
	animo = clampf(move_toward(animo, clampf(meta_animo, 5.0, 100.0), 0.5 * d), 0.0, 100.0)
	_aprender(cantores * 0.030 * d)
	# Crías
	_cria -= d * (1.0 + 0.4 * trad("cunas")) * (1.25 if animo > 70.0 else 1.0)
	if _cria <= 0.0:
		_cria = DatosTribu.CADA_CRIA
		if n < cupo() and recursos["comida"] > DatosTribu.COSTO_CRIA + n * 0.9 and animo > 30.0:
			recursos["comida"] -= DatosTribu.COSTO_CRIA
			nacer()
	# Huertos y torres
	for e in edificios:
		if e["hecho"] < 1.0:
			continue
		if e["tipo"] == "huerto":
			e["crece"] = minf(e["crece"] + d / (30.0 if not es_frio() else 66.0) * (1.0 + 0.4 * trad("riego")), 1.0)
		elif e["tipo"] == "torre":
			e["espera"] = e.get("espera", 0.0) - d
			if e["espera"] <= 0.0:
				var x := enemigo_cerca(e["p"], 92.0 + 12.0 * trad("vigias"), 0)
				if x:
					e["espera"] = 1.5
					_tiro(e["p"] - Vector2(0, 30), x.pos, Color("ffe08a"))
					_herir(x, 7.0 * (1.0 + 0.4 * trad("vigias")), null)
	var cura := 1.3 * (1.0 + 2.2 * cuantos("curandero"))
	for a in gente:
		if a.vida < a.vida_max and a.pos.distance_to(comarca.hogar) < 60.0 and fuego > 10.0:
			a.vida = minf(a.vida + cura * d, a.vida_max)
	for e in edificios:
		e["vida"] = minf(e["vida"] + 0.5 * d, vida_edificio(e["tipo"]))
	_defender_hogar(d)
	_clanes(d)
	if otros.filter(func(a): return a.oficio == "presa").size() < 9 and randf() < 0.06:
		_nueva_presa()
	_visitas()
	_misiones()
	if n == 0:
		viva = false
		congelado = true
		murio.emit()


func _caer_noche() -> void:
	Sonido.tocar("alarma", 0.8)
	var n := clampi(1 + int(dia * 0.65), 1, 9)
	for i in n:
		var p := Vector2.INF
		for k in 20:
			var q := comarca.hogar + Vector2.from_angle(randf() * TAU) * randf_range(territorio() + 70.0, territorio() + 170.0)
			if comarca.libre(q):
				p = q
				break
		if p == Vector2.INF:
			continue
		var z := clampi(int(dia / 2.0), 0, 3)
		var l := range(5).filter(func(j): return Datos.FAUNA_TIERRA[z][j]["modo"] == "cazador")
		var a := Aldeano.new(Datos.FAUNA_TIERRA[z][l[0]]["genes"], 4.6 + 0.35 * z, p, 9, "fiera")
		a.vida_max = 24.0 + 8.0 * dia
		a.dano = 4.6 + 0.95 * dia
		a.vel = DatosTribu.PASO * 1.12
		if dia > 3 and randf() < 0.2:
			a.alfa = true
			a.cuerpo.genes["alfa"] = 1
			a.cuerpo.crecer(a.radio + 1.4)
			a.radio += 1.4
			a.vida_max *= 1.7
			a.dano *= 1.35
		a.vida = a.vida_max
		otros.append(a)


func _amanecer() -> void:
	dia += 1
	Sonido.tocar("responde", 1.2)
	for a in otros:
		if a.oficio == "fiera" and a.pos.distance_to(comarca.hogar) > territorio() + 30.0:
			a.muerto = true
	for k in N:
		var c: Dictionary = clanes[k]
		var d: Dictionary = DatosTribu.CLANES[k]
		if not mio(k):
			c["amistad"] = move_toward(c["amistad"], d["amistad"] - (10.0 if liga else 0.0), 3.0)
			if c["estado"] == "vasallo" and randf() < DatosTribu.REBELION:
				c["estado"] = "libre"
				c["amo"] = -1
				if c["visto"]:
					panel.avisar("El %s se liberó de su amo" % d["nombre"], 4.0)
		else:
			guardar_recurso(d["da"], (9 if c["estado"] == "aliado" else 7) + 2 * c["nivel"])
			if c["estado"] == "dominado" and animo < 34.0 and randf() < 0.3:
				_rebelion(k)
	for a in otros:
		if a.oficio == "vecino":
			_fuerzas_clan(a)
	var nota := ": los clanes trajeron regalos" if ganados() > 0 else ""
	if es_frio() and not es_frio(dia - 1):
		nota = ": llegó el frío. No hay bayas y el fuego gasta el doble"
	elif es_frio(dia + 1) and not es_frio():
		nota = ": mañana llega el frío. Guarda comida y madera"
	elif not es_frio() and es_frio(dia - 1):
		nota = ": se fue el frío"
	panel.avisar("Día %d" % dia + nota, 5.0 if nota.length() > 34 else 3.5)
	Especie.respaldar_tribu()
	Especie.guardar()


func nacer(of := "libre") -> Aldeano:
	var a := _aldeano(comarca.hogar + _azar(20.0), of)
	nacidos += 1
	_aprender(2.0)
	Sonido.tocar("nace", randf_range(0.95, 1.15))
	letrero("¡Nació una cría!", a.pos - Vector2(0, 12), Color("ffd98a"))
	return a


# ==================== Trabajo ====================
func deposito(p: Vector2) -> Vector2:
	var mejor := comarca.hogar
	var d := p.distance_to(mejor)
	for e in edificios:
		if e["tipo"] == "granero" and e["hecho"] >= 1.0:
			var t: float = p.distance_to(e["p"])
			if t < d:
				d = t
				mejor = e["p"]
	return mejor


func guardar_recurso(t: String, n: float) -> float:
	var cabe := maxf(minf(n, bodega() - recursos[t]), 0.0)
	recursos[t] += cabe
	return cabe


func entregar(a: Aldeano) -> void:
	var n := guardar_recurso(a.carga, a.cuanto)
	if en_vista(a.pos, 10.0):
		letrero("+%d" % roundi(n) if n > 0.0 else "Bodega llena", a.pos - Vector2(0, 10), {"comida": Color("ff9ec0"), "madera": Color("e8b48a"), "piedra": Color("c8d4f0")}[a.carga])
		if velocidad_juego == 1:
			Sonido.tocar("brote", randf_range(0.9, 1.1))
	_aprender(0.30)
	a.carga = ""
	a.cuanto = 0.0


func al_juntar(a: Aldeano) -> void:
	anotar({"recolector": "cosecha", "lenador": "tala", "cantero": "piedra"}.get(a.oficio, "cosecha"))
	if en_vista(a.pos) and velocidad_juego == 1:
		Sonido.tocar({"lenador": "talar", "cantero": "picar"}.get(a.oficio, "brote"), randf_range(0.9, 1.15))


func recurso_para(a: Aldeano) -> Variant:
	var tipo: String = DatosTribu.OFICIOS[a.oficio]["fuente"]
	var mejor = null
	var d := 1e9
	if tipo == "arbusto":
		for e in edificios:
			if e["tipo"] == "huerto" and e["hecho"] >= 1.0 and e["crece"] >= 1.0 and int(e.get("quien", 0)) == 0:
				var t: float = e["p"].distance_to(a.pos) * 0.5
				if t < d:
					d = t
					mejor = e
	for n in comarca.nodos:
		if n["tipo"] == tipo and n["n"] > 0 and int(n.get("quien", 0)) < 2 and n.get("vedado", 0.0) < tiempo:
			var h: float = n["p"].distance_to(comarca.hogar)
			if h > territorio() + 190.0:
				continue
			var t: float = n["p"].distance_to(a.pos) + h * 0.6 + (45.0 if int(n.get("quien", 0)) > 0 else 0.0)
			if t < d and comarca.descubierto(n["p"]):
				d = t
				mejor = n
	return mejor


func lugar_de_canto() -> Vector2:
	for e in edificios:
		if e["tipo"] == "circulo" and e["hecho"] >= 1.0:
			return e["p"]
	return comarca.hogar


# --- Edificios ---
func _poner_edificio(t: String, p: Vector2, hecho := 0.0) -> void:
	edificios.append({"tipo": t, "p": p, "hecho": hecho, "manos": 0, "crece": 0.0, "espera": 0.0, "vida": vida_edificio(t)})
	for n in comarca.nodos:                       # Despeja el terreno
		if absf(n["p"].x - p.x) < 26.0 and absf(n["p"].y - p.y) < 22.0:
			n["n"] = 0
			n["regresa"] = 1e12
	for dx in [-8, 8]:
		comarca.estorbo(p + Vector2(dx, 0), 5.0)


static func vida_edificio(t: String) -> float:
	return DatosTribu.VIDA_EDIFICIO.get(t, 75.0)


## Un saqueador golpea un edificio.
func golpear_edificio(a: Aldeano, e: Dictionary) -> void:
	e["vida"] -= a.dano * randf_range(0.8, 1.2)
	e["golpe"] = tiempo + 0.15
	if en_vista(e["p"]):
		for i in 3:
			_chispa(e["p"] + _azar(12.0), _azar(34.0), Color("ffb35a"), 0.5)
		if velocidad_juego == 1:
			Sonido.tocar("golpe", randf_range(1.2, 1.4))
	if e["vida"] <= 0.0 and edificios.has(e):
		for i in 22:
			_chispa(e["p"] + _azar(16.0), _azar(60.0), Color("ff8f4a") if i % 2 else Color("4a3040"), 1.2)
		_quitar_edificio(e)
		animo = maxf(animo - 5.0, 0.0)
		Sonido.tocar("muerte", 0.8)
		Especie.vibrar(90)
		panel.avisar("Destruyeron: " + DatosTribu.EDIFICIOS[e["tipo"]]["nombre"], 4.0)


## Si los atacantes llegan al fuego y nadie lo defiende, lo toman y pierdes.
func _defender_hogar(d: float) -> void:
	var malos := 0
	var de := -1
	for a in otros:
		if a.oficio == "saqueador" and not a.muerto and a.botin <= 0.0 and a.pos.distance_to(comarca.hogar) < 62.0:
			malos += 1
			de = a.bando - 1
	var buenos := 0
	for a in gente:
		if a.oficio in ["guerrero", "guardian"] and not a.muerto and a.pos.distance_to(comarca.hogar) < 120.0:
			buenos += 1
	if malos >= 2 and buenos == 0:
		toma += d
		if toma >= DatosTribu.TOMA_HOGAR and viva:
			sometido_por = de
			viva = false
			congelado = true
			murio.emit()
	else:
		toma = maxf(toma - d * 2.0, 0.0)


func se_puede(t: String, p: Vector2) -> bool:
	if p.distance_to(comarca.hogar) > territorio() or p.distance_to(comarca.hogar) < 40.0:
		return false
	for d in [Vector2.ZERO, Vector2(-14, 0), Vector2(14, 0), Vector2(0, 10), Vector2(0, -10)]:
		if not comarca.libre(p + d):
			return false
	for e in edificios:
		var v: Vector2 = e["p"] - p
		var ancho := 42.0 if "huerto" in [t, e["tipo"]] or "circulo" in [t, e["tipo"]] else 34.0
		if t == "torre" or e["tipo"] == "torre":
			ancho -= 8.0
		if absf(v.x) < ancho and absf(v.y) < 30.0:
			return false
	return true


func construir(t: String, p: Vector2) -> bool:
	if lleno(t) or not alcanza(t):
		return false
	var c := costo(t)
	if t == "hoguera":
		hogueras += 1
		fuego = 100.0
		for i in 40:
			_chispa(comarca.hogar + _azar(10.0), _azar(90.0) - Vector2(0, 30), Color("ffb35a"), 1.4)
		Sonido.tocar("fuente")
		anotar("obra", 5.0)
	else:
		if not se_puede(t, p):
			return false
		_poner_edificio(t, p.round())
		Sonido.tocar("construir")
	recursos["madera"] -= c["madera"]
	recursos["piedra"] -= c["piedra"]
	return true


func derribar(e: Dictionary) -> void:
	var c := costo(e["tipo"])
	guardar_recurso("madera", c["madera"] * 0.5)
	guardar_recurso("piedra", c["piedra"] * 0.5)
	_quitar_edificio(e)
	Sonido.tocar("golpe", 0.8)


func _quitar_edificio(e: Dictionary) -> void:
	for a in gente:
		if (a.obra != null and is_same(a.obra, e)) or (a.nodo != null and is_same(a.nodo, e)):
			a.obra = null
			a.nodo = null
			a.tarea = ""
	for dx in [-8, 8]:
		comarca.estorbo(e["p"] + Vector2(dx, 0), 1.0)
	for i in edificios.size():
		if is_same(edificios[i], e):
			edificios.remove_at(i)
			break
	for a in gente:
		_fuerzas(a)


## Obra que le toca a este aldeano. Primero van los libres; si no hay, ayudan los demás.
func obra_para(a: Aldeano) -> Variant:
	var hay_libres := false
	for x in gente:
		hay_libres = hay_libres or x.oficio == "libre"
	var mejor = null
	var d := 1e9
	for e in edificios:
		if e["hecho"] < 1.0 and int(e["manos"]) < (4 if a.oficio == "libre" else 2):
			if a.oficio != "libre" and (hay_libres or e["manos"] >= 2):
				continue
			var t: float = e["p"].distance_to(a.pos)
			if t < d:
				d = t
				mejor = e
	return mejor


func avanzar_obra(e: Dictionary, delta: float) -> void:
	var antes: float = e["hecho"]
	e["hecho"] += delta * factor_animo() * (1.0 + 0.2 * trad("manos")) / DatosTribu.EDIFICIOS[e["tipo"]]["obra"]
	if int(antes * 8.0) != int(e["hecho"] * 8.0) and en_vista(e["p"]) and velocidad_juego == 1:
		Sonido.tocar("talar", randf_range(1.2, 1.4))
	if e["hecho"] >= 1.0:
		e["hecho"] = 1.0
		anotar("obra", 5.0)
		for a in gente:
			_fuerzas(a)
		Sonido.tocar("construir", 1.25)
		letrero(DatosTribu.EDIFICIOS[e["tipo"]]["nombre"], e["p"] - Vector2(0, 26), Color("ffd98a"))
		for i in 16:
			_chispa(e["p"] + _azar(16.0), _azar(40.0), Color("ffe6b0"), 0.8)


# ==================== Peleas ====================
## El enemigo más cercano para alguien de ese bando.
func enemigo_cerca(p: Vector2, hasta: float, bando: int) -> Aldeano:
	var mejor: Aldeano = null
	if bando == 0 or mio(bando - 1):           # Tu gente y la de tus aliados
		for a in otros:
			if not a.muerto and (a.oficio == "fiera" or a.oficio == "saqueador" or (a.oficio == "vecino" and clanes[a.bando - 1]["guerra"])):
				var d := a.pos.distance_to(p)
				if d < hasta:
					hasta = d
					mejor = a
	else:
		for a in gente:
			if not a.muerto:
				var d := a.pos.distance_to(p)
				if d < hasta:
					hasta = d
					mejor = a
		for a in otros:
			if a.oficio == "vecino" and not a.muerto and mio(a.bando - 1):
				var d := a.pos.distance_to(p)
				if d < hasta:
					hasta = d
					mejor = a
	return mejor


func presa_cerca(p: Vector2) -> Aldeano:
	var mejor: Aldeano = null
	var d := 1e9
	for a in otros:
		if a.oficio == "presa" and a.pos.distance_to(comarca.hogar) < territorio() + 190.0 and comarca.descubierto(a.pos):
			var t := a.pos.distance_to(p)
			if t < d:
				d = t
				mejor = a
	return mejor


func golpear(a: Aldeano, b: Aldeano) -> void:
	var d := a.dano * randf_range(0.8, 1.2)
	if a.tuyo():
		d *= lerpf(0.8, 1.12, animo / 100.0)
	_herir(b, d, a)


func _herir(b: Aldeano, d: float, a: Aldeano) -> void:
	if b.muerto:
		return
	b.vida -= d
	b.cuerpo.golpe = 1.0
	if a:
		b.pos += (b.pos - a.pos).normalized() * 1.5
		if b.oficio == "vecino" and a.tuyo():
			clanes[b.bando - 1]["guerra"] = true
		if not b.rival and b.oficio != "presa":
			b.rival = a
			if b.tuyo() or b.oficio == "vecino":
				b.soltar_nodo()
				b.tarea = "pelea"
	if en_vista(b.pos):
		for i in 3:
			_chispa(b.pos, _azar(30.0), b.cuerpo.c_luz, 0.4)
		if velocidad_juego == 1:
			Sonido.tocar("embestida", randf_range(1.0, 1.3))
	if b.vida <= 0.0:
		_caer(b, a)


func _caer(b: Aldeano, a: Aldeano) -> void:
	if b.tuyo():
		_morir(b, "Perdiste a un guardián" if b.oficio == "guardian" else "Perdiste a alguien")
		return
	b.muerto = true
	for i in 8:
		_chispa(b.pos, _azar(46.0), b.cuerpo.c_base, 0.7)
	if b.oficio == "presa":
		anotar("caza", 1.2)
		if a and a.tuyo() and a.oficio == "guerrero":
			a.carga = "comida"
			a.cuanto = 9.0 * carga_extra()
			a.tarea = "lleva"
	else:
		anotar("guerra", 2.2)
		if b.oficio == "fiera":
			guardar_recurso("comida", 5)
		if b.bando >= 1 and b.bando <= N:
			var k := b.bando - 1
			clanes[k]["gente"] = maxi(clanes[k]["gente"] - 1, 0)
			if b.oficio == "saqueador" and not otros.any(func(x): return x.oficio == "saqueador" and x.bando == b.bando and not x.muerto):
				_incursion_vencida(k)


func _morir(a: Aldeano, aviso: String) -> void:
	a.soltar_nodo()
	a.muerto = true
	muertos += 1
	animo = maxf(animo - 50.0 / (poblacion() + 4.0), 0.0)
	Sonido.tocar("muerte", 1.3)
	Especie.vibrar(60)
	panel.avisar(aviso, 3.0)
	for i in 14:
		_chispa(a.pos, _azar(40.0), a.cuerpo.c_brillo, 1.2)


func _tiro(p: Vector2, q: Vector2, c: Color) -> void:
	for i in 8:
		_chispa(p.lerp(q, i / 8.0), (q - p) * 0.15, c, 0.25 + 0.03 * i)


func _nueva_presa() -> void:
	for k in 16:
		var p := comarca.hogar + Vector2.from_angle(randf() * TAU) * randf_range(130.0, territorio() + 170.0)
		if comarca.libre(p) and not en_vista(p, 12.0):
			var z := randi() % 3
			for i in randi_range(1, 2):
				var a := Aldeano.new(Datos.FAUNA_TIERRA[z][0]["genes"], randf_range(2.2, 2.8), p + _azar(10.0), 8, "presa")
				a.vida_max = 12.0
				a.vida = 12.0
				a.vel = DatosTribu.PASO * 0.78
				otros.append(a)
			return


func robar(a: Aldeano) -> float:
	var t := "comida" if recursos["comida"] >= recursos["madera"] else "madera"
	var n: float = minf(recursos[t], 7.0 + dia)
	recursos[t] -= n
	a.carga = t
	letrero("¡Robaron %d!" % roundi(n), a.pos - Vector2(0, 12), Color("ff8f9c"))
	Sonido.tocar("golpe")
	return maxf(n, 1.0)


func volvio_saqueador(a: Aldeano) -> void:
	a.oficio = "vecino"
	a.carga = ""
	a.botin = 0.0
	a.tarea = ""
	a.vida = a.vida_max


# ==================== Clanes ====================
func _clanes(d: float) -> void:
	for k in N:
		var c: Dictionary = clanes[k]
		var dt: Dictionary = DatosTribu.CLANES[k]
		c["regalo"] = maxf(c["regalo"] - d, 0.0)
		c["coro"] = maxf(c["coro"] - d, 0.0)
		if not c["visto"] and comarca.descubierto(comarca.clanes[k]):
			c["visto"] = true
			_aprender(6.0)
			Sonido.tocar("unirse")
			panel.avisar("Encontraste al " + dt["nombre"], 4.0)
		_prosperar(k, d * (1.0 if not mio(k) else 0.6))
		if mio(k):
			_cercar(k, d)
			continue
		if c["guerra"] and envio == Vector2.INF and not gente.any(func(a): return a.pos.distance_to(comarca.clanes[k]) < 150.0):
			c["guerra"] = false
		# Atacan los hostiles, y también los que ya someten a otros y quieren más
		var ambicion: bool = c["estado"] == "libre" and vasallos(k).size() >= 2 and c["amistad"] < 72.0
		if c["estado"] == "libre" and (c["amistad"] < DatosTribu.HOSTIL or ambicion) and dia >= DatosTribu.INCURSION_DESDE:
			c["ataque"] -= d * (1.35 if liga else 1.0) * (1.0 + 0.08 * (c["nivel"] - 1))
			if c["ataque"] <= 0.0:
				c["ataque"] = randf_range(DatosTribu.CADA_INCURSION[0], DatosTribu.CADA_INCURSION[1])
				incursion(k)
	_politica -= d
	if _politica <= 0.0:
		_politica = DatosTribu.CADA_POLITICA * randf_range(0.8, 1.2)
		if dia >= 3:
			_intriga()
	if not liga and ganados() >= DatosTribu.LIGA_DESDE:
		liga = true
		for k in N:
			if not mio(k):
				clanes[k]["amistad"] = maxf(clanes[k]["amistad"] - 12.0, 0.0)
				clanes[k]["ataque"] = minf(clanes[k]["ataque"], randf_range(20.0, 45.0))
		Sonido.tocar("tambor_guerra")
		panel.avisar("Los clanes libres te temen: hicieron una liga contra ti", 6.0)
	# Tomar un clan: sus fuegos se apagan si nadie los defiende
	var tomando := -1
	for k in N:
		if not mio(k) and clanes[k]["guerra"]:
			var mios := gente.filter(func(a): return a.oficio == "guerrero" and a.pos.distance_to(comarca.clanes[k]) < 60.0).size()
			var suyos := otros.filter(func(a): return a.bando == k + 1 and a.oficio == "vecino" and a.pos.distance_to(comarca.clanes[k]) < 110.0).size()
			if mios > 0 and suyos == 0:
				tomando = k
	if tomando < 0:
		sitio = {}
	else:
		if sitio.get("k", -1) != tomando:
			sitio = {"k": tomando, "t": 0.0}
		sitio["t"] += d
		if sitio["t"] >= 5.0:
			sitio = {}
			_dominar(tomando)


## Un clan junta riqueza, crece de nivel y tiene crías, igual que tú.
func _prosperar(k: int, d: float) -> void:
	var c: Dictionary = clanes[k]
	var r: float = DatosTribu.CLANES[k]["ritmo"] * (0.6 if es_frio() else 1.0)
	c["riqueza"] += d * r * (0.35 + 0.055 * c["gente"] + 0.12 * vasallos(k).size())
	if c["nivel"] < DatosTribu.NIVEL_CLAN_MAX and c["riqueza"] >= 125.0 * pow(1.22, c["nivel"] - 1):
		c["riqueza"] = 0.0
		c["nivel"] += 1
		for a in otros:
			if a.bando == k + 1:
				_fuerzas_clan(a)
		if c["visto"] and en_vista(comarca.clanes[k], 60.0):
			letrero("Creció a nivel %d" % c["nivel"], comarca.clanes[k] - Vector2(0, 44), DatosTribu.CLANES[k]["color"])
	c["cria"] -= d * r
	if c["cria"] <= 0.0:
		c["cria"] = 24.0
		if c["gente"] < gente_clan_max(k):
			c["gente"] += 1
			_vecino(k)


## Los clanes fuertes someten a los débiles. Si uno junta demasiados, se vuelve tu gran rival.
func _intriga() -> void:
	var l := range(N).filter(func(k): return clanes[k]["estado"] == "libre" and randf() < DatosTribu.CLANES[k]["agresion"])
	if l.is_empty():
		return
	l.sort_custom(func(a, b): return fuerza_clan(a) > fuerza_clan(b))
	var k: int = l[0] if randf() < 0.6 else l.pick_random()
	var presas := range(N).filter(func(j): return j != k and not mio(j) and clanes[j]["amo"] != k)
	if presas.is_empty():
		return
	var j := -1
	var mejor := 1e9
	for x in presas:
		var f := fuerza_clan(x) * (0.7 + comarca.clanes[x].distance_to(comarca.clanes[k]) / 1400.0)
		if f < mejor:
			mejor = f
			j = x
	var a := fuerza_clan(k) * randf_range(0.75, 1.25)
	var b := fuerza_clan(j) * randf_range(0.8, 1.2)
	if a > b:
		clanes[j]["golpes"] += 1
		_perder_gente(j, 2)
		if clanes[j]["golpes"] >= 2:
			_someter(j, k)
	else:
		_perder_gente(k, 1)


func _perder_gente(k: int, n: int) -> void:
	for a in otros:
		if n <= 0 or clanes[k]["gente"] <= 3:
			return
		if a.bando == k + 1 and a.oficio == "vecino" and not a.muerto and not en_vista(a.pos):
			a.muerto = true
			clanes[k]["gente"] -= 1
			n -= 1


func _someter(j: int, k: int) -> void:
	for x in vasallos(j):                      # Sus vasallos cambian de amo
		clanes[x]["amo"] = k
	clanes[j]["estado"] = "vasallo"
	clanes[j]["amo"] = k
	clanes[j]["golpes"] = 0
	clanes[j]["guerra"] = false
	var n := vasallos(k).size()
	var t := "Rumor: el %s sometió al %s" % [DatosTribu.CLANES[k]["nombre"], DatosTribu.CLANES[j]["nombre"]]
	if n >= 2:
		t = "¡El %s ya domina %d clanes y te tiene en la mira!" % [DatosTribu.CLANES[k]["nombre"], n]
		Sonido.tocar("tambor_guerra")
	panel.avisar(t, 5.5)


## Enemigos junto al fuego de un aliado: si nadie los saca, lo pierdes.
func _cercar(k: int, d: float) -> void:
	var c: Dictionary = clanes[k]
	var malos := otros.filter(func(a): return a.oficio == "saqueador" and a.destino == k and not a.muerto and a.pos.distance_to(comarca.clanes[k]) < 50.0)
	if malos.is_empty():
		c["cerco"] = maxf(c["cerco"] - d, 0.0)
		return
	c["cerco"] += d
	if c["cerco"] >= DatosTribu.TOMA_ALIADO:
		c["cerco"] = 0.0
		var amo: int = malos[0].bando - 1
		c["estado"] = "libre"
		c["amistad"] = 46.0
		if c["gente"] <= 0:
			c["gente"] = 3
			for i in 3:
				_vecino(k)
		for a in malos:
			a.botin = 1.0
		_someter(k, amo)
		animo = maxf(animo - 10.0, 0.0)
		panel.avisar("Perdiste al %s: lo tomó el %s" % [DatosTribu.CLANES[k]["nombre"], DatosTribu.CLANES[amo]["nombre"]], 6.0)


func incursion(k: int) -> void:
	var c: Dictionary = clanes[k]
	var van := _juntar_saqueo(k, clampi(roundi(0.3 + 0.75 * c["nivel"] + 0.24 * dia), 1, 13))
	for j in vasallos(k):
		if van.size() < DatosTribu.MAX_INCURSION:
			van += _juntar_saqueo(j, 1 + int(clanes[j]["nivel"] / 3.0))
	if van.is_empty():
		return
	# A veces van contra uno de tus aliados
	var blancos := range(N).filter(func(j): return mio(j))
	var contra := -1
	if not blancos.is_empty() and randf() < 0.4:
		blancos.sort_custom(func(a, b): return comarca.clanes[a].distance_to(comarca.clanes[k]) < comarca.clanes[b].distance_to(comarca.clanes[k]))
		contra = blancos[0]
	for a in van:
		a.destino = contra
	Sonido.tocar("tambor_guerra")
	Especie.vibrar(120)
	if contra < 0:
		panel.avisar("¡Viene el %s! Son %d" % [DatosTribu.CLANES[k]["nombre"], van.size()], 5.0)
	else:
		panel.avisar("¡El %s va contra el %s! Mándales ayuda" % [DatosTribu.CLANES[k]["nombre"], DatosTribu.CLANES[contra]["nombre"]], 6.0)


func _juntar_saqueo(k: int, n: int) -> Array:
	var l := otros.filter(func(a): return a.bando == k + 1 and a.oficio == "vecino" and not a.muerto)
	var van := []
	for i in mini(n, l.size() - 2):
		l[i].oficio = "saqueador"
		l[i].tarea = ""
		l[i].botin = 0.0
		l[i].destino = -1
		l[i].furia = 0.0
		l[i].pensar = 0.0
		_fuerzas_clan(l[i])
		l[i].vida = l[i].vida_max
		l[i].cuerpo.herramienta = "lanza"
		van.append(l[i])
	return van


func _incursion_vencida(k: int) -> void:
	var g: String = DatosTribu.CLANES[k]["gusta"]
	var n := 13.0 if g == "fuerza" else 4.0
	ganar_amistad(k, n)
	panel.avisar("Rechazaste al %s%s" % [DatosTribu.CLANES[k]["nombre"], ". Ahora te respeta más" if g == "fuerza" else ""], 4.0)
	animo = minf(animo + 5.0, 100.0)


func ganar_amistad(k: int, n: float) -> void:
	var c: Dictionary = clanes[k]
	if mio(k):
		return
	if n > 0.0:                                # Los clanes grandes son más orgullosos
		n /= 1.0 + 0.09 * (c["nivel"] - 1)
		if liga:
			n *= DatosTribu.AMISTAD_LIGA
	c["amistad"] = clampf(c["amistad"] + n, 0.0, 100.0)
	if en_vista(comarca.clanes[k], 60.0):
		letrero("%+d amistad" % roundi(n), comarca.clanes[k] - Vector2(0, 34), Color("ffa8e0") if n > 0.0 else Color("ff8f9c"))
	if c["amistad"] >= 100.0:
		_aliar(k)


func regalar(k: int) -> bool:
	var c: Dictionary = clanes[k]
	if c["regalo"] > 0.0 or recursos["comida"] < DatosTribu.REGALO or mio(k):
		return false
	recursos["comida"] -= DatosTribu.REGALO
	c["regalo"] = DatosTribu.ESPERA_REGALO
	c["guerra"] = false
	var g: String = DatosTribu.CLANES[k]["gusta"]
	ganar_amistad(k, 6.0 * {"regalo": 1.6, "canto": 1.0, "fuerza": 0.65}[g] * (1.0 + 0.35 * trad("trueque")))
	Sonido.tocar("responde")
	_aprender(1.5)
	return true


func visitar(k: int) -> bool:
	if con_oficio("cantor").is_empty() or clanes[k]["coro"] > 0.0 or mio(k):
		return false
	visita = k
	for a in con_oficio("cantor"):
		a.pensar = 0.0
	return true


func _visitas() -> void:
	if visita < 0:
		return
	var l := con_oficio("cantor")
	if l.is_empty() or mio(visita):
		visita = -1
		return
	var cerca := l.filter(func(a): return a.pos.distance_to(comarca.clanes[visita]) < 44.0).size()
	if cerca >= ceili(l.size() * 0.6) and not congelado:
		for a in l:
			a.quieto()
			a.mirar(comarca.clanes[visita])
		congelado = true
		_cam_f = comarca.clanes[visita] - vista * 0.5
		llegada_coro.emit(visita)


## `puntos` va de 0 a 1 según qué tan a tiempo cantaste.
func fin_coro(puntos: float) -> float:
	var k := visita
	visita = -1
	congelado = false
	if k < 0:
		return 0.0
	var n := con_oficio("cantor").size()
	var g: String = DatosTribu.CLANES[k]["gusta"]
	var a: float = (3.6 + 2.3 * pow(n, 0.75)) * (0.25 + 1.05 * puntos) * {"canto": 1.5, "regalo": 1.0, "fuerza": 0.78}[g]
	a *= (1.0 + 0.35 * trad("tambores")) * (1.0 + 0.10 * (Especie.nivel("cresta") + Especie.nivel("lazo"))) * (1.0 + 0.2 * cuantos("circulo"))
	clanes[k]["coro"] = DatosTribu.ESPERA_CORO
	_cam_va = comarca.hogar - vista * 0.5
	_cam_t = 3.0
	clanes[k]["guerra"] = false
	for i in 6:
		anotar("canto")
	_aprender(4.0 + 5.0 * puntos)
	ganar_amistad(k, a)
	return a


func atacar(k: int) -> bool:
	if con_oficio("guerrero").is_empty() or mio(k):
		return false
	clanes[k]["guerra"] = true
	clanes[k]["amistad"] = maxf(clanes[k]["amistad"] - 30.0, 0.0)
	enviar(comarca.clanes[k])
	Sonido.tocar("tambor_guerra")
	return true


func _aliar(k: int) -> void:
	var c: Dictionary = clanes[k]
	_soltar_vasallos(k)
	c["estado"] = "aliado"
	c["amo"] = -1
	c["guerra"] = false
	for i in 2:                                # Dos de los suyos se mudan a cuidarte
		var g := _guardian(DatosTribu.CLANES[k]["ser"], comarca.clanes[k] + _azar(20.0))
		g.radio = 3.6
		g.cuerpo.herramienta = "lanza"
	for a in otros:
		if a.bando == k + 1 and a.oficio == "saqueador":
			volvio_saqueador(a)
	_unido(k, "El %s se unió a tu fuego" % DatosTribu.CLANES[k]["nombre"])


func _dominar(k: int) -> void:
	var c: Dictionary = clanes[k]
	_soltar_vasallos(k)
	c["estado"] = "dominado"
	c["amo"] = -1
	c["guerra"] = false
	envio = Vector2.INF
	for a in otros:
		if a.bando == k + 1:
			a.muerto = true
	c["gente"] = 4                             # Los que quedan defienden su fuego para ti
	for i in 4:
		_vecino(k)
	for i in 3:
		_aldeano(comarca.orilla(comarca.clanes[k] + _azar(20.0)), "libre", DatosTribu.CLANES[k]["ser"])
	guardar_recurso("comida", 30)
	guardar_recurso("madera", 30)
	guardar_recurso("piedra", 20)
	animo = maxf(animo - 8.0, 0.0)
	for j in N:                                # Los demás se enteran: te odian más, pero lo piensan dos veces
		clanes[j]["ataque"] += 75.0
		if j != k:
			ganar_amistad(j, -14.0 if DatosTribu.CLANES[j]["gusta"] != "fuerza" else 8.0)
	_unido(k, "El %s quedó bajo tu mando" % DatosTribu.CLANES[k]["nombre"])


## Al caer un amo, los suyos quedan libres y agradecidos.
func _soltar_vasallos(k: int) -> void:
	for j in vasallos(k):
		clanes[j]["estado"] = "libre"
		clanes[j]["amo"] = -1
		clanes[j]["amistad"] = minf(clanes[j]["amistad"] + 24.0, 92.0)


func _rebelion(k: int) -> void:
	clanes[k]["estado"] = "libre"
	clanes[k]["amistad"] = 8.0
	clanes[k]["ataque"] = 30.0
	panel.avisar("¡El %s se rebeló! Tu gente está descontenta" % DatosTribu.CLANES[k]["nombre"], 6.0)
	Sonido.tocar("tambor_guerra")


func _unido(k: int, t: String) -> void:
	_aprender(18.0)
	Sonido.tocar("fuente")
	Especie.vibrar(120)
	panel.avisar(t, 5.0)
	for i in 40:
		_chispa(comarca.clanes[k] + _azar(20.0), _azar(70.0), DatosTribu.CLANES[k]["color"], 1.5)
	Especie.guardar()


func ganados() -> int:
	return clanes.filter(func(c): return c["estado"] in ["aliado", "dominado"]).size()


# ==================== Órdenes ====================
func enviar(p: Vector2) -> void:
	envio = p
	for a in con_oficio("guerrero"):
		a.pensar = 0.0
		a.rival = null


func regresar() -> void:
	envio = Vector2.INF
	visita = -1
	for a in gente:
		if a.oficio in ["guerrero", "cantor"]:
			a.pensar = 0.0
			a.quieto()


## Mueve gente entre oficios. `n` es +1 o -1; el resto queda libre.
func repartir(of: String, n: int) -> bool:
	if n > 0:
		var l := con_oficio("libre")
		if l.is_empty():
			return false
		l.sort_custom(func(a, b): return a.vida > b.vida)
		l[0].cambiar_oficio(of)
		_fuerzas(l[0])
	else:
		var l := con_oficio(of)
		if l.is_empty():
			return false
		l[-1].cambiar_oficio("libre")
		_fuerzas(l[-1])
	return true


func _descubrir() -> void:
	comarca.descubrir(comarca.hogar, territorio() + 75.0)
	for a in gente:
		comarca.descubrir(a.pos, 82.0 if a.oficio in ["guerrero", "cantor"] else 58.0)
	for e in edificios:
		if e["tipo"] == "torre" and e["hecho"] >= 1.0:
			comarca.descubrir(e["p"], 190.0)


func _misiones() -> void:
	if ganados() >= DatosTribu.META_CLANES and not completa:
		completa = true
		mision = DatosTribu.MISIONES.size()
		Especie.tribu_completa = true
		Especie.guardar()
		mision_nueva.emit()
	if mision >= DatosTribu.MISIONES.size():
		return
	var lista_m := false
	match DatosTribu.MISIONES[mision][0]:
		"reparte": lista_m = con_oficio("recolector").size() >= 3
		"madera": lista_m = con_oficio("lenador").size() >= 1 and recursos["madera"] >= 24
		"choza": lista_m = cuantos("choza") >= 1
		"huerto": lista_m = cuantos("huerto") >= 1
		"noche": lista_m = dia >= 2 and not es_noche()
		"guerreros": lista_m = con_oficio("guerrero").size() >= 2
		"explorar": lista_m = clanes.any(func(c): return c["visto"])
		"cantores": lista_m = ganados() >= 1 or con_oficio("cantor").size() >= 2 and clanes.any(func(c): return c["coro"] > 0.0 or c["estado"] in ["aliado", "dominado"])
		"clan1": lista_m = ganados() >= 1
		"clan4": return
	if lista_m:
		mision += 1
		_aprender(3.0)
		Sonido.tocar("unirse", 1.2)
		mision_nueva.emit()


## La tribu se perdió: vuelve a un amanecer guardado. 0 es el último; 2, dos días antes.
func renacer(atras := 0) -> void:
	get_tree().paused = false
	Especie.empacar = Callable()
	Especie.cargar()
	if not Especie.tribu_dias.is_empty():
		var i := maxi(Especie.tribu_dias.size() - 1 - atras, 0)
		Especie.tribu = Especie.tribu_dias[i].duplicate(true)
		Especie.tribu_dias.resize(i + 1)
	get_tree().change_scene_to_file("res://escenas/aldea.tscn")


# ==================== Cámara y toques ====================
func _camara(delta: float) -> void:
	if _cam_va != Vector2.INF:
		_cam_t -= delta
		if _cam_t <= 0.0:
			_cam_f = _cam_f.lerp(_cam_va, 1.0 - exp(-delta * 4.0))
			if _cam_f.distance_to(_cam_va) < 2.0:
				_cam_va = Vector2.INF
	_cam_f = _cam_f.clamp(Vector2(-20, -30), Vector2(Comarca.ANCHO + 20, Comarca.ALTO + 40) - vista)
	cam = _cam_f.round()
	position = -cam
	_mat.set_shader_parameter("cam", cam)
	_mat.set_shader_parameter("tam", vista)
	_mat.set_shader_parameter("tiempo", tiempo)
	_mat.set_shader_parameter("noche", noche)
	_frio = move_toward(_frio, 1.0 if es_frio() else 0.0, 0.004)
	_mat.set_shader_parameter("frio", _frio)
	_mat.set_shader_parameter("territorio", Vector4(comarca.hogar.x, comarca.hogar.y, territorio(), 1.0 if modo == "construir" else 0.0))
	var l := PackedVector4Array()
	l.append(Vector4(comarca.hogar.x, comarca.hogar.y, radio_luz() + 4.0 * sin(tiempo * 6.0) * noche, 1.0 if fuego > 5.0 else 0.0))
	for k in N:
		var c := comarca.clanes[k]
		l.append(Vector4(c.x, c.y, 62.0 + 2.0 * sin(tiempo * 5.0 + k), 0.9 if clanes[k]["estado"] != "dominado" else 0.4))
	for e in edificios:
		if l.size() < 23 and e["hecho"] >= 1.0 and e["tipo"] in ["torre", "circulo", "taller"]:
			l.append(Vector4(e["p"].x, e["p"].y, 44.0, 0.75))
	while l.size() < 24:
		l.append(Vector4.ZERO)
	_mat.set_shader_parameter("luces", l)


func centrar(p: Vector2) -> void:
	_cam_va = Vector2.INF
	_cam_f = p - vista * 0.5


func _unhandled_input(ev: InputEvent) -> void:
	if congelado or get_tree().paused:
		return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_apretado = true
			_arrastre = false
			_desde = ev.position
		elif _apretado:
			_apretado = false
			if not _arrastre:
				_tocar(ev.position + cam)
	elif ev is InputEventMouseMotion and _apretado:
		if not _arrastre and ev.position.distance_to(_desde) > 5.0:
			_arrastre = true
		if _arrastre:
			_cam_va = Vector2.INF
			_cam_f -= ev.relative


func _tocar(p: Vector2) -> void:
	if modo == "construir":
		fantasma = p.round()
		Sonido.tocar("toque")
		return
	if modo == "enviar":
		modo = ""
		enviar(comarca.orilla(p))
		Sonido.tocar("toque")
		panel.avisar("Van para allá. Toca Regresar para llamarlos", 3.0)
		return
	for k in N:
		if clanes[k]["visto"] and p.distance_to(comarca.clanes[k]) < 46.0:
			toque.emit({"clan": k})
			return
	if p.distance_to(comarca.hogar) < 16.0:
		toque.emit({"hogar": true})
		return
	for e in edificios:
		if absf(p.x - e["p"].x) < 18.0 and p.y > e["p"].y - 26.0 and p.y < e["p"].y + 12.0:
			toque.emit({"edificio": e})
			return
	toque.emit({})


# ==================== Dibujo ====================
## Separa a los que se enciman.
func _separar() -> void:
	var n := gente.size()
	for i in n:
		var a := gente[i]
		for j in range(i + 1, n):
			var v := a.pos - gente[j].pos
			if absf(v.x) < 7.0 and absf(v.y) < 7.0:
				var d := v.length()
				if d < 6.5:
					var u := v / d * 0.22 if d > 0.1 else _azar(0.4)
					a.pos += u
					gente[j].pos -= u


func _tinte() -> Color:
	return Color.WHITE.lerp(Color(0.42, 0.50, 0.78), noche)


func _color_en(p: Vector2) -> Color:
	if noche < 0.02:
		return Color.WHITE
	var l := clampf(1.35 - p.distance_to(comarca.hogar) / radio_luz(), 0.0, 1.0) if fuego > 5.0 else 0.0
	for c in comarca.clanes:
		l = maxf(l, clampf(1.35 - p.distance_to(c) / 62.0, 0.0, 1.0))
	return Color.WHITE.lerp(Color(0.40, 0.48, 0.76).lerp(Color(1.06, 0.96, 0.86), l), noche)


func _dibujar() -> void:
	var ci := _capa
	var orden := []
	_quien.clear()
	var n := 0
	var r := Rect2(cam, vista).grow(26.0)
	for x in comarca.nodos:
		if r.has_point(x["p"]) and comarca.descubierto(x["p"]) and x["regresa"] < 1e11:
			orden.append([x["p"].y, n])
			_quien[n] = x
			n += 1
	for e in edificios:
		if r.has_point(e["p"]):
			orden.append([e["p"].y + (9.0 if not e["tipo"] in ["huerto", "circulo"] else -14.0), n])
			_quien[n] = e
			n += 1
	for a in gente:
		if r.has_point(a.pos):
			orden.append([a.pos.y, n])
			_quien[n] = a
			n += 1
	for a in otros:
		if r.has_point(a.pos) and comarca.descubierto(a.pos):
			orden.append([a.pos.y, n])
			_quien[n] = a
			n += 1
	for k in N:
		var c := comarca.clanes[k]
		if r.grow(60.0).has_point(c) and comarca.descubierto(c):
			for j in mini(2 + clanes[k]["nivel"], 8):
				orden.append([c.y + CHOZAS[j].y + 9.0, n])
				_quien[n] = {"clan": k, "j": j}
				n += 1
			orden.append([c.y, n])
			_quien[n] = {"fuego": k}
			n += 1
	orden.append([comarca.hogar.y, n])
	_quien[n] = {"fuego": -1}
	orden.sort()
	if envio != Vector2.INF:
		_bandera(ci, envio)
	for x in orden:
		var q = _quien[x[1]]
		if q is Aldeano:
			q.cuerpo.dibujar(ci)
		elif q.has("fuego"):
			_dibujar_fuego(ci, q["fuego"])
		elif q.has("clan"):
			_dibujar_choza_clan(ci, q["clan"], q["j"])
		elif q.has("hecho"):
			_dibujar_edificio(ci, q)
		else:
			_dibujar_nodo(ci, q)
	if modo == "construir" and por_construir != "hoguera":
		var t: Texture2D = _tex[por_construir if por_construir != "huerto" else "huerto_2"]
		var bien := se_puede(por_construir, fantasma)
		var c := Color(0.6, 1.0, 0.75, 0.8) if bien else Color(1.0, 0.45, 0.45, 0.7)
		ci.draw_texture(t, _esquina(por_construir, fantasma, t), c)


func _esquina(tipo: String, p: Vector2, t: Texture2D) -> Vector2:
	var s := t.get_size()
	return (p - Vector2(s.x * 0.5, s.y * 0.5 if tipo in ["huerto", "circulo"] else s.y - 10.0)).round()


func _dibujar_nodo(ci: CanvasItem, n: Dictionary) -> void:
	var p: Vector2 = n["p"]
	var c := _color_en(p)
	match n["tipo"]:
		"arbol":
			if n["n"] > 0:
				var i := comarca.celda(p)
				var t: Texture2D = _tex["arbol_%d" % ((int(p.x / 300.0) + int(p.y / 260.0) + int(n["var"] == 3)) % 4)]
				ci.draw_texture(t, (p - Vector2(14, 30)).round() + Vector2(roundf(sin(tiempo * 0.8 + i.x) * 0.5), 0), c)
			else:
				ci.draw_texture(_tex["tocon"], (p - Vector2(6, 7)).round(), c)
		"arbusto":
			ci.draw_texture(_tex["arbusto"], (p - Vector2(11, 12)).round(), c)
			for k in ceili(n["n"] / 2.0):
				var q := p + Vector2([-5, 3, -1, 5, -3, 1][k % 6], [-6, -7, -3, -3, -9, -10][k % 6])
				Cuerpo.px(ci, q, Color("ff7fa8") * c, 2.0)
		"roca":
			if n["n"] > 0:
				ci.draw_texture(_tex["roca_%d" % (n["var"] % 3)], (p - Vector2(11, 12)).round(), c)
			else:
				for k in 3:
					Cuerpo.px(ci, p + Vector2(k * 4 - 5, k % 2 * 2), Color("66719a") * c, 2.0)


func _dibujar_edificio(ci: CanvasItem, e: Dictionary) -> void:
	var p: Vector2 = e["p"]
	var tipo: String = e["tipo"]
	var t: Texture2D = _tex[tipo if tipo != "huerto" else "huerto_%d" % clampi(int(e["crece"] * 2.0 + 0.02), 0, 2)]
	var q := _esquina(tipo, p, t)
	var c := _color_en(p)
	if e["hecho"] >= 1.0:
		ci.draw_texture(t, q, c if e.get("golpe", 0.0) < tiempo else Color(2.0, 1.4, 1.2))
		if e["vida"] < vida_edificio(tipo) * 0.97:
			var b := (p + Vector2(-10, 12)).round()
			ci.draw_rect(Rect2(b - Vector2.ONE, Vector2(22, 4)), Color("0a0c18"))
			ci.draw_rect(Rect2(b, Vector2(roundf(20.0 * e["vida"] / vida_edificio(tipo)), 2)), Color("ffb35a"))
		return
	# En obra: se levanta desde abajo entre postes
	var s := t.get_size()
	var h := roundf(s.y * e["hecho"])
	ci.draw_rect(Rect2(q + Vector2(2, s.y - 8), Vector2(s.x - 4, 7)), Color("4a3040") * c)
	if h > 0.0:
		ci.draw_texture_rect_region(t, Rect2(q + Vector2(0, s.y - h), Vector2(s.x, h)), Rect2(0, s.y - h, s.x, h), c)
	for x in [1.0, s.x - 3.0]:
		ci.draw_rect(Rect2(q + Vector2(x, 4), Vector2(2, s.y - 5)), Color("b98a68") * c)
	ci.draw_rect(Rect2(q + Vector2(1, 6), Vector2(s.x - 2, 1)), Color("b98a68") * c)


func _dibujar_choza_clan(ci: CanvasItem, k: int, j: int) -> void:
	var p: Vector2 = comarca.clanes[k] + CHOZAS[j]
	var c := _color_en(p)
	if clanes[k]["estado"] == "dominado":
		c = c.darkened(0.45)
	if j == 5 or j == 7:                       # Los clanes grandes también ponen torres
		ci.draw_texture(_tex["torre"], (p - Vector2(12, 36)).round(), c)
	else:
		ci.draw_texture(_tex["choza_%d" % k], (p - Vector2(18, 24)).round(), c)
	if j == 0 and clanes[k]["estado"] == "vasallo":    # Bandera de su amo
		var q := (p + Vector2(0, -38)).round()
		ci.draw_rect(Rect2(q, Vector2(1, 14)), Color("e8d2b0"))
		ci.draw_rect(Rect2(q + Vector2(1, 0), Vector2(9, 6)), DatosTribu.CLANES[clanes[k]["amo"]]["color"])


func _dibujar_fuego(ci: CanvasItem, k: int) -> void:
	var p := comarca.hogar if k < 0 else comarca.clanes[k]
	var f := clampf(fuego / 100.0, 0.0, 1.0) * (1.0 + 0.22 * hogueras) if k < 0 else (0.75 if clanes[k]["estado"] != "dominado" else 0.0)
	var r := 9.0 + (1.5 * hogueras if k < 0 else -1.5)
	for i in 10:
		var a := TAU * i / 10.0
		Cuerpo.disco(ci, p + Vector2(cos(a) * r, sin(a) * r * 0.7 + 1.0), 2.5, Color("2a2f48"))
		Cuerpo.disco(ci, p + Vector2(cos(a) * r, sin(a) * r * 0.7), 1.5, Color("8f9ac4"))
	for s in [-1.0, 1.0]:
		ci.draw_line((p + Vector2(-6 * s, 2)).round(), (p + Vector2(6 * s, -2)).round(), Color("6d4a3a"), 2.0)
	if f <= 0.04:
		return
	for i in 5:
		var h := (9.0 + 4.0 * sin(tiempo * 9.0 + i * 1.9)) * f * (1.0 - absf(i - 2) * 0.24)
		var x := p.x + (i - 2) * 2.6 * minf(f, 1.2)
		Cuerpo.tri(ci, Vector2(x - 3, p.y + 1), Vector2(x + 3, p.y + 1), Vector2(x + sin(tiempo * 7.0 + i) * 1.5, p.y - h), Color("ff7a3d"))
		Cuerpo.tri(ci, Vector2(x - 2, p.y + 1), Vector2(x + 2, p.y + 1), Vector2(x + sin(tiempo * 7.0 + i) * 1.0, p.y - h * 0.62), Color("ffd166"))
	if randf() < 0.18 and not get_tree().paused:
		_chispa(p + _azar(4.0) - Vector2(0, 8), Vector2(randf_range(-6, 6), -26), Color("ffb35a"), 0.9)
	if k >= 0 and clanes[k]["estado"] == "aliado":
		Cuerpo.disco(ci, p + Vector2(0, -20 + sin(tiempo * 2.0)), 3.5, Color("0a0c18"))
		Cuerpo.disco(ci, p + Vector2(0, -20 + sin(tiempo * 2.0)), 2.5, Color("ffa8e0"))


func _bandera(ci: CanvasItem, p: Vector2) -> void:
	ci.draw_line(p.round(), (p - Vector2(0, 16)).round(), Color("e8d2b0"), 1.0)
	for y in 6:
		var w := 9.0 + roundf(sin(tiempo * 5.0 + y * 0.6) * 1.5)
		ci.draw_rect(Rect2((p + Vector2(1, -16 + y)).round(), Vector2(w, 1)), Color("ff7a6b"))


func _dibujar_brillo() -> void:
	var ci := _capa_brillo
	var f := lerpf(0.10, 0.5, noche)
	if fuego > 5.0:
		Cuerpo.halo(ci, comarca.hogar - Vector2(0, 4), 52.0 if hogueras < 2 else 76.0, Color(1.0, 0.62, 0.28, f + 0.05 * sin(tiempo * 8.0)))
	for k in N:
		if clanes[k]["visto"] and clanes[k]["estado"] != "dominado" and en_vista(comarca.clanes[k], 60.0):
			Cuerpo.halo(ci, comarca.clanes[k] - Vector2(0, 4), 36.0, Color(DatosTribu.CLANES[k]["color"], f))
	if noche > 0.1:
		for e in edificios:
			if e["hecho"] >= 1.0 and en_vista(e["p"], 30.0):
				if e["tipo"] == "choza":
					Cuerpo.halo(ci, e["p"] - Vector2(0, -1), 16.0, Color(1.0, 0.7, 0.35, 0.45 * noche))
				elif e["tipo"] == "circulo":
					Cuerpo.halo(ci, e["p"], 36.0, Color(1.0, 0.6, 0.9, 0.3 * noche))
				elif e["tipo"] == "torre":
					Cuerpo.halo(ci, e["p"] - Vector2(0, 22), 24.0, Color(1.0, 0.8, 0.4, 0.4 * noche))
		for a in gente:
			if en_vista(a.pos):
				Cuerpo.halo(ci, a.pos, 10.0, Color(a.cuerpo.c_brillo, 0.30 * noche))
		for a in otros:
			if a.alfa and en_vista(a.pos):
				Cuerpo.halo(ci, a.pos, 24.0, Color(1.0, 0.2, 0.2, 0.4))


func _dibujar_frente() -> void:
	var ci := _capa_frente
	for a in gente:
		if en_vista(a.pos):
			if a.vida < a.vida_max * 0.97:
				_barrita(ci, a, Color("8dff7a"))
			if a.tarea == "canta" and a.cuerpo.baile > 0.5:
				var u := fposmod(tiempo * 0.7 + a.lugar, 1.0)
				var p := a.pos + Vector2(sin(u * 6.0 + a.lugar) * 4.0, -8.0 - u * 14.0)
				ci.draw_rect(Rect2(p.round(), Vector2(1, 4)), Color(1.0, 0.66, 0.88, 1.0 - u))
				ci.draw_rect(Rect2((p + Vector2(-2, 3)).round(), Vector2(3, 2)), Color(1.0, 0.66, 0.88, 1.0 - u))
	for a in otros:
		if en_vista(a.pos) and comarca.descubierto(a.pos):
			if a.oficio in ["fiera", "saqueador"] or (a.oficio == "vecino" and clanes[a.bando - 1]["guerra"]):
				var p := (a.pos - Vector2(0, a.radio + 7.0)).round()
				for y in 4:
					ci.draw_rect(Rect2(p + Vector2(-4 + y, y - 4), Vector2(9 - y * 2, 2)), Color("0a0c18"))
				for y in 3:
					ci.draw_rect(Rect2(p + Vector2(-2 + y, y - 3), Vector2(5 - y * 2, 1)), Color("ff5a5a"))
				if a.vida < a.vida_max:
					_barrita(ci, a, Color("ff5a5a"))
	for k in N:
		if clanes[k]["visto"] and en_vista(comarca.clanes[k], 30.0):
			var p := (comarca.clanes[k] + Vector2(-22, 16)).round()
			var d: Dictionary = DatosTribu.CLANES[k]
			Interfaz.texto(ci, comarca.clanes[k] + Vector2(0, 72), "%s · nivel %d" % [d["nombre"], clanes[k]["nivel"]], d["color"], HORIZONTAL_ALIGNMENT_CENTER)
			if clanes[k]["cerco"] > 0.0:
				Interfaz.texto(ci, comarca.clanes[k] - Vector2(0, 30), "¡Lo están tomando! %d" % ceili(DatosTribu.TOMA_ALIADO - clanes[k]["cerco"]), Color("ff8f9c"), HORIZONTAL_ALIGNMENT_CENTER)
			if not mio(k):
				ci.draw_rect(Rect2(p - Vector2.ONE, Vector2(46, 5)), Color("0a0c18"))
				ci.draw_rect(Rect2(p, Vector2(roundf(44.0 * clanes[k]["amistad"] / 100.0), 3)), Color("ff6b6b") if clanes[k]["amistad"] < DatosTribu.HOSTIL else Color("ffa8e0"))
			if sitio.get("k", -1) == k:
				Interfaz.texto(ci, comarca.clanes[k] - Vector2(0, 24), "Tomando... %d" % ceili(5.0 - sitio["t"]), Color("ff8f9c"), HORIZONTAL_ALIGNMENT_CENTER)
	if toma > 0.5:
		Interfaz.texto(ci, comarca.hogar - Vector2(0, 30), "¡Toman tu fuego! %d" % ceili(DatosTribu.TOMA_HOGAR - toma), Color("ff5a5a") if int(tiempo * 4.0) % 2 == 0 else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 16)
	if _frio > 0.3:                              # Copos
		for i in 26:
			var f := Vector2(fposmod(i * 71.0 + sin(tiempo + i) * 9.0 - cam.x * 0.2, vista.x), fposmod(i * 43.0 + tiempo * (16.0 + i % 5 * 4.0), vista.y))
			Cuerpo.px(ci, cam + f, Color(1, 1, 1, 0.75 * _frio), 1.0 + i % 2)
	_dibujar_chispas(ci)
	_dibujar_letreros(ci)


func _barrita(ci: CanvasItem, a: Aldeano, c: Color) -> void:
	var p := (a.pos - Vector2(5, a.radio + 6.0)).round()
	ci.draw_rect(Rect2(p - Vector2.ONE, Vector2(12, 4)), Color("0a0c18"))
	ci.draw_rect(Rect2(p, Vector2(roundf(10.0 * clampf(a.vida / a.vida_max, 0.0, 1.0)), 2)), c)
