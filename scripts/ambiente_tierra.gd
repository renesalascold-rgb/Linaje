class_name AmbienteTierra
extends Node2D
## Lo que hace más viva la tierra, encima del mundo y debajo de la interfaz:
## el clima de cada zona (bruma, esporas, arena y nieve) y plantas muy cerca de la cámara,
## que pasan más rápido que el suelo y dan profundidad.

const CERCA := 1.45                   ## Cuánto más rápido que el suelo pasan las plantas cercanas
const PASO := 34.0                    ## Distancia media entre una planta cercana y otra

var o: Tierra
var _parts: Array = []                ## {p (en pantalla), v, t, vida, k (zona), r}
var _cam := Vector2.INF
var _rng := RandomNumberGenerator.new()


func _process(delta: float) -> void:
	if o == null:
		return
	delta = minf(delta, 0.05)
	var v := o.vista
	var mueve := (o.cam - _cam) if _cam != Vector2.INF else Vector2.ZERO
	_cam = o.cam
	var z := Terreno.zona_de(o.cam.x + v.x * 0.5)
	var cuantas: int = [14, 26, 30, 40][z]
	if _parts.size() < cuantas and _rng.randf() < delta * 30.0:
		_nueva(z, v, false)
	for i in range(_parts.size() - 1, -1, -1):
		var x: Dictionary = _parts[i]
		x["t"] += delta
		x["p"] += x["v"] * delta - mueve * x["r"]
		match x["k"]:
			1: x["p"].x += sin(x["t"] * 1.7 + x["r"] * 9.0) * delta * 6.0
			3: x["p"].x += sin(x["t"] * 2.3 + x["r"] * 5.0) * delta * 8.0
		if x["t"] > x["vida"] or x["p"].x < -40.0 or x["p"].x > v.x + 40.0 or x["p"].y < -30.0 or x["p"].y > v.y + 20.0:
			_parts.remove_at(i)
	queue_redraw()


func _nueva(z: int, v: Vector2, cualquiera: bool) -> void:
	var r := _rng.randf_range(0.6, 1.3)            # Qué tan cerca: lo cercano pasa más rápido
	var p := Vector2(_rng.randf() * v.x, _rng.randf() * v.y)
	var vel := Vector2.ZERO
	var vida := _rng.randf_range(4.0, 8.0)
	match z:
		0:                                          # Bruma que va y viene
			vel = Vector2(_rng.randf_range(4, 9), 0)
			p.y = _rng.randf_range(v.y * 0.35, v.y * 0.95)
			vida = _rng.randf_range(6.0, 10.0)
		1:                                          # Esporas que suben despacio
			vel = Vector2(_rng.randf_range(-3, 3), _rng.randf_range(-9, -4))
			if not cualquiera:
				p.y = v.y + 4.0
		2:                                          # Arena que corre con el viento
			vel = Vector2(_rng.randf_range(90, 150), _rng.randf_range(-6, 6))
			if not cualquiera:
				p.x = -10.0
			vida = 3.0
		3:                                          # Nieve
			vel = Vector2(_rng.randf_range(-14, -6), _rng.randf_range(16, 28))
			if not cualquiera:
				p = Vector2(_rng.randf_range(0, v.x + 60), -6)
	_parts.append({"p": p, "v": vel * r, "t": 0.0, "vida": vida, "k": z, "r": r * 0.25})


func _draw() -> void:
	if o == null:
		return
	var v := o.vista
	var noche: float = o.noche
	var luz := lerpf(1.0, 0.6, noche)
	for x in _parts:
		var a := clampf(minf(x["t"], x["vida"] - x["t"]) * 1.5, 0.0, 1.0)
		var p: Vector2 = x["p"].round()
		var col: Color = Datos.ZONAS_TIERRA[x["k"]]["brillo"]
		match x["k"]:
			0:
				var w: float = 26.0 + x["r"] * 60.0
				draw_rect(Rect2(p - Vector2(w * 0.5, 1), Vector2(w, 2)), Color(0.8, 0.95, 1.0, 0.06 * a * luz))
				draw_rect(Rect2(p - Vector2(w * 0.3, 0), Vector2(w * 0.6, 1)), Color(0.8, 0.95, 1.0, 0.07 * a * luz))
			1:
				Cuerpo.px(self, p, Color(col, 0.55 * a), 1.0 if x["r"] < 0.25 else 2.0)
				if x["r"] > 0.28:
					Cuerpo.halo(self, p, 3.0, Color(col, 0.12 * a))
			2:
				var l: float = 3.0 + x["r"] * 14.0
				draw_rect(Rect2(p, Vector2(l, 1)), Color(Color("f2c890"), 0.35 * a * luz))
			3:
				Cuerpo.px(self, p, Color(0.92, 0.96, 1.0, 0.75 * a * luz), 1.0 if x["r"] < 0.22 else 2.0)
	_cerca(v, noche)


