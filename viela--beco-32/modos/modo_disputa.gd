class_name ModoDisputa
extends Modo
## O que Player vs Player e Player vs Bots tem em comum: dinheiro igual, loja ao nascer,
## protecao, fim de jogo e volta para a sala. Os numeros ficam em disputa/disputa.tres.

## Variavel, e nao const: o GDScript trocaria os numeros por copias ao compilar.
static var DADOS: DadosDisputa = preload("res://disputa/disputa.tres")

var regras := {}
var fase := "jogo"  # jogo, fim

var _mudou := true
var _volta := 0


func iniciar() -> void:
	regras = Rede.regras.duplicate()
	for z in range(1, partida.mapa.zonas.size()):
		partida.abrir_zona(z)


func entrou(j: Jogador) -> void:
	j.dinheiro = DADOS.dinheiro_inicial
	_mudou = true


func saiu(_j: Jogador) -> void:
	_mudou = true


func nasceu(j: Jogador) -> void:
	if j.id > 0:
		j.protegido_ate = partida.tick + roundi(DADOS.protegido * 60)


func segundos_loja() -> float:
	return DADOS.loja


func pode_ferir(autor: Jogador, alvo: Jogador) -> bool:
	return fase == "jogo" and autor.equipe != alvo.equipe and partida.tick >= alvo.protegido_ate


func tick() -> void:
	if fase == "fim":
		if _volta > 0 and partida.tick >= _volta:
			_volta = 0
			Rede.terminar()
	else:
		_jogar()
	if _mudou:
		_mudou = false
		var e := _contar()
		e["modo"] = regras["modo"]
		e["fase"] = fase
		e["meta"] = regras["meta"]
		partida.contar(e)


## Um tick de jogo.
func _jogar() -> void:
	pass


## O que a tela precisa saber alem do comum.
func _contar() -> Dictionary:
	return {}


func acabar() -> void:
	if fase == "fim":
		return
	fase = "fim"
	_volta = partida.tick + roundi(DADOS.resultado * 60)
	_mudou = true
	partida.sinal("onda_termina")


## Dos lugares possiveis, um dos mais longe de quem pode atirar.
func longe_dos_outros(lugares: Array, j: Jogador) -> Transform3D:
	var melhor: Transform3D = lugares[0]
	var nota := -INF
	for t: Transform3D in lugares:
		var perto := 60.0
		for o: Jogador in partida.jogadores.values():
			if o != j and o.vivo():
				var d := o.position.distance_to(t.origin)
				# Um colega no mesmo lugar tambem atrapalha, mas pouco
				perto = minf(perto, d if o.equipe != j.equipe else 40.0 if d < 1.5 else 60.0)
		perto += randf() * 6.0
		if perto > nota:
			nota = perto
			melhor = t
	return melhor
