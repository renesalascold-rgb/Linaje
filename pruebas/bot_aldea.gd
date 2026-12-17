extends Node
## Administra la tribu solo para medir el equilibrio.
## godot --headless res://pruebas/bot_aldea.tscn -- partidas=3 dias=25 estilo=canto|guerra|mixto|descuidado coro=0.65
## Con mostrar=1 corre a velocidad normal (para grabar). Ojo: borra la especie guardada.

var o: Aldea
var partidas := 3
var dias := 25
var estilo := "mixto"
var coro := 0.65
var mostrar := false
var listo := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		var p := a.split("=")
		match p[0]:
			"partidas": partidas = int(p[1])
			"dias": dias = int(p[1])
			"estilo": estilo = p[1]
			"coro": coro = float(p[1])
			"mostrar": mostrar = p[1] == "1"
	Especie.ajustes = {"sonido": mostrar, "musica": mostrar, "vibrar": false}
	for n in partidas:
		seed(900 + n)
		Especie.nueva(700 + n * 53)
		for m in ["aletas", "mandibula", "cresta", "patas"]:
			Especie.genes[m] = 1
		Especie.genes["pares"] = 2
		Especie.gen_tierra = 7
		Especie.generacion = 15
		Especie.manada = [{"zona": 0, "idx": 1, "radio": 5.0}, {"zona": 1, "idx": 1, "radio": 7.0}]
		Especie.fundar_tribu()
		Especie.arboles = [true, true, true, true]
		o = load("res://escenas/aldea.tscn").instantiate()
		add_child(o)
		o.velocidad_juego = 2 if mostrar else 1
		o.llegada_coro.connect(_coro)
		var t := 0.0
		var linea := PackedStringArray()
		var dia := 1
		var rival := 0
		var ganados := 0
		var peor := 99.0
		while o.dia <= dias and not o.completa and o.viva:
			await get_tree().process_frame
			if not mostrar:
				for k in 40:
					if o.congelado or not o.viva:
						break
					o._paso(0.05)
					t += 0.05
					if fmod(t, 1.0) < 0.05:
						_mandar()
			else:
				t += get_process_delta_time()
				if t > 1.0:
					t = 0.0
					_mandar()
			for k in Aldea.N:
				rival = maxi(rival, o.vasallos(k).size() if o.clanes[k]["estado"] == "libre" else 0)
			peor = minf(peor, o.recursos["comida"])
			if o.dia != dia:
				dia = o.dia
				if dia % 3 == 0:
					linea.append("d%d:%dg/%dc a%d m%d f%d/%d †%d" % [dia, o.poblacion(), o.recursos["comida"], o.animo, o.recursos["madera"], o.fuerza_tuya(), range(Aldea.N).map(func(k): return 0.0 if o.mio(k) else o.fuerza_clan(k)).max(), o.muertos])
			if o.ganados() != ganados:
				ganados = o.ganados()
				linea.append("[clan %d d%d]" % [ganados, dia])
		print("Partida %d (%s): %s | día %d, gente %d, perdidos %d, clanes %s, rival máx %d, %s" % [n + 1, estilo, " ".join(linea), o.dia, o.poblacion(), o.muertos, " ".join(o.clanes.map(func(c): return "%s%d" % [c["estado"].left(2), c["nivel"]])), rival, "COMPLETA" if o.completa else ("PERDIDA" if not o.viva else "sin terminar")])
		print("   tradiciones ", o.tradiciones, " edificios ", o.edificios.size(), " hogueras ", o.hogueras, " misión ", o.mision)
		get_tree().paused = false
		Especie.empacar = Callable()
		o.queue_free()
		await get_tree().process_frame
	Especie.borrar()
	get_tree().quit()


func _coro(_k: int) -> void:
	if mostrar:
		await get_tree().process_frame
		for c in o.panel.get_children():
			if c is Coro:
				c.automatico = coro
	else:
		for c in o.panel.get_children():
			if c is Coro:
				c.queue_free()
		o.fin_coro(coro)


