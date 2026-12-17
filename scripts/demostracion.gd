class_name Demostracion
extends Control
## Escena chiquita en bucle que enseña qué hace una mutación o un don, con el cuerpo de tu propia especie.
## Lo que se ve apagado es "antes"; lo brillante es "después".

const DURA := 3.4
const CAZADOR := {"seg": 7, "perfil": 0, "tono": 0.02, "tono2": 0.06, "mandibula": 1, "aletas": 1}
const PEZ := {"seg": 4, "perfil": 0, "tono": 0.13, "tono2": 0.16}
const GORDO := {"seg": 5, "perfil": 3, "tono": 0.40, "tono2": 0.28}
const BROTE := Color("d8ff8a")

var que := ""
var yo: Cuerpo
var antes: Cuerpo
var tierra := false
var _pies := {}                       ## En tierra: un Andante por cuerpo
var otros: Array[Cuerpo] = []
var t := 0.0
var u := 0.0                          ## Avance del bucle, de 0 a 1
var _d := 0.0
var _nuevos := {}                     ## Seres que aún no entran a escena en esta vuelta


static func crear(clave: String, genes_antes: Dictionary, genes_despues: Dictionary, tam: Vector2) -> Demostracion:
	var x := Demostracion.new()
	x.que = clave
	x.custom_minimum_size = tam
	x.clip_contents = true
	x.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r := minf(5.0, 30.0 / (0.62 * (int(genes_despues["seg"]) - 1) + 1.0))
	x.tierra = genes_despues.has("pares")
	x.yo = x._cuerpo(genes_despues, r)
	x.antes = x._cuerpo(genes_antes, r)
	_apagar(x.antes)
	match clave:
		"garras", "cuernos", "lazo": x._traer([CAZADOR], r * 1.15)
		"cresta": x._traer([GORDO], r * 0.95)
		"mandibula": x._traer([GORDO], r * 1.1)
		"sombra", "coraza", "espinas", "esporas": x._traer([CAZADOR], r * 1.25)
		"destello", "descarga": x._traer([CAZADOR, CAZADOR], r * 1.05)
		"linterna", "ojos", "remolino": x._traer([PEZ, PEZ, PEZ], 2.5)
	if clave == "lazo":
		x._traer([GORDO, PEZ], r * 0.7)
	return x


## En tierra todos llevan patas.
func _cuerpo(g: Dictionary, r: float) -> Cuerpo:
	if not tierra:
		return Cuerpo.new(g, r)
	var h := g.duplicate()
	h["pares"] = h.get("pares", 2)
	return CuerpoTierra.new(h, r)


static func _apagar(c: Cuerpo) -> void:
	c.c_contorno = c.c_contorno.lerp(Color("0a1a33"), 0.4)
	c.c_sombra = c.c_sombra.lerp(Color("16305a"), 0.75)
	c.c_base = c.c_base.lerp(Color("24487a"), 0.75)
	c.c_luz = c.c_luz.lerp(Color("3a6496"), 0.75)
	c.c_brillo = c.c_brillo.lerp(Color("3a6496"), 0.7)


func _traer(genes: Array, r: float) -> void:
	for g in genes:
		otros.append(_cuerpo(g, r))


func _ready() -> void:
	_empezar()


func _empezar() -> void:
	u = 0.0
	_d = 0.0
	for c: Cuerpo in [yo, antes] + otros:
		c.colocar(size * 0.5, Vector2.RIGHT)
		_nuevos[c] = true


func _process(delta: float) -> void:
	_d = delta
	t += delta
	u += delta / DURA
	if u >= 1.0:
		_empezar()
	queue_redraw()


# --- Ayudas ---
## 0 antes de a, 1 después de b, suave en medio.
func _tramo(a: float, b: float) -> float:
	return smoothstep(a, b, u)


func _ser(c: Cuerpo, p: Vector2, d := Vector2.RIGHT, rap := 30.0) -> void:
	if tierra:
		_anda(c, p.x, size.y - 12.0, 0.0, 1.0 if d.x >= 0.0 else -1.0)
		return
	if _nuevos.erase(c):
		c.lado = 1.0 if d.x >= 0.0 else -1.0
		c.colocar(p, d)
	c.mover(p, d, _d, rap)
	c.dibujar(self)


