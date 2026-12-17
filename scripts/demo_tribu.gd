class_name DemoTribu
extends Control
## Escena en bucle que enseña qué hace una tradición. Lo apagado es "antes"; lo brillante, "después".

const DURA := 3.6
var que := ""
var t := 0.0
var u := 0.0
var _d := 0.0
var _seres := {}
var _tex := {}


static func crear(clave: String, tam: Vector2) -> DemoTribu:
	var x := DemoTribu.new()
	x.que = clave
	x.custom_minimum_size = tam
	x.clip_contents = true
	x.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for n in ["arbol_0", "arbusto", "roca_0", "huerto_0", "huerto_1", "huerto_2", "choza", "torre", "circulo"]:
		x._tex[n] = load("res://arte/aldea/%s.png" % n)
	return x


func _process(delta: float) -> void:
	_d = delta
	t += delta
	u += delta / DURA
	if u >= 1.0:
		u = 0.0
		_seres.clear()
	queue_redraw()


func _tramo(a: float, b: float) -> float:
	return smoothstep(a, b, u)


## Un aldeano que va a `p`. `id` lo distingue de los demás de la escena.
func _ser(id: String, p: Vector2, d := Vector2.ZERO, h := "", apagado := false, genes := {}) -> CuerpoArriba:
	var c: CuerpoArriba = _seres.get(id)
	if c == null:
		c = CuerpoArriba.new(CuerpoArriba.simple(genes if not genes.is_empty() else Especie.genes), 4.0)
		if apagado:
			Demostracion._apagar(c)
		c.poner(p, d if d != Vector2.ZERO else Vector2.RIGHT)
		c.set_meta("p", p)
		_seres[id] = c
	var v: Vector2 = p - c.get_meta("p")
	c.set_meta("p", p)
	c.herramienta = h
	c.andar(p, v if v.length() > 0.05 else d, _d, v.length() / maxf(_d, 0.001))
	c.dibujar(self)
	return c


func _sprite(n: String, p: Vector2, c := Color.WHITE) -> void:
	var x: Texture2D = _tex[n]
	draw_texture(x, (p - x.get_size() * 0.5).round(), c)


func _barra(p: Vector2, lleno: float, extra: float, c: Color, ce: Color, ancho := 30.0) -> void:
	draw_rect(Rect2((p - Vector2.ONE).round(), Vector2(ancho + 2, 5)), Interfaz.NOCHE)
	draw_rect(Rect2(p.round(), Vector2(ancho, 3)), Color("1b2546"))
	draw_rect(Rect2(p.round(), Vector2(roundf(ancho * lleno), 3)), c)
	draw_rect(Rect2((p + Vector2(roundf(ancho * lleno), 0)).round(), Vector2(roundf(ancho * extra), 3)), ce)


func _fuego(p: Vector2, f := 1.0) -> void:
	for i in 3:
		var h := (7.0 + 3.0 * sin(t * 9.0 + i * 2.0)) * f
		Cuerpo.tri(self, p + Vector2(i * 3 - 6, 1), p + Vector2(i * 3, 1), p + Vector2(i * 3 - 3, -h), Color("ff7a3d"))
		Cuerpo.tri(self, p + Vector2(i * 3 - 5, 1), p + Vector2(i * 3 - 1, 1), p + Vector2(i * 3 - 3, -h * 0.6), Color("ffd166"))
	draw_rect(Rect2((p + Vector2(-6, 1)).round(), Vector2(12, 2)), Color("6d4a3a"))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("2f6b52"))
	for i in 12:
		Cuerpo.px(self, Vector2(fposmod(i * 37.0, size.x), fposmod(i * 23.0 + 5.0, size.y)), Color("4a9468"))
	call("_" + que)


func _ida_vuelta() -> float:
	return _tramo(0.05, 0.35) * (1.0 - _tramo(0.48, 0.88))


func _cestas() -> void:
	_sprite("arbusto", Vector2(size.x - 12, 18))
	_sprite("arbusto", Vector2(size.x - 12, 42))
	var k := _ida_vuelta()
	for i in 2:
		var c := _ser("a%d" % i, Vector2(lerpf(14.0, size.x - 28.0, k), 16.0 + 24.0 * i), Vector2.RIGHT, "canasta", i == 0)
		if u > 0.42 and u < 0.9:
			for j in 2 if i == 0 else 4:
				Cuerpo.px(self, c.puntos[1] + Vector2(-4 + j * 3, -8 - (j % 2) * 2), Color("ff7fa8"), 3.0)


