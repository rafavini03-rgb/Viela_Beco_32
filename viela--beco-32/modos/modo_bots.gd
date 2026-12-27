class_name ModoBots
extends ModoDisputa
## Player vs Bots: a equipe toda contra os inimigos. Ganha ao derrubar a meta, com um chefe no
## meio. As vidas sao da equipe: quando acabam, quem cai nao volta.

const CORPO_FICA := 150  # ticks

var vidas := 0
var derrubados := 0
var venceu := false

var _chegaram := 0
var _chefe := true
var _proximo := 180
var _corpos := {}


func entrou(j: Jogador) -> void:
	super(j)
	vidas += DADOS.vidas_por_jogador


func nascimento(j: Jogador) -> Transform3D:
	return longe_dos_outros(partida.mapa.nascimentos("A"), j)


func vivos() -> int:
	return partida.jogadores.values().filter(func(j: Jogador) -> bool: return j.id < 0 and j.vivo()).size()


func juntos() -> int:
	return mini(DADOS.maximo_bots, DADOS.bots_base + DADOS.bots_por_jogador * partida.pessoas().size())


func _jogar() -> void:
	var t := partida.tick
	for id: int in _corpos.keys():
		if t >= _corpos[id]:
			_corpos.erase(id)
			partida.tirar_jogador(id)
	if t >= _proximo and _chegaram < regras["meta"] and vivos() < juntos():
		_chegar()
	if t % 30 == 0 and vidas <= 0 and partida.pessoas().all(func(j: Jogador) -> bool: return not j.vivo() and j.renasce_em == 0):
		acabar()


func _chegar() -> void:
	_proximo = partida.tick + roundi(DADOS.segundos_entre_bots * randf_range(0.6, 1.4) * 60)
	_chegaram += 1
	var parte := float(_chegaram) / int(regras["meta"])
	var ondas: DadosOndas = ModoWaves.DADOS
	var tipo := ondas.sortear(1 + int(parte * 8))
	if _chefe and parte >= 0.5:
		_chefe = false
		tipo = ondas.chefe
		partida.avisar("O chefe chegou")
	var dif: int = regras["dificuldade"]
	var dados: DadosDisputa = DADOS
	partida.criar_bot(tipo, partida.mapa.nascimento_bot(partida.pessoas()), 1, dados.vida[dif], dados.dano[dif])


func ao_morrer(alvo: Jogador, autor: Jogador, _cabeca: bool) -> float:
	_mudou = true
	if alvo.id < 0:
		_corpos[alvo.id] = partida.tick + CORPO_FICA
		derrubados += 1
		if autor and autor.id > 0:
			autor.dinheiro += TiposBot.LISTA[alvo.tipo_bot].dinheiro
		if derrubados >= regras["meta"]:
			venceu = true
			acabar()
		return -1.0
	alvo.dinheiro += DADOS.por_morte
	if vidas <= 0:
		return -1.0
	vidas -= 1
	return DADOS.renascer


func _contar() -> Dictionary:
	return {"vidas": vidas, "derrubados": derrubados, "venceu": venceu}