## Un ser de tierra parado en `y`; `alto` es cuánto va en el aire.
func _anda(c: CuerpoTierra, x: float, y: float, alto := 0.0, cara := 1.0) -> void:
	var a: Andante = _pies.get(c)
	if a == null:
		a = Andante.new()
		_pies[c] = a
	var entra: bool = _nuevos.erase(c)
	var v := 0.0 if entra or _d <= 0.0 else (x - a.pie.x) / _d
	var vy := 0.0 if entra or _d <= 0.0 else (y - alto - a.pie.y) / _d
	a.pie = Vector2(x, y - alto)
	a.v = Vector2(clampf(v, -160.0, 160.0), clampf(vy, -200.0, 200.0))
	a.cara = cara
	a.en_suelo = alto < 1.0
	if entra:
		c.parar(a, null)
	c.andar(a, null, _d)
	c.dibujar(self)


func _estallido(p: Vector2, u0: float, c: Color, r := 16.0) -> void:
	var k := (u - u0) / 0.16
	if k < 0.0 or k > 1.0:
		return
	for i in 10:
		Cuerpo.px(self, p + Vector2.from_angle(i * 0.63 + 0.3) * r * sqrt(k) * (0.6 + 0.4 * (i % 3) / 2.0), Color(c, 1.0 - k), 2.0)


func _aro(p: Vector2, r: float, c: Color, salto := 2) -> void:
	var n := maxi(int(r * 3.0), 8)
	for i in range(0, n, salto):
		Cuerpo.px(self, p + Vector2.from_angle(TAU * i / n + t * 0.3) * r, c)


## Barra de abajo. `extra` marca la parte que se gana o que se salva.
func _barra(lleno: float, extra: float, c: Color, ce: Color, ancho := 46.0) -> void:
	var p := Vector2(roundf((size.x - ancho) * 0.5), size.y - 8.0)
	draw_rect(Rect2(p - Vector2.ONE, Vector2(ancho + 2, 6)), Interfaz.NOCHE)
	draw_rect(Rect2(p, Vector2(ancho, 4)), Color("1b2546"))
	draw_rect(Rect2(p, Vector2(roundf(ancho * lleno), 4)), c)
	if extra > 0.0:
		draw_rect(Rect2(p + Vector2(roundf(ancho * lleno), 0), Vector2(roundf(ancho * extra), 4)), ce)


func _estrellas(p: Vector2) -> void:
	for k in 3:
		Cuerpo.px(self, p + Vector2(0, -9) + Vector2.from_angle(t * 5.0 + k * TAU / 3.0) * Vector2(7, 2), Color("fff3b0"), 2.0)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("0a1a33"))
	if tierra:
		draw_rect(Rect2(Vector2.ZERO, size), Color("1a2c52"))
		draw_rect(Rect2(0, size.y * 0.45, size.x, size.y), Color("24406a"))
		_piso(0.0, size.x, size.y - 12.0)
	for i in 8 if not tierra else 0:
		Cuerpo.px(self, Vector2(fposmod(i * 37.0 - t * (4.0 + i % 3 * 2.0), size.x), fposmod(i * 23.0 + 5.0, size.y)), Color("2b5a7a"))
	if has_method("_" + que):
		call("_" + que)
	else:
		_ser(yo, size * 0.5 + Vector2(yo.largo() * 0.4, 0))


# --- Mutaciones ---
func _mandibula() -> void:
	var y := size.y * 0.5
	var presa := Vector2(size.x * 0.76, y)
	var x := lerpf(size.x * 0.42, presa.x - yo.radio * 2.4, _tramo(0.3, 0.45))
	if u < 0.45:
		_ser(otros[0], presa + Vector2(_tramo(0.25, 0.45) * 3.0, sin(t * 3.0)), Vector2.RIGHT, 20.0)
	yo.boca = _tramo(0.15, 0.35) * (1.0 - _tramo(0.45, 0.5))
	_ser(yo, Vector2(x, y), Vector2.RIGHT, 60.0 if u > 0.3 and u < 0.45 else 25.0)
	_estallido(presa, 0.45, otros[0].c_luz)


