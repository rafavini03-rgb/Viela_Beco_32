class_name Boneco
extends Node3D
## Corpo dos outros jogadores, animado por codigo.

const CORES := [Color(0.9, 0.35, 0.3), Color(0.35, 0.6, 0.95), Color(0.95, 0.8, 0.35)]

var _pecas := {}
var _materiais: Array[ShaderMaterial] = []
var _materiais_corpo: Array[ShaderMaterial] = []
var _arma: Node3D
var _dados: DadosArma
var _fase := 0.0
var _queda := 0.0
var _rotulo := Label3D.new()
var _coice := 0.0
var _sinal := Label3D.new()
var _humor := -1
## Desligado para inimigos em disputas: o nome entregaria a posicao.
var mostrar_nome := true


func montar(nome: String, cor: Color, arma: DadosArma, tamanho := 1.0) -> void:
	scale = Vector3.ONE * tamanho
	var m: Node3D = preload("res://modelos/boneco.glb").instantiate()
	add_child(m)
	for p in ["Tronco", "Cabeca", "BracoE", "BracoD", "PernaE", "PernaD"]:
		_pecas[p] = m.get_node(p)
	_materiais_corpo = Materiais.vestir(self, cor)
	segurar(arma)
	_rotulo.text = nome
	_rotulo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_rotulo.font_size = 32
	_rotulo.pixel_size = 0.0085
	_rotulo.outline_size = 8
	_rotulo.position.y = 2.05
	_rotulo.visibility_range_end = 25.0
	add_child(_rotulo)
	_sinal.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sinal.font_size = 64
	_sinal.pixel_size = 0.008
	_sinal.outline_size = 14
	_sinal.position.y = 2.25
	_sinal.visibility_range_end = 40.0
	add_child(_sinal)


func segurar(arma: DadosArma) -> void:
	if arma == _dados:
		return
	_dados = arma
	if _arma:
		_arma.free()
	_arma = arma.modelo.instantiate()
	(_pecas["BracoD"] as Node3D).add_child(_arma)
	_arma.position = Vector3(0, -0.56, -0.02)
	_arma.rotation.x = -PI / 2
	_arma.scale = Vector3.ONE * 1.15
	for mao in ["MaoDireita", "MaoEsquerda"]:
		_arma.get_node(mao).free()
	_materiais = _materiais_corpo + Materiais.vestir(_arma)


## Sinal acima da cabeca: o que o inimigo sabe, ou o que o refem faz.
func sentir(h: Jogador.Humor, vivo: bool) -> void:
	_arma.visible = h < Jogador.Humor.PRESO
	var v := int(h) if vivo else 0
	if v == _humor:
		return
	_humor = v
	_sinal.text = ["", "?", "?!", "!", "", "", "...", ""][v]
	_sinal.modulate = [Color.WHITE, Color(1, 0.9, 0.3), Color(1, 0.6, 0.2), Color(1, 0.25, 0.2), Color.WHITE, Color.WHITE, Color(0.6, 0.9, 1), Color.WHITE][v]


func boca() -> Vector3:
	return (_arma.get_node("Cano") as Node3D).global_position


func atirou() -> void:
	_coice = 1.0


func animar(dt: float, vel: Vector3, altura: float, inclinacao: float, vivo: bool, recarregando: bool) -> void:
	var v := Vector2(vel.x, vel.z).length()
	_fase += v * dt * 2.4
	_coice = move_toward(_coice, 0, dt * 7)
	var agacha := clampf(inverse_lerp(Jogador.ALTURA, Jogador.ALTURA_AGACHADO, altura), 0, 1)
	var passo := sin(_fase) * clampf(v / 4.0, 0, 1) * 0.7
	var baixa := agacha * 0.5
	_pecas["PernaE"].rotation.x = passo + agacha * 1.1
	_pecas["PernaD"].rotation.x = -passo + agacha * 1.1
	_pecas["PernaE"].position.y = 0.84 - baixa
	_pecas["PernaD"].position.y = 0.84 - baixa
	_pecas["Tronco"].position.y = 0.82 - baixa + absf(cos(_fase)) * 0.02 * clampf(v, 0, 1)
	_pecas["Cabeca"].position.y = 1.44 - baixa - agacha * 0.08
	_pecas["Cabeca"].rotation.x = inclinacao * 0.7
	var braco := PI / 2 + inclinacao + _coice * (0.25 if _dados.tipo == DadosArma.Tipo.FOGO else -0.9) - (0.6 if recarregando else 0.0)
	_pecas["BracoD"].position.y = 1.36 - baixa
	_pecas["BracoE"].position.y = 1.36 - baixa
	_pecas["BracoD"].rotation = Vector3(braco, 0, 0)
	_pecas["BracoE"].rotation = Vector3(braco - (0.5 if recarregando else 0.05), -0.5, 0)
	_queda = move_toward(_queda, 0.0 if vivo else 1.0, dt * (3.0 if not vivo else 100.0))
	rotation.x = _queda * _queda * PI / 2
	position.y += _queda * 0.12
	_rotulo.visible = vivo and mostrar_nome


func iluminar(luz: Color) -> void:
	Materiais.iluminar(_materiais, luz)
