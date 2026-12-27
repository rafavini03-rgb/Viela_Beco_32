class_name ModoCapture
extends Modo
## Achar os refens, solta-los e leva-los ate a extracao, escondido ou lutando. Cada resgate
## concluido deixa o proximo mais dificil. Os numeros ficam em resgate/capture.tres.

const DADOS: DadosCapture = preload("res://resgate/capture.tres")

## O que passa de um resgate para o outro. Vazio: comeca do zero.
static var carreira := {}

var nivel := 1
var fase := "preparo"  # preparo, missao, fim
var refens: Array[Jogador] = []

var _saida := Vector3.ZERO
var _inicio := 0
var _alarme := false
var _salvos := 0
var _ganho := 0
var _resumo: Array = []
var _venceu := false
var _lugares: PackedStringArray = []
var _mudou := true


func iniciar() -> void:
	for z in range(1, partida.mapa.zonas.size()):
		partida.abrir_zona(z)
	nivel = carreira.get("nivel", 1)
	for j in partida.pessoas():
		j.dinheiro = carreira.get("dinheiro", DADOS.dinheiro_inicial)
		if carreira.has("armas"):
			j.armas.assign(carreira["armas"])
			j.reservas.assign(carreira["reservas"])
			for l in 3:
				j.pentes[l] = Catalogo.ARMAS[j.armas[l]].pente if j.armas[l] != Catalogo.NADA else 0
			j.melhorias.assign(carreira["melhorias"])
			j.colete = carreira["colete"]
			j.colete_vida = carreira["colete_vida"]
			j.vida = j.vida_max()
		_saida = j.position
	_por_refens()
	_por_vigias()


func _por_refens() -> void:
	var lugares := partida.mapa.refens.duplicate()
	lugares.shuffle()
	var tipo: DadosBot = null
	for d in TiposBot.LISTA:
		if d.refem:
			tipo = d
	for i in mini(DADOS.refens(nivel), lugares.size()):
		var r := partida.criar_bot(tipo, lugares[i][1], 0)
		r.humor = Jogador.Humor.PRESO
		partida.trocar_cerebro(r, CerebroRefem.new(partida, r, tipo))
		refens.append(r)
		var z := partida.mapa.zonas[lugares[i][0]]
		if not z in _lugares:
			_lugares.append(z)


func _por_vigias() -> void:
	var rotas: Array = partida.mapa.rondas.values()
	rotas.shuffle()
	for i in DADOS.inimigos(nivel):
		var d := DADOS.sortear(nivel)
		var rota: Array
		if i < refens.size():
			# Um guarda fica ao lado de cada refem
			var r := refens[i].position
			var q := partida.mapa.chao_perto(r + Vector3(1.6 if r.x < 0 else -1.6, 0, 1.4))
			rota = [q]
			if i == 0 and nivel % DADOS.chefe_a_cada == 0:
				d = DADOS.chefe
		else:
			rota = rotas[i % rotas.size()]
		var onde: Vector3 = rota.pick_random()
		if i >= refens.size() + rotas.size():
			rota = rota.duplicate()
			rota.reverse()
		var b := partida.criar_bot(d, onde, 1, 1.0 + DADOS.vida_por_nivel * (nivel - 1), DADOS.dano_base)
		var sentidos: DadosBot = d.duplicate()
		sentidos.visao_luz = DADOS.visao_luz
		sentidos.visao_escuro = DADOS.visao_luz * DADOS.visao_escuro
		partida.trocar_cerebro(b, CerebroVigia.new(partida, b, sentidos, rota))


func pode_ferir(autor: Jogador, alvo: Jogador) -> bool:
	return autor.equipe != alvo.equipe or alvo.refem()


func vigias() -> Array[CerebroVigia]:
	var r: Array[CerebroVigia] = []
	for c: Cerebro in partida.cerebros():
		if c is CerebroVigia and c.j.vivo():
			r.append(c)
	return r


func tick() -> void:
	if fase == "fim":
		_contar()
		return
	if fase == "preparo":
		for j in partida.pessoas():
			if j.position.distance_to(_saida) > 8.0:
				fase = "missao"
				_inicio = partida.tick
				_mudou = true
	for r in refens:
		if r.vivo() and r.humor in [Jogador.Humor.SEGUINDO, Jogador.Humor.ESPERANDO] and r.position.distance_to(partida.mapa.extracao) < 3.4:
			_salvar(r)
	if refens.all(func(r: Jogador) -> bool: return not r.vivo() or r.humor == Jogador.Humor.SALVO):
		_acabar(_salvos > 0)
	_contar()