func _tentaculos() -> void:
	var p := Vector2(size.x * 0.44, size.y * 0.42)
	_ser(yo, p)
	for i in 4:
		var o := Vector2(size.x * (0.72 + 0.07 * (i % 3)), size.y * (0.2 + 0.2 * i))
		var k := _tramo(0.15 + i * 0.13, 0.33 + i * 0.13)
		if k < 1.0:
			var q := o.lerp(yo.boca_en(), k * k)
			if k > 0.0:
				draw_line((p + Vector2(yo.radio, 1)).round(), q.round(), yo.c_base, 1.0)
			Cuerpo.px(self, q, BROTE, 2.0)


func _filtros() -> void:
	_ser(yo, Vector2(size.x * 0.46, size.y * 0.42))
	var comidos := 0
	for i in 3:
		var k := clampf((u - 0.08 - i * 0.2) / 0.22, 0.0, 1.0)
		if k < 1.0:
			Cuerpo.disco(self, Vector2(size.x + 8, size.y * 0.42).lerp(yo.boca_en(), k), 1.5, BROTE)
		else:
			comidos += 1
	_barra(0.18 * comidos, 0.08 * comidos, Color("3c8f86"), Interfaz.ACENTO)


func _simbiontes() -> void:
	var p := Vector2(size.x * 0.5 + yo.largo() * 0.35, size.y * 0.42)
	_ser(yo, p)
	for i in 5:
		var k := fposmod(t * 0.7 + i * 0.2, 1.0)
		Cuerpo.px(self, p + Vector2(-i * 6.0 + 4.0, -3.0 - k * 13.0), Color(0.62, 1.0, 0.45, 1.0 - k), 2.0)
	_barra(0.35, 0.5 * _tramo(0.1, 0.85), Color("ffe08a"), Color("9dff72"))


func _carrera(x_antes: float, x_yo: float, v_antes: float, v_yo: float) -> void:
	_ser(antes, Vector2(x_antes, size.y * 0.27), Vector2.RIGHT, v_antes)
	_ser(yo, Vector2(x_yo, size.y * 0.72), Vector2.RIGHT, v_yo)


func _aletas() -> void:
	var k := clampf(u / 0.85, 0.0, 1.0)
	_carrera(lerpf(12.0, size.x * 0.66, k), lerpf(12.0, size.x * 0.94, k), 40.0, 65.0)


func _cola() -> void:
	var a := clampf((u - 0.1) / 0.28, 0.0, 1.0)
	var b := clampf((u - 0.1) / 0.55, 0.0, 1.0)
	var x1 := lerpf(size.x * 0.34, size.x * 0.58, a)
	var x2 := lerpf(size.x * 0.34, size.x * 0.92, b)
	for i in 5:
		var s := fposmod(t * 3.0 + i * 0.2, 1.0)
		if a > 0.0 and a < 1.0:
			Cuerpo.px(self, Vector2(x1 - antes.largo() - s * 14.0, size.y * 0.27 + (i - 2) * 2.0), Color(0.5, 0.7, 0.9, 0.7 - 0.7 * s))
		if b > 0.0 and b < 1.0:
			Cuerpo.px(self, Vector2(x2 - yo.largo() - s * 18.0, size.y * 0.72 + (i - 2) * 2.0), Color(0.8, 1, 1, 1.0 - s), 2.0)
	_carrera(x1, x2, 90.0 if a > 0.0 and a < 1.0 else 12.0, 90.0 if b > 0.0 and b < 1.0 else 12.0)


func _sombra() -> void:
	var p := Vector2(size.x * 0.5 + yo.largo() * 0.4, size.y * 0.8)
	var h := Vector2(lerpf(size.x + 30.0, -20.0, u), size.y * 0.24)
	_aro(h, size.y * 0.72, Color(1.0, 0.45, 0.45, 0.28), 5)          # Hasta dónde veía antes
	_aro(h, size.y * 0.40, Color("ff6b6b"))
	_ser(otros[0], h, Vector2.LEFT, 35.0)
	_ser(yo, p, Vector2.RIGHT, 12.0)


