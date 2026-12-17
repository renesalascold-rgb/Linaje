extends Node
## Retrata las animaciones de habilidades. xvfb-run -a godot --rendering-driver opengl3 res://pruebas/demos.tscn -- fotos=/tmp

func _ready() -> void:
	var carpeta := "/tmp"
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	for a in OS.get_cmdline_user_args():
		if a.begins_with("fotos="):
			carpeta = a.trim_prefix("fotos=")
	var g: Dictionary = {"seg": 6, "perfil": 0, "tono": 0.49, "tono2": 0.15, "ojos": 0}
	var caja := GridContainer.new()
	caja.columns = 4
	add_child(caja)
	var l := Datos.MUTACIONES.keys().filter(func(m): return Datos.MUTACIONES[m].get("etapa", "mar") != "tierra") + Datos.DONES.keys()
	if OS.get_cmdline_user_args().has("tierra=1"):
		g["pares"] = 2
		g["aletas"] = 1
		l = Datos.MUTACIONES.keys().filter(func(m): return Datos.MUTACIONES[m].get("etapa", "mar") != "mar")
	for m in l:
		var h := g.duplicate()
		if Datos.MUTACIONES.has(m):
			h[m] = 1
		caja.add_child(Demostracion.crear(m, g, h, Vector2(92, 54)))
	for i in 8:
		await get_tree().create_timer(Demostracion.DURA / 8.0 - 0.02).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/demo_%d.png" % [carpeta, i])
	get_tree().quit()
