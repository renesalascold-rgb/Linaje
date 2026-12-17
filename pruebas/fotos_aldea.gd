extends Node
## Retratos de la tribu. xvfb-run -a godot --rendering-driver opengl3 res://pruebas/fotos_aldea.tscn -- fotos=/tmp

var carpeta := "/tmp"
var o: Aldea


func foto(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [carpeta, n])


func pasar(s: float) -> void:
	await get_tree().create_timer(s, true).timeout


func correr(s: float) -> void:
	for i in int(s * 20.0):
		o._paso(0.05)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("fotos="):
			carpeta = a.trim_prefix("fotos=")
	seed(5)
	Especie.ajustes = {"sonido": false, "musica": false, "vibrar": false}
	Especie.nueva(77)
	for m in ["aletas", "linterna", "mandibula", "cresta", "espinas"]:
		Especie.genes[m] = 1
	Especie.genes["pares"] = 2
	Especie.generacion = 15
	Especie.gen_tierra = 7
	Especie.manada = [{"zona": 0, "idx": 1, "radio": 5.0}, {"zona": 1, "idx": 1, "radio": 7.0}]
	Especie.fundar_tribu()
	o = load("res://escenas/aldea.tscn").instantiate()
	add_child(o)
	await pasar(0.8)
	await foto("a01_inicio")
	o.panel.abrir_oficios()
	get_window().size = Vector2i(960, 540)
	for of in ["recolector", "recolector", "recolector", "lenador", "cantero"]:
		o.repartir(of, 1)
	await pasar(0.4)
	await foto("a02_oficios")
	o.panel.cerrar()
	get_window().size = Vector2i(1200, 540)
	correr(9.0)
	await pasar(0.3)
	await foto("a03_trabajo")
	o.recursos = {"comida": 75.0, "madera": 80.0, "piedra": 60.0}
	o.panel.abrir_construir()
	await pasar(0.4)
	await foto("a04_construir")
	o.panel._elegir_edificio("choza")
	await pasar(0.4)
	await foto("a05_poner")
	o.panel._poner()
	for t in ["huerto", "torre", "granero", "circulo", "taller", "choza", "huerto"]:
		o.recursos = {"comida": 75.0, "madera": 80.0, "piedra": 60.0}
		for k in 200:
			var q := o.comarca.hogar + Vector2.from_angle(k * 0.83 + 0.5) * (56.0 + k * 0.7)
			if o.se_puede(t, q):
				o.construir(t, q)
				break
	correr(4.0)
	await pasar(0.3)
	await foto("a06_obras")
	for i in 8:
		o.nacer(["guerrero", "cantor", "recolector", "lenador"][i % 4])
	correr(40.0)
	o.centrar(o.comarca.hogar)
	await pasar(0.4)
	await foto("a07_aldea")
	o.tiempo = DatosTribu.DIA * (o.dia - 1 + 0.72)
	correr(9.0)
	await pasar(0.4)
	await foto("a08_noche")
	o.tiempo = DatosTribu.DIA * (o.dia + 0.1)
	for k in Aldea.N:
		o.comarca.descubrir(o.comarca.clanes[k], 150.0)
	correr(1.0)
	o._someter(6, 3)
	o._someter(4, 3)
	o.clanes[3]["nivel"] = 6
	o.clanes[6]["nivel"] = 4
	for k in [3, 6]:
		o.centrar(o.comarca.clanes[k])
		await pasar(0.3)
		await foto("a1%d_clan" % k)
	o.panel.abrir_clanes()
	await pasar(0.3)
	await foto("a20_clanes")
	o.panel.abrir_clan(1)
	await pasar(0.3)
	await foto("a21_clan")
	o.panel.cerrar()
	for a in o.con_oficio("cantor"):
		a.pos = o.comarca.clanes[1] + Vector2(20, 20)
	o.visitar(1)
	correr(0.6)
	await pasar(2.6)
	await foto("a22_coro")
	await pasar(9.5)
	await foto("a23_fin_coro")
	o.atacar(0)
	for a in o.con_oficio("guerrero"):
		a.pos = o.comarca.clanes[0] + Vector2(50, 10)
	correr(3.0)
	o.centrar(o.comarca.clanes[0])
	await pasar(0.2)
	await foto("a24_guerra")
	o.regresar()
	o.centrar(o.comarca.hogar)
	o.dia = 5
	for k in 400:
		o._frio = 1.0
	o.clanes[2]["nivel"] = 4
	o._aldeano(o.comarca.hogar, "libre")
	o.incursion(2)
	for x in o.otros:
		if x.oficio == "saqueador":
			x.pos = o.comarca.hogar + Vector2(80, 30) + o._azar(30.0)
			x.destino = -1
	correr(3.0)
	await pasar(0.2)
	await foto("a24b_frio")
	for c in o.costumbres:
		o.costumbres[c] = 5
	o.panel.abrir_consejo()
	await pasar(1.5)
	await foto("a25_consejo")
	o.panel.cerrar()
	o.panel.abrir_pausa()
	await pasar(0.3)
	await foto("a26_pausa")
	for c in o.clanes:
		c["estado"] = "aliado"
	o.panel.abrir_final()
	await pasar(0.3)
	await foto("a27_final")
	Especie.empacar = Callable()
	Especie.borrar()
	get_tree().quit()
