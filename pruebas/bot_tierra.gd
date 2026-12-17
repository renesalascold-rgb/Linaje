extends Node
## Juega la tierra solo para medir la dificultad.
## godot --headless --fixed-fps 30 res://pruebas/bot_tierra.tscn -- partidas=3 minutos=30
## estilo=caza o estilo=canto cambia cómo juega. Ojo: borra la especie guardada en esta computadora.

var o: Tierra
var partidas := 3
var minutos := 25.0
var estilo := "mixto"
var mostrar := false
var _ver := 0.0
var _atasco := 0.0
var _antes := 0.0
var _salta := 0.0
var _rumbo := 1.0
var _mojar := false
var _regresa := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("partidas="):
			partidas = int(a.trim_prefix("partidas="))
		if a.begins_with("minutos="):
			minutos = float(a.trim_prefix("minutos="))
		if a.begins_with("estilo="):
			estilo = a.trim_prefix("estilo=")
		mostrar = mostrar or a == "mostrar=1"
	Especie.ajustes = {"sonido": mostrar, "musica": mostrar, "vibrar": false}
	for n in partidas:
		seed(300 + n)
		Especie.nueva(500 + n * 41)
		for m in ["aletas", "mandibula", "corazon", "linterna"]:
			Especie.genes[m] = 1
		Especie.generacion = 8
		Especie.don = ["destello", "esporas", "descarga"][n % 3]
		Especie.salir_a_tierra()
		o = load("res://escenas/tierra.tscn").instantiate()
		o.set_meta("bot", true)
		add_child(o)
		var gen := 1
		var arb := 0
		var linea := PackedStringArray()
		var max_manada := 0
		var apuros := 0                   # Veces que bajó de 30% de luz
		var mal := false
		var suma := 0.0
		var cuadros := 0
		while o.tiempo < minutos * 60.0 and not Especie.tierra_completa:
			await get_tree().process_frame
			if o.hud.abierta():
				_ver += 1.0 / 30.0
				if not mostrar or _ver > 2.6:
					_ver = 0.0
					_ventana()
				continue
			if not o.viva:
				continue
			_jugar(1.0 / 30.0)
			var f := Especie.vida / Especie.vida_max()
			suma += f
			cuadros += 1
			if f < 0.3 and not mal:
				apuros += 1
			mal = f < 0.3
			max_manada = maxi(max_manada, o.manada().size())
			if Especie.gen_tierra != gen or Especie.arboles.count(true) != arb:
				linea.append("%s %d:%02d †%d" % ["G%d" % Especie.gen_tierra if Especie.gen_tierra != gen else "A%d" % Especie.arboles.count(true), int(o.tiempo / 60), int(o.tiempo) % 60, Especie.muertes])
				gen = Especie.gen_tierra
				arb = Especie.arboles.count(true)
		print("Partida %d: %s | fin %d:%02d muertes %d apuros %d luz media %d%% | x=%d | manada %d (máx %d) | %s | %s | %s" % [n + 1, " ".join(linea), int(o.tiempo / 60), int(o.tiempo) % 60, Especie.muertes, apuros, 100.0 * suma / maxi(cuadros, 1), o.pos.x, o.manada().size(), max_manada, Especie.nombre(), Especie.tierra_completa, Especie.totales_tierra()])
		get_tree().paused = false
		o.queue_free()
		await get_tree().process_frame
	Especie.borrar()
	get_tree().quit()


func _ventana() -> void:
	if not o.viva:
		o.hud.cerrar()
		o.renacer()
	elif o.lista:
		o.hud._elegir(Especie.opciones()[0])
	else:
		o.hud.cerrar()


func _jugar(delta: float) -> void:
	if o.lista:
		o.hud.abrir_evolucion()
		return
	_salta -= delta
	_regresa -= delta
	var x := o.pos.x
	var ir := 0.0
	# Meta: el siguiente árbol, cuando ya tiene cuerpo para eso
	var z := Especie.arboles.find(false)
	var meta := o.terreno.arboles[z].x if z >= 0 else x + 200.0 * _rumbo
	if z >= 0 and Especie.gen_tierra < [1, 2, 4, 5][z]:
		var base := o.terreno.arboles[maxi(z - 1, 0)].x
		if absf(x - base) > 700.0:
			_rumbo = signf(base - x)
		meta = x + 100.0 * _rumbo
	if z < 0 and (x < 4000 or x > Terreno.ANCHO - 200):
		_rumbo = 1.0 if x < 4000 else -1.0
	ir = signf(meta - x)
	# Agua
	if Especie.humedad < 0.3:
		_mojar = true
	if _mojar:
		var c := o.terreno.charca_cercana(x)
		var cx := clampf(x, c["x0"] + 14.0, c["x1"] - 14.0)
		ir = signf(cx - x) if absf(cx - x) > 3.0 else 0.0
		if Especie.humedad > 0.9:
			_mojar = false
	# Comida cercana
	elif Especie.avance < Especie.meta():
		var d := 90.0
		for m in o.motas:
			var t: float = absf(m["p"].x - x)
			if t < d and absf(m["p"].y - o.pos.y) < 34.0:
				d = t
				ir = signf(m["p"].x - x)
		for pl in o.terreno.plantas_en(maxf(x - 90.0, 0.0), x + 90.0):
			for f in pl["frutos"]:
				var t := absf(pl["p"].x + f["o"].x - x)
				if f["listo"] <= o.tiempo and t < d:
					d = t
					ir = signf(pl["p"].x + f["o"].x - x)
	# Seres
	for e in o.seres:
		if e.aliado or e.muerto:
			continue
		var v := e.centro() - o.pos
		var t := absf(v.x) - e.radio
		if e.caza() or e.enojo > 0.0:
			if e.estado == "prepara" and t < 80.0 and _salta < -0.3 and e.contra_jugador:
				_salta = 0.28
			if t < 70.0 and absf(v.y) < 40.0 and (e.contra_jugador or t < 40.0):
				ir = signf(v.x) if t > 12.0 else 0.0
				if Especie.vida < Especie.vida_max() * 0.35:
					ir = -signf(v.x)
					o.usar_don()
				if t < o.radio * 2.0 + 14.0:
					if o.andante.cara != signf(v.x) and ir == 0.0:
						ir = signf(v.x)
					o.morder()
		elif e.social() and estilo != "caza" and v.length() < 85.0 and o.manada().size() < Especie.cupo_manada():
			if absf(v.x) > 40.0:
				ir = signf(v.x)
			elif not _mojar:
				ir = 0.0
			if e.brilla():
				o.cantar()
		elif (e.modo == "chico" or estilo == "caza" and e.modo == "pastor") and t < 60.0 and absf(v.y) < 26.0:
			ir = signf(v.x)
			if t < o.radio * 2.0 + 10.0:
				o.morder()
	# Junto a un árbol dormido se queda a cantar, aunque lo ataquen
	var za := o.arbol_dormido()
	if za >= 0 and za == z and not _mojar and Especie.gen_tierra >= [1, 2, 4, 5][z]:
		if absf(meta - x) < 30.0 and ir == signf(meta - x):
			ir = 0.0
		o.cantar()
	if _regresa > 0.0:
		ir = -ir
	# Paredes y atascos
	if o.andante.pared and o.andante.en_suelo:
		_salta = 0.35
	_atasco += delta
	if _atasco > 2.5:
		if absf(x - _antes) < 8.0 and not _mojar and za < 0:
			_salta = 0.4
			if randf() < 0.4:
				_regresa = 0.8
		_antes = x
		_atasco = 0.0
	o.entrada = Vector2(ir, 0)
	o.boton_salto = _salta > 0.0
