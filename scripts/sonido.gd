extends Node
## Autoload "Sonido": efectos y música. Los archivos están en sonido/ y se pueden cambiar por otros con el mismo nombre.

const NOMBRES := ["toque", "brote", "comer", "impulso", "golpe", "embestida", "alarma", "lista", "evolucion", "muerte", "fuente", "antiguo", "don_destello", "don_esporas", "don_remolino", "don_descarga",
	"salto", "aterriza", "mordida", "canto", "responde", "unirse",
	"talar", "picar", "construir", "nace", "tambor", "tambor_guerra",
	"moneda", "disparo", "motor", "noticia", "invento",
	"tiro_nave", "salto_luz"]
var _clips := {}
var _voces: Array[AudioStreamPlayer] = []
var _i := 0
var _cual := ""
var _musica := AudioStreamPlayer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in NOMBRES:
		_clips[n] = load("res://sonido/%s.wav" % n)
	for i in 10:
		var v := AudioStreamPlayer.new()
		v.volume_db = -6.0
		add_child(v)
		_voces.append(v)
	_musica.volume_db = -11.0
	add_child(_musica)


func tocar(n: String, tono := 1.0) -> void:
	if not Especie.ajustes["sonido"] or not _clips.has(n):
		return
	var v := _voces[_i]
	_i = (_i + 1) % _voces.size()
	v.stream = _clips[n]
	v.pitch_scale = tono
	v.play()


func musica(n: String) -> void:
	if _cual != n:
		_cual = n
		_musica.stop()
		var s: AudioStreamOggVorbis = load("res://sonido/%s.ogg" % n)
		s.loop = true
		_musica.stream = s
	aplicar()


func aplicar() -> void:
	if Especie.ajustes["musica"] and _musica.stream:
		if not _musica.playing:
			_musica.play()
	else:
		_musica.stop()
