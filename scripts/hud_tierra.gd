class_name HudTierra
extends Hud
## Barras, avisos y ventanas de la etapa de tierra.

func _crear_controles() -> Controles:
	return ControlesTierra.new()


func _al_empezar() -> void:
	if Especie.tierra_completa:
		avisar("Tu manada ya puede fundar una tribu: ábrelo en la pausa", 7.0)
		return
	if Especie.gen_tierra == 1 and Especie.avance < 1.0:
		_vistos["peligro"] = false
		avisar("Tu especie respira aire por primera vez", 4.5)
		await get_tree().create_timer(6.0, false).timeout
		avisar("Fuera del agua te secas. Vuelve a las charcas para mojarte", 5.5)


func _nombre_zona(z: int) -> String:
	return Datos.ZONAS_TIERRA[z]["nombre"]


func _primera(clave: String) -> void:
	if _vistos.get(clave, false) or (Especie.gen_tierra > 2 and not clave in ["alfa", "seco", "arbol", "oleada"]):
		return
	_vistos[clave] = true
	match clave:
		"peligro": avisar("¡Un cazador! Salta cuando se agache para atacar", 5.0)
		"fruto": avisar("Los arbustos vuelven a dar fruto después de un rato", 4.0)
		"manada": avisar("Tu manada te sigue y ataca lo que tú muerdas", 5.0)
		"alfa": avisar("Hay un alfa cerca: ojos rojos, siempre más grande que tú", 5.0)
		"arbol": avisar("Un árbol dormido. Cántale para despertarlo", 5.0)
		"oleada": avisar("Tu canto atrae cazadores. ¡Defiéndete y sigue cantando!", 5.0)
		"seco": avisar("Te estás secando: la flecha azul lleva al agua", 5.0)


