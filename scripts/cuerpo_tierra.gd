class_name CuerpoTierra
extends Cuerpo
## El mismo cuerpo del mar, pero erguido sobre patas que dan pasos. Suma las mutaciones de tierra.

const PISADA := 0.58                  ## Parte del ciclo en que la pata está en el suelo

var terreno: Terreno
var cara := 1.0
var marcha := 0.0                     ## Fase de los pasos
var andar_v := 0.0                    ## 0 quieto, 1 andando
var en_aire := 0.0
var planeando := 0.0
var eje := Vector2.RIGHT
var arriba := Vector2.UP
var pie_y := 0.0
var lengua_t := 0.0                   ## 1 recién disparada
var _giro := 1.0


func pares() -> int:
	return int(genes.get("pares", 2)) + (1 if gen("patas") >= 3 else 0)


func largo_pata() -> float:
	return radio * (0.80 + 0.16 * gen("patas") + 0.30 * gen("zanco") + 0.10 * gen("muelle")) + 2.0


## Alto del centro del cuerpo sobre el piso.
func alzada() -> float:
	return largo_pata() * 0.86 + radio * 0.55


func torso() -> int:
	return clampi(int(ceil(puntos.size() * 0.62)), 2, puntos.size())


func parar(a: Andante, t: Terreno) -> void:
	terreno = t
	cara = a.cara
	_giro = cara
	pie_y = a.pie.y
	for i in puntos.size():
		puntos[i] = a.pie + Vector2(cara * (radio * 0.8 - paso() * i), -alzada())


func andar(a: Andante, t: Terreno, delta: float) -> void:
	terreno = t
	cara = a.cara
	_giro = move_toward(_giro, cara, delta * 9.0)
	var rap := absf(a.v.x)
	andar_v = lerpf(andar_v, clampf(rap / 26.0, 0.0, 1.0), 1.0 - exp(-delta * 10.0))
	en_aire = move_toward(en_aire, 0.0 if a.en_suelo else 1.0, delta * 8.0)
	marcha += a.v.x * cara * delta / maxf(largo_pata() * 1.9, 5.0)
	fase = fposmod(fase + delta * (3.0 + rap * 0.05), TAU * 100.0)
	golpe = maxf(golpe - delta * 4.0, 0.0)
	lengua_t = maxf(lengua_t - delta * 4.5, 0.0)
	pie_y = a.pie.y
	var inclina := 0.0
	if t and a.en_suelo and not a.en_repisa:
		inclina = clampf(t.pendiente(a.pie.x), -0.8, 0.8) * cara
	elif not a.en_suelo:
		inclina = clampf(a.v.y / 420.0, -0.5, 0.5)
	eje = eje.slerp(Vector2(cara, inclina * 0.9).normalized(), 1.0 - exp(-delta * 12.0)) if eje.dot(Vector2(cara, 0)) > 0.0 else Vector2(cara, 0)
	arriba = Vector2(eje.y, -eje.x) * cara
	lado = cara
	dir = Vector2(cara, inclina * 0.4).normalized()
	var bota := absf(sin(marcha * TAU)) * radio * 0.14 * andar_v
	var respira := sin(fase * 0.5) * 0.4
	var c := a.pie + Vector2(0, -alzada() - bota + respira)
	var n := puntos.size()
	var nt := torso()
	for i in n:
		var alto := 0.0
		if i == 0:
			alto = radio * (0.55 + 0.22 * gen("zanco"))
		elif i == 1:
			alto = radio * 0.2
		elif i >= nt:
			var k := float(i - nt + 1) / maxf(n - nt, 1)
			alto = -radio * 0.35 * k + sin(fase * 0.6 - i * 0.6) * radio * 0.35 * k
		var atras := (radio * 0.85 - paso() * i) * absf(_giro)
		var meta_p := c + eje * atras + arriba * alto
		# La cola va más suelta que la cabeza
		puntos[i] = puntos[i].lerp(meta_p, 1.0 - exp(-delta * lerpf(30.0, 12.0, float(i) / n)))
	# Nunca se quedan atrás al ir rápido
	for i in range(1, n):
		var d := puntos[i] - puntos[i - 1]
		if d.length() > paso() * 1.25:
			puntos[i] = puntos[i - 1] + d.normalized() * paso() * 1.25


## Camina sin avanzar, sobre piso plano (retratos y demostraciones).
func andar_quieto(a: Andante, delta: float) -> void:
	andar(a, null, delta)


func _onda(i: int) -> Vector2:
	var nt := torso()
	if i < nt:
		return Vector2.ZERO
	return Vector2(0, sin(fase * 0.8 - i * 0.7) * radio * 0.15)


func _lomo(i: int) -> Vector2:
	if i == 0:
		return arriba
	var d := puntos[i - 1] - puntos[i]
	if d.length_squared() < 0.2:
		return arriba
	d = d.normalized()
	var l := Vector2(d.y, -d.x)
	return l if l.dot(arriba) >= 0.0 else -l


