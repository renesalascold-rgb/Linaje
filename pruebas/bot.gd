extends Node
## Juega solo para medir la dificultad.
## godot --headless --fixed-fps 30 res://pruebas/bot.tscn -- partidas=3 minutos=15
## Ojo: borra la especie guardada en esta computadora.

var o: Oceano
var partidas := 3
var minutos := 12.0
var hasta := 0                        ## Si se da, sigue hasta esa generación aunque complete la etapa
var _plan := 0.0
var _meta_p := Vector2.INF
var _atasco := 0.0
var _antes := Vector2.ZERO
var _desvio := 0.0
var _ang := 0.0
var mostrar := false                  ## Deja ver las ventanas un momento (para grabar video)
var _ver := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("partidas="):
			partidas = int(a.trim_prefix("partidas="))
		if a.begins_with("minutos="):
			minutos = float(a.trim_prefix("minutos="))
		if a.begins_with("hasta="):
			hasta = int(a.trim_prefix("hasta="))
		mostrar = mostrar or a == "mostrar=1"
	Especie.ajustes = {"sonido": mostrar, "musica": mostrar, "vibrar": false}
	for n in partidas:
		seed(100 + n)
		Especie.nueva(1000 + n * 37)
		o = load("res://escenas/oceano.tscn").instantiate()
		o.set_meta("bot", true)
		add_child(o)
		var gen := 1
		var linea := PackedStringArray()
		var peor := 0.0
		while o.tiempo < minutos * 60.0 and not (Especie.terminada and Especie.generacion >= hasta):
			await get_tree().process_frame
			if o.hud.abierta():
				_ver += 1.0 / 30.0
				if not mostrar or _ver > 2.6:
					_ver = 0.0
					_ventana()
				continue
			if not o.viva:
				continue
			var t0 := Time.get_ticks_usec()
			_jugar(1.0 / 30.0)
			peor = maxf(peor, Time.get_ticks_usec() - t0)
			if Especie.generacion != gen:
				gen = Especie.generacion
				linea.append("G%d %d:%02d †%d" % [gen, int(o.tiempo / 60), int(o.tiempo) % 60, Especie.muertes])
		var f := 0
		for x in Especie.fuentes:
			f += int(x)
		print("Partida %d: %s | muertes %d | fuentes %d | %s | terminó: %s | %s" % [n + 1, " ".join(linea), Especie.muertes, f, Especie.nombre(), Especie.terminada, Especie.totales])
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
		var op: Dictionary = Especie.opciones()[0]
		o.hud._elegir(op)
	elif o._fuente_cerca >= 0 and Especie.don == "":
		o.hud._tomar(Datos.ZONAS[o._fuente_cerca]["don"])
	else:
		o.hud.cerrar()


func _jugar(delta: float) -> void:
	if o.lista:
		o.hud.abrir_evolucion()
		return
	_plan -= delta
	_desvio -= delta
	_atasco += delta
	if _atasco > 2.0:
		if o.pos.distance_to(_antes) < 14.0:
			_desvio = 0.9
			_ang = randf() * TAU
		_antes = o.pos
		_atasco = 0.0
	var ir := Vector2.ZERO
	var huye := false
	for e in o.seres:
		var t := e.pos.distance_to(o.pos)
		if (e.tras_jugador and t < 110.0 + e.radio) or (e.modo in ["medusa", "cazador"] and not Especie.puede_comer(e.radio) and t < 34.0 + e.radio + o.radio):
			ir += (o.pos - e.pos).normalized() * (80.0 / maxf(t - e.radio, 8.0))
			huye = huye or e.tras_jugador
	if huye and Especie.don != "" and Especie.vida < Especie.vida_max() * 0.6:
		o.usar_don()
	if ir == Vector2.ZERO:
		if _plan <= 0.0:
			_plan = 0.35
			_elegir_meta()
		ir = (_meta_p - o.pos).normalized() if _meta_p != Vector2.INF else o.mundo.rumbo(o.pos)
	else:
		ir = (ir.normalized() + o.mundo.salida(o.pos) * o.mundo.roca_en(o.pos + ir.normalized() * 20.0) * 2.0).normalized()
	if _desvio > 0.0:
		ir = Vector2.from_angle(_ang)
	o.entrada = ir
	o.boton_impulso = huye and o.aliento > 0.1


func _elegir_meta() -> void:
	_meta_p = Vector2.INF
	var z := o._meta_rumbo
	# Baja a la siguiente fuente cuando ya tiene cuerpo para eso; si no, come.
	if z >= 0 and Especie.generacion >= [2, 4, 6, 8][z] and Especie.vida > Especie.vida_max() * 0.45:
		return
	var mejor := 170.0
	for e in o.seres:
		if Especie.puede_comer(e.radio):
			var t := e.pos.distance_to(o.pos) - e.radio * 8.0
			if t < mejor and _libre(e.pos):
				mejor = t
				_meta_p = e.pos
	for m in o.motas:
		var t: float = m["p"].distance_to(o.pos) + 20.0
		if t < mejor and _libre(m["p"]):
			mejor = t
			_meta_p = m["p"]
	if _meta_p == Vector2.INF:
		_meta_p = o.pos + Vector2.from_angle(randf() * TAU) * 80.0
		_plan = 1.5


func _libre(p: Vector2) -> bool:
	for k in 4:
		if o.mundo.roca_en(o.pos.lerp(p, k / 4.0)) > 0.5:
			return false
	return true
