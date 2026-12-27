class_name DadosCapture
extends Resource
## Regras do modo Capture.

@export var dinheiro_inicial := 400

@export_group("Dificuldade")
@export var inimigos_no_primeiro := 6
@export var inimigos_por_nivel := 1.5
## Todos ficam no mapa ao mesmo tempo. Pesa no celular.
@export var maximo_inimigos := 14
@export var maximo_refens := 3
## A cada quantos resgates entra mais um refém.
@export var niveis_por_refem := 2
@export var dano_base := 0.5
@export var vida_por_nivel := 0.05
@export var chefe_a_cada := 5
@export var chefe: DadosBot
@export var mistura: Array[EntradaOnda] = []

@export_group("Sentidos")
## Alcance da visão, em metros, e quanto dela sobra no escuro.
@export var visao_luz := 28.0
@export_range(0, 1) var visao_escuro := 0.2
## Até onde se ouve cada barulho, em metros.
@export var som_correr := 10.0
@export var som_andar := 4.0
@export var som_agachado := 1.0
@export var som_lampada := 16.0
@export var som_caixa := 7.0
## Porta aberta na corrida.
@export var som_porta := 12.0
## Parte do alcance do som do tiro que os inimigos ouvem.
@export var som_tiro := 0.5

@export_group("Recompensa")
@export var por_refem := 600
@export var bonus_ileso := 200
@export var bonus_tempo := 400
@export var tempo_alvo := 180.0
@export var tempo_por_refem := 60.0
## Se ninguém chegou a entrar em combate.
@export var bonus_fantasma := 300


func inimigos(nivel: int) -> int:
	return mini(maximo_inimigos, roundi(inimigos_no_primeiro + inimigos_por_nivel * (nivel - 1)))


func refens(nivel: int) -> int:
	return mini(maximo_refens, 1 + (nivel - 1) / niveis_por_refem)


func sortear(nivel: int) -> DadosBot:
	var total := 0.0
	for e in mistura:
		if nivel >= e.desde:
			total += e.peso
	var x := randf() * total
	for e in mistura:
		if nivel >= e.desde:
			x -= e.peso
			if x <= 0.0:
				return e.bot
	return mistura[0].bot