func boca_en() -> Vector2:
	return puntos[0] + dir * radio * 0.9


# --- Patas ---
func _cadera(par: int) -> int:
	var p := pares()
	if p == 1:
		return mini(1, torso() - 1)
	return clampi(roundi(lerpf(1.0, torso() - 1.0, float(par) / (p - 1))), 0, puntos.size() - 1)


func _pie_de(par: int, cercana: bool) -> Vector2:
	var i := _cadera(par)
	var cad := puntos[i]
	var l := largo_pata()
	if en_aire > 0.5:
		var f := -0.5 if par == 0 else -0.9
		return cad + Vector2(cara * l * (f + (0.35 if cercana else 0.0)), l * (0.75 - 0.2 * planeando))
	var desfase := (0.5 if cercana else 0.0) + 0.5 * (par % 2) + 0.13 * par
	var f := fposmod(marcha + desfase, 1.0)
	var zancada := l * 1.15 * andar_v
	var x := 0.0
	var alza := 0.0
	if f < PISADA:
		x = lerpf(0.5, -0.5, f / PISADA) * zancada
	else:
		var k := (f - PISADA) / (1.0 - PISADA)
		x = lerpf(-0.5, 0.5, smoothstep(0.0, 1.0, k)) * zancada
		alza = sin(k * PI) * l * 0.34 * andar_v
	x = cad.x + cara * (x + l * (0.12 if cercana else -0.05))
	var y := pie_y
	if terreno:
		y = clampf(terreno.piso(x, pie_y - l * 0.4), pie_y - l * 0.6, pie_y + l * 0.5)
	return Vector2(x, y - alza)


func _pata(ci: CanvasItem, par: int, cercana: bool) -> void:
	var i := _cadera(par)
	var r := radios[i]
	var cad := puntos[i] - arriba * r * 0.35
	var p := _pie_de(par, cercana)
	var l := largo_pata()
	# Rodilla por trigonometría: dos huesos iguales
	var d := p - cad
	var hueso := maxf(l * 0.62, d.length() * 0.505)
	var m := cad + d * 0.5
	var doble := -cara if par > 0 or pares() == 1 else cara
	var rod := m + Vector2(d.y, -d.x).normalized() * sqrt(maxf(hueso * hueso - d.length_squared() * 0.25, 0.0)) * (1.0 if signf(d.y) == doble else -1.0) * signf(d.y)
	if signf(rod.x - m.x) != doble:
		rod = m * 2.0 - rod
	var g := clampf(radio * (0.20 + 0.06 * gen("patas")), 1.0, 4.0)
	var c := (c_base if cercana else c_sombra).lerp(Color.WHITE, golpe)
	var b := c_contorno.lerp(Color.WHITE, golpe)
	ci.draw_line(cad.round(), rod.round(), b, g + 2.0)
	ci.draw_line(rod.round(), p.round(), b, g + 1.0)
	Cuerpo.disco(ci, cad, r * 0.42 + 1.0 if cercana else 1.0, c)
	ci.draw_line(cad.round(), rod.round(), c, g)
	ci.draw_line(rod.round(), p.round(), c, maxf(g - 1.0, 1.0))
	var pw := roundf(g + 2.0)
	ci.draw_rect(Rect2(p.round() + Vector2(-1.0 if cara > 0.0 else -pw + 1.0, -1), Vector2(pw, 2)), b)
	if gen("muelle") > 0 and par == pares() - 1:
		Cuerpo.px(ci, rod - Vector2(1, 1), c_brillo, 2.0)
	if gen("garras") > 0:
		for k in gen("garras"):
			Cuerpo.px(ci, p + Vector2(cara * (g + k) + (0.0 if cara > 0.0 else -1.0), -1.0 + (k % 2)), Color("f4ead2"))


func dibujar(ci: CanvasItem) -> void:
	if gen("alas") > 0:
		_ala(ci, false)
	for k in pares():
		_pata(ci, k, false)
	if gen("joroba") > 0:
		_joroba(ci)
	super.dibujar(ci)
	if gen("escamas") > 0:
		_escamas(ci)
	if gen("lazo") > 0:
		_melena(ci)
	for k in pares():
		_pata(ci, k, true)
	if gen("planeo") > 0:
		_membrana(ci)
	if gen("alas") > 0:
		_ala(ci, true)
	if gen("cuernos") > 0:
		_cuernos(ci)
	if gen("cresta") > 0:
		_cresta(ci)
	if lengua_t > 0.0 and gen("lengua") > 0:
		var b := boca_en()
		var q := b + Vector2(cara, 0) * alcance_lengua() * sin(lengua_t * PI)
		ci.draw_line(b.round(), q.round(), Color("ff7f9a"), 2.0 if radio > 6.0 else 1.0)
		Cuerpo.disco(ci, q, 2.0, Color("ffb3c2"))


func alcance_lengua() -> float:
	return 14.0 * gen("lengua")


