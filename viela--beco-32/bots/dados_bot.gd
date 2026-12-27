class_name DadosBot
extends Resource
## Um tipo de inimigo. Ele usa o mesmo corpo e as mesmas armas dos jogadores.

@export var nome := "Capanga"
@export var cor := Color(0.5, 0.5, 0.5)
## Tamanho do boneco e do alvo.
@export_range(0.8, 1.5) var escala := 1.0

@export_group("Corpo")
@export var vida := 60.0
@export var velocidade := 0.9
## Posição do colete no Catálogo, ou -1 sem colete.
@export var colete := -1

@export_group("Combate")
## Posição da arma no Catálogo: 0 faca, 1 pistola, 2 submetralhadora, 3 escopeta, 4 fuzil, 5 rifle.
@export var arma := 1
## Multiplica o dano da arma. Abaixo de 1, dá tempo de o jogador reagir.
@export var dano := 0.4
## Erro da mira, em graus.
@export var erro := 3.0
## Segundos entre ver o alvo e atirar.
@export var reacao := 0.6
## Tiros por rajada e pausa entre elas, em segundos.
@export var rajada := 3
@export var pausa := 0.9
## Distância, em metros, em que ele prefere lutar.
@export var distancia := 9.0
## Até onde enxerga um alvo iluminado e um alvo no escuro.
@export var visao_luz := 40.0
@export var visao_escuro := 11.0

@export_group("Recompensa")
@export var dinheiro := 60

@export_group("Capture")
## Refém: não luta, e segue quem o soltou.
@export var refem := false
