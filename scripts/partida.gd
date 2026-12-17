class_name Partida
extends Node2D
## Lo que comparten el mar (Oceano) y la tierra (Tierra): estado del jugador, partículas, letreros y cámara.

signal generacion_lista
signal fuente_tocada(zona: int)
signal murio
signal zona_nueva(zona: int)
signal primera_vez(clave: String)

var hud: Hud
var cuerpo: Cuerpo
var pos := Vector2.ZERO
var velocidad := Vector2.ZERO
var radio := 4.0
var viva := true
var lista := false                    ## Ya puede evolucionar
var entrada := Vector2.ZERO           ## La pone el HUD (o el bot de pruebas)
var espera_don := 0.0
var escondida := 0.0
var temblor := 0.0
var tiempo := 0.0
var zona := -1
var rincones := {}
var cam := Vector2.ZERO
var vista := Vector2(320, 180)
var chispas: Array = []               ## Partículas: [p, v, color, queda, dura]
var letreros: Array = []              ## Textos que flotan
var _avisos := {}


# --- Lo que cada etapa define ---
func usar_don() -> void:
	pass

func evolucionar(_op: Dictionary) -> void:
	pass

func renacer() -> void:
	pass

## {"u": dirección, "c": color}, o vacío si no hay nada que señalar.
func flecha() -> Dictionary:
	return {}


# --- Partículas y textos ---
func _azar(r: float) -> Vector2:
	return Vector2.from_angle(randf() * TAU) * randf() * r


func _chispa(p: Vector2, v: Vector2, c: Color, dura: float) -> void:
	if chispas.size() < 160:
		chispas.append([p, v, c, dura, dura])


func letrero(t: String, p: Vector2, c: Color) -> void:
	letreros.append({"t": t, "p": p, "c": c, "vida": 1.4})


func _mover_chispas(delta: float) -> void:
	var i := chispas.size() - 1
	while i >= 0:
		var c: Array = chispas[i]
		c[0] += c[1] * delta
		c[1] *= 1.0 - delta * 2.2
		c[3] -= delta
		if c[3] <= 0.0:
			chispas.remove_at(i)
		i -= 1
	i = letreros.size() - 1
	while i >= 0:
		letreros[i]["vida"] -= delta
		letreros[i]["p"] += Vector2(0, -12.0 * delta)
		if letreros[i]["vida"] <= 0.0:
			letreros.remove_at(i)
		i -= 1


func _dibujar_chispas(ci: CanvasItem) -> void:
	for c in chispas:
		Cuerpo.px(ci, c[0], Color(c[2], c[2].a * minf(1.0, 2.0 * c[3] / c[4])), 2.0 if c[3] / c[4] > 0.5 else 1.0)


func _dibujar_letreros(ci: CanvasItem) -> void:
	for l in letreros:
		Interfaz.texto(ci, l["p"], l["t"], Color(l["c"], minf(l["vida"] * 2.0, 1.0)), HORIZONTAL_ALIGNMENT_CENTER)


func en_vista(p: Vector2, margen := 20.0) -> bool:
	return Rect2(cam, vista).grow(margen).has_point(p)


func _notification(que: int) -> void:
	if que == NOTIFICATION_APPLICATION_PAUSED or que == NOTIFICATION_WM_CLOSE_REQUEST:
		Especie.guardar()
