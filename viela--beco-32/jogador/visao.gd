class_name Visao
extends Camera3D
## Camera e arma em primeira pessoa. So aparencia: nada aqui muda a simulacao.

## A arma e desenhada a 1/4 do tamanho e da distancia. A imagem e igual, mas ela nao atravessa paredes.
const ESCALA := 0.25

var _suporte := Node3D.new()
var _modelo: Node3D
var _ferrolho: Node3D
var _carregador: Node3D
var _mao: Node3D
var _base := {}
var _materiais: Array[ShaderMaterial] = []
var _brilho := MeshInstance3D.new()
var _dados: DadosArma
var _mira := 0.0
var _coice := 0.0
var _fase := 0.0
var _balanco := Vector2.ZERO
var _tremida := 0.0
var _sobe := 0.0
var _visivel := true


func _init() -> void:
	near = 0.03
	far = 400.0  # alem das serras e da esfera do ceu
	add_to_group("camera_local")
	_suporte.scale = Vector3.ONE * ESCALA
	add_child(_suporte)
	var q := QuadMesh.new()
	q.size = Vector2(0.42, 0.42)
	_brilho.mesh = q
	_brilho.visible = false


func equipar(d: DadosArma) -> void:
	_dados = d
	_sobe = 1.0
	_coice = 0.0
	_base.clear()
	if _modelo:
		_brilho.get_parent().remove_child(_brilho)
		_modelo.queue_free()
	_modelo = d.modelo.instantiate()
	_suporte.add_child(_modelo)
	_ferrolho = _modelo.get_node("Ferrolho")
	_carregador = _modelo.get_node("Carregador")
	_mao = _modelo.get_node("MaoEsquerda")
	for n: Node3D in [_ferrolho, _carregador, _mao]:
		_base[n] = n.position
	_materiais = Materiais.vestir(_modelo)
	_brilho.material_override = Materiais.brilho(Color(1.0, 0.75, 0.35))
	_brilho.position = (_modelo.get_node("Cano") as Node3D).position
	_modelo.add_child(_brilho)


func boca() -> Vector3:
	# Ponto aparente do cano, a uma distancia real da camera
	return global_transform * ((_suporte.transform * _modelo.transform * (_modelo.get_node("Cano") as Node3D).position) / ESCALA)


func atirou() -> void:
	_coice = 1.0
	_brilho.visible = true
	_brilho.rotation.z = randf() * TAU


func tremer(f: float) -> void:
	_tremida = maxf(_tremida, f)


func animar(dt: float, vel: float, mirando: bool, fracao_recarga: float, giro_mouse: Vector2, no_chao: bool) -> void:
	if _modelo == null:
		return
	_mira = move_toward(_mira, 1.0 if mirando else 0.0, dt * 7)
	var m := smoothstep(0, 1, _mira)
	_coice = move_toward(_coice, 0, dt * 8)
	if _coice < 0.75:
		_brilho.visible = false
	_fase += vel * dt * 2.2
	_balanco = _balanco.lerp(giro_mouse.limit_length(0.05), minf(1, dt * 12))
	var amp := clampf(vel / 6.0, 0, 1) * (1.0 - m * 0.85) * (1.0 if no_chao else 0.3)
	var pos := _dados.pos_quadril.lerp(_dados.pos_mira, m)
	pos += Vector3(sin(_fase) * 0.02, -absf(cos(_fase)) * 0.022, 0) * amp
	pos += Vector3(_balanco.x, -_balanco.y, 0) * 0.5 * (1.0 - m * 0.7)
	var faca := _dados.tipo == DadosArma.Tipo.FACA
	pos.z += _coice * 0.05 * (-3.0 if faca else 1.0)
	_sobe = move_toward(_sobe, 0, dt * 3.6)
	pos.y -= _sobe * _sobe * 0.35
	_suporte.position = pos * ESCALA
	_suporte.rotation = Vector3(_coice * 0.12, _balanco.x * 1.2, _balanco.x * 0.8)
	if faca:
		_suporte.rotation = Vector3(-_coice * 0.5, _coice * 1.1 + _balanco.x, _coice * 0.7)
		_brilho.visible = false
	_ferrolho.position = _base[_ferrolho] + Vector3(0, 0, clampf(_coice * 2 - 1, 0, 1) * 0.045)
	# Recarga: 0 parada; sobe de 0 a 1
	var r := fracao_recarga
	var sai := smoothstep(0.05, 0.3, r) - smoothstep(0.45, 0.68, r)
	var incl := smoothstep(0, 0.15, r) - smoothstep(0.8, 1.0, r)
	_suporte.rotation += Vector3(0.25, 0.15, 0.45) * incl
	_carregador.position = _base[_carregador] + Vector3(-0.02, -0.28, 0.06) * sai
	_mao.position = _base[_mao] + Vector3(-0.03, -0.26, 0.05) * sai
	if r > 0.75 and r < 0.92:
		_ferrolho.position.z += 0.04
	var alvo: float = Ajustes.ler("campo_visao")
	fov = lerpf(alvo, alvo * _dados.zoom, m)
	_suporte.visible = _visivel and not na_luneta()
	_tremida = move_toward(_tremida, 0, dt * 3)
	h_offset = sin(Time.get_ticks_msec() * 0.09) * _tremida * 0.03
	v_offset = cos(Time.get_ticks_msec() * 0.11) * _tremida * 0.03


func iluminar(luz: Color) -> void:
	Materiais.iluminar(_materiais, luz)


func mostrar_arma(sim: bool) -> void:
	_visivel = sim


func na_luneta() -> bool:
	return _dados != null and _dados.luneta and _mira > 0.85
