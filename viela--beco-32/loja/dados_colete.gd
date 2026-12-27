class_name DadosColete
extends Resource
## Colete: absorve parte do dano no corpo e se gasta. A cabeça fica desprotegida.

@export var nome := "Colete"
@export_multiline var descricao := ""
@export var preco := 400
## Quanto dano ele aguenta até acabar.
@export_range(1, 255) var resistencia := 60
## Parte do dano que ele segura.
@export_range(0, 1) var absorcao := 0.35
## Velocidade de quem usa, em relação ao normal.
@export_range(0.3, 1) var velocidade := 0.97