func _ataque(p: Vector2, rebote: float) -> void:
	var lejos := Vector2(size.x + 26.0, p.y)
	var junto := p + Vector2(yo.radio + otros[0].radio * 1.6, 0)
	var q := lejos.lerp(junto, _tramo(0.12, 0.36)) + Vector2(rebote * _tramo(0.37, 0.55), 0)
	otros[0].boca = 1.0 if u < 0.36 else 0.3
	_ser(otros[0], q, Vector2.LEFT, 50.0)


func _espinas() -> void:
	var p := Vector2(size.x * 0.45, size.y * 0.5)
	if u > 0.36 and u < 0.40:
		otros[0].golpe = 1.0
	_ser(yo, p)
	_ataque(p, 34.0)
	_estallido(p + Vector2(yo.radio * 2.2, 0), 0.36, Color("ff6b6b"), 18.0)


func _coraza() -> void:
	var p := Vector2(size.x * 0.45, size.y * 0.42)
	_ser(yo, p)
	_ataque(p, 14.0)
	_estallido(p + Vector2(yo.radio * 1.8, 0), 0.36, Color("f4ead2"), 12.0)
	var niv := yo.gen("coraza")
	var k := _tramo(0.36, 0.48)
	_barra(1.0 - 0.5 * k, 0.5 * 0.22 * niv * k, Color("ffe08a"), Color.WHITE)


func _corazon() -> void:
	_ser(yo, Vector2(size.x * 0.5 + yo.largo() * 0.35, size.y * 0.42))
	var k := _tramo(0.25, 0.5)
	var ancho := roundf(lerpf(40.0, 60.0, k))
	_barra(40.0 / ancho if k < 1.0 else lerpf(0.667, 1.0, _tramo(0.5, 0.75)), 0.0, Color("ffe08a"), Color.WHITE, ancho)
	_estallido(Vector2(size.x * 0.5, size.y - 6.0), 0.46, Color("ff6b7d"), 30.0)


func _ojos() -> void:
	var p := Vector2(size.x * 0.40, size.y * 0.5)
	var r := lerpf(size.y * 0.30, size.y * 0.86, _tramo(0.35, 0.5))
	draw_rect(Rect2(Vector2.ZERO, size), Color("050711"))
	Cuerpo.disco(self, p, minf(r, 39.0), Color("123a52"))
	Cuerpo.disco(self, p, minf(r, 39.0) * 0.7, Color("1a5266"))
	var lugares := [Vector2(0.72, 0.28), Vector2(0.78, 0.66), Vector2(0.64, 0.86)]
	for i in 3:
		var q: Vector2 = lugares[i] * size
		if q.distance_to(p) < r + 4.0:
			_ser(otros[i], q + Vector2(0, sin(t * 2.0 + i)), Vector2.LEFT, 15.0)
		else:
			_nuevos[otros[i]] = true
			Cuerpo.px(self, q, Color("27304a"), 2.0)
	_ser(yo, p, Vector2.RIGHT, 15.0)


func _linterna() -> void:
	var p := Vector2(size.x * 0.42, size.y * 0.58)
	for i in 3:
		var a := 0.1 + i * 0.22
		var k := _tramo(a, a + 0.3)
		if k < 1.0:
			var o := Vector2(size.x * 0.95, size.y * (0.2 + 0.3 * i))
			var q := o.lerp(yo.boca_en(), k)
			_ser(otros[i], q, (yo.boca_en() - o).normalized(), 30.0)
		_estallido(yo.boca_en(), a + 0.3, otros[i].c_luz, 8.0)
	yo.boca = 0.5 + 0.5 * sin(t * 5.0)
	_ser(yo, p, Vector2.RIGHT, 12.0)
	Cuerpo.halo(self, yo._punta_linterna(), 10.0, Color(yo.c_brillo, 0.35 + 0.15 * sin(t * 4.0)))


