class_name Practica
extends RefCounted
## Práctica guiada de tropas en un mapa aparte: no toca la partida guardada.
## Cada paso espera a que la persona haga el movimiento; una mano señala cómo.

const D := preload("res://scripts/datos_naciones.gd")
const SEMILLA := 4242

var o: MapaNaciones
var paso := 0
var hecho := false                    ## Ya hizo el movimiento; falta que termine de pasar
var cap := -1
var junto := -1                       ## A dónde se mueve en el primer paso
var orilla := -1                      ## La región que atacan
var rival := -1                       ## La región que se conquista al final
var _lista := false


func _init(mapa: MapaNaciones) -> void:
	o = mapa


func preparar(genes: Dictionary) -> void:
	var s := o.s
	s.practica = true
	s.libre = true
	s.guardia = false
	s.fundar("Práctica", Color("7df3e1"), genes, [])
	for r in s.reg.size():                     # Solo importan dos naciones
		if s.reg[r]["dueno"] > 0 and s.reg[r]["capital"] < 0:
			s._tomar(r, Naciones.LIBRE)
	cap = s.nac[0]["capital"]
	var v: Array = o.c.vecinos[cap].duplicate()
	for r in v:
		if s.reg[r]["dueno"] != 0 and s.regiones_de(0).size() < 5 and s.reg[r]["capital"] < 0:
			s._tomar(r, 0)
	var mejor := 1e9
	for a in v:
		if s.reg[a]["dueno"] != 0:
			continue
		for b in o.c.vecinos[a]:
			var d: float = o.c.lugares[b].distance_to(o.c.lugares[cap])
			if s.reg[b]["dueno"] < 0 and not b in v and d < mejor:
				mejor = d
				orilla = a
				rival = b
	for a in v:
		if a != orilla and s.reg[a]["dueno"] == 0:
			junto = a
	s._tomar(rival, 4)
	for r in s.reg.size():
		s.reg[r]["tropas"] = []
		s.reg[r]["gente"] = 4.0
		s.reg[r]["mil"] = s.milicia_max(r)
	_poner(cap, 0, ["blindado", "blindado", "rodador", "blindado"])
	for n in range(1, 6):
		s.nac[n]["rel"][0] = 0.0
		s.nac[0]["rel"][n] = 0.0
		s.nac[0]["guerra"][n] = false
		s.nac[n]["guerra"][0] = false


func _poner(r: int, n: int, l: Array) -> void:
	for t in l:
		o.s.reg[r]["tropas"].append({"n": n, "t": t, "v": D.VEHICULOS[t]["vida"]})


func empezar() -> void:
	o.esc = MapaNaciones.LEJOS
	o._cam_f = (o.c.lugares[cap] + o.c.lugares[orilla]) * 0.5
	Sonido.tocar("lista")


## El tiempo solo corre cuando ya se hizo el movimiento, para leer con calma.
func ritmo() -> int:
	return 2 if hecho else 0


func texto() -> String:
	var s := o.s
	var n := o.c.nombres
	match paso:
		0: return "Van por el camino. Mientras escoges a dónde, el tiempo se detiene" if hecho else "El número con borde claro es tu ejército. Arrástralo hasta %s" % n[junto]
		1: return "Tu ayuda ya va. La barra compara tu fuerza con la de ellos" if hecho else "¡Púa viene por %s! Toca Defender e irán tus tropas más cercanas" % n[orilla]
		2: return "Llegan todas juntas, para pegar con toda su fuerza" if hecho else ("El panel dice si te alcanza. Toca Atacar" if o.panel._cual == "region" and o.elegida == rival else "Ahora te toca a ti. Toca %s, que es de Púa" % n[rival])
		_: return ""


## Qué señala la mano: uno o dos puntos en la pantalla.
func mano() -> Array:
	if hecho or o.modo != "":
		return []
	match paso:
		0: return [o.puesto_bandera(cap) + Vector2(5, 0), o.a_pantalla(o.c.lugares[junto])]
		1:
			var b: Button = o.panel.boton_tarjeta()
			return [b.get_global_rect().get_center()] if b else []
		2:
			if o.panel._cual == "region" and o.elegida == rival:
				var b: Button = o.panel.buscar_boton("Atacar")
				return [b.get_global_rect().get_center()] if b else []
			return [o.a_pantalla(o.c.lugares[rival])]
	return []


func revisar() -> void:
	var s := o.s
	if paso >= 3:
		return
	if not hecho:
		match paso:
			0: hecho = s.marchas.any(func(m): return m["n"] == 0)
			1: hecho = s.marchas.any(func(m): return m["n"] == 0 and m["ruta"][-1] == orilla)
			2: hecho = s.marchas.any(func(m): return m["n"] == 0 and m["ruta"][-1] == rival)
		if hecho:
			Sonido.tocar("lista")
			if paso == 1:                        # Que el ataque llegue junto con la ayuda
				for m in s.marchas:
					if m["n"] == 4:
						m["espera"] = maxf(s.falta(s.marchas.filter(func(x): return x["n"] == 0)[-1]) - s.falta(m) + m["espera"], 0.0)
		return
	if not s.marchas.is_empty() or range(s.reg.size()).any(func(r): return s.hay_pelea(r)):
		return
	match paso:
		0:
			if s.tropas_de(cap, 0).is_empty() and s.tropas_de(junto, 0).is_empty():
				return
			_atacar()
		1:
			if s.reg[orilla]["dueno"] != 0:      # No debería pasar, pero que nadie se quede atorado
				_repetir()
				return
			paso = 2
			hecho = false
		2:
			if s.reg[rival]["dueno"] != 0:
				_repetir()
				return
			paso = 3
			o.hechos["practica"] = true
			o.panel.fin_practica()


func _atacar() -> void:
	var s := o.s
	paso = 1
	hecho = false
	s.nac[0]["guerra"][4] = true
	s.nac[4]["guerra"][0] = true
	_poner(rival, 4, ["rodador", "rodador", "rodador", "rodador"])
	s.reg[orilla]["mil"] = s.milicia_max(orilla)
	if s.tropas_de(orilla, 0).size() > 0:       # Si las mandó justo ahí, que las tenga que traer
		for u in s.tropas_de(orilla, 0):
			s.reg[orilla]["tropas"].erase(u)
			s.reg[cap]["tropas"].append(u)
	s.mover(4, rival, orilla)
	s.marchas[-1]["espera"] = 1.0


func _repetir() -> void:
	MapaNaciones.practicar = true
	o.get_tree().reload_current_scene()
