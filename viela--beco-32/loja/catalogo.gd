class_name Catalogo
## Tudo o que existe para usar e comprar. A posição na lista é o número que viaja pela rede:
## acrescente itens no fim.

enum Item { ARMA, MUNICAO, COLETE, MELHORIA, CURATIVO }

const NADA := 255
const FACA := 0
const PISTOLA := 1
const PRECO_CURATIVO := 250
const CURA := 60.0
const ARMAS: Array[DadosArma] = [preload("res://armas/faca.tres"), preload("res://armas/pistola.tres"),
	preload("res://armas/submetralhadora.tres"), preload("res://armas/escopeta.tres"),
	preload("res://armas/fuzil.tres"), preload("res://armas/rifle.tres")]
const COLETES: Array[DadosColete] = [preload("res://loja/colete_leve.tres"), preload("res://loja/colete_medio.tres"),
	preload("res://loja/colete_pesado.tres")]
const MELHORIAS: Array[DadosMelhoria] = [preload("res://loja/melhoria_vida.tres"), preload("res://loja/melhoria_recarga.tres"),
	preload("res://loja/melhoria_velocidade.tres")]


## Preço para este jogador, ou -1 se ele não pode comprar isso agora.
static func preco(j: Jogador, item: int, i: int) -> int:
	match item:
		Item.ARMA:
			if i <= FACA or i >= ARMAS.size() or i in j.armas:
				return -1
			return ARMAS[i].preco
		Item.MUNICAO:
			if i < 0 or i > 2 or j.armas[i] == NADA or ARMAS[j.armas[i]].reserva == 0 or j.reservas[i] >= ARMAS[j.armas[i]].reserva:
				return -1
			return ARMAS[j.armas[i]].preco_municao
		Item.COLETE:
			if i < 0 or i >= COLETES.size() or (j.colete == i and j.colete_vida >= COLETES[i].resistencia):
				return -1
			return COLETES[i].preco
		Item.MELHORIA:
			if i < 0 or i >= MELHORIAS.size() or j.melhorias[i] >= MELHORIAS[i].niveis:
				return -1
			return MELHORIAS[i].preco_do_nivel(j.melhorias[i])
		Item.CURATIVO:
			return PRECO_CURATIVO if j.vida < j.vida_max() else -1
	return -1


## Host: entrega o item. O preço já foi cobrado.
static func entregar(j: Jogador, item: int, i: int) -> void:
	match item:
		Item.ARMA:
			j.receber_arma(i)
		Item.MUNICAO:
			j.reservas[i] = ARMAS[j.armas[i]].reserva
		Item.COLETE:
			j.colete = i
			j.colete_vida = COLETES[i].resistencia
		Item.MELHORIA:
			j.melhorias[i] += 1
			if MELHORIAS[i].efeito == DadosMelhoria.Efeito.VIDA:
				j.vida += MELHORIAS[i].valor
		Item.CURATIVO:
			j.vida = minf(j.vida + CURA, j.vida_max())
