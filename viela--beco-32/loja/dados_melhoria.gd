class_name DadosMelhoria
extends Resource
## Melhoria que dura a partida inteira e pode ter vários níveis.

enum Efeito { VIDA, RECARGA, VELOCIDADE }

@export var nome := "Melhoria"
@export_multiline var descricao := ""
@export var efeito := Efeito.VIDA
@export var niveis := 3
## Preço do primeiro nível. Cada nível seguinte soma aumento_preco.
@export var preco := 500
@export var aumento_preco := 400
## Ganho por nível: pontos de vida, ou fração de recarga e velocidade.
@export var valor := 25.0


func preco_do_nivel(atual: int) -> int:
	return preco + aumento_preco * atual