# --- Solo en tierra ---
func _piso(x0: float, x1: float, y: float, grueso := 40.0) -> void:
	draw_rect(Rect2(x0, y, x1 - x0, minf(grueso, size.y - y)), Color("152c3a"))
	draw_rect(Rect2(x0, y, x1 - x0, 1), Color("5fc2a8"))


func _patas() -> void:
	var y1 := size.y * 0.46
	_piso(0, size.x, y1, 3.0)
	var k := clampf(u / 0.85, 0.0, 1.0)
	_anda(antes, lerpf(12.0, size.x * 0.64, k), y1)
	_anda(yo, lerpf(12.0, size.x * 0.92, k), size.y - 12.0)


func _muelle() -> void:
	var y := size.y - 12.0
	var k := clampf((u - 0.15) / 0.45, 0.0, 1.0)
	var salto1 := 4.0 * k * (1.0 - k) * 7.0
	_piso(size.x * 0.66, size.x * 0.96, y - 12.0, 4.0)
	_anda(antes, size.x * 0.26, y, salto1)
	var x := lerpf(size.x * 0.52, size.x * 0.83, smoothstep(0.1, 0.9, k))
	var alto := 4.0 * k * (1.0 - k) * 13.0 + 12.0 * smoothstep(0.5, 1.0, k)
	if k >= 1.0:
		_anda(yo, x, y - 12.0)
	else:
		_anda(yo, x, y, maxf(alto, 0.0))


func _planeo() -> void:
	var y := size.y * 0.42
	draw_rect(Rect2(0, size.y - 12.0, size.x, 12.0), Color("1a2c52").darkened(0.45))
	_piso(0, size.x * 0.24, y)
	_piso(size.x * 0.80, size.x, y + 10.0)
	var k := clampf((u - 0.12) / 0.62, 0.0, 1.0)
	var x := lerpf(size.x * 0.18, size.x * 0.90, k)
	var c := yo as CuerpoTierra
	c.planeando = 1.0 if k > 0.12 and k < 1.0 else 0.0
	var k2 := clampf((u - 0.12) / 0.34, 0.0, 1.0)
	if k2 < 1.0:
		_anda(antes, lerpf(size.x * 0.10, size.x * 0.46, k2), y, 4.0 * 9.0 * k2 * (1.0 - k2) - 46.0 * k2 * k2 if k2 > 0.0 else 0.0)
	_anda(yo, x, y, 0.0 if k <= 0.0 else (4.0 * 13.0 * k * (1.0 - k) - 10.0 * k if k < 1.0 else -10.0))


func _embiste(a: float, empuja: float) -> Vector2:
	var y := size.y - 12.0
	var x := size.x * 0.34 + 13.0 * _tramo(a, a + 0.06) * (1.0 - _tramo(a + 0.08, a + 0.2))
	var q := size.x * 0.68 + empuja * _tramo(a + 0.06, a + 0.22)
	yo.boca = 1.0 if u > a - 0.08 and u < a + 0.08 else 0.0
	if u > a + 0.06 and u < a + 0.10:
		otros[0].golpe = 1.0
	_anda(yo, x, y)
	_anda(otros[0], q, y, 0.0, -1.0)
	return Vector2(q, y - 12.0)


func _garras() -> void:
	var p := _embiste(0.3, 5.0)
	_estallido(p, 0.36, Color("f4ead2"))
	var k := _tramo(0.36, 0.42)
	_barra(1.0 - 0.62 * k, 0.0, Color("ff5a5a"), Color.WHITE)
	var w := roundf(46.0 * 0.30 * k)
	draw_rect(Rect2(Vector2(roundf((size.x - 46.0) * 0.5) + roundf(46.0 * (1.0 - 0.62 * k)), size.y - 8.0), Vector2(w, 4)), Color.WHITE)


func _cuernos() -> void:
	var p := _embiste(0.28, 17.0)
	_estallido(p, 0.34, Color("f7efd9"), 18.0)
	if u > 0.44:
		_estrellas(p + Vector2(0, 2))


