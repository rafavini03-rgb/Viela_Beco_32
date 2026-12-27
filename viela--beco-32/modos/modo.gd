class_name Modo
extends Node
## Regras de um modo. Roda so no host. A Partida cuida de rede, movimento e tiros;
## o modo decide onde nascer, o que uma morte vale e quando acaba.

enum Ruido { AGACHADO, ANDAR, CORRER, LAMPADA, CAIXA, TIRO, PORTA }

var partida: Partida


## Chamado quando a partida comeca no host.
func iniciar() -> void:
	pass


## Uma pessoa entrou, antes de nascer.
func entrou(_j: Jogador) -> void:
	pass


func saiu(_j: Jogador) -> void:
	pass


func nasceu(_j: Jogador) -> void:
	pass


## Por quanto tempo a loja fica aberta depois de nascer.
func segundos_loja() -> float:
	return 0.0


func equipe_para(_id: int) -> int:
	return 0


func nascimento(j: Jogador) -> Transform3D:
	return partida.mapa.nascimento("A" if j.equipe == 0 else "B", partida.jogadores.values())


## Chamado a cada tick, antes da simulacao.
func tick() -> void:
	pass


## O botao USAR foi apertado. Devolve true se o modo aproveitou.
func usar(_j: Jogador) -> bool:
	return false


## O botao de ordem aos refens foi apertado.
func ordem(_j: Jogador) -> void:
	pass


## Uma pessoa fez barulho. alcance: ate onde se ouve o tiro da arma, em metros.
func barulho(_onde: Vector3, _tipo: Ruido, _alcance := 0.0) -> void:
	pass


## Um inimigo teve certeza de que ha alguem ali.
func alarme() -> void:
	pass


func usa_portoes() -> bool:
	return false


func pode_ferir(_autor: Jogador, _alvo: Jogador) -> bool:
	return true


## Devolve em quantos segundos o jogador renasce. Negativo: nao renasce.
func ao_morrer(_alvo: Jogador, _autor: Jogador, _cabeca: bool) -> float:
	return 3.0
