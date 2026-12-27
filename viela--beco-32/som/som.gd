extends Node
## Canais de volume e sons posicionais. Som atras de parede passa pelo canal Abafado.

const CANAIS := {"Master": "vol_geral", "Musica": "vol_musica", "Efeitos": "vol_efeitos", "Ambiente": "vol_ambiente"}

var _livres: Array[AudioStreamPlayer3D] = []
var _cache := {}


func _ready() -> void:
	for nome: String in ["Musica", "Efeitos", "Ambiente", "Abafado"]:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, nome)
		AudioServer.set_bus_send(i, "Efeitos" if nome == "Abafado" else "Master")
	var baixo := AudioEffectLowPassFilter.new()
	baixo.cutoff_hz = 750
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Abafado"), baixo)
	Ajustes.mudou.connect(func(c: String) -> void: if c.begins_with("vol_"): _volumes())
	_volumes()
	for i in 24:
		var p := AudioStreamPlayer3D.new()
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.finished.connect(func() -> void: _livres.append(p))
		add_child(p)
		_livres.append(p)


func _volumes() -> void:
	for canal: String in CANAIS:
		var v: float = Ajustes.ler(CANAIS[canal])
		var i := AudioServer.get_bus_index(canal)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
		AudioServer.set_bus_mute(i, v < 0.005)


func pegar(nome: String) -> AudioStream:
	if not _cache.has(nome):
		_cache[nome] = load("res://sons/%s.wav" % nome)
	return _cache[nome]


## Toca no mundo. alcance e a distancia em que o som some.
func em(som: AudioStream, pos: Vector3, volume_db := 0.0, alcance := 40.0) -> void:
	var cam := _camera()
	if som == null or cam == null or _livres.is_empty() or cam.global_position.distance_to(pos) > alcance:
		return
	var p: AudioStreamPlayer3D = _livres.pop_back()
	p.stream = som
	p.volume_db = volume_db
	p.max_distance = alcance
	p.unit_size = alcance * 0.16
	p.pitch_scale = randf_range(0.95, 1.05)
	p.bus = &"Abafado" if _tapado(cam, pos) else &"Efeitos"
	p.global_position = pos
	p.play()


## Toca sem posicao, para o proprio jogador e a interface.
func aqui(som: AudioStream, volume_db := 0.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = som
	p.volume_db = volume_db
	p.bus = &"Efeitos"
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()


func _camera() -> Camera3D:
	return get_tree().get_first_node_in_group("camera_local") as Camera3D


func _tapado(cam: Camera3D, pos: Vector3) -> bool:
	if not Engine.is_in_physics_frame():
		return false
	var de := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(de, pos + (de - pos).normalized() * 0.2, 1)
	return not cam.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
