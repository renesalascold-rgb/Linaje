class_name DemoEspacio
extends Control
## Animaciones cortas que muestran lo que hace cada parte de la nave y cada edificio de una colonia.

const D := preload("res://scripts/datos_espacio.gd")

var cual := "casco"
var nivel := 1                        ## El que se va a tener
var _t := 0.0
var _n: CuerpoNave


static func crear(que: String, tam: Vector2, n := 1) -> DemoEspacio:
	var d := DemoEspacio.new()
	d.cual = que
	d.nivel = n
	d.custom_minimum_size = tam
	d.size = tam
	d.clip_contents = true
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d._n = CuerpoNave.new(Especie.genes, 7.0)
	return d


func _process(delta: float) -> void:
	_t += delta
	_n.mover(Vector2.RIGHT, delta, 40.0 + (30.0 * nivel if cual == "motor" else 0.0))
	queue_redraw()


func _partes(n: int) -> Dictionary:
	var p: Dictionary = {}
	if D.PARTES.has(cual):
		p[cual] = n
	return p


func _draw() -> void:
	var w := size.x
	var h := size.y
	var m := Vector2(w * 0.5, h * 0.5)
	draw_rect(Rect2(Vector2.ZERO, size), Color("080d24"))
	var corre := _t * ((26.0 + nivel * 22.0) if cual == "motor" else 10.0)
	for k in 26:
		Cuerpo.px(self, Vector2(fposmod(k * 47.0 - corre * (0.5 + k % 3 * 0.5), w), fposmod(k * 29.0, h)), Color(0.6, 0.72, 1.0, 0.35 + 0.2 * (k % 3)))
	var u := fposmod(_t, 2.4) / 2.4
	match cual:
		"casco":
			_n.dibujar(self, m - Vector2(16, 0), _partes(nivel))
			for k in 3:
				var q := fposmod(_t * 1.3 + k * 0.33, 1.0)
				var p := Vector2(lerpf(w, m.x, q), m.y + (k - 1) * 9.0)
				if q < 0.9:
					Cuerpo.disco(self, p, 2.0, Color("ff8fb0"))
				else:
					_n.golpe = 0.4
					for i in 4:
						Cuerpo.px(self, Vector2(m.x, p.y) + Vector2.from_angle(i * 1.6) * 6.0, Color("ffffff"))
		"canon":
			_n.dibujar(self, Vector2(w * 0.24, m.y), _partes(nivel))
			var blanco := Vector2(w * 0.80, m.y + sin(_t * 1.5) * 4.0)
			var golpe := 0.0
			for k in 3:
				var q := fposmod(_t * 2.0 + k * 0.33, 1.0)
				var p := Vector2(lerpf(w * 0.34, blanco.x, q), lerpf(m.y, blanco.y, q))
				draw_line((p - Vector2(5 + nivel, 0)).round(), p.round(), _n.b.c_brillo, 1.0 + float(nivel > 1))
				golpe = maxf(golpe, float(q > 0.92))
			CuerpoNave.polilla(self, blanco, Vector2.LEFT, _t, 6.0, golpe, false, false)
			Interfaz.texto(self, blanco + Vector2(0, -12), "-%d" % D.PARTES["canon"]["valor"][nivel], Color("ffe08a"), HORIZONTAL_ALIGNMENT_CENTER)
		"escudo":
			_n.dibujar(self, m - Vector2(10, 0), _partes(nivel), 0.4 + 0.6 * absf(sin(_t)))
			var q := fposmod(_t * 0.9, 1.0)
			var p := Vector2(lerpf(w, m.x + 4.0, minf(q * 1.6, 1.0)), m.y)
			if q < 0.62:
				Cuerpo.disco(self, p, 2.0, Color("ff8fb0"))
			else:
				draw_arc(m - Vector2(10, 0), 13.0, -0.8, 0.8, 8, Color(0.6, 0.9, 1.0, 1.0 - (q - 0.62) * 2.6), 2.0)
		"motor":
			_n.dibujar(self, Vector2(w * 0.45 + sin(_t) * 6.0, m.y), _partes(nivel))
			for k in 6:
				Cuerpo.px(self, Vector2(w * 0.45 - 24 - fposmod(_t * 70.0 + k * 9.0, 40.0), m.y + sin(k * 2.1) * 3.0), _n.b.c_brillo, 2.0)
		"vela":
			for k in 2:
				var x: float = [w * 0.16, w * 0.88][k]
				Cuerpo.halo(self, Vector2(x, m.y), 16.0, Color(1.0, 0.9, 0.6, 0.5))
				Cuerpo.disco(self, Vector2(x, m.y), 4.0, Color("ffe9a8") if k == 0 else Color("9fd0ff"))
			var q := smoothstep(0.1, 0.8, u)
			_n.dibujar(self, Vector2(lerpf(w * 0.18, w * 0.84, q), m.y - sin(q * PI) * h * 0.22), _partes(nivel))
		"bodega":
			_n.dibujar(self, m, _partes(nivel))
			for k in 5:
				var q := fposmod(_t * 0.6 + k * 0.2, 1.0)
				var a := Vector2.from_angle(k * 2.4 + 0.4) * Vector2(w * 0.46, h * 0.6)
				Interfaz.icono(self, m + a * (1.0 - q) - Vector2(4, 4), D.BIENES[k])
		"antena":
			_n.dibujar(self, Vector2(w * 0.26, m.y), _partes(nivel))
			for k in 3:
				var q := fposmod(_t * 0.7 + k * 0.33, 1.0)
				draw_arc(Vector2(w * 0.26 + 10, m.y), 6.0 + q * w * 0.6, -0.5, 0.5, 14, Color(Interfaz.ACENTO, 1.0 - q), 1.0)
			if fposmod(_t * 0.7, 1.0) > 0.4:
				Interfaz.icono(self, Vector2(w * 0.74, m.y - 13), "polilla")
				Interfaz.icono(self, Vector2(w * 0.84, m.y + 1), "lupa")
		"faro":
			_planeta(Vector2(w * 0.28, m.y), Color("3f7fa0"))
			var a := _t * 1.6
			for s in [0.0, PI]:
				var d := Vector2.from_angle(a + s)
				Cuerpo.tri(self, Vector2(w * 0.28, m.y), Vector2(w * 0.28, m.y) + d.rotated(0.2) * w * 0.6, Vector2(w * 0.28, m.y) + d.rotated(-0.2) * w * 0.6, Color(1.0, 0.95, 0.65, 0.22))
			for k in 3:
				var huye := absf(wrapf(a - k * 0.5, -PI * 0.5, PI * 0.5)) < 0.6
				CuerpoNave.polilla(self, Vector2(w * (0.66 + k * 0.11) + (10.0 if huye else 0.0), m.y + (k - 1) * 11.0), Vector2.RIGHT if huye else Vector2.LEFT, _t + k, 4.0, 0.0, false, false)
		"domo":
			var y := h - 5.0
			draw_rect(Rect2(0, y, w, 6), Color("3a5a4a"))
			for k in 1 + int(u * 3.0):
				var x := w * 0.28 + k * 28.0
				Cuerpo.disco(self, Vector2(x, y), 13.0, Color("2b6a80"))
				Cuerpo.disco(self, Vector2(x - 2, y - 2), 8.0, Color("4fa8b4"))
				draw_rect(Rect2(x - 14, y, 29, 6), Color("3a5a4a"))
				Interfaz.icono(self, Vector2(x - 4, y - 24 + sin(_t * 3.0 + k) * 2.0), "gente")
		"extractor":
			var y := h - 5.0
			draw_rect(Rect2(0, y, w, 6), Color("5a4a44"))
			var g := sin(_t * 3.0) * 4.0
			draw_rect(Rect2(w * 0.3 - 1, y - 18, 3, 18), Color("8a94b8"))
			draw_line(Vector2(w * 0.3 - 9, y - 16 + g).round(), Vector2(w * 0.3 + 10, y - 18 - g).round(), Color("c8d4f0"), 2.0)
			for k in 4:
				var q := fposmod(_t * 0.7 + k * 0.25, 1.0)
				Interfaz.icono(self, Vector2(lerpf(w * 0.36, w * 0.9, q), y - 10 - sin(q * PI) * 14.0), "metal")
		"puerto":
			var y := h - 5.0
			draw_rect(Rect2(0, y, w, 6), Color("3a4468"))
			draw_rect(Rect2(m.x - 18, y - 2, 36, 3), Color("b4c2e0"))
			_n.dibujar(self, Vector2(m.x, y - 13 + sin(_t * 2.0) * 2.0), {"casco": 1 + int(u * 3.0)})
			Interfaz.icono(self, Vector2(m.x + 24, y - 24), "martillo")
			if int(_t * 5.0) % 3 == 0:
				Cuerpo.px(self, Vector2(m.x + 8, y - 10), Color("fff3b0"), 2.0)
		"astillero":
			_n.dibujar(self, m + Vector2(10, -4), {})
			for s in [-1.0, 1.0]:
				CuerpoNave.nave(self, m + Vector2(-14, s * 11.0 - 2.0 + sin(_t * 2.0 + s)), Vector2.RIGHT, _t, Interfaz.ACENTO, 0.0, 2, 5.0)


func _planeta(p: Vector2, c: Color) -> void:
	Cuerpo.disco(self, p, 11.0, c.darkened(0.5))
	Cuerpo.disco(self, p + Vector2(-1, -1), 9.0, c)
	Cuerpo.disco(self, p + Vector2(-3, -3), 4.0, c.lightened(0.25))