## Panel de arriba: luz, crecer y humedad con íconos; generación, árboles y manada.
func _dibujar() -> void:
	var v := _barras.size
	var x := 6.0 + controles.margen.x
	var t := o as Tierra
	var r := Rect2(x - 3, 3, 124, 28)
	_barras.draw_rect(r, Color(Interfaz.NOCHE, 0.72))
	_barras.draw_rect(r, Color(Interfaz.LINEA, 0.85), false, 1.0)
	var poca := _vida_v < Especie.vida_max() * 0.3
	_renglon(Vector2(x, 5), "sol", _vida_v / Especie.vida_max(), Color("ff6b7d") if poca else Color("ffe08a"))
	_renglon(Vector2(x, 13), "semilla", Especie.avance / Especie.meta(), Interfaz.ACENTO)
	var seca := Especie.humedad < 0.32
	_renglon(Vector2(x, 21), "gota", Especie.humedad, Color("ff9d5c") if seca and int(o.tiempo * 4.0) % 2 == 0 else Color("5fb8ff"))
	_barras.draw_rect(Rect2(x + 66, 6, 1, 22), Color(Interfaz.LINEA, 0.7))
	Interfaz.texto(_barras, Vector2(x + 70, 12), "Gen %d" % Especie.generacion, Interfaz.SUAVE)
	for z in 4:
		_arbolito(Vector2(x + 72 + z * 11, 17), Datos.ZONAS_TIERRA[z]["arbol"], Especie.arboles[z])
	var m := t.manada().size()
	for k in Especie.cupo_manada():
		t._corazon(_barras, Vector2(x + 3 + k * 9, 38), Color("ffa8e0") if k < m else Color("33405f"))
	if not _vistos.get("cantar", false) and t.viva and t.por_convencer(95.0):
		_vistos["cantar"] = true
		if Especie.gen_tierra <= 2:
			avisar("Canta cuando su nota se ilumine para ganarte su confianza", 6.0)
	if o.viva:
		_flecha(v)
	if _zona_t > 0.0:
		var a := minf(minf(_zona_t, 3.6 - _zona_t) * 2.0, 1.0)
		Interfaz.texto(_barras, Vector2(v.x * 0.5, 54), _zona, Color(Interfaz.TINTA, a), HORIZONTAL_ALIGNMENT_CENTER, 16)
	elif _aviso_t > 0.0:
		var aw := Interfaz.fuente.get_string_size(_aviso, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		var al := minf(_aviso_t * 2.0, 1.0)
		_barras.draw_rect(Rect2(roundf(v.x * 0.5 - aw * 0.5) - 4, 45, aw + 8, 12), Color(Interfaz.NOCHE, 0.7 * al))
		Interfaz.texto(_barras, Vector2(v.x * 0.5, 54), _aviso, Color(Interfaz.TINTA, al), HORIZONTAL_ALIGNMENT_CENTER)
	if Especie.vida < Especie.vida_max() * 0.3 and o.viva and int(o.tiempo * 3.0) % 2 == 0:
		for k in 2:
			_barras.draw_rect(Rect2(Vector2(k, k), v - Vector2(k, k) * 2.0), Color(1.0, 0.35, 0.4, 0.5), false, 1.0)


func _renglon(p: Vector2, ic: String, k: float, c: Color) -> void:
	Interfaz.icono(_barras, p, ic)
	var w := 52.0
	var q := p + Vector2(11, 2)
	_barras.draw_rect(Rect2(q, Vector2(w, 4)), Color("1b2546"))
	var l := roundf(w * clampf(k, 0.0, 1.0))
	if l > 0:
		_barras.draw_rect(Rect2(q, Vector2(l, 4)), c)
		_barras.draw_rect(Rect2(q, Vector2(l, 1)), c.lightened(0.4))
		_barras.draw_rect(Rect2(q + Vector2(0, 3), Vector2(l, 1)), c.darkened(0.25))


## Un árbol madre chiquito: encendido si ya despertó.
func _arbolito(p: Vector2, c: Color, vivo: bool) -> void:
	var hoja := c if vivo else Color("26304f")
	var tronco := Color("8a6a5a") if vivo else Color("1e2640")
	_barras.draw_rect(Rect2(p + Vector2(3, 5), Vector2(2, 4)), tronco)
	_barras.draw_rect(Rect2(p + Vector2(1, 1), Vector2(6, 4)), hoja)
	_barras.draw_rect(Rect2(p + Vector2(2, 0), Vector2(4, 1)), hoja)
	if vivo:
		Cuerpo.px(_barras, p + Vector2(2, 1), Color(1, 1, 1, 0.7))


func _extras(x: float) -> void:
	_barra(Vector2(x, 29), 74.0, Especie.humedad, Color("ff9d5c") if Especie.humedad < 0.32 and int(o.tiempo * 4.0) % 2 == 0 else Color("5fb8ff"), "HUMEDAD")
	Interfaz.texto(_barras, Vector2(x, 47), "Gen %d" % Especie.generacion, Interfaz.SUAVE)
	for z in 4:
		_cuadrito(Vector2(x + 36 + z * 9, 41), Datos.ZONAS_TIERRA[z]["arbol"], Especie.arboles[z])
	var t := o as Tierra
	var m := t.manada().size()
	for k in Especie.cupo_manada():
		t._corazon(_barras, Vector2(x + 3 + k * 9, 57), Color("ffa8e0") if k < m else Color("33405f"))
	# Primer encuentro con alguien que puede unirse
	if not _vistos.get("cantar", false) and t.viva and t.por_convencer(95.0):
		_vistos["cantar"] = true
		if Especie.gen_tierra <= 2:
			avisar("Canta cuando su nota se ilumine para ganarte su confianza", 6.0)


func _en_fuente(z: int) -> void:
	var v := _abrir()
	var d: Dictionary = Datos.ZONAS_TIERRA[z]
	v.add_child(Interfaz.rotulo("Árbol madre", d["arbol"], 16))
	v.add_child(Interfaz.rotulo(d["nombre"], Interfaz.SUAVE))
	v.add_child(Interfaz.rotulo("Tu canto lo despertó. Ahora caben %d en tu manada." % Especie.cupo_manada()))
	v.add_child(Interfaz.rotulo("A su lado hay paz: te cura, te moja y aquí renaces.", Interfaz.SUAVE))
	_fila(v, [Interfaz.boton("Seguir", cerrar, true, 90)])


func abrir_muerte() -> void:
	var v := _abrir()
	v.add_child(Interfaz.rotulo("Tu luz se apagó", Color("ff8f9c"), 16))
	v.add_child(Interfaz.rotulo("El linaje sigue desde el último árbol. Pierdes la mitad de lo crecido.", Interfaz.SUAVE))
	_fila(v, [
		Interfaz.boton("Salir", _al_menu, false, 60),
		Interfaz.boton("Renacer", func():
			cerrar()
			o.renacer(), true, 80)])


func abrir_final() -> void:
	var v := _abrir(5)
	Sonido.tocar("fuente")
	v.add_child(Interfaz.rotulo("Tu manada encendió la tierra", Interfaz.ACENTO, 16, true, 280))
	v.add_child(_centrado(Retrato.crear(Especie.genes, Especie.radio(), Vector2(150, 60))))
	v.add_child(Interfaz.rotulo(Especie.nombre()))
	var t := Especie.totales_tierra()
	v.add_child(Interfaz.rotulo("%d generaciones · %d presas · %d cantos · manada de %d" % [Especie.generacion, t["caza"], t["canto"], Especie.manada.size()], Interfaz.SUAVE))
	v.add_child(Interfaz.rotulo("Empiezan a juntarse alrededor del fuego.", Interfaz.SUAVE))
	_fila(v, [Interfaz.boton("Seguir aquí", cerrar, false, 80), Interfaz.boton("Fundar la tribu", a_tribu, true, 100)])