func _lengua() -> void:
	var y := size.y - 12.0
	var c := yo as CuerpoTierra
	_anda(yo, size.x * 0.34, y)
	for i in 2:
		var a := 0.2 + 0.38 * i
		var fruta := Vector2(size.x * (0.74 + 0.08 * i), y - 12.0)
		var ida := _tramo(a, a + 0.08)
		var vuelta := _tramo(a + 0.09, a + 0.2)
		var b := c.boca_en()
		if ida > 0.0 and vuelta < 1.0:
			var q := b.lerp(fruta, ida * (1.0 - vuelta))
			draw_line(b.round(), q.round(), Color("ff7f9a"), 2.0)
			if vuelta > 0.0:
				Cuerpo.disco(self, q, 2.0, BROTE)
		if vuelta <= 0.0:
			Cuerpo.disco(self, fruta, 2.0, BROTE)


func _sol() -> void:
	Cuerpo.disco(self, Vector2(size.x - 12.0, 9.0), 5.0, Color("ffd98a"))


func _escamas() -> void:
	_sol()
	var y1 := size.y * 0.46
	_piso(0, size.x, y1, 3.0)
	_anda(antes, size.x * 0.32, y1)
	_anda(yo, size.x * 0.32, size.y - 12.0)
	for i in 2:
		var p := Vector2(size.x * 0.52, (y1 if i == 0 else size.y - 12.0) - 10.0)
		draw_rect(Rect2(p - Vector2.ONE, Vector2(34, 6)), Interfaz.NOCHE)
		draw_rect(Rect2(p, Vector2(roundf(32.0 * (1.0 - u * (0.95 if i == 0 else 0.5))), 4)), Color("4a78a8") if i == 0 else Color("5fb8ff"))


func _joroba() -> void:
	_sol()
	_anda(yo, size.x * 0.5 + yo.largo() * 0.2, size.y - 12.0)
	var k := _tramo(0.2, 0.45)
	var ancho := roundf(lerpf(38.0, 58.0, k))
	_barra(38.0 / ancho if k < 1.0 else lerpf(0.655, 1.0, _tramo(0.45, 0.7)), 0.0, Color("5fb8ff"), Color.WHITE, ancho)


func _cresta() -> void:
	var y := size.y - 12.0
	_anda(yo, size.x * 0.32, y)
	var k := _tramo(0.75, 0.95)
	_anda(otros[0], size.x * 0.74 - 12.0 * k, y, 0.0, -1.0)
	for i in 3:
		var s := (u - 0.1 - 0.2 * i) / 0.25
		if s > 0.0 and s < 1.0:
			_aro(yo.boca_en(), 4.0 + s * size.x * 0.4, Color(yo.c_brillo, 1.0 - s), 2)
	yo.boca = 1.0 if fposmod(u - 0.1, 0.2) < 0.08 and u > 0.1 and u < 0.6 else 0.0
	var p := Vector2(size.x * 0.74 - 12.0 * k, y - 27.0)
	var n := int(clampf((u - 0.12) / 0.2 + 1.0, 0.0, 3.0)) if u > 0.2 else 0
	if n < 3:
		for j in 3:
			Cuerpo.px(self, p + Vector2(j * 4 - 5, 2), Color("ffa8e0") if j < n else Color("33405f"), 2.0)
	else:
		draw_rect(Rect2((p + Vector2(-2, -1)).round(), Vector2(2, 3)), Color("ffa8e0"))
		draw_rect(Rect2((p + Vector2(1, -1)).round(), Vector2(2, 3)), Color("ffa8e0"))
		draw_rect(Rect2((p + Vector2(-1, 0)).round(), Vector2(3, 3)), Color("ffa8e0"))


func _lazo() -> void:
	var y := size.y - 12.0
	var k := _tramo(0.3, 0.42) * (1.0 - _tramo(0.5, 0.65))
	_anda(otros[0], size.x * 0.84 + 8.0 * _tramo(0.42, 0.55), y, 0.0, -1.0)
	_anda(otros[1], size.x * 0.22 + size.x * 0.36 * k, y)
	_anda(otros[2], size.x * 0.10 + size.x * 0.36 * _tramo(0.36, 0.48) * (1.0 - _tramo(0.56, 0.7)), y)
	_anda(yo, size.x * 0.46, y)
	if u > 0.42 and u < 0.5:
		otros[0].golpe = 1.0
	_estallido(Vector2(size.x * 0.82, y - 10.0), 0.42, Color("ffa8e0"), 16.0)


