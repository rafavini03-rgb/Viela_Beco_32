class_name DadosDisputa
extends Resource
## Regras de Player vs Player e Player vs Bots. A meta e o tempo o host escolhe na sala.

@export_group("Dinheiro")
@export var dinheiro_inicial := 1000
@export var por_abate := 300
## Consolo de quem caiu, para poder comprar de novo.
@export var por_morte := 200

@export_group("Tempos em segundos")
@export var renascer := 4.0
## A loja abre para todos por este tempo depois de nascer, em qualquer lugar.
@export var loja := 15.0
## Ninguém fere quem acabou de nascer. Atirar tira a proteção.
@export var protegido := 2.5
## Resultado na tela antes de voltar para a sala.
@export var resultado := 12.0

@export_group("Player vs Bots")
@export var bots_base := 3
@export var bots_por_jogador := 2
## Pesa no aparelho do host.
@export var maximo_bots := 10
@export var segundos_entre_bots := 1.4
@export var vidas_por_jogador := 4
## Um valor por dificuldade: fácil, normal, difícil.
@export var dano: PackedFloat32Array = PackedFloat32Array([0.35, 0.5, 0.75])
@export var vida: PackedFloat32Array = PackedFloat32Array([0.85, 1.0, 1.25])
