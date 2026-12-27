class_name DadosOndas
extends Resource
## Regras do modo Waves.

@export var dinheiro_inicial := 400
## Segundos entre as ondas, para comprar.
@export var intervalo := 25.0
@export var primeiro_intervalo := 12.0

@export_group("Quantidade")
@export var inimigos_na_primeira := 5
@export var inimigos_a_mais := 2.0
## Quantos podem estar vivos ao mesmo tempo. Pesa no celular.
@export var ao_mesmo_tempo := 8
@export var juntos_no_comeco := 2
@export var segundos_entre_chegadas := 2.2

@export_group("Dificuldade")
## Multiplica o dano de todos os inimigos.
@export var dano_base := 0.45
## Quanto a vida e o dano crescem a cada onda.
@export var vida_por_onda := 0.07
@export var dano_por_onda := 0.05
@export var chefe_a_cada := 5
@export var chefe: DadosBot
@export var mistura: Array[EntradaOnda] = []

@export_group("Recompensa")
@export var bonus_onda := 150
@export var bonus_por_onda := 40
@export var bonus_cabeca := 25
@export var bonus_faca := 50
## Parte da vida que volta ao fim de cada onda.
@export_range(0, 1) var cura_no_fim := 0.5


func quantos(onda: int) -> int:
	return roundi(inimigos_na_primeira + inimigos_a_mais * (onda - 1))


func juntos(onda: int) -> int:
	return mini(ao_mesmo_tempo, juntos_no_comeco + onda / 2)


func sortear(onda: int) -> DadosBot:
	var total := 0.0
	for e in mistura:
		if onda >= e.desde:
			total += e.peso
	var x := randf() * total
	for e in mistura:
		if onda >= e.desde:
			x -= e.peso
			if x <= 0.0:
				return e.bot
	return mistura[0].bot
