class_name DadosArma
extends Resource
## Numeros de uma arma. Edite os arquivos .tres no Inspetor, sem mexer no codigo.

enum Tipo { FOGO, FACA }
enum Lugar { FACA, SECUNDARIA, PRINCIPAL }

@export var nome := "Arma"
@export var modelo: PackedScene
@export var tipo := Tipo.FOGO
## Espaço que a arma ocupa. Comprar outra do mesmo espaço substitui a atual.
@export var lugar := Lugar.PRINCIPAL

@export_group("Loja")
@export var preco := 0
@export var preco_municao := 100
@export_multiline var descricao := ""

@export_group("Dano")
@export var dano := 25.0
@export var multiplicador_cabeca := 2.0
## Só na faca: golpe pelas costas.
@export var multiplicador_costas := 1.0
## Balins por tiro. O dano vale para cada um.
@export_range(1, 16) var chumbos := 1
## Ate esta distancia, em metros, o dano e cheio.
@export var alcance_cheio := 15.0
## Distancia maxima do tiro.
@export var alcance := 60.0
## Fracao do dano que sobra no alcance maximo.
@export_range(0, 1) var dano_no_limite := 0.4

@export_group("Cadencia e municao")
@export var tiros_por_minuto := 360.0
@export var automatica := false
@export var pente := 12
@export var reserva := 60
@export var tempo_recarga := 1.3

@export_group("Precisao")
## Angulos em graus.
@export var dispersao := 0.7
@export var dispersao_movendo := 2.2
@export_range(0, 1) var dispersao_mirando := 0.25
@export var coice_vertical := 1.5
@export var coice_lateral := 0.5
## Campo de visao ao mirar, em relacao ao normal.
@export_range(0.2, 1) var zoom := 0.78
## Mira telescópica: some com a arma e mostra a luneta.
@export var luneta := false

@export_group("Primeira pessoa")
@export var pos_quadril := Vector3(0.17, -0.2, -0.42)
@export var pos_mira := Vector3(0, -0.092, -0.36)

@export_group("Sons")
@export var som_tiro: AudioStream
@export var som_recarga: AudioStream
@export var som_seco: AudioStream
## Distancia, em metros, em que o tiro e ouvido.
@export var barulho := 70.0


func intervalo_ticks() -> int:
	return maxi(1, roundi(3600.0 / tiros_por_minuto))


func recarga_ticks() -> int:
	return roundi(tempo_recarga * 60.0)


func dano_a(distancia: float) -> float:
	var t := clampf(inverse_lerp(alcance_cheio, alcance, distancia), 0, 1)
	return dano * lerpf(1.0, dano_no_limite, t)