func _mandar() -> void:
	if o.saber >= o.meta_saber():
		if mostrar:
			if o.panel._cual != "consejo":
				o.panel.abrir_consejo()
				await get_tree().create_timer(3.0).timeout
				o.panel.cerrar()
				o.adoptar(o.opciones()[0]["tradicion"])
			return
		var ops := o.opciones()
		if not ops.is_empty():
			o.adoptar(ops[0]["tradicion"])
	var n := o.poblacion()
	# Reparto según lo que falta
	var lleno: float = o.recursos["comida"] / o.bodega()
	var quiero := {"recolector": ceili(n * (0.22 if lleno > 0.8 else (0.34 if lleno > 0.4 else 0.48))), "lenador": ceili(n * (0.10 if o.recursos["madera"] > 90 else (0.16 if o.recursos["madera"] > 45 else 0.3))), "cantero": 0, "guerrero": 0, "cantor": 0}
	if n >= 7:
		quiero["cantero"] = 1 if o.recursos["piedra"] > 40 else 2
		quiero["guerrero"] = int(n * {"canto": 0.26, "guerra": 0.45, "mixto": 0.32, "descuidado": 0.0}[estilo])
		quiero["cantor"] = int(n * {"canto": 0.22, "guerra": 0.0, "mixto": 0.16, "descuidado": 0.2}[estilo])
	for of in quiero:
		while o.con_oficio(of).size() > quiero[of]:
			o.repartir(of, -1)
	for of in ["recolector", "lenador", "guerrero", "cantor", "cantero"]:
		while o.con_oficio(of).size() < quiero[of] and o.repartir(of, 1):
			pass
	# Construir: una obra a la vez
	if not o.edificios.any(func(e): return e["hecho"] < 1.0):
		var t := ""
		if o.cuantos("choza") == 0 or n >= o.cupo() - 1:
			t = "choza"
		elif o.cuantos("huerto") < n / 6:
			t = "huerto"
		else:
			var cuenta := {}
			for x in ["torre", "taller", "cuartel", "granero", "circulo", "curandero", "hoguera", "torre", "cuartel", "torre", "taller", "granero", "torre"] if estilo != "descuidado" else ["taller", "circulo", "granero", "hoguera"]:
				cuenta[x] = cuenta.get(x, 0) + 1
				if not o.lleno(x) and (o.cuantos(x) if x != "hoguera" else o.hogueras) < cuenta[x]:
					t = x
					break
		if t != "" and o.alcanza(t) and not o.lleno(t):
			if t == "hoguera":
				o.construir(t, Vector2.ZERO)
			for k in 160:
				var q := o.comarca.hogar + Vector2.from_angle(k * 0.83) * (52.0 + k * 0.7)
				if t != "hoguera" and o.se_puede(t, q):
					o.construir(t, q)
					break
	# Explorar y tratar con los clanes
	var g := o.con_oficio("guerrero").size()
	var aqui := o.otros.any(func(a): return a.oficio == "saqueador" and a.destino < 0)
	var ayuda := -1
	for k in Aldea.N:
		if o.mio(k) and o.otros.any(func(a): return a.oficio == "saqueador" and a.destino == k):
			ayuda = k
	if aqui and o.envio != Vector2.INF:
		o.regresar()
	elif ayuda >= 0 and not aqui and g >= 3:
		if o.envio != o.comarca.clanes[ayuda]:
			o.enviar(o.comarca.clanes[ayuda])
	elif not o.es_noche() and o.dia >= 2 and g >= 2 and o.envio == Vector2.INF and not aqui:
		for k in Aldea.N:
			if not o.clanes[k]["visto"]:
				o.enviar(o.comarca.clanes[k] + (o.comarca.hogar - o.comarca.clanes[k]).normalized() * 40.0)
				break
	elif o.envio != Vector2.INF:
		var cerca := false
		for k in Aldea.N:
			if o.clanes[k]["visto"] and o.envio.distance_to(o.comarca.clanes[k]) < 60.0 and not o.clanes[k]["guerra"]:
				cerca = true
		if cerca or (o.es_noche() and not o.clanes.any(func(c): return c["guerra"])):
			o.regresar()
	for k in Aldea.N:
		var c: Dictionary = o.clanes[k]
		if not c["visto"] or o.mio(k):
			continue
		if estilo != "guerra":
			if o.recursos["comida"] > 48:
				o.regalar(k)
			if o.visita < 0 and o.hora() < 0.45 and o.con_oficio("cantor").size() >= 2:
				o.visitar(k)
		elif o.envio == Vector2.INF and o.hora() < 0.3 and o.fuerza_tuya() > o.fuerza_clan(k) * 1.15 and g >= 4 and not o.clanes.any(func(x): return x["guerra"]):
			o.atacar(k)