func _joroba(ci: CanvasItem) -> void:
	var i := mini(2, torso() - 1)
	var r := radio * (0.45 + 0.14 * gen("joroba"))
	var p := puntos[i] + arriba * radios[i] * 0.75
	Cuerpo.disco(ci, p, r + 1.0, c_contorno)
	Cuerpo.disco(ci, p, r, c_base)
	Cuerpo.disco(ci, p + arriba * r * 0.35, r * 0.5, c_luz)


func _escamas(ci: CanvasItem) -> void:
	for i in range(1, puntos.size()):
		var r := radios[i]
		if r < 2.0:
			continue
		for k in 1 + gen("escamas"):
			var p := puntos[i] + arriba * r * (0.65 - 0.42 * k) + eje * ((k % 2) * paso() * 0.5 - 1.0)
			ci.draw_rect(Rect2(p.round(), Vector2(2, 1)), c_contorno)
			Cuerpo.px(ci, p + Vector2(0, 1), c_luz)


func _melena(ci: CanvasItem) -> void:
	var k := 4 + gen("lazo") * 2
	for j in k:
		var a := lerpf(-2.5, 0.9, float(j) / (k - 1))
		var u := (eje * cos(a) + arriba * -sin(a))
		var o := puntos[0] - dir * radio * 0.45
		var q := o + u * (radio * (1.0 + 0.14 * gen("lazo")) + sin(fase * 0.7 + j) * 0.8)
		Cuerpo.tri(ci, o + u.orthogonal() * radio * 0.35, o - u.orthogonal() * radio * 0.35, q, c_brillo if j % 2 else c_luz)
	Cuerpo.disco(ci, puntos[0] + dir * radio * 0.1, radio * 0.82, c_base)
	_ojos(ci, puntos[0], c_contorno)


func _cuernos(ci: CanvasItem) -> void:
	var t := radio * (0.5 + 0.28 * gen("cuernos")) + 1.0
	for s in 2:
		var o := puntos[0] + arriba * radio * 0.7 + dir * radio * (0.35 - 0.5 * s)
		var m := o + arriba * t * 0.7 + dir * t * 0.1
		var q := o + arriba * t + dir * t * 0.75
		Cuerpo.tri(ci, o - dir * radio * 0.24, o + dir * radio * 0.24, m + arriba, c_contorno)
		Cuerpo.tri(ci, o - dir * radio * 0.16, o + dir * radio * 0.16, m, Color("e9dcc0"))
		Cuerpo.tri(ci, m - dir * 1.0, o + dir * radio * 0.2, q, Color("f7efd9"))


func _cresta(ci: CanvasItem) -> void:
	var k := 2 + gen("cresta")
	var t := radio * (0.65 + 0.2 * gen("cresta")) + 1.0
	for j in k:
		var a := lerpf(0.15, 1.35, float(j) / maxf(k - 1, 1)) + sin(fase * 0.5 + j) * 0.06
		var u := arriba * cos(a) - dir * sin(a)
		var o := puntos[0] + arriba * radio * 0.6 - dir * radio * 0.15
		var q := o + u * t
		Cuerpo.tri(ci, o + u.orthogonal() * 1.5, o - u.orthogonal() * 1.5, q, c_brillo if j % 2 == 0 else c_luz)
		Cuerpo.px(ci, q - Vector2(1, 1), c_brillo, 2.0)


func _membrana(ci: CanvasItem) -> void:
	var a := puntos[0] - dir * radio * 0.3 - arriba * radio * 0.2
	var b := puntos[torso() - 1]
	var abre := maxf(planeando, 0.16)
	var t := radio * (1.2 + 0.35 * gen("planeo")) * abre
	var q := a.lerp(b, 0.65) - arriba * -t * 0.4 * (1.0 + 0.25 * sin(fase * 2.0)) - eje * t * 0.9
	if planeando > 0.1:
		Cuerpo.tri(ci, a + arriba, b, q + arriba, c_contorno)
	Cuerpo.tri(ci, a, b, q, Color(c_luz, 0.92))
	ci.draw_line(a.round(), q.round(), c_brillo, 1.0)


func _ala(ci: CanvasItem, cercana: bool) -> void:
	var i := mini(1, puntos.size() - 1)
	var o := puntos[i] + arriba * radios[i] * 0.4
	var t := radio * (1.3 + 0.45 * gen("alas"))
	var b := sin(fase * 2.2 + (0.0 if cercana else 0.4))
	var q := o + arriba * t * b - eje * t * 0.35
	var w := o - eje * t * 0.75 + arriba * t * b * 0.35
	var c := c_luz if cercana else c_sombra
	Cuerpo.tri(ci, o + eje * radio * 0.4, q + (q - o).normalized(), w, c_contorno)
	Cuerpo.tri(ci, o + eje * radio * 0.3, q, w + eje, c)
	if cercana:
		ci.draw_line(o.round(), q.round(), c_brillo, 1.0)
