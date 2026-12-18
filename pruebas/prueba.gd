extends Node
## Pruebas automáticas. godot --headless res://pruebas/prueba.tscn
## Ojo: borra la especie guardada en esta computadora.

var o: Oceano
var fallos := 0
var listas := 0                       ## Partes que llegaron al final: un error de código corta la suya sin contar como falla


func ok(c: bool, n: String) -> void:
	print(("  bien   " if c else "  FALLA  ") + n)
	if not c:
		fallos += 1


func cuadros(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func abrir() -> void:
	if o:
		o.queue_free()
		await get_tree().process_frame
	o = load("res://escenas/oceano.tscn").instantiate()
	o.set_meta("bot", true)
	add_child(o)
	await cuadros(2)


func vacio() -> void:
	o.seres.clear()
	o.motas.clear()
	o._aparecer = 1e9


func poner(d: Dictionary, p: Vector2, r: float) -> Ser:
	var e := Ser.new(d, p)
	e.radio = r
	e.vida = r * 8.0
	e.cuerpo.crecer(r)
	e.cuerpo.colocar(p, Vector2.LEFT)
	o.seres.append(e)
	return e


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Especie.ajustes = {"sonido": false, "musica": false, "vibrar": false}
	print("Mundo")
	var malos := 0
	var plantas := 0
	var vueltas := 0
	var t0 := Time.get_ticks_msec()
	for s in range(1, 41):
		var m := Mundo.new(s * 7919)
		plantas += m.total_plantas
		vueltas += m.intentos
		var bien := m.fuentes.size() == 4
		for f in m.fuentes:
			m.trazar(f)
			var k := int(m.inicio.y / Mundo.CELDA) * Mundo.COLS + int(m.inicio.x / Mundo.CELDA)
			bien = bien and m._dist[k] > 0
		for z in m.fuentes.size():
			bien = bien and Mundo.zona_de(m.fuentes[z].y) == z
		malos += int(not bien)
	ok(malos == 0, "40 mares con sus 4 fuentes alcanzables (malos: %d)" % malos)
	print("         %d ms por mar, %.2f intentos" % [(Time.get_ticks_msec() - t0) / 40, vueltas / 40.0])
	ok(plantas > 8000, "plantas por mar: %d" % int(plantas / 40.0))
	var a := Mundo.new(55)
	ok(a.d == Mundo.new(55).d and a.fuentes == Mundo.new(55).fuentes, "la misma semilla da el mismo mar")

	print("Evolución")
	Especie.nueva(5)
	Especie.anotar("caza", 10)
	Especie.anotar("pasto", 3)
	var todas_bien := true
	for i in 60:
		var ops := Especie.opciones()
		todas_bien = todas_bien and ops.size() == 3 and ops[0]["costumbre"] == "caza" and ops[1]["costumbre"] == "pasto" and ops[2]["costumbre"] == ""
		todas_bien = todas_bien and "caza" in Datos.MUTACIONES[ops[0]["mutacion"]]["de"]
		todas_bien = todas_bien and ops[0]["mutacion"] != ops[1]["mutacion"] and ops[1]["mutacion"] != ops[2]["mutacion"] and ops[0]["mutacion"] != ops[2]["mutacion"]
	ok(todas_bien, "las opciones salen de las costumbres, sin repetirse")
	var tono: float = Especie.genes["tono"]
	Especie.evolucionar({"mutacion": "mandibula", "costumbre": "caza"})
	ok(Especie.nivel("mandibula") == 1 and Especie.generacion == 2 and Especie.genes["tono"] != tono, "la mutación, la generación y el color cambian")
	ok(Especie.nombre() == "Vorax dentata", "el nombre refleja a la especie: " + Especie.nombre())
	ok(Especie.historia.size() == 2 and Especie.historia[1]["porque"].contains("10 presas"), "el linaje guarda el porqué")
	for m in Datos.MUTACIONES:
		Especie.genes[m] = 3
	ok(Especie.opciones().is_empty(), "sin mutaciones pendientes no truena")

	print("Guardado")
	Especie.nueva(9)
	Especie.anotar("pasto", 7)
	Especie.evolucionar({"mutacion": "filtros", "costumbre": "pasto"})
	Especie.don = "esporas"
	Especie.fuentes[1] = true
	Especie.lugar = Vector2(800, 1500)
	Especie.guardar()
	var copia := Especie.genes.duplicate()
	Especie.genes = {}
	Especie.generacion = 99
	ok(Especie.cargar() and Especie.generacion == 2 and Especie.nivel("filtros") == 1 and Especie.don == "esporas" and Especie.fuentes[1] and Especie.lugar == Vector2(800, 1500), "se recupera completa")
	ok(is_equal_approx(Especie.genes["tono"], copia["tono"]), "conserva el color")
	var f := FileAccess.open(Especie.RUTA, FileAccess.WRITE)
	f.store_string("{roto")
	f.close()
	ok(not Especie.cargar(), "un archivo dañado no truena")

	print("Dificultad")
	Especie.nueva(3)
	ok(Especie.prob_alfa() == 0.0, "sin alfas al empezar")
	Especie.generacion = 10
	var alfas_bien := Especie.prob_alfa() > 0.3
	for i in 40:
		var al := Ser.new(Datos.FAUNA[0][4], Vector2.ZERO)
		al.volver_alfa(Especie.radio())
		alfas_bien = alfas_bien and Especie.radio() < al.radio * 0.95 and not Especie.puede_comer(al.radio)
	ok(alfas_bien, "un alfa siempre amenaza a una especie grande")
	for m in Datos.MUTACIONES.keys() + Datos.DONES.keys():
		var de := Demostracion.crear(m, Especie.genes, Especie.genes, Vector2(92, 54))
		alfas_bien = alfas_bien and de.has_method("_" + m)
		de.free()
	ok(alfas_bien, "cada mutación y cada don tiene su animación")

	print("Partida")
	Especie.nueva(21)
	await abrir()
	vacio()
	var presa: Dictionary = Datos.FAUNA[0][1]
	var caz: Dictionary = Datos.FAUNA[0][4]
	poner(presa, o.cuerpo.boca_en() + Vector2(3, 0), 2.6)
	await cuadros(3)
	ok(Especie.costumbres["caza"] == 1 and Especie.avance > 1.0 and o.seres.is_empty(), "comer una presa alimenta y cuenta como caza")
	vacio()
	o.invul = 0.0
	var v := Especie.vida
	var g := poner(caz, o.pos + Vector2(9, 0), 8.0)
	g.dir = Vector2.LEFT
	for i in 30:
		await cuadros(1)
		if Especie.vida < v - 5.0:
			break
	ok(Especie.vida < v - 5.0 and Especie.costumbres["golpe"] == 1, "un cazador muerde y cuenta como golpe")
	vacio()
	o.invul = 0.0
	Especie.vida = 3.0
	poner(caz, o.pos + Vector2(9, 0), 8.0).dir = Vector2.LEFT
	for i in 60:
		await cuadros(1)
		if not o.viva:
			break
	ok(not o.viva and Especie.vida == 0.0, "sin luz se muere")
	Especie.avance = 10.0
	o.renacer()
	ok(o.viva and Especie.avance == 5.0 and Especie.vida == Especie.vida_max(), "renace con la mitad de lo crecido")
	vacio()
	Especie.avance = Especie.meta() - 0.1
	o._alimentar(1.0)
	o.hud.abrir_evolucion()
	ok(o.lista and o.hud.abierta() and get_tree().paused, "al llenarse se abre la evolución en pausa")
	o.hud._elegir(Especie.opciones()[0])
	ok(Especie.generacion == 2 and not get_tree().paused and not o.lista, "elegir evoluciona y sigue el juego")
	for d in Datos.DONES:
		vacio()
		Especie.don = d
		o.espera_don = 0.0
		var b := poner(presa, o.pos + Vector2(40, 0), 2.5)
		o.usar_don()
		await cuadros(4)
		var bien: bool = {"destello": b.aturdido > 0.0, "esporas": o.oculto(), "remolino": o.remolino > 0.0, "descarga": b.muerto}[d]
		ok(bien and o.espera_don > 5.0, "don: " + d)
	vacio()
	Especie.don = ""
	o.hud.cerrar()
	o.pos = o.mundo.fuentes[0]
	await cuadros(3)
	ok(Especie.fuentes[0] and o.hud.abierta(), "la fuente se descubre y ofrece su don")
	o.hud._tomar("destello")
	ok(Especie.don == "destello" and not o.hud.abierta(), "se acepta el don")
	for z in 4:
		Especie.fuentes[z] = true
	Especie.generacion = Datos.GENERACION_FINAL - 1
	o.lista = true
	o.hud._elegir({"mutacion": "ojos", "costumbre": ""})
	ok(Especie.terminada and not Especie.etapa_completa(), "con 4 fuentes y la generación %d se completa la etapa" % Datos.GENERACION_FINAL)
	for m in Datos.MUTACIONES:
		Especie.genes[m] = 3
	o.cuerpo.cambiar(Especie.genes, 14.0)
	await cuadros(20)
	ok(true, "el cuerpo con todas las mutaciones al máximo se dibuja")

	await tierra()
	await tribu()
	await ciudad()
	await tropas()
	await espacio()
	ok(listas == 5, "las 5 etapas se probaron completas (%d)" % listas)
	Especie.borrar()
	print("Fallos: %d" % fallos)
	get_tree().quit(1 if fallos else 0)


# --- Tierra ---
var t: Tierra

func bestia(z: int, i: int, dx: float, r := -1.0) -> Bestia:
	var e := Bestia.new(z, i, t.andante.pie.x + dx, t.terreno, 900 + i, r)
	t.seres.append(e)
	return e


func tierra() -> void:
	print("Terreno")
	var malos := 0
	var secos := 0
	for s in range(1, 41):
		var m := Terreno.new(s * 7919)
		# Un caminante que solo corre y salta debe llegar de punta a punta, en los dos sentidos
		for sentido in [1.0, -1.0]:
			var a := Andante.new()
			a.pie = Vector2(60.0 if sentido > 0.0 else Terreno.ANCHO - 60.0, 0)
			a.pie.y = m.suelo(a.pie.x)
			a.en_suelo = true
			var n := 0
			while n < 9000 and (a.pie.x < Terreno.ANCHO - 40 if sentido > 0.0 else a.pie.x > 40.0):
				n += 1
				if a.pared and a.en_suelo:
					a.saltar(Datos.SALTO_TIERRA)
				a.caminar(m, sentido, Datos.PASO_TIERRA, 1.0 / 30.0)
			malos += int(n >= 9000)
		secos += int(m.charcas.size() < 8)
		for k in m.arboles:
			malos += int(not m.agua_en(k - Vector2(0, 1)).is_empty())
	ok(malos == 0, "40 tierras se cruzan completas en ambos sentidos (malas: %d)" % malos)
	ok(secos == 0, "todas tienen charcas suficientes (secas: %d)" % secos)

	print("Del mar a la tierra")
	Especie.nueva(31)
	Especie.generacion = 8
	Especie.fuentes = [true, true, true, true]
	ok(Especie.etapa_completa(), "el mar se completa")
	Especie.completar_etapa()
	Especie.salir_a_tierra()
	ok(Especie.etapa == "tierra" and Especie.generacion == 9 and Especie.genes["pares"] == 2 and not Especie.etapa_completa(), "sale a tierra con patas")
	Especie.manada = [{"zona": 0, "idx": 1, "radio": 5.0}]
	Especie.arboles[0] = true
	Especie.guardar()
	Especie.etapa = "mar"
	ok(Especie.cargar() and Especie.etapa == "tierra" and Especie.manada.size() == 1 and Especie.arboles[0], "la tierra se guarda y se recupera")
	# Una partida guardada por la versión 0.1 no traía nada de tierra
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Especie.RUTA))
	for k in ["etapa", "gen_tierra", "humedad", "arboles", "manada", "tierra_completa"]:
		d.erase(k)
	for h in d["historia"]:
		h.erase("etapa")
	var f := FileAccess.open(Especie.RUTA, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	ok(Especie.cargar() and Especie.etapa == "mar" and Especie.terminada, "una partida vieja carga bien y puede salir a la tierra")
	Especie.salir_a_tierra()
	var solo_tierra := true
	Especie.anotar("canto", 9)
	Especie.anotar("salto", 60)
	for i in 40:
		for op in Especie.opciones():
			solo_tierra = solo_tierra and Datos.MUTACIONES[op["mutacion"]].get("etapa", "mar") != "mar"
	ok(solo_tierra, "en tierra solo salen mutaciones de tierra")

	print("Partida en tierra")
	if o:
		o.queue_free()
		o = null
	t = load("res://escenas/tierra.tscn").instantiate()
	t.set_meta("bot", true)
	add_child(t)
	await cuadros(3)
	t._aparecer = 1e9
	t.andante.pie = Vector2(1000, t.terreno.suelo(1000))
	t.seres.clear()
	t.motas.clear()
	var y0 := t.andante.pie.y
	t.boton_salto = true
	var alto := 0.0
	for i in 90:
		await cuadros(1)
		alto = maxf(alto, y0 - t.andante.pie.y)
	t.boton_salto = false
	ok(alto > 38.0, "el salto alcanza %d pixeles" % alto)
	for i in 120:
		await cuadros(1)
		if t.andante.en_suelo:
			break
	t.andante.cara = 1.0
	Especie.costumbres["caza"] = 0
	bestia(0, 0, 16.0, 2.5)
	t.morder()
	await cuadros(3)
	ok(Especie.costumbres["caza"] == 1 and t.motas.size() > 0, "morder a un brinquitos deja carne")
	t.seres.clear()
	t.invul = 0.0
	var v := Especie.vida
	var c := bestia(0, 4, 30.0, 7.0)
	for i in 400:
		await cuadros(1)
		if Especie.vida < v - 8.0:
			break
	ok(Especie.vida < v - 8.0 and c.mordio, "un cazador se agacha, salta y muerde")
	t.seres.clear()
	t.invul = 5.0
	for k in 60:
		await cuadros(1)
	var s := bestia(0, 1, 30.0, 5.0)
	s.grupo = 77
	Especie.historia[-1]["costumbres"] = {"canto": 20}
	for i in 40:
		s.pulso = PI * 0.5
		s.quiere = 0.0
		t._espera_cantar = 0.0
		t.cantar()
		await cuadros(2)
		if s.aliado:
			break
	ok(s.aliado and Especie.manada.size() == 1, "cantar a tiempo lo une a la manada")
	t.andante.pie.x += 600.0
	t.andante.pie.y = t.terreno.suelo(t.andante.pie.x)
	for i in 30:
		await cuadros(1)
	ok(absf(s.pie.x - t.andante.pie.x) < 330.0, "la manada no se pierde")
	Especie.humedad = 0.2
	t.andante.pie = Vector2(t.terreno.charcas[2]["x0"] * 0.5 + t.terreno.charcas[2]["x1"] * 0.5, 0)
	t.andante.pie.y = t.terreno.suelo(t.andante.pie.x)
	for i in 60:
		await cuadros(1)
	ok(Especie.humedad > 0.25, "las charcas mojan")
	Especie.humedad = 0.0
	t.andante.pie.x = t.terreno.arboles[0].x + 120.0
	t.andante.pie.y = t.terreno.suelo(t.andante.pie.x)
	v = Especie.vida
	for i in 60:
		await cuadros(1)
	ok(Especie.vida < v, "seca, pierde luz")
	Especie.arboles = [true, true, true, false]
	t.hud.cerrar()
	t.andante.pie = t.terreno.arboles[3]
	await cuadros(3)
	ok(not Especie.arboles[3] and t.arbol_dormido() == 3, "el árbol no despierta solo")
	var antes := t.seres.size()
	for i in 30:
		t._espera_cantar = 0.0
		t.cantar()
		if Especie.arboles[3]:
			break
	ok(Especie.arboles[3] and t.hud.abierta() and t.seres.size() > antes, "cantarle lo despierta y atrae cazadores")
	t.hud.cerrar()
	Especie.vida = 1.0
	Especie.humedad = 0.0
	t.invul = 0.0
	t._danar(50.0, t.pos)
	ok(not t.viva, "sin luz se muere")
	t.renacer()
	ok(t.viva and Especie.vida == Especie.vida_max() and t.pos.distance_to(t.terreno.arboles[3]) < 60.0, "renace junto al último árbol")
	Especie.gen_tierra = Datos.GENERACION_FINAL_TIERRA - 1
	t.lista = true
	t.hud._elegir({"mutacion": "cresta", "costumbre": "canto"})
	ok(Especie.tierra_completa, "con 4 árboles y %d generaciones se completa la tierra" % Datos.GENERACION_FINAL_TIERRA)
	for m in Datos.MUTACIONES:
		Especie.genes[m] = 3
	t.cuerpo.cambiar(Especie.genes, 11.0)
	await cuadros(10)
	ok(Especie.opciones().is_empty() and Especie.genes_con({"mutacion": "", "costumbre": ""}) == Especie.genes, "con todo al máximo solo crece")
	listas += 1

# --- Tribu ---
var a: Aldea

func correr(s: float) -> void:
	for i in int(s * 20.0):
		a._paso(0.05)


func abrir_aldea() -> void:
	if a:
		a.queue_free()
		await get_tree().process_frame
	a = load("res://escenas/aldea.tscn").instantiate()
	add_child(a)
	await cuadros(2)


func lugar(t2: String) -> Vector2:
	for k in 300:
		var q := a.comarca.hogar + Vector2.from_angle(k * 0.83) * (50.0 + k * 0.4)
		if a.se_puede(t2, q):
			return q
	return Vector2.INF


func tribu() -> void:
	if t:
		t.queue_free()
		t = null
	print("Comarca")
	var malas := 0
	var pobres := 0
	for s in range(1, 31):
		var m := Comarca.new(s * 7919)
		for c in m.clanes:
			malas += int(m.camino(m.hogar, c).is_empty())
		for x in [["arbol", 12], ["arbusto", 7], ["roca", 4]]:
			var n := m.nodos.filter(func(q): return q["tipo"] == x[0] and q["p"].distance_to(m.hogar) < 240.0 and not m.camino(m.hogar, q["p"]).is_empty()).size()
			pobres += int(n < x[1])
	ok(malas == 0, "30 comarcas con camino a los 7 clanes (malas: %d)" % malas)
	ok(pobres == 0, "todas tienen recursos cerca (pobres: %d)" % pobres)

	print("De la tierra a la tribu")
	Especie.nueva(41)
	Especie.saltar_etapa()
	ok(Especie.etapa == "tierra", "saltar etapa lleva a la tierra")
	Especie.manada = [{"zona": 0, "idx": 1, "radio": 5.0}]
	Especie.saltar_etapa()
	ok(Especie.etapa == "tribu" and Especie.escena().ends_with("aldea.tscn"), "y luego a la tribu")
	await abrir_aldea()
	a.set_process(false)
	a.otros = a.otros.filter(func(x): return x.oficio == "vecino")
	ok(a.poblacion() == 6 and a.con_oficio("guardian").size() == 1, "empieza con 6 y la manada cuida")

	print("Trabajo")
	for k in 3:
		a.repartir("recolector", 1)
	a.repartir("lenador", 1)
	a.repartir("cantero", 1)
	ok(a.con_oficio("libre").size() == 1 and a.repartir("cantor", 1) and not a.repartir("cantor", 1), "reparte oficios hasta que no hay libres")
	a.repartir("cantor", -1)
	var c0: float = a.recursos["comida"]
	correr(45.0)
	ok(a.recursos["comida"] > c0 and a.recursos["madera"] > 30.0 and a.recursos["piedra"] > 0.0, "juntan comida, madera y piedra")
	a.recursos = {"comida": 70.0, "madera": 80.0, "piedra": 80.0}
	ok(not a.construir("choza", a.comarca.hogar), "no deja construir encima del fuego")
	var lug := lugar("choza")
	ok(a.construir("choza", lug) and a.recursos["madera"] == 56.0, "construir cobra los materiales")
	correr(30.0)
	ok(a.cuantos("choza") == 1 and a.cupo() == DatosTribu.CUPO_INICIAL + 4, "los libres levantan la choza y suma cupo")
	a.construir("huerto", lugar("huerto"))
	correr(25.0)
	ok(a.cuantos("huerto") == 1, "el huerto queda listo")
	a.recursos["madera"] = 0.0
	for x in a.con_oficio("lenador"):
		x.cambiar_oficio("libre")
	correr(40.0)
	ok(a.fuego < 60.0, "sin madera el fuego se apaga")
	a.recursos["madera"] = 60.0

	print("Noche y peleas")
	a.tiempo = DatosTribu.DIA * 0.65
	correr(4.0)
	ok(a.es_noche() and a.otros.any(func(x): return x.oficio == "fiera"), "de noche llegan fieras")
	var d0 := a.dia
	a.recursos["comida"] = 80.0
	correr(DatosTribu.DIA * 0.36)
	ok(a.dia == d0 + 1 and a.viva, "amanece y la tribu sigue")
	a.clanes[2]["amistad"] = 10.0
	a.incursion(2)
	ok(a.otros.any(func(x): return x.oficio == "saqueador"), "un clan hostil manda una incursión")
	var am: float = a.clanes[2]["amistad"]
	for x in a.otros:
		if x.oficio == "saqueador":
			a._herir(x, 999.0, null)
	ok(a.clanes[2]["amistad"] > am, "rechazarla gana respeto")

	print("Clanes")
	a.recursos["comida"] = 80.0
	am = a.clanes[0]["amistad"]
	ok(a.regalar(0) and a.clanes[0]["amistad"] > am and not a.regalar(0), "un regalo suma amistad y tiene espera")
	ok(not a.visitar(1), "sin cantores no hay visita")
	while a.con_oficio("libre").size() < 2:
		a.nacer()
	a.repartir("cantor", 1)
	a.repartir("cantor", 1)
	ok(a.visitar(1), "los cantores salen de visita")
	for x in a.con_oficio("cantor"):
		x.pos = a.comarca.clanes[1] + Vector2(15, 15)
	correr(1.0)
	ok(a.congelado and a.panel.get_children().any(func(x): return x is Coro), "al llegar empieza el coro")
	var c := a.panel.get_children().filter(func(x): return x is Coro)[0] as Coro
	c.set_process(false)
	var total := 0.0
	for n in c.notas:
		c.t = n["t"] + 0.02
		c.cantar()
	total = c.puntos / c.notas.size()
	ok(total > 0.99, "tocar a tiempo da perfecto (%.2f)" % total)
	am = a.clanes[1]["amistad"]
	c.termino.emit(total)
	ok(a.clanes[1]["amistad"] > am + 5.0 and not a.congelado, "el coro gana amistad")
	var gu := a.con_oficio("guardian").size()
	a.ganar_amistad(1, 100.0)
	ok(a.clanes[1]["estado"] == "aliado" and a.con_oficio("guardian").size() == gu + 2, "con 100 se vuelve aliado y manda gente")
	for k in 4:
		a.nacer("guerrero")
	ok(a.atacar(0), "se puede atacar")
	for x in a.con_oficio("guerrero"):
		x.pos = a.comarca.clanes[0] + Vector2(20, 0)
	for x in a.otros:
		if x.bando == 1:
			x.muerto = true
	correr(8.0)
	ok(a.clanes[0]["estado"] == "dominado", "sin defensores el clan queda dominado")

	print("Consejo y guardado")
	a.costumbres["canto"] = 60
	var ops := a.opciones()
	ok(ops.size() == 3 and "canto" in DatosTribu.TRADICIONES[ops[0]["tradicion"]]["de"], "el consejo propone según las costumbres")
	var v0: float = a.gente[0].vida_max
	a.adoptar("pieles")
	ok(a.trad("pieles") == 1 and a.gente[0].vida_max > v0, "una tradición cambia a la gente")
	for x in DatosTribu.TRADICIONES:
		var de := DemoTribu.crear(x, Vector2(92, 54))
		if not de.has_method("_" + x):
			ok(false, "falta la animación de " + x)
		de.free()
	var g := a.poblacion()
	var e := a.edificios.size()
	Especie.guardar()
	Especie.tribu = {}
	ok(Especie.cargar() and Especie.etapa == "tribu", "la tribu se guarda")
	await abrir_aldea()
	ok(a.poblacion() == g and a.edificios.size() == e and a.clanes[1]["estado"] == "aliado" and a.clanes[0]["estado"] == "dominado" and a.trad("pieles") == 1, "y se recupera igual")
	# Una aldea de la 0.4: 4 clanes y mapa chico
	var vieja: Dictionary = Especie.tribu.duplicate(true)
	vieja.erase("version")
	vieja["clanes"] = vieja["clanes"].slice(0, 4).map(func(x): return {"amistad": x["amistad"], "gente": x["gente"], "estado": x["estado"], "visto": true, "guerra": false, "regalo": 0.0, "coro": 0.0, "ataque": 50.0})
	for x in vieja["edificios"]:
		x["x"] -= a.comarca.hogar.x - 896.0
		x["y"] -= a.comarca.hogar.y - 672.0
		x.erase("vida")
	Especie.empacar = Callable()
	Especie.tribu = vieja
	await abrir_aldea()
	ok(a.clanes.size() == 7 and a.edificios.size() == e and a.clanes[1]["estado"] == "aliado" and a.edificios.all(func(x): return x["p"].distance_to(a.comarca.hogar) < 260.0), "una aldea de la 0.4 se adapta al mapa nuevo")
	a.clanes[5]["estado"] = "libre"
	a._someter(5, 3)
	a._someter(6, 3)
	ok(a.vasallos(3).size() == 2 and a.fuerza_clan(3) > 12.0, "un clan somete a otros")
	a.ganar_amistad(3, 500.0)
	ok(a.mio(3) and a.vasallos(3).is_empty() and a.clanes[5]["estado"] == "libre", "al ganar a un amo se liberan sus vasallos")
	a._poner_edificio("torre", a.comarca.hogar + Vector2(60, 0), 1.0)
	var b0 := a.edificios.size()
	var malo := Aldeano.new(Especie.genes, 4.0, a.comarca.hogar, 3, "saqueador")
	for x in 60:
		if a.edificios.size() == b0:
			a.golpear_edificio(malo, a.edificios[-1])
	ok(a.edificios.size() == b0 - 1, "los saqueadores pueden destruir edificios")
	a.gente = a.gente.filter(func(x): return not x.oficio in ["guerrero", "guardian"])
	for x in 3:
		a.otros.append(Aldeano.new(Especie.genes, 4.0, a.comarca.hogar + Vector2(20, x * 5), 3, "saqueador"))
	for x in 40:
		if a.viva:
			a._defender_hogar(0.5)
	ok(not a.viva and a.sometido_por == 2, "si toman el fuego sin defensa, pierdes")
	a.viva = true
	a.congelado = false
	a.panel.cerrar()
	for x in a.clanes:
		x["estado"] = "aliado"
	a._misiones()
	ok(a.completa and Especie.tribu_completa, "con 6 clanes se completa la etapa")
	a.panel.cerrar()
	for x in a.gente:
		x.muerto = true
	a.congelado = false
	correr(1.0)
	ok(not a.viva, "si no queda nadie, se pierde")
	a.panel.cerrar()
	Especie.empacar = Callable()
	a.queue_free()
	listas += 1


# ==================== Naciones ====================
var m: MapaNaciones


func abrir_mapa() -> void:
	if is_instance_valid(m):
		m.queue_free()
		await get_tree().process_frame
	m = load("res://escenas/naciones.tscn").instantiate()
	m.hechos["guia_tropas"] = true
	add_child(m)
	await cuadros(2)


func meses(n: float, s: Naciones = m.s) -> void:
	for k in int(n * 10.0):
		s.avanzar(0.1)


func ciudad() -> void:
	print("Continente")
	var malos := 0
	var t0 := Time.get_ticks_msec()
	for k in 40:
		var c := Continente.new(k * 7919 + 1)
		var bien := c.lugares.size() == DatosNaciones.N_REGIONES and c.terreno.size() == c.lugares.size()
		if bien:
			for t in DatosNaciones.TERRENOS:
				bien = bien and c.terreno.count(t) >= 4
			for r in c.lugares.size():
				bien = bien and not c.vecinos[r].is_empty() and c.region_en(c.lugares[r]) == r
			var x := Naciones.new(c)
			x.fundar("Prueba", Color.WHITE, {}, [])
			var caps := {}
			for n in x.nac.size():
				caps[x.nac[n]["capital"]] = true
			bien = bien and caps.size() == 6 and c.terreno[x.nac[0]["capital"]] == "llanura"
		malos += int(not bien)
	ok(malos == 0, "40 continentes con 34 regiones unidas y 6 capitales (%d ms cada uno)" % ((Time.get_ticks_msec() - t0) / 40))

	print("Fundar la ciudad")
	seed(12)
	Especie.empacar = Callable()
	Especie.nueva(31)
	Especie.genes["pares"] = 2
	Especie.etapa = "tribu"
	Especie.tribu = {"clanes": ["aliado", "aliado", "dominado", "libre", "aliado", "dominado", "aliado"].map(func(e): return {"estado": e}), "tradiciones": {"pieles": 1}}
	Especie.guardar()
	ok(Especie.cargar() and Especie.nacion.is_empty() and not Especie.nacion_completa, "una partida de la tribu se abre igual")
	Especie.fundar_ciudad()
	ok(Especie.escena().ends_with("naciones.tscn"), "la ciudad tiene su escena")
	await abrir_mapa()
	var s := m.s
	var cap: int = s.nac[0]["capital"]
	ok(s.unidades(0) == 2 and s.nac[0]["dinero"] > 170.0, "los clanes dominados dan vehículos y los aliados dinero")
	ok(s.regiones_de(0).size() == 2, "empiezas con dos regiones")
	for t in DatosNaciones.EDIFICIOS:
		ok(t == "muralla" or m._tex.has(t), "hay dibujo de " + t)
	for t in DatosNaciones.VEHICULOS:
		ok(m._tex.has(t) and m._tex.has(t + "_c"), "hay dibujo de " + t)

	print("Economía")
	m.set_process(false)
	var d0: float = s.nac[0]["dinero"]
	var granjas: int = s.reg[cap]["edif"]["granja"]
	ok(s.construir(0, cap, "granja") and s.nac[0]["dinero"] == d0 - 30.0, "construir cuesta")
	ok(not s.puede_construir(0, cap, "mina"), "no se puede pasar de los lugares que hay")
	ok(not s.construir(0, s.nac[1]["capital"], "granja"), "no se construye en tierra ajena")
	meses(3)
	ok(s.reg[cap]["edif"]["granja"] == granjas + 1, "y se termina a los dos meses")
	s.nac[0]["dinero"] = 1000.0
	var p0: float = s.precios["hierro"]
	s.comprar(0, "hierro", 40.0)
	var p1: float = s.precios["hierro"]
	s.vender(0, "hierro", 40.0)
	ok(p1 > p0 and s.precios["hierro"] < p1 and s.nac[0]["dinero"] < 1000.0, "comprar sube el precio, vender lo baja y no hay ganancia gratis")
	s.nac[0]["bienes"]["madera"] = 90.0
	s.nac[0]["auto"]["madera"] = -1
	meses(1.2)
	ok(s.nac[0]["bienes"]["madera"] < 46.0, "las órdenes automáticas venden lo que sobra")
	s.nac[0]["bienes"]["comida"] = 0.0
	for r in s.regiones_de(0):
		s.reg[r]["edif"].erase("granja")
	s.reg[cap]["gente"] = 12.0
	var an: float = s.reg[cap]["animo"]
	meses(6)
	ok(s.nac[0]["hambre"] and s.reg[cap]["animo"] < an, "sin comida baja el ánimo")
	s.nac[0]["bienes"]["comida"] = 500.0

	print("Influencia, ciencia y tratos")
	var libre := -1
	for r in s.reg.size():
		if s.reg[r]["dueno"] == Naciones.LIBRE and s.puede_invertir(0, r):
			libre = r
	s.nac[0]["dinero"] = 9000.0
	var veces := 0
	while s.reg[libre]["dueno"] != 0 and veces < 9:
		s.invertir(0, libre)
		veces += 1
	ok(s.reg[libre]["dueno"] == 0 and veces >= 3, "una región libre se une con %d inversiones" % veces)
	ok(not s.puede_invertir(0, s.nac[2]["capital"]), "una capital no se compra")
	ok("acero" in s.disponibles(0) and not "polvora" in s.disponibles(0), "los inventos piden el anterior")
	s.nac[0]["estudia"] = "acero"
	s.nac[0]["ciencia"] = 500.0
	meses(1.2)
	ok(s.tiene(0, "acero") and "polvora" in s.disponibles(0), "al juntar la ciencia se inventa")
	m.panel.cerrar()
	for n in range(1, 6):
		s.nac[n]["guerra"][0] = false
		s.nac[0]["guerra"][n] = false
		s.nac[0]["trato"][n] = false
		s.nac[n]["trato"][0] = false
		s._relacion(0, n, -s.nac[0]["rel"][n] - 60.0)
	ok(not s.tratar(0, 3), "si desconfían no firman")
	for k in 9:
		s.mes += DatosNaciones.MESES_REGALO
		s.regalar(0, 3)
	ok(s.tratar(0, 3) and s.nac[3]["trato"][0], "con regalos se llega a un tratado")
	meses(1.2)
	ok(s.nac[0]["det"]["rutas"] > 0.0, "la ruta deja dinero")

	print("Guerra")
	var vecina := -1
	var mia := -1
	for r in s.reg.size():
		for w in m.c.vecinos[r]:
			if s.reg[r]["dueno"] == 0 and s.reg[w]["dueno"] > 0:
				mia = r
				vecina = w
	if vecina < 0:                             # Acercar una región rival para la prueba
		mia = cap
		vecina = m.c.vecinos[cap].filter(func(w): return w != libre)[0]
		s._perder(vecina)
		s._tomar(vecina, 2)
	var e: int = s.reg[vecina]["dueno"]
	s.reg[vecina]["tropas"] = []
	s.reg[mia]["tropas"] = []
	for k in 12:
		s.reg[mia]["tropas"].append({"n": 0, "t": "blindado", "v": 46.0})
	ok(not s.mover(0, mia, vecina), "sin guerra no se entra a tierra ajena")
	s.nac[0]["trato"][e] = true
	s.nac[e]["trato"][0] = true
	s.declarar(0, e)
	ok(s.nac[e]["guerra"][0] and not s.nac[0]["trato"][e], "declarar la guerra rompe el tratado")
	ok(s.alcanzables(0, mia).has(vecina) and s.mover(0, mia, vecina), "en guerra sí")
	meses(9)
	ok(s.reg[vecina]["dueno"] == 0, "doce blindados toman una región sin tropas")
	var gano := [0, 0, 0]
	var van := [0, 0, 0]
	for k in 240:                              # El pronóstico que se muestra tiene que ser cierto
		var x := Naciones.new(m.c)
		x.fundar("A", Color.WHITE, {}, [])
		x.nac[0]["guerra"][1] = true
		x.nac[1]["guerra"][0] = true
		var r: int = m.c.vecinos[x.nac[0]["capital"]][0]
		x._tomar(r, 1)
		x.reg[r]["gente"] = randf_range(3, 14)
		x.reg[r]["mil"] = x.milicia_max(r)
		x.reg[r]["tropas"] = []
		for q in randi() % 6:
			var t: String = DatosNaciones.VEHICULOS.keys().pick_random()
			x.reg[r]["tropas"].append({"n": 1, "t": t, "v": DatosNaciones.VEHICULOS[t]["vida"]})
		var def := x.defensa(r)
		var l := []
		for q in randi_range(1, 14):
			var t: String = DatosNaciones.VEHICULOS.keys().pick_random()
			l.append({"n": 0, "t": t, "v": DatosNaciones.VEHICULOS[t]["vida"]})
		var f := x.fuerza_tropas(l, 0) / def
		var z := 2 if f > 1.5 else (1 if f > 1.05 else 0)
		x.reg[r]["tropas"].append_array(l)
		for q in 400:
			if x.hay_pelea(r):
				x._batallas()
		van[z] += 1
		gano[z] += int(x.reg[r]["dueno"] == 0)
	print("       pronóstico: no alcanza %d/%d, con bajas %d/%d, fácil %d/%d" % [gano[0], van[0], gano[1], van[1], gano[2], van[2]])
	ok(gano[2] >= van[2] * 0.95 and gano[1] >= van[1] * 0.6 and gano[0] <= van[0] * 0.3, "el pronóstico de batalla dice la verdad")
	s._firmar_paz(0, e)
	ok(not s.nac[0]["guerra"][e] and s.nac[0]["tregua"][e] > s.mes, "la paz deja una tregua")

	print("Ventanas")
	for r in s.reg.size():
		m.panel.abrir_region(r)
		await get_tree().process_frame
	for r in [cap, vecina]:
		m.panel.abrir_construir(r)
		await cuadros(2)
		m.panel.abrir_vehiculos(r)
		await cuadros(2)
	m.panel.abrir_economia()
	await cuadros(2)
	m.panel.abrir_ciencia()
	await cuadros(2)
	m.panel.abrir_naciones()
	await cuadros(2)
	for n in range(1, 6):
		m.panel.abrir_nacion(n)
		await cuadros(2)
	for x in DatosNaciones.SUCESOS:
		for g in x["mundo"]:
			ok(DatosNaciones.PRECIO.has(g), "suceso con bien conocido")
		m.panel.abrir_suceso(x)
		await get_tree().process_frame
		s.efecto(x["a"][1])
		s.efecto(x["b"][1])
	m.panel.cerrar()
	for x in DatosNaciones.INVENTOS.keys() + DatosNaciones.EDIFICIOS.keys() + DatosNaciones.VEHICULOS.keys() + ["ampliar"]:
		var de := DemoNaciones.crear(x)
		add_child(de)
		await get_tree().process_frame
		de.queue_free()
	ok(true, "todas las ventanas y animaciones abren")
	m.set_process(true)
	m._tocar(m.c.lugares[cap])
	ok(m.elegida == cap and m.panel._cual == "region", "tocar la ciudad abre su región")
	m.panel.cerrar()

	print("Guardar y terminar")
	m.set_process(false)
	meses(8)
	m.panel.cerrar()
	var antes := JSON.stringify(s.empacar())
	Especie.guardar()
	Especie.nacion = {}
	ok(Especie.cargar() and Especie.etapa == "ciudad", "la ciudad se guarda")
	await abrir_mapa()
	m.set_process(false)
	s = m.s
	ok(JSON.stringify(s.empacar()) == JSON.stringify(JSON.parse_string(antes)) or s.empacar()["reg"].size() == 34 and s.nac[0]["inventos"].has("acero") and s.reg[vecina]["dueno"] == JSON.parse_string(antes)["reg"][vecina]["dueno"], "y se recupera igual")
	meses(14)
	m.panel.cerrar()
	var sano := true
	for n in s.nac:
		sano = sano and is_finite(n["dinero"]) and n["bienes"].values().all(func(v): return is_finite(v) and v >= 0.0)
	ok(sano, "después de cargar, el mundo sigue con números sanos")
	Especie.nacion_anos = []
	for k in 3:
		Especie.respaldar_nacion()
		Especie.nacion_anos[-1]["mes"] = 100.0 + k * 12
	# Aliarse con todas
	for n in range(1, 6):
		s.nac[n]["vivo"] = true
		for x in 6:
			for y in ["guerra", "alianza", "trato"]:
				s.nac[n][y][x] = false
				s.nac[x][y][n] = false
		s.nac[0]["tregua"][n] = 999.0
	s.nac[0]["dinero"] = 900.0
	ok(not s.puede_aliarse(0, 2), "sin tratado no hay alianza")
	s._relacion(0, 2, 200.0)
	s.tratar(0, 2)
	s.nac[2]["inventos"] = s.nac[0]["inventos"].duplicate()
	s.nac[2]["inventos"]["riego"] = true
	s.nac[2]["inventos"]["vapor"] = true
	s.nac[2]["inventos"]["fuertes"] = true
	s.mes = 60.0
	ok(not s.cumple(0, 2), "Zancón no se alía con quien sabe menos")
	m.panel.abrir_nacion(2)
	await _ver_boton(m.panel, "Proponer alianza", true)
	for i in s.nac[2]["inventos"]:
		s.nac[0]["inventos"][i] = true
	m.panel.abrir_nacion(2)
	await _ver_boton(m.panel, "Proponer alianza", false)
	ok(s.aliar(0, 2) and s.nac[2]["alianza"][0] and s.cuenta(0) == 1 and s.confianza(0) == s.confianza(3) + DatosNaciones.REL_SUBE, "con lo que pide, acepta; y las demás piden más confianza")
	var r0: float = s.nac[0]["rel"][3]
	ok(s.regalar(0, 3) and s.nac[0]["rel"][3] > r0 and not s.regalar(0, 3), "un regalo acerca, pero no dos seguidos")
	s._relacion(0, 4, 60.0 - s.nac[0]["rel"][4])
	s._relacion(0, 3, 60.0 - s.nac[0]["rel"][3])
	s.nac[3]["guerra"][4] = true
	s.nac[4]["guerra"][3] = true
	s.nac[0]["dinero"] = 900.0
	ok(s.mediar(0, 3, 4) and not s.nac[3]["guerra"][4] and s.nac[0]["rel"][3] > 60.0, "poner paz entre dos naciones te acerca a las dos")
	m.panel.abrir_naciones()
	await get_tree().process_frame
	ok(m.panel._cual != "", "la ventana de naciones cuenta las que tienes")
	# Que ataquen a tu aliada: te preguntan; y si hay varias noticias, una espera a la otra
	var preguntas := []
	var oye := func(x: Dictionary) -> void: preguntas.append(x["clave"])
	s.suceso.connect(oye)
	m.panel.cerrar()
	s.nac[5]["tregua"][2] = 0.0
	s.declarar(5, 2)
	s._llamar(5, 2)
	ok(preguntas == ["llamado", "llamado"] and m.panel._sucesos.size() == 1, "si atacan a tu aliada te piden ayuda")
	m.panel._sucesos.clear()
	m.panel.cerrar()
	s.suceso.disconnect(oye)
	var otra: float = s.nac[0]["rel"][4]
	s.nac[0]["tregua"][2] = 0.0
	s.declarar(0, 2)
	ok(not s.nac[0]["alianza"][2] and s.nac[0]["rel"][4] <= otra - 20.0, "traicionar a una aliada molesta a todas")
	s._firmar_paz(0, 2)
	m.panel.cerrar()
	for n in range(1, 5):
		s.nac[0]["alianza"][n] = true
		s.nac[n]["alianza"][0] = true
	s._comprobar()
	ok(not s.terminado and s.faltan(0) == [5], "con cuatro de cinco todavía no se gana")
	s.nac[0]["alianza"][5] = true
	s.nac[5]["alianza"][0] = true
	s._comprobar()
	ok(s.terminado and s.ganador == 0 and s.como == "alianza" and Especie.nacion_completa, "con todas aliadas se gana")
	m.seguir()
	s._comprobar()
	ok(not s.terminado, "y se puede seguir gobernando")
	# Conquistar una y aliarse con las otras
	s.libre = false
	s.nac[0]["alianza"][5] = false
	s.nac[5]["alianza"][0] = false
	for r in s.regiones_de(5):
		s._perder(r)
		s._tomar(r, 0)
	s._comprobar()
	ok(s.terminado and s.ganador == 0 and s.como == "mixta", "o aliándose con unas y conquistando a otras")
	m.panel.cerrar()
	s.terminado = false
	for n in range(1, 5):
		for r in s.regiones_de(n):
			s._perder(r)
			s._tomar(r, 0)
	s._comprobar()
	ok(s.terminado and s.como == "conquista", "o conquistando a todas")
	m.panel.cerrar()
	# Un rival con todas menos tú
	m.viva = true
	s.terminado = false
	var i := 0
	for r in s.reg.size():
		if s.reg[r]["dueno"] == 0 and i < 25 and r != s.nac[0]["capital"]:
			i += 1
			s._perder(r)
			s._tomar(r, 1 + i % 5)
	for n in range(1, 6):
		s.nac[n]["vivo"] = true
		for x in 6:
			s.nac[n]["alianza"][x] = false
			s.nac[x]["alianza"][n] = false
	for n in [1, 2, 4, 5]:
		s.nac[3]["alianza"][n] = true
		s.nac[n]["alianza"][3] = true
		s._relacion(3, n, 100.0)
	preguntas.clear()
	s.suceso.connect(oye)
	s._diplomacia()
	s.nac[3]["tregua"][0] = 9999.0
	ok(preguntas == ["ultimatum"], "si a un rival solo le faltas tú, te lo advierte")
	s.efecto({"guerra_de": 3})
	ok(s.nac[0]["guerra"][3], "y negarse es la guerra")
	m.panel.cerrar()
	for r in s.regiones_de(0):
		s._perder(r)
		s._tomar(r, 3)
	s._comprobar()
	ok(s.terminado and s.ganador == 3 and not m.viva, "sin regiones se pierde")
	# Una partida guardada con las reglas de antes
	var vieja: Dictionary = JSON.parse_string(antes)
	for n in vieja["nac"]:
		n.erase("alianza")
	vieja["nac"][0]["estudia"] = "estrella"
	var v := Naciones.new(Continente.new(int(vieja.get("semilla", 1))))
	v.desempacar(vieja, {})
	ok(v.nac[0]["alianza"].size() == 6 and v.nac[0]["estudia"] != "estrella", "una partida de antes se abre con las reglas nuevas")
	for k in 40:
		v.avanzar(0.5)
	ok(v.mes > vieja["mes"], "y sigue andando")
	m.panel.cerrar()
	Especie.empacar = Callable()
	m.queue_free()
	await get_tree().process_frame
	listas += 1


func _ver_boton(panel: Node, dice: String, apagado: bool) -> void:
	await get_tree().process_frame
	var l := panel.find_children("*", "Button", true, false).filter(func(b): return not b.is_queued_for_deletion() and (b.text == dice or b.find_children("*", "Label", true, false).any(func(t): return t.text == dice)))
	ok(not l.is_empty() and l[-1].disabled == apagado, "el botón «%s» %s" % [dice, "dice que aún no" if apagado else "ya sirve"])


# ==================== Tropas ====================
func _meter(x: Naciones, r: int, n: int, tipos: Array) -> void:
	for t in tipos:
		x.reg[r]["tropas"].append({"n": n, "t": t, "v": DatosNaciones.VEHICULOS[t]["vida"]})


## Un gesto de verdad: aprieta en a, arrastra y suelta en b.
func _gesto(a: Vector2, b: Vector2) -> void:
	for k in 8:
		var e: InputEvent
		if k == 0 or k == 7:
			e = InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = k == 0
		else:
			e = InputEventMouseMotion.new()
			e.relative = (b - a) / 6.0
		e.position = a if k == 0 else a.lerp(b, minf(k / 6.0, 1.0))
		if k == 0:
			m._unhandled_input(e)
		else:
			m._input(e)
		await get_tree().process_frame


func tropas() -> void:
	print("Tropas")
	seed(21)
	Especie.empacar = Callable()
	Especie.nueva(31)
	Especie.genes["pares"] = 2
	Especie.etapa = "tribu"
	Especie.tribu = {"clanes": [], "tradiciones": {}}
	Especie.fundar_ciudad()
	await abrir_mapa()
	var s := m.s
	s.practica = true                          # Los rivales quietos, para medir solo el movimiento
	s.libre = true
	var cap: int = s.nac[0]["capital"]
	for r in s.reg.size():
		s.reg[r]["tropas"] = []
		if s.reg[r]["capital"] < 0:
			s._tomar(r, Naciones.LIBRE)
	var v: Array = m.c.vecinos[cap]
	for r in v:
		s._tomar(r, 0)
	var lejos := -1
	var puente := -1
	for r in v:
		for w in m.c.vecinos[r]:
			if s.reg[w]["dueno"] < 0 and not w in v and lejos < 0:
				lejos = w
				puente = r
	s._tomar(lejos, 2)
	s.reg[lejos]["mil"] = s.milicia_max(lejos)
	var otra: int = v.filter(func(r): return r != puente)[0]
	_meter(s, cap, 0, ["blindado", "blindado"])
	m.ritmo = 0
	m._cam_f = m.c.lugares[cap]
	await cuadros(3)
	await _gesto(m.puesto_bandera(cap) + Vector2(4, 0), m.a_pantalla(m.c.lugares[otra]))
	ok(s.marchas.size() == 1 and s.marchas[0]["ruta"][-1] == otra and m.modo == "", "arrastrar la banderita mueve las tropas")
	ok(m.hechos.has("mover") and s.falta(s.marchas[0]) > 0.2, "y se sabe cuánto tardan")
	var t := s.falta(s.marchas[0])
	meses(t + 0.15)
	ok(s.tropas_de(otra, 0).size() == 2, "llegan cuando se dijo")
	await _gesto(m.puesto_bandera(otra) + Vector2(4, 0), m.puesto_bandera(otra) + Vector2(9, 3))
	ok(s.marchas.is_empty() and m.modo == "", "soltar donde mismo no hace nada")
	m._cam_f += Vector2(0, 40)
	await cuadros(1)
	var antes := m._cam_f
	var suelo := Vector2(40, 60)
	while m._tropas_en(suelo) >= 0:
		suelo.x += 20
	await _gesto(suelo, suelo + Vector2(24 if m._cam_f.x > 500.0 else -24, 0))
	ok(s.marchas.is_empty() and m._cam_f != antes, "fuera de una banderita, arrastrar mueve el mapa")
	m.centrar(m.c.lugares[otra])
	m._cam_f = m.c.lugares[otra]
	await cuadros(2)
	var pb := m.puesto_bandera(otra) + Vector2(4, 0)
	await _gesto(pb, pb)
	ok(m.modo == "mover" and m.de == otra, "tocar tu banderita escoge esas tropas")
	m.modo = ""
	m.esc = MapaNaciones.LEJOS
	ok(m.zoom_paso(true) and m.esc == 2.0 and m.zoom_paso(true) and m.esc == 1.0 and not m.zoom_paso(true), "se acerca paso a paso: lejos, a media altura y de cerca")
	m.esc = MapaNaciones.LEJOS
	var dd := [InputEventScreenTouch.new(), InputEventScreenTouch.new()]
	for i in 2:
		dd[i].index = i
		dd[i].pressed = true
		dd[i].position = Vector2(140 + i * 40, 90)
		m._input(dd[i])
	for k in 8:
		var ar := InputEventScreenDrag.new()
		ar.index = 1
		ar.position = Vector2(180 + k * 14, 90)
		m._input(ar)
	var cerca_e := m.esc
	for k in 12:
		var ar := InputEventScreenDrag.new()
		ar.index = 1
		ar.position = Vector2(270 - k * 10, 90)
		m._input(ar)
	for i in 2:
		dd[i].pressed = false
		m._input(dd[i])
	ok(cerca_e < MapaNaciones.LEJOS and m.esc > cerca_e and m._pellizco.is_empty(), "con dos dedos: separar acerca y juntar aleja")
	m.ordenar(otra, lejos)
	ok(m.panel._cual == "guerra" and s.marchas.is_empty(), "sin guerra, primero pregunta")
	m.panel.cerrar()
	s.nac[0]["guerra"][2] = true
	s.nac[2]["guerra"][0] = true
	_meter(s, lejos, 2, ["blindado", "blindado", "canon", "canon", "blindado"])
	m.ordenar(otra, lejos)
	ok(m.panel._cual == "ataque" and s.marchas.is_empty(), "si no alcanza, avisa antes de mandarlas")
	m.panel.cerrar()
	_meter(s, cap, 0, ["blindado", "canon", "canon", "blindado", "dirigible"])
	_meter(s, puente, 0, ["blindado", "canon", "rodador"])
	var g := s.grupos(0, lejos)
	ok(g.size() == 3 and g[0]["r"] == puente and g[0]["t"] <= g[1]["t"] and g[1]["t"] <= g[2]["t"], "ve los grupos, del más cercano al más lejano")
	ok(s.mandar(0, g, lejos) == 10, "los manda a todos")
	var ll := s.marchas.map(func(x): return s.falta(x))
	ok(ll.max() - ll.min() < 0.05, "y llegan al mismo tiempo")
	ok(s.regresar(s.marchas[0]) and s.tropas_de(puente, 0).size() == 3, "se pueden regresar")
	s.marchas.clear()
	s.reg[cap]["tropas"] = []
	s.reg[otra]["tropas"] = []
	s.reg[puente]["tropas"] = []

	s.guardia = false
	_meter(s, cap, 0, ["blindado", "blindado", "canon", "blindado"])
	s.reg[lejos]["tropas"] = []
	_meter(s, lejos, 2, ["rodador", "rodador", "rodador"])
	s.mover(2, lejos, puente)
	var p := s.peligros(0)
	ok(p.size() == 1 and p[0]["r"] == puente and p[0]["llega"] > 0.0 and p[0]["n"] == 2, "avisa del ataque antes de que llegue")
	ok(absf(s.defensa(puente) - p[0]["mia"]) < 0.1, "y la defensa no cuenta a los que atacan")
	var d := Consejero.peligro(m)
	ok(d["urgente"] and d["botones"][0][0].begins_with("Defender"), "la tarjeta ofrece defender")
	d["botones"][0][1].call()
	ok(s.marchas.any(func(x): return x["n"] == 0 and x["ruta"][-1] == puente), "Defender manda a las más cercanas")
	ok(Consejero.peligro(m)["botones"][0][0] == "Ver", "y ya no pide más")
	meses(9)
	ok(s.reg[puente]["dueno"] == 0 and not s.hay_pelea(puente), "la región se salva")
	s.mover(0, puente, cap)
	meses(4)
	s.guardia = true
	for x in s.reg[cap]["tropas"]:
		x["v"] = DatosNaciones.VEHICULOS[x["t"]]["vida"]
	_meter(s, lejos, 2, ["rodador", "rodador", "rodador"])
	s.mover(2, lejos, puente)
	s.avanzar(0.3)
	ok(s.marchas.any(func(x): return x["n"] == 0), "la defensa sola responde sin que hagas nada")
	meses(14)
	ok(s.reg[puente]["dueno"] == 0 and s.tropas_de(puente, 0).is_empty() and not s.tropas_de(cap, 0).is_empty(), "y al terminar vuelven a su lugar")
	_meter(s, lejos, 0, ["rodador"])
	s.reg[lejos]["mil"] = 400.0
	s.reg[lejos]["tropas"] = s.tropas_de(lejos, 0)
	s.reg[lejos]["mil"] = 0.0
	s.reg[lejos]["edif"].erase("muralla")
	s.avanzar(0.45)
	ok(s.reg[lejos]["dueno"] == 2 and s.reg[lejos]["toma"] > 0.0, "una región sin defensa no cae de inmediato")
	ok(s.retirar(0, lejos) and s.tropas_de(lejos, 0).is_empty(), "se puede retirar de una batalla")
	var q := {"x": s.empacar()}
	var vuelta: Dictionary = JSON.parse_string(JSON.stringify(q))["x"]
	s.desempacar(vuelta, {})
	ok(s.marchas.size() == vuelta["marchas"].size() and typeof(s.marchas[0]["tropas"][0]["n"]) == TYPE_INT, "las marchas se guardan")

	print("Consejos")
	s.marchas.clear()
	m.hechos.clear()
	m.mision = 5
	ok(Consejero.consejos(m)[0]["clave"] == "practica", "primero ofrece la práctica")
	m.hechos["practica"] = true
	s.nac[0]["bienes"]["comida"] = 3.0
	s.nac[0]["cambio"]["comida"] = -2.0
	s.nac[0]["dinero"] = 900.0
	s.reg[cap]["edif"].erase("cuartel")
	s.mes = 30.0
	var claves := Consejero.consejos(m).map(func(x): return x["clave"])
	ok("comida" in claves and "taller" in claves, "avisa de la comida y del taller que falta")
	for x in Consejero.consejos(m):            # Todos los botones tienen que funcionar
		if x["clave"] != "practica":
			x["botones"][0][1].call()
			await get_tree().process_frame
			m.panel.cerrar()
	s.reg[cap]["edif"]["cuartel"] = 1
	s.nac[0]["guerra"][2] = true
	s.nac[2]["guerra"][0] = true
	s.reg[lejos]["tropas"] = []
	s._tomar(lejos, 2)
	_meter(s, puente, 0, ["blindado", "blindado", "canon", "canon"])
	claves = Consejero.consejos(m).map(func(x): return x["clave"])
	ok("blanco%d" % lejos in claves, "señala un blanco fácil")
	s.reg[puente]["tropas"] = []
	_meter(s, lejos, 2, ["rodador", "rodador", "rodador", "rodador", "rodador"])
	s.nac[0]["inventos"]["acero"] = true
	claves = Consejero.consejos(m).map(func(x): return x["clave"])
	ok("contra2rodador" in claves and "frontera%d" % puente in claves, "dice qué vehículo le gana y qué frontera reforzar")
	m.panel.abrir_ejercito()
	await cuadros(2)
	m.panel.cerrar()
	ok(Consejero.consejos(m).all(func(x): return Interfaz.ICONOS.has(x["icono"])), "todos los consejos tienen ícono")

	vuelta = JSON.parse_string(JSON.stringify(s.empacar()))      # Como las guardaba la 0.6.0
	vuelta.erase("guardia")
	for x in vuelta["marchas"]:
		x.erase("espera")
	s.desempacar(vuelta, {})
	meses(3)
	ok(s.guardia and s.marchas.is_empty(), "una partida de la 0.6.0 sigue igual")

	print("Práctica")
	Especie.guardar()
	var guardado := JSON.stringify(Especie.nacion)
	MapaNaciones.practicar = true
	await abrir_mapa()
	s = m.s
	var pr := m.practica
	ok(pr != null and pr.junto >= 0 and pr.orilla >= 0 and pr.rival >= 0 and pr.junto != pr.orilla, "la práctica arma su mapa")
	m.set_process(false)
	ok(pr.mano().size() == 2, "una mano enseña a arrastrar")
	for k in 4:
		m._process(0.05)
	await _gesto(m.puesto_bandera(pr.cap) + Vector2(4, 0), m.a_pantalla(m.c.lugares[pr.junto]))
	for paso in 3:
		for k in 900:
			m._process(0.05)
			if pr.paso == 1 and not pr.hecho and paso == 0:
				break
			if pr.paso == 2 and paso == 1:
				break
			if pr.paso == 3:
				break
		if paso == 0:
			ok(pr.paso == 1 and not s.peligros(0).is_empty(), "al llegar, empieza el ataque")
			Consejero.peligro(m)["botones"][0][1].call()
		elif paso == 1:
			ok(pr.paso == 2, "se defiende la región")
			m._tocar(m.c.lugares[pr.rival])
			m.panel.buscar_boton("Atacar").pressed.emit()
	ok(pr.paso == 3 and s.reg[pr.rival]["dueno"] == 0, "se conquista la otra y termina")
	ok(JSON.stringify(Especie.nacion) == guardado, "la partida guardada no cambia con la práctica")
	m.panel.cerrar()
	Especie.empacar = Callable()
	m.queue_free()
	await get_tree().process_frame
	listas += 1


# ==================== Espacio ====================
const D_ESP := preload("res://scripts/datos_espacio.gd")
var e: Espacio


## Toca el botón visible que empieza con ese texto.
func _pulsar(n: Node, t: String) -> bool:
	for b in n.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and not b.is_queued_for_deletion() and b.text.begins_with(t):
			b.pressed.emit()
			await cuadros(2)
			return true
	return false


func espacio() -> void:
	print("Galaxia")
	var formas := {}
	var bien := true
	for k in 30:
		var x := Galaxia.new()
		x.formar(300 + k * 11)
		formas[x.forma] = true
		var cerca := 1e9
		for q in x.jardin:
			cerca = minf(cerca, x.distancia(q, x.jardin))
		bien = bien and x.camino(x.casa, x.jardin, 114.0).size() > 1 and x.camino(x.casa, x.jardin, 92.0).is_empty() and cerca > 92.0
		for q in x.jardin:
			bien = bien and (q == x.casa or not x.camino(x.casa, q, 92.0).is_empty())
	ok(formas.size() >= 4, "la galaxia sale con formas distintas: %s" % ", ".join(formas.keys()))
	ok(bien, "todo se alcanza con la vela de fábrica, menos el Jardín, que pide una mejor")
	var a := Galaxia.new()
	a.formar(10)
	var b := Galaxia.new()
	b.formar(11)
	ok(a.estrellas[a.casa]["pos"] != b.estrellas[b.casa]["pos"] and a.estrellas[a.jardin]["pos"] != b.estrellas[b.jardin]["pos"], "cada partida tiene otro mapa")

	print("Despegar")
	Especie.nueva(55)
	Especie.etapa = "ciudad"
	Especie.don = "descarga"
	for m in ["coraza", "aletas", "linterna"]:
		Especie.genes[m] = 1
	Especie.genes["pares"] = 2
	Especie.nacion = {"nac": [{"inventos": {"riego": true, "acero": true}, "trato": [false, true, true], "gusto": {"guerra": 1.0}}]}
	Especie.nacion_completa = true
	Especie.despegar()
	ok(Especie.etapa == "espacio" and Especie.escena().ends_with("espacio.tscn"), "de la ciudad se despega al espacio")
	e = load("res://escenas/espacio.tscn").instantiate()
	e.set_meta("bot", true)
	add_child(e)
	await cuadros(3)
	var g := e.g
	ok(g.colonias().size() == 1 and e.estado == "vuelo" and g.nave["partes"]["canon"] == 1, "se empieza volando, con tu mundo y lo que trajiste de la ciudad")
	e.v.entrada = Vector2.RIGHT
	for i in 30:
		e._volar(1.0 / 30.0)
	ok(e.v.vel.length() > 30.0, "la nave vuela con la palanca")
	e.v.entrada = Vector2.ZERO

	print("Rastros y ruinas")
	var p2: Dictionary = g.estrellas[g.casa]["planetas"][2]
	e.v.pos = Vuelo.lugar(p2) + Vector2(0, p2["r"] + 6.0)
	e.v.vel = Vector2.ZERO
	e._volar(0.02)
	ok(e.cerca == 2, "junto a un mundo se puede bajar")
	e.bajar(2)
	await cuadros(2)
	ok(e.estado == "suelo" and e.panel._cual == "mundo" and e.panel._pestana == "rastro", "al bajar se ve el rastro")
	var hecho := await _pulsar(e.panel, "Entrar")
	for i in 3:
		hecho = hecho and await _pulsar(e.panel, "Buscar otra") or await _pulsar(e.panel, "Esperar a") or await _pulsar(e.panel, "Dar toda") or await _pulsar(e.panel, "Apuntalarlo") or await _pulsar(e.panel, "Probar sonidos") or await _pulsar(e.panel, "Quitarlas")
	ok(g.rastros[0]["hallado"] and g.rastros[1]["visto"] and e.panel._cual == "hallazgo", "la ruina se cruza paso a paso y deja una pista")
	await _pulsar(e.panel, "Seguir")
	await _pulsar(e.panel, "Despegar")
	ok(e.estado == "vuelo" and e.panel._cual == "", "se despega")

	print("Saltar")
	var s := -1
	for q in g._cercanas(g.casa):
		if g.puede_saltar(q) and g.estrellas[q]["plaga"] <= 0.0 and g.estrellas[q]["piratas"] <= 0.0 and g.estrellas[q]["dueno"] == Galaxia.NADIE:
			s = q
			break
	var luz: float = g.nave["energia"]
	ok(s >= 0 and e.saltar_a(s), "se salta a una estrella cercana")
	for i in 30:
		if e.estado == "salto":
			e._saltando(0.1)
	ok(g.aqui == s and e.estado == "vuelo" and g.nave["energia"] < luz, "el salto gasta luz y llega")
	e.v.pos = Vector2(60, 0)
	g.nave["energia"] = 10.0
	for i in 60:
		e._volar(0.1)
	ok(g.nave["energia"] > 30.0, "junto a la estrella se carga la luz")
	e.panel.abrir_mapa()
	await cuadros(2)
	for q in g.estrellas.size():
		e.panel._ver_estrella(q)
	await cuadros(2)
	e.panel.abrir_mapa(g.pueblos[0]["casa"])
	await cuadros(2)
	ok(e.panel._mapa != null and e.panel._mapa.sel == g.pueblos[0]["casa"] or not g.estrellas[g.pueblos[0]["casa"]]["vista"], "el mapa muestra cada estrella")
	e.panel.cerrar()

	print("Pueblos, mercado y nave")
	var z: int = g.pueblos[0]["casa"]
	g.aqui = z
	g.pueblos[0]["rel"] = 20.0
	e._llegar(Vector2(50, 0))
	var k := 0
	for i in g.estrellas[z]["planetas"].size():
		if g.estrellas[z]["planetas"][i]["pueblo"] == 0:
			k = i
	e.bajar(k)
	await cuadros(2)
	ok(e.panel._pestana == "mercado", "en un pueblo se abre su mercado")
	g.nave["lumen"] = 600.0
	var barato: String = g.estrellas[z]["vende"][0]
	var antes: float = g.nave["lumen"]
	await _pulsar(e.panel, "Comprar %d" % g.precio_compra(z, barato))
	ok(g.nave["carga"][barato] >= 1 and g.nave["lumen"] < antes, "se compra")
	var gana := false
	for q in g.jardin:
		if g.estrellas[q]["dueno"] >= 0 and q != z and g.precio_venta(q, barato) > g.precio_compra(z, barato):
			gana = true
	ok(gana, "lo que un pueblo vende barato, otro lo paga mejor")
	e.panel._pestana_ver("hablar")
	await cuadros(2)
	var r0: float = g.pueblos[0]["rel"]
	await _pulsar(e.panel, "Regalar")
	ok(g.pueblos[0]["rel"] > r0, "los regalos dan confianza")
	g.pueblos[0]["rel"] = 70.0
	e.panel._pestana_ver("hablar")
	await cuadros(2)
	await _pulsar(e.panel, "Aliarse")
	ok(g.pueblos[0]["alianza"] and g.escoltas_max() >= 1, "con confianza se alían y te dan una escolta")
	e.panel._pestana_ver("puerto")
	await cuadros(2)
	g.nave["carga"]["metal"] = 10
	var vm := g.vida_max()
	e.panel._parte = "casco"
	e.panel._pestana_ver("puerto")
	await cuadros(2)
	await _pulsar(e.panel, "Crecer")
	ok(g.nave["partes"]["casco"] == 1 and g.vida_max() > vm, "en el puerto crece una parte de la nave")
	g.nave["vida"] = 20.0
	ok(g.reparar() and g.nave["vida"] == g.vida_max(), "y se repara")
	g.pueblos[0]["oferta"] = g._encargo(0, "mirar", g.casa)
	ok(g.aceptar(0) and g.encargos.size() == 1, "se acepta un encargo")
	await _pulsar(e.panel, "Despegar")

	print("Colonias")
	g.aqui = g.casa
	e._llegar(Vector2(-50, 0))
	ok(g.encargos.is_empty(), "el encargo se cumple al llegar")
	var pc: Dictionary = g.estrellas[g.casa]["planetas"][0]
	var ideal := g.ideal()
	g.nave["lumen"] = 2000.0
	g.nave["carga"] = {"hielo": 12, "metal": 12, "esporas": 4, "gas": 10, "cristal": 4}
	var h0 := g.habitable(pc)
	var q0: String = "agua" if absf(pc["agua"] - ideal["agua"]) > 10.0 else "calor"
	ok(g.cuidado(pc, q0, 1 if ideal[q0] > pc[q0] else -1) and g.habitable(pc) > h0, "cuidar un mundo lo hace más cómodo")
	for q in ideal:
		pc[q] = ideal[q]
	e.bajar(0)
	e.panel._pestana_ver("cuidar")
	await cuadros(2)
	await _pulsar(e.panel, "Fundar colonia")
	ok(g.colonias().size() == 2 and e.panel._pestana == "colonia", "se funda una colonia")
	e.panel._edif = "faro"
	e.panel._pestana_ver("colonia")
	await cuadros(2)
	for i in 30:
		g._colonia(g.casa, pc)
	await _pulsar(e.panel, "Construir")
	ok(g.hay_faro(g.casa), "se construye un faro")
	ok(g.sembrar_vida(pc) and pc["vida"], "con esporas se siembra vida de tu linaje")
	for t in ["colonia", "cuidar", "puerto"]:
		e.panel._pestana_ver(t)
		await cuadros(1)

	print("Minijuegos, rasgos y guías")
	var rasgos := {}
	var fijo := true
	for q in g.estrellas.size():
		for pl in g.estrellas[q]["planetas"]:
			rasgos[g.rasgo_mundo(pl)] = true
			fijo = fijo and g.rasgo_mundo(pl) == g.rasgo_mundo(pl.duplicate(true))
	ok(fijo, "el rasgo de un mundo no cambia")
	ok(rasgos.size() >= 5, "hay mundos con rasgos distintos: %s" % ", ".join(rasgos.keys()))
	e.panel._pestana_ver("colonia")
	await cuadros(1)
	await _pulsar(e.panel, "Impulsar")
	ok(e.panel._cual == "mini" and e.panel._mini != null and e.panel._mini.modo == "ritmo", "en tu colonia se juega A tiempo para impulsarla")
	var l1: float = g.nave["lumen"]
	var h1: float = pc["colonia"]["hay"]
	e.panel._mini.resolver(5)
	await cuadros(2)
	ok(e.panel._cual == "premio" and g.nave["lumen"] > l1 and pc["colonia"]["hay"] > h1 and g.espera_mini(pc["colonia"], "impulso") > 0, "acertar adelanta el trabajo de la colonia, y hay que esperar para repetir")
	await _pulsar(e.panel, "Seguir")
	ok(e.panel._cual == "mundo" and e.panel._pestana == "colonia", "y se vuelve al mundo")
	var zr: int = g.pueblos[0]["casa"]
	var aqui0 := g.aqui
	g.aqui = zr
	var pc0 := g.precio_compra(zr, "metal")
	var pv0 := g.precio_venta(zr, "metal")
	ok(g.regatear(zr, 3) > 0.15 and g.precio_compra(zr, "metal") < pc0 and g.precio_venta(zr, "metal") > pv0 and g.espera_mini(g.estrellas[zr], "regateo") > 0, "regatear abarata lo que compras y sube lo que vendes")
	ok(g.trato_queda(zr) > 0 and g.trato_queda(zr) <= int(D_ESP.MINI_ESPERA), "el trato dura unos ciclos")
	g.estrellas[zr]["trato"]["hasta"] = g.ciclo - 0.1
	ok(g.trato(zr) == 0.0 and g.trato_queda(zr) == 0, "y luego se acaba")
	var mr := Minijuego.crear("regatear", g.estrellas[zr]["planetas"][0], "metal", "cristal")
	add_child(mr)
	mr.empezar()
	for i in 3:
		mr._pausa = 0.0
		mr._tocar(Vector2.ZERO)
	ok(mr.estado == "fin" and mr.marcas.size() == 3, "regatear son tres intentos")
	mr.queue_free()
	g.aqui = aqui0
	var pm: Dictionary = g.estrellas[g.casa]["planetas"][2]
	pm["calor"] = 10.0
	var hm := g.habitable(pm)
	ok(g.cuidar_a_mano(pm, 5) > 0.0 and g.habitable(pm) > hm and pm["calor"] > 10.0, "cuidar a mano acerca el mundo sin gastar")
	g.nave["carga"] = {"hielo": 0, "metal": 0, "esporas": 0, "gas": 0, "cristal": 0}
	pm.erase("mini")
	var x0 := g.premio_mini(pm, 15, 2)
	ok(x0["n"] >= 5 and x0["nv"] == 2 and g.espera_mini(pm, "mini") > 0, "excavar bien saca más que recoger, y lo escondido")
	await _pulsar(e.panel, "Despegar")
	e.panel.abrir_recursos()
	await cuadros(1)
	ok(e.panel._cual == "recursos" and e.hechos.has("recursos"), "se ven tus recursos y de dónde sale cada uno")
	e.panel.cerrar()
	e.set_meta("guia", true)
	e.hechos.erase("guia_inicio")
	e.panel.guia("inicio")
	await cuadros(1)
	ok(e.panel._guia != null and e.get_tree().paused, "la guía sale y pausa")
	for i in 3:
		await _pulsar(e.panel._guia, "Siguiente") or await _pulsar(e.panel._guia, "Entendido")
	await cuadros(1)
	ok(e.panel._guia == null and not e.get_tree().paused and e.hechos.has("guia_inicio"), "y se cierra tras sus páginas, una sola vez")
	e.remove_meta("guia")
	for m in ["excavar", "atrapar", "ritmo"]:
		var mj := Minijuego.crear(m, pm, "metal", "cristal")
		add_child(mj)
		mj.empezar()
		for i in 40:
			mj._tocar(Vector2(randf() * 250, randf() * 110))
			await cuadros(1)
		mj.queue_free()
	ok(true, "los tres minijuegos se juegan sin errores")

	print("Pelear")
	var sp := -1
	for q in g._cercanas(g.casa):
		if g.estrellas[q]["dueno"] == Galaxia.NADIE and not g.estrellas[q]["nido"] and q != g.jardin:
			sp = q
			break
	g.estrellas[sp]["plaga"] = 5.0
	g.aqui = sp
	e._llegar(Vector2(40, 0))
	ok(e.v.pelea and e.v.vivos() > 5, "en una estrella con polillas hay pelea")
	var l0: float = g.nave["lumen"]
	e.v.fuego = true
	for i in 300:
		var x: Array = e.v.enemigos.filter(func(y): return y["t"] != "roca")
		if x.is_empty():
			break
		e.v.pos = x[0]["p"] + Vector2(-50, 0)
		e.v.mira = Vector2.RIGHT
		g.nave["vida"] = g.vida_max()
		e._volar(0.1)
	e.v.fuego = false
	e._volar(0.05)
	ok(not e.v.pelea and g.estrellas[sp]["plaga"] <= 0.0, "se limpia la estrella disparando")
	e.v.pos = Vector2(150, 0)
	for i in 80:
		e._volar(0.1)
	ok(g.nave["lumen"] > l0, "las polillas sueltan lumen")
	ok(e.v.usar_don() and not e.v.usar_don(), "el don se usa y tarda en volver")
	e.v.herir(99999.0, Vector2.RIGHT)
	ok(e.v.caida, "con la vida en cero la nave cae")
	var lu: float = g.nave["lumen"]
	e.volver_a_casa()
	ok(g.aqui == g.casa and g.nave["vida"] == g.vida_max() and g.nave["lumen"] < lu and g.muertes == 1, "al caer vuelves a casa y pierdes algo")

	print("Guerra y la Madre")
	var d: int = 1
	g.declarar(d)
	g.aqui = g.pueblos[d]["casa"]
	e._llegar(Vector2(40, 0))
	ok(e.v.que_hay == "guardias" and e.v.vivos() > 0, "en guerra, sus guardias te atacan")
	for y in e.v.enemigos.duplicate():
		e.v.lastimar(y, 9999.0)
	e._volar(0.05)
	ok(g.estrellas[g.aqui]["dueno"] == Galaxia.TU, "venciendo a sus guardias, su estrella es tuya")
	for i in [1, 2, 3]:
		g.hallar(i)
	var nido := -1
	for i in g.estrellas.size():
		if g.estrellas[i]["nido"]:
			nido = i
	g.aqui = nido
	e._llegar(Vector2(40, 0))
	ok(e.v.que_hay == "madre", "en el nido está la Madre")
	for i in 20:
		for y in e.v.enemigos.duplicate():
			e.v.lastimar(y, 9999.0)
		e._volar(0.05)
	e.panel.cerrar()
	ok(g.rastros[4]["hallado"] and g.rastros[5]["visto"] and not g.estrellas[g.jardin]["oculta"], "vencer a la Madre muestra el Jardín")

	print("El final")
	g.aqui = g.jardin
	e._llegar(Vector2(40, 0))
	e.bajar(0)
	await cuadros(2)
	ok(e.panel._pestana == "rastro", "en el Jardín se puede sembrar")
	await _pulsar(e.panel, "Sembrar")
	ok(e.estado == "vuelo" and e.v.oleada > 0.0, "al sembrar llegan polillas por el brote")
	var mordido := false
	for i in 900:
		if e.v.oleada < 0.0:
			break
		e.v.pos = e.v.brote + Vector2(0, 30)
		g.nave["vida"] = g.vida_max()
		mordido = mordido or e.v.brote_vida < 100.0
		if i % 3 == 0:
			for y in e.v.enemigos.filter(func(w): return w["t"] != "roca" and w["p"].distance_to(e.v.brote) < 110.0):
				e.v.lastimar(y, 9999.0)
		e._volar(0.1)
	await cuadros(2)
	print("       brote %.0f, oleada %.1f, ventana %s, mordido %s" % [e.v.brote_vida, e.v.oleada, e.panel._cual, mordido])
	ok(e.panel._cual == "siembra" and Especie.espacio_completa and e.completa, "si el brote aguanta, se escoge qué dejarle a la vida nueva")
	await _pulsar(e.panel, "Aletas") or await _pulsar(e.panel, "Coraza") or await _pulsar(e.panel, "Señuelo")
	ok(e.panel._cual == "final", "y se ve el final")
	var nombre := Especie.nombre()
	var regalo: String = e.panel._regalo
	Especie.guardar()
	var antes_g := JSON.stringify(g.empacar())
	Especie.espacio = {}
	ok(Especie.cargar() and Especie.etapa == "espacio" and not Especie.espacio.is_empty(), "el espacio se guarda")
	var g2 := Galaxia.new()
	g2.desempacar(Especie.espacio)
	ok(g2.forma == g.forma and g2.estrellas.size() == g.estrellas.size() and g2.estrellas[g2.jardin]["pos"] == g.estrellas[g.jardin]["pos"] and JSON.stringify(g2.empacar()).length() == antes_g.length(), "y se recupera igual, con su forma")
	e.panel.cerrar()
	e.queue_free()
	await cuadros(2)
	Especie.sembrar(regalo)
	ok(Especie.etapa == "mar" and Especie.generacion == 1 and Especie.ancestros.size() == 1 and Especie.ancestros[0]["nombre"] == nombre and Especie.genes.get(regalo, 0) == 1, "se siembra una especie nueva con tu regalo y tu linaje")
	var vl := VistaLinaje.new()
	add_child(vl)
	await cuadros(2)
	vl.queue_free()

	print("Perder")
	Especie.etapa = "ciudad"
	Especie.despegar()
	e = load("res://escenas/espacio.tscn").instantiate()
	e.set_meta("bot", true)
	add_child(e)
	await cuadros(3)
	g = e.g
	ok(g.estrellas.size() > 20 and Especie.espacio_ciclos.is_empty(), "otro viaje empieza en otro cielo")
	Especie.respaldar_espacio()
	g.estrellas[g.casa]["luz"] = 0.0
	g.pasar(1.0)
	await cuadros(2)
	ok(g.terminada and e.panel._cual == "perdiste", "si se apaga tu último mundo, pierdes")
	e.panel.abrir_pausa()
	e.panel.abrir_rastros()
	e.panel.cerrar()
	e.queue_free()
	await cuadros(2)
	listas += 1
