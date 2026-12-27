class_name ModoWaves
extends Modo
## Ondas cada vez mais difíceis, com loja entre elas e chefe a cada 5. Os números ficam em
## ondas/waves.tres. Feito para um jogador, mas nada aqui depende disso.

const DADOS: DadosOndas = preload("res://ondas/waves.tres")
const CORPO_FICA := 150  # ticks

var onda := 0
var fase := "intervalo"  # intervalo, onda, fim

var _ate := 0            # tick em que o intervalo acaba
var _faltam := 0         # ainda vao chegar
var _chefe := false
var _proximo := 0
var _corpos := {}        # id -> tick para sumir
var _mudou := true


func iniciar() -> void:
	for j in partida.pessoas():
		j.dinheiro = DADOS.dinheiro_inicial
	_ate = partida.tick + roundi(DADOS.primeiro_intervalo * 60)


func usa_portoes() -> bool:
	return true


func pode_ferir(autor: Jogador, alvo: Jogador) -> bool:
	return autor.equipe != alvo.equipe


func vivos() -> int:
	var n := 0
	for j: Jogador in partida.jogadores.values():
		if j.id < 0 and j.vivo():
			n += 1
	return n


## O jogador não quer esperar o intervalo acabar.
func adiantar() -> void:
	if fase == "intervalo":
		_ate = mini(_ate, partida.tick + 60)
		_mudou = true


func tick() -> void:
	var t := partida.tick
	for id: int in _corpos.keys():
		if t >= _corpos[id]:
			_corpos.erase(id)
			partida.tirar_jogador(id)
	match fase:
		"intervalo":
			if t >= _ate:
				_comecar_onda()
		"onda":
			if t >= _proximo and (_faltam > 0 or _chefe) and vivos() < DADOS.juntos(onda):
				_chegar()
			elif _faltam == 0 and not _chefe and vivos() == 0:
				_terminar_onda()
	if _mudou:
		_mudou = false
		partida.contar({"modo": "waves", "onda": onda, "fase": fase, "ate": _ate, "faltam": _faltam + int(_chefe) + vivos(),
			"loja": fase == "intervalo", "tem_chefe": onda > 0 and onda % DADOS.chefe_a_cada == 0})


func _comecar_onda() -> void:
	onda += 1
	fase = "onda"
	_faltam = DADOS.quantos(onda)
	_chefe = onda % DADOS.chefe_a_cada == 0
	_proximo = partida.tick + 60
	_mudou = true
	partida.sinal("onda_comeca")
	# Senao, apagar tudo uma vez deixaria os inimigos quase cegos ate o fim
	for c in partida.mapa.caixas:
		if not c.ligada:
			partida.mudar_energia(c.setor, true)


func _chegar() -> void:
	_proximo = partida.tick + roundi(DADOS.segundos_entre_chegadas * randf_range(0.6, 1.4) * 60)
	var vida := 1.0 + DADOS.vida_por_onda * (onda - 1)
	var dano := DADOS.dano_base * (1.0 + DADOS.dano_por_onda * (onda - 1))
	var tipo := DADOS.sortear(onda)
	# O chefe entra no meio da onda
	if _chefe and _faltam <= DADOS.quantos(onda) / 2.0:
		_chefe = false
		tipo = DADOS.chefe
	else:
		_faltam -= 1
	partida.criar_bot(tipo, partida.mapa.nascimento_bot(partida.pessoas()), 1, vida, dano)
	_mudou = true


func _terminar_onda() -> void:
	fase = "intervalo"
	_ate = partida.tick + roundi(DADOS.intervalo * 60)
	_mudou = true
	for j in partida.pessoas():
		j.dinheiro += DADOS.bonus_onda + DADOS.bonus_por_onda * onda
		if j.vivo():
			j.vida = minf(j.vida + j.vida_max() * DADOS.cura_no_fim, j.vida_max())
	partida.sinal("onda_termina")


func ao_morrer(alvo: Jogador, autor: Jogador, cabeca: bool) -> float:
	_mudou = true
	if alvo.id < 0:
		_corpos[alvo.id] = partida.tick + CORPO_FICA
		if autor and autor.id > 0:
			var d := TiposBot.LISTA[alvo.tipo_bot].dinheiro
			if autor.arma.tipo == DadosArma.Tipo.FACA:
				d += DADOS.bonus_faca
			elif cabeca:
				d += DADOS.bonus_cabeca
			autor.dinheiro += d
		return -1.0
	if partida.pessoas().all(func(j: Jogador) -> bool: return not j.vivo()):
		fase = "fim"
	return -1.0
