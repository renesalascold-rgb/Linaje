class_name Retrato
extends Control
## Dibuja un ser nadando en su lugar. Sirve para tarjetas, menú y árbol del linaje.

var cuerpo: Cuerpo
var fondo := true
var hacia := Vector2.RIGHT
var _a: Andante
var _paso := 0.0


static func crear(genes: Dictionary, radio: float, tam: Vector2, con_fondo := true) -> Retrato:
	var r := Retrato.new()
	r.custom_minimum_size = tam
	r.fondo = con_fondo
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Que quepa completo a lo largo y a lo alto
	var tierra: bool = genes.has("pares")
	var c: Cuerpo = CuerpoTierra.new(genes, radio) if tierra else Cuerpo.new(genes, radio)
	var k := minf(1.0, minf((tam.x - 10.0) / (c.largo() + radio * 2.6), (tam.y - 4.0) / (radio * 4.2)))
	if tierra:
		k = minf(k, (tam.y - 12.0) / (radio * 4.6))
	c.crecer(maxf(radio * k, 2.2))
	c.colocar(Vector2.ZERO, Vector2.RIGHT)
	r.cuerpo = c
	return r


func _process(delta: float) -> void:
	if cuerpo is CuerpoTierra:
		if _a == null:
			_a = Andante.new()
			_a.en_suelo = true
			_a.pie = Vector2(size.x * 0.5 + cuerpo.largo() * 0.2, size.y - 9.0)
			cuerpo.parar(_a, null)
		_a.v.x = 34.0
		_paso += 34.0 * delta
		cuerpo.andar_quieto(_a, delta)
		queue_redraw()
		return
	var mitad := size * 0.5
	var p := mitad + Vector2(cuerpo.largo() * 0.5 - cuerpo.radio * 0.6, sin(cuerpo.fase * 0.3) * 1.5)
	cuerpo.mover(p, hacia, delta, 30.0)
	queue_redraw()


func _draw() -> void:
	if fondo:
		draw_rect(Rect2(Vector2.ZERO, size), Color("0a1a33"))
		for i in 9:
			Cuerpo.px(self, Vector2(fposmod(i * 37.0 - cuerpo.fase * (1.5 + i % 3), size.x), fposmod(i * 23.0 + 5.0, size.y)), Color("2b5a7a"))
	if cuerpo is CuerpoTierra:
		if fondo:
			suelo_de_paso(self, size, _paso)
		if _a == null:
			return
	cuerpo.dibujar(self)


## Piso que corre bajo las patas mientras el ser camina en su lugar.
static func suelo_de_paso(ci: CanvasItem, tam: Vector2, paso: float) -> void:
	ci.draw_rect(Rect2(0, tam.y - 9.0, tam.x, 9.0), Color("152c3a"))
	ci.draw_rect(Rect2(0, tam.y - 9.0, tam.x, 1.0), Color("3d8a86"))
	for i in 7:
		Cuerpo.px(ci, Vector2(fposmod(i * 29.0 - paso, tam.x), tam.y - 6.0 + (i % 3) * 2.0), Color("2b5a6a"), 2.0)
