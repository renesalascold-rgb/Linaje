class_name Andante
extends RefCounted
## Física de todo lo que camina: pie en el suelo, paredes bajas, repisas, saltos y agua.

var pie := Vector2.ZERO               ## Punto donde pisa
var v := Vector2.ZERO
var cara := 1.0                       ## Hacia dónde mira: 1 derecha, -1 izquierda
var en_suelo := false
var en_repisa := false
var mojado := false
var pared := false                    ## Chocó con una pared en este cuadro
var caida := 1.0                      ## Cuánto pesa la gravedad (menos al planear)
var coyote := 0.0


func caminar(t: Terreno, quiere: float, vel: float, delta: float, bajar := false) -> void:
	var a := 11.0 if en_suelo else 5.5
	if mojado:
		vel *= 0.78
	v.x = lerpf(v.x, quiere * vel, 1.0 - exp(-delta * a))
	if absf(quiere) > 0.15:
		cara = signf(quiere)
	fisica(t, delta, bajar)


func saltar(fuerza: float) -> void:
	v.y = -fuerza
	en_suelo = false
	en_repisa = false
	coyote = 0.0


func fisica(t: Terreno, delta: float, bajar := false) -> void:
	coyote = 0.1 if en_suelo else coyote - delta
	pared = false
	var nx := clampf(pie.x + v.x * delta, 12.0, Terreno.ANCHO - 12.0)
	# Pared: el suelo sube demasiado justo adelante
	var s := signf(v.x)
	if s != 0.0 and absf(v.x) > 1.0:
		var adelante := t.suelo(nx + s * 5.0)
		if pie.y - adelante > Terreno.PARED and t.suelo(pie.x) - adelante > Terreno.PARED * 0.8:
			pared = true
			nx = pie.x
			v.x *= 0.2
	pie.x = nx
	if en_suelo:
		var y := t.suelo(pie.x)
		if en_repisa:
			var sigue := false
			for r in t.repisas_en(pie.x):
				if absf(pie.x - r["x"]) <= r["w"] * 0.5 + 2.0 and absf(r["y"] - pie.y) < 2.0:
					sigue = true
			if bajar or not sigue:
				en_suelo = false
				en_repisa = false
				if bajar:
					pie.y += 3.0
			elif y < pie.y:                  # La repisa se mete en la loma
				en_repisa = false
				pie.y = y
		elif y - pie.y > 9.0:
			en_suelo = false
		else:
			pie.y = y
			v.y = 0.0
	if not en_suelo:
		v.y = minf(v.y + Datos.GRAVEDAD * caida * delta, 330.0)
		var antes := pie.y
		pie.y += v.y * delta
		if v.y >= 0.0:
			var y := t.suelo(pie.x)
			if not bajar:
				for r in t.repisas_en(pie.x):
					if absf(pie.x - r["x"]) <= r["w"] * 0.5 + 2.0 and antes <= r["y"] + 1.0 and pie.y >= r["y"] and r["y"] < y:
						y = r["y"]
						en_repisa = true
			if pie.y >= y:
				pie.y = y
				v.y = 0.0
				en_suelo = true
			else:
				en_repisa = false
		elif pie.y > t.suelo(pie.x):        # Subiendo pegado a una pared
			pie.y = t.suelo(pie.x)
	mojado = not t.agua_en(pie).is_empty()
