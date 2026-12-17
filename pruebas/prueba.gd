extends Node
## Pruebas automáticas. godot --headless res://pruebas/prueba.tscn
## Ojo: borra la especie guardada en esta computadora.

var o: Oceano
var fallos := 0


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