func _riego() -> void:
	_sprite("huerto_%d" % clampi(int(u * 2.0), 0, 2), Vector2(23, 28), Color(0.6, 0.65, 0.8))
	_sprite("huerto_%d" % clampi(int(u * 4.5), 0, 2), Vector2(size.x - 23, 28))
	for i in 6:
		var s := fposmod(t * 1.4 + i * 0.17, 1.0)
		Cuerpo.px(self, Vector2(size.x - 42 + i * 7.5, 6 + s * 30.0), Color(0.5, 0.85, 1.0, 1.0 - s), 2.0)


func _hachas() -> void:
	for i in 2:
		var y := 18.0 + 24.0 * i
		var f := 1.0 if i == 0 else 1.9
		_sprite("roca_0", Vector2(size.x * 0.62, y), Color.WHITE if i else Color(0.6, 0.65, 0.8))
		var c := _ser("a%d" % i, Vector2(size.x * 0.40, y), Vector2.RIGHT, "pico", i == 0)
		c.trabajo = fposmod(t * f, 1.0)
		_barra(Vector2(size.x - 24, y - 1), minf(u * (0.5 if i == 0 else 0.95), 1.0), 0.0, Color("6d7fa8") if i == 0 else Color("b4e0ff"), Color.WHITE, 18.0)


func _senderos() -> void:
	draw_rect(Rect2(0, 36, size.x, 9), Color("a8895c"))
	draw_rect(Rect2(0, 37, size.x, 7), Color("bd9d6c"))
	_ser("a", Vector2(lerpf(8.0, size.x * 0.62, u), 15), Vector2.RIGHT, "", true)
	_ser("b", Vector2(lerpf(8.0, size.x * 0.92, u), 40), Vector2.RIGHT)


func _rival(x: float, y: float) -> CuerpoArriba:
	return _ser("r", Vector2(x, y), Vector2.LEFT, "", false, Datos.FAUNA_TIERRA[0][4]["genes"])


func _lanzas() -> void:
	var k := _tramo(0.15, 0.3)
	var c := _ser("a", Vector2(lerpf(20.0, size.x * 0.42, k), 26), Vector2.RIGHT, "lanza")
	var toque := u > 0.34 and u < 0.40 or u > 0.55 and u < 0.61
	c.trabajo = 0.25 if toque else 0.0
	draw_line((c.puntos[0] + Vector2(2, 4)).round(), (c.puntos[0] + Vector2(17 + (4 if toque else 0), 4)).round(), Color("ffe6b0"), 1.0)
	var r := _rival(size.x * 0.70 + 4.0 * _tramo(0.34, 0.5), 28)
	if toque:
		r.golpe = 1.0
	var q := _tramo(0.34, 0.38) * 0.45 + _tramo(0.55, 0.59) * 0.45
	_barra(Vector2(size.x * 0.58, 44), 1.0 - q, 0.0, Color("ff5a5a"), Color.WHITE)


func _pieles() -> void:
	var k := _tramo(0.15, 0.32) * (1.0 - _tramo(0.42, 0.6))
	var c := _ser("a", Vector2(size.x * 0.34, 24), Vector2.RIGHT, "lanza")
	Cuerpo.disco(self, c.puntos[1], 3.5, Color("8a5a40"))
	Cuerpo.disco(self, c.puntos[1], 2.0, Color("d9a878"))
	_rival(lerpf(size.x + 8.0, size.x * 0.58, k), 24)
	if u > 0.34 and u < 0.38:
		c.golpe = 1.0
	var q := _tramo(0.34, 0.42)
	_barra(Vector2(size.x * 0.20, 44), 1.0 - 0.5 * q, 0.22 * q, Color("8dff7a"), Color.WHITE)


func _notas(p: Vector2, n: int, c: Color) -> void:
	for i in n:
		var s := fposmod(t * 0.6 + i / float(n), 1.0)
		var q := p + Vector2(s * size.x * 0.4, sin(s * 7.0 + i) * 5.0 - 6.0)
		draw_rect(Rect2(q.round(), Vector2(1, 4)), Color(c, 1.0 - s))
		draw_rect(Rect2((q + Vector2(-2, 3)).round(), Vector2(3, 2)), Color(c, 1.0 - s))