func _salvar(r: Jogador) -> void:
	r.humor = Jogador.Humor.SALVO
	_salvos += 1
	_mudou = true
	_ganho += DADOS.por_refem
	_resumo.append(["Refém entregue", DADOS.por_refem])
	if r.vida >= r.vida_max():
		_ganho += DADOS.bonus_ileso
		_resumo.append(["Saiu ileso", DADOS.bonus_ileso])
	partida.sinal("onda_termina")


func _acabar(ganhou: bool) -> void:
	fase = "fim"
	_venceu = ganhou
	_mudou = true
	if not ganhou:
		return
	var alvo := DADOS.tempo_alvo + DADOS.tempo_por_refem * (refens.size() - 1)
	var resta := 1.0 - (partida.tick - _inicio) / 60.0 / alvo
	if resta > 0.0:
		_resumo.append(["Bônus de tempo", roundi(DADOS.bonus_tempo * resta / 10.0) * 10])
		_ganho += _resumo[-1][1]
	if not _alarme:
		_ganho += DADOS.bonus_fantasma
		_resumo.append(["Ninguém deu o alarme", DADOS.bonus_fantasma])
	for j in partida.pessoas():
		j.dinheiro += _ganho
		carreira = {"nivel": nivel + 1, "dinheiro": j.dinheiro, "armas": j.armas.duplicate(), "reservas": j.reservas.duplicate(),
			"melhorias": j.melhorias.duplicate(), "colete": j.colete, "colete_vida": j.colete_vida}


func _contar() -> void:
	if not _mudou:
		return
	_mudou = false
	partida.contar({"modo": "capture", "fase": fase, "nivel": nivel, "inicio": _inicio, "acabou": partida.tick, "salvos": _salvos, "total": refens.size(),
		"vivos": refens.filter(func(r: Jogador) -> bool: return r.vivo()).size(), "lugares": _lugares, "loja": fase == "preparo",
		"venceu": _venceu, "resumo": _resumo, "ganho": _ganho})


func ao_morrer(alvo: Jogador, autor: Jogador, _cabeca: bool) -> float:
	_mudou = true
	if alvo.id > 0:
		if partida.pessoas().all(func(j: Jogador) -> bool: return not j.vivo()):
			_acabar(false)
	elif alvo.refem():
		partida.avisar("Um refém caiu")
	elif autor and autor.id > 0:
		autor.dinheiro += TiposBot.LISTA[alvo.tipo_bot].dinheiro / 2
	return -1.0


func alarme() -> void:
	_alarme = true


func barulho(onde: Vector3, tipo: Ruido, alcance := 0.0) -> void:
	var raio: float = [DADOS.som_agachado, DADOS.som_andar, DADOS.som_correr, DADOS.som_lampada, DADOS.som_caixa, alcance * DADOS.som_tiro, DADOS.som_porta][tipo]
	for v in vigias():
		v.ouvir(onde, raio)


func usar(j: Jogador) -> bool:
	var r := partida.refem_perto(j)
	if r:
		_mandar(r, j, r.humor != Jogador.Humor.SEGUINDO)
		return true
	var c := partida.caixa_perto(j)
	if c == null or not c.ligada:
		return false  # apagada, quem liga e a Partida, como nos outros modos
	partida.mudar_energia(c.setor, false)
	barulho(c.global_position, Ruido.CAIXA)
	# O vigia livre mais perto vai religar
	var perto := 45.0
	var quem: CerebroVigia = null
	for v in vigias():
		var d := v.j.position.distance_to(c.global_position)
		if v.livre_para_religar() and d < perto:
			perto = d
			quem = v
	if quem:
		quem.religar(c.setor)
	return true


## Com alguem seguindo, todos esperam. Senao, todos os soltos voltam a seguir.
func ordem(j: Jogador) -> void:
	var soltos := refens.filter(func(r: Jogador) -> bool: return r.vivo() and r.humor in [Jogador.Humor.SEGUINDO, Jogador.Humor.ESPERANDO])
	var seguir := soltos.all(func(r: Jogador) -> bool: return r.humor == Jogador.Humor.ESPERANDO)
	for r: Jogador in soltos:
		_mandar(r, j, seguir)


func _mandar(r: Jogador, j: Jogador, seguir: bool) -> void:
	(partida.cerebro_de(r) as CerebroRefem).mandar(j, seguir)
	partida.falar(r, "voz_alerta_%d" % (absi(r.id) % 3))
	_mudou = true
