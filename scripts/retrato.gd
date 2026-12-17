class_name Retrato
extends Control
## Dibuja un ser nadando en su lugar. Sirve para tarjetas, menú y árbol del linaje.

var cuerpo: Cuerpo
var fondo := true
var hacia := Vector2.RIGHT


static func crear(genes: Dictionary, radio: float, tam: Vector2, con_fondo := true) -> Retrato:
	var r := Retrato.new()
	r.custom_minimum_size = tam
	r.fondo = con_fondo
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Que quepa completo a lo largo y a lo alto
	var c := Cuerpo.new(genes, radio)
	var k := minf(1.0, minf((tam.x - 10.0) / (c.largo() + radio * 2.6), (tam.y - 4.0) / (radio * 4.2)))
	c.crecer(maxf(radio * k, 2.2))
	c.colocar(Vector2.ZERO, Vector2.RIGHT)
	r.cuerpo = c
	return r


func _process(delta: float) -> void:
	var mitad := size * 0.5
	var p := mitad + Vector2(cuerpo.largo() * 0.5 - cuerpo.radio * 0.6, sin(cuerpo.fase * 0.3) * 1.5)
	cuerpo.mover(p, hacia, delta, 30.0)
	queue_redraw()


func _draw() -> void:
	if fondo:
		draw_rect(Rect2(Vector2.ZERO, size), Color("0a1a33"))
		for i in 9:
			Cuerpo.px(self, Vector2(fposmod(i * 37.0 - cuerpo.fase * (1.5 + i % 3), size.x), fposmod(i * 23.0 + 5.0, size.y)), Color("2b5a7a"))
	cuerpo.dibujar(self)