func _tambores() -> void:
	for i in 2:
		var c := _ser("a%d" % i, Vector2(18, 16 + i * 20), Vector2.RIGHT, "tambor")
		c.baile = 1.0
		c.trabajo = fposmod(t * 2.0, 1.0)
	_notas(Vector2(28, 28), 5, Color("ffa8e0"))
	_ser("v", Vector2(size.x * 0.80, 24), Vector2.LEFT, "", false, Datos.FAUNA_TIERRA[0][2]["genes"]).baile = _tramo(0.4, 0.6)
	_barra(Vector2(size.x * 0.62, 44), u * 0.6, u * 0.35, Color("a86a90"), Color("ffa8e0"))


func _cuentos() -> void:
	_fuego(size * 0.5 + Vector2(0, 4))
	for i in 5:
		var a := TAU * i / 5.0 + 0.5
		_ser("a%d" % i, size * 0.5 + Vector2(cos(a) * 26.0, sin(a) * 17.0), -Vector2.from_angle(a)).baile = 0.7
	Interfaz.icono(self, Vector2(size.x * 0.5 - 4, 3 + sin(t * 2.0)), "cara")


func _manos() -> void:
	var h := _tramo(0.1, 0.8)
	var x: Texture2D = _tex["choza"]
	var p := Vector2(size.x * 0.5 - 18, 12)
	draw_rect(Rect2(p + Vector2(2, 26), Vector2(32, 7)), Color("4a3040"))
	draw_texture_rect_region(x, Rect2(p + Vector2(0, roundf(34 * (1.0 - h))), Vector2(36, roundf(34 * h))), Rect2(0, roundf(34 * (1.0 - h)), 36, roundf(34 * h)))
	for s in [-1.0, 1.0]:
		_ser("a%d" % int(s), Vector2(size.x * 0.5 + s * 27.0, 36), Vector2(-s, 0), "hacha").trabajo = fposmod(t * 2.0, 1.0)
	Interfaz.icono(self, Vector2(4, 4), "madera")
	draw_rect(Rect2(14, 7, 5, 1), Color("8dff7a"))


func _cunas() -> void:
	_sprite("choza", Vector2(size.x * 0.28, 26))
	for i in 3:
		var a := 0.12 + 0.25 * i
		if u > a:
			var k := _tramo(a, a + 0.3)
			_ser("c%d" % i, Vector2(size.x * 0.28, 38).lerp(Vector2(size.x * (0.60 + 0.15 * i), 18.0 + 14.0 * (i % 2)), k), Vector2.DOWN)


func _vigias() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("101a38"))
	var p := Vector2(size.x * 0.28, 30)
	var r := lerpf(20.0, 38.0, _tramo(0.2, 0.4))
	Cuerpo.disco(self, p, r, Color("24503f"))
	Cuerpo.disco(self, p, r * 0.75, Color("2f6b52"))
	_sprite("torre", p - Vector2(0, 8))
	var e := _rival(size.x * 0.84, 34)
	var k := fposmod((u - 0.45) / 0.2, 1.0)
	if u > 0.45:
		Cuerpo.px(self, (p - Vector2(0, 18)).lerp(Vector2(size.x * 0.80, 34), k), Color("ffe08a"), 3.0)
		if k > 0.9:
			e.golpe = 1.0


func _trueque() -> void:
	var k := _tramo(0.1, 0.4)
	var c := _ser("a", Vector2(lerpf(14.0, size.x * 0.42, k), 26), Vector2.RIGHT)
	_ser("v", Vector2(size.x * 0.76, 26), Vector2.LEFT, "", false, Datos.FAUNA_TIERRA[0][1]["genes"]).baile = _tramo(0.5, 0.6)
	var m := _tramo(0.45, 0.6)
	var p := (c.puntos[0] + Vector2(4, -9)).lerp(Vector2(size.x * 0.76 - 4, 10), m)
	Interfaz.icono(self, p, "comida")
	if u > 0.62:
		for i in 3:
			Interfaz.icono(self, Vector2(size.x * 0.60 + i * 10, 40 - 4.0 * _tramo(0.62, 0.8)), "corazon")
