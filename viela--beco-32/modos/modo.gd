class_name Modo
extends Node
## Regras de um modo. Roda so no host. A Partida cuida de rede, movimento e tiros;
## o modo decide onde nascer, o que uma morte vale e quando acaba.

var partida: Partida


## Chamado quando a partida comeca no host.
func iniciar() -> void:
	pass


func equipe_para(_id: int) -> int:
	return 0


func nascimento(j: Jogador) -> Transform3D:
	return partida.mapa.nascimento("A" if j.equipe == 0 else "B", partida.jogadores.values())


## Chamado a cada tick, antes da simulacao.
func tick() -> void:
	pass


func usa_portoes() -> bool:
	return false


func pode_ferir(_autor: Jogador, _alvo: Jogador) -> bool:
	return true


## Devolve em quantos segundos o jogador renasce. Negativo: nao renasce.
func ao_morrer(_alvo: Jogador, _autor: Jogador, _cabeca: bool) -> float:
	return 3.0