## Hierbas, helechos, hongos y piedras muy cerca de la cámara, en la orilla de abajo.
func _cerca(v: Vector2, noche: float) -> void:
	var u := o.cam.x * CERCA
	var i0 := int(floorf((u - 40.0) / PASO))
	var i1 := int(ceilf((u + v.x + 40.0) / PASO))
	for i in range(i0, i1 + 1):
		var h := _hash(i)
		if h < 0.38:
			continue                                # Huecos: no todo está tapado
		var x := i * PASO + _hash(i * 7 + 3) * PASO * 0.8 - u
		var z := Terreno.zona_de((x + u) / CERCA)
		var d: Dictionary = Datos.ZONAS_TIERRA[z]
		var sombra: Color = d["suelo"].lerp(d["borde"], 0.18).darkened(0.45)
		var borde: Color = d["borde"].darkened(0.1 + 0.3 * noche)
		var base := Vector2(roundf(x), v.y + 2.0)
		var alto := 10.0 + _hash(i * 13 + 1) * 18.0
		var t := o.tiempo
		var forma := int(_hash(i * 5 + 2) * 4.0) if z != 2 else 4
		match forma:
			0, 1:                                   # Mata de hierba
				for k in 7:
					var lado := (k - 3) * 2.2
					var punta := base + Vector2(lado * 1.6 + sin(t * 1.3 + i + k) * 2.0, -alto * (0.55 + 0.45 * _hash(i * 3 + k)))
					_hoja(base + Vector2(lado, 0), punta, sombra, borde)
			2:                                      # Helecho o planta de esporas
				var tallo := base + Vector2(sin(t * 0.9 + i) * 2.0, -alto)
				draw_line(base, tallo.round(), sombra, 2.0)
				for k in 5:
					var q := base.lerp(tallo, 0.3 + k * 0.15)
					for s in [-1.0, 1.0]:
						_hoja(q, q + Vector2(s * (8.0 - k), -3.0), sombra, borde)
				if z == 1:
					Cuerpo.disco(self, tallo, 3.0, sombra)
					Cuerpo.px(self, tallo + Vector2(-1, -2), Color(d["brillo"], 0.5), 1.0)
			3:                                      # Piedra con musgo
				var w := 9.0 + _hash(i * 11) * 10.0
				Cuerpo.disco(self, base + Vector2(0, -2), w * 0.6, sombra)
				draw_rect(Rect2((base + Vector2(-w * 0.45, -w * 0.62 - 1)).round(), Vector2(roundf(w * 0.8), 1)), borde)
			4:                                      # En las dunas: cristales y arbustos secos
				for k in 3:
					var q := base + Vector2((k - 1) * 4.0, 0)
					var pt := q + Vector2((k - 1) * 3.0, -alto * (0.5 + 0.2 * k))
					Cuerpo.tri(self, q + Vector2(-2, 0), pt, q + Vector2(2, 0), sombra)
					draw_line(q.round(), pt.round(), Color(borde, 0.8), 1.0)


func _hoja(a: Vector2, b: Vector2, sombra: Color, borde: Color) -> void:
	Cuerpo.tri(self, a + Vector2(-1.5, 0), b, a + Vector2(1.5, 0), sombra)
	Cuerpo.px(self, b, borde, 1.0)


func _hash(n: int) -> float:
	var x := sin(float(n) * 12.9898 + 78.233) * 43758.5453
	return x - floorf(x)
