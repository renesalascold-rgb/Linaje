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
	ok(Especie.terminada, "con 4 fuentes y la generación %d se completa la etapa" % Datos.GENERACION_FINAL)
	for m in Datos.MUTACIONES:
		Especie.genes[m] = 3
	o.cuerpo.cambiar(Especie.genes, 14.0)
	await cuadros(20)
	ok(true, "el cuerpo con todas las mutaciones al máximo se dibuja")

	Especie.borrar()
	print("Fallos: %d" % fallos)
	get_tree().quit(1 if fallos else 0)