# --- Dones ---
func _cercan(k: float) -> void:
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		var q := size * 0.5 + Vector2(s * lerpf(size.x * 0.62, size.x * 0.27, k), s * 4.0)
		_ser(otros[i], q, Vector2(-s, 0), 45.0 if k < 1.0 else 0.0)


func _onda(u0: float, c: Color) -> void:
	var k := (u - u0) / 0.2
	if k > 0.0 and k < 1.0:
		_aro(size * 0.5, k * size.x * 0.5, Color(c, 1.0 - k), 1)
		_aro(size * 0.5, k * size.x * 0.5 - 2.0, Color(c, 0.6 - 0.6 * k), 1)


func _destello() -> void:
	_cercan(_tramo(0.0, 0.32))
	if u > 0.36:
		for i in 2:
			_estrellas(otros[i].puntos[0])
	var sale := _tramo(0.55, 0.9)
	_ser(yo, size * 0.5 + Vector2(yo.largo() * 0.3, -sale * size.y * 0.8), Vector2.RIGHT.rotated(-1.2 * minf(sale * 4.0, 1.0)), 20.0 + 50.0 * sale)
	_onda(0.32, Datos.DONES["destello"]["color"])


func _esporas() -> void:
	var p := size * 0.5 + Vector2(yo.largo() * 0.3, size.y * 0.12)
	_ser(yo, p, Vector2.RIGHT, 10.0)
	_ser(otros[0], Vector2(lerpf(size.x + 24.0, -30.0, u), size.y * 0.26 + 4.0 * sin(u * 9.0)), Vector2.LEFT, 35.0)
	var k := _tramo(0.1, 0.22) * (1.0 - _tramo(0.85, 1.0))
	for i in 10:
		Cuerpo.disco(self, size * 0.5 + Vector2(0, size.y * 0.12) + Vector2.from_angle(i * 0.7 + t * 0.6) * Vector2(17, 8) * k, 7.0 * k + 0.5, Color(Datos.DONES["esporas"]["color"], 0.28 * k))


func _remolino() -> void:
	var p := size * 0.5
	for i in 26:
		var s := fposmod(i / 26.0 - t * 0.5, 1.0)
		Cuerpo.px(self, p + Vector2.from_angle(s * 9.0 + t) * s * size.x * 0.45 * Vector2(1, 0.6), Color(Datos.DONES["remolino"]["color"], 0.7 * _tramo(0.08, 0.2) * (1.0 - s)), 2.0)
	for i in 3:
		var k := _tramo(0.15, 0.55 + i * 0.12)
		if k < 1.0:
			var a := i * 2.1 + k * 5.0
			_ser(otros[i], p + Vector2.from_angle(a) * Vector2(1, 0.6) * lerpf(size.x * 0.4, 5.0, k), Vector2.from_angle(a + 1.9), 40.0)
		_estallido(p, 0.55 + i * 0.12, otros[i].c_luz, 9.0)
	_ser(yo, p + Vector2(yo.largo() * 0.3, 0), Vector2.RIGHT, 12.0)


func _descarga() -> void:
	if u < 0.40:
		_cercan(_tramo(0.0, 0.32))
	_ser(yo, size * 0.5 + Vector2(yo.largo() * 0.3, 0), Vector2.RIGHT, 12.0)
	var c: Color = Datos.DONES["descarga"]["color"]
	if u > 0.32 and u < 0.44:
		for i in 2:
			var ant := size * 0.5
			for s in range(1, 6):
				var q := size * 0.5 + Vector2((1.0 if i == 0 else -1.0) * size.x * 0.27 * s / 5.0, randf_range(-5, 5))
				draw_line(ant.round(), q.round(), c, 1.0)
				ant = q
	_onda(0.32, c)
	for s in [1.0, -1.0]:
		_estallido(size * 0.5 + Vector2(s * size.x * 0.27, s * 4.0), 0.40, Color("ff8f6b"), 18.0)
