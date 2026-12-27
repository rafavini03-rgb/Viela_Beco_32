extends "res://testes/telas.gd"
## Roteiro de tres processos: --papel=host, --papel=a (acha a sala pela busca) e --papel=b (entra
## por IP). Passa por equipes, todos contra todos e bots, sempre voltando para a sala.
## Com --saida, o host e o cliente a fotografam as telas.

var raiz: Control


func ate(cond: Callable, segundos: float) -> bool:
	var fim_em := Time.get_ticks_msec() + segundos * 1000
	while Time.get_ticks_msec() < fim_em:
		if cond.call():
			return true
		await get_tree().process_frame
	return cond.call()


func foto(nome: String) -> void:
	if Ajustes.tem_arg("saida"):
		await super(Ajustes.arg("papel") + "_" + nome)


func na_sala() -> bool:
	return is_instance_valid(raiz._sala) and raiz.partida == null


func na_partida(modo: String) -> bool:
	if raiz.partida == null or raiz.partida.eu == null or raiz.partida.estado.get("modo") != modo:
		return false
	p = raiz.partida
	return true


func _ready() -> void:
	raiz = get_parent()
	ModoDisputa.DADOS.resultado = 3.0
	match Ajustes.arg("papel"):
		"host":
			await _host()
		_:
			await _cliente(Ajustes.arg("papel") == "a")


## Poe os dois frente a frente no Largo.
func _duelo(a: Jogador, b: Jogador) -> void:
	por(a, Vector3(0, 0.02, 16))
	por(b, Vector3(0, 0.02, 10))


func _host() -> void:
	confere(await ate(func() -> bool: return Rede.perfis.size() == 3, 25), "tres na sala")
	Rede.mudar_regra("modo", "equipes")
	Rede.mudar_regra("meta", 3)
	Rede.escolher_equipe(0)
	confere(await ate(func() -> bool: return Rede.perfis.values().filter(func(x: Dictionary) -> bool: return x["equipe"] == 1).size() == 2, 6), "os dois clientes escolheram Azuis")
	await foto("1_sala")
	Rede.comecar()
	confere(await ate(func() -> bool: return na_partida("equipes") and p._prontos.size() == 2, 25), "equipes: os dois carregaram")
	var m: ModoPvp = p.modo
	var b: Array[Jogador] = p.pessoas().filter(func(j: Jogador) -> bool: return j != p.eu)
	confere(b[0].equipe == 1 and b[1].equipe == 1 and p.eu.equipe == 0, "equipes respeitadas")
	# Quem carregou antes pode ja ter comprado a submetralhadora: o preco dela conta como dinheiro
	confere(p.jogadores.values().all(func(j: Jogador) -> bool:
		return j.dinheiro + (Catalogo.ARMAS[2].preco if j.armas[2] == 2 else 0) == ModoDisputa.DADOS.dinheiro_inicial), "todos com o mesmo dinheiro")
	confere(not m.pode_ferir(b[0], b[1]) and not m.pode_ferir(p.eu, b[0]), "sem fogo amigo, e quem nasceu esta protegido")
	await ticks(170)
	confere(m.pode_ferir(p.eu, b[0]), "a protecao acaba")
	for i in 3:
		if not await ate(func() -> bool: return b[0].vivo() and p.tick >= b[0].protegido_ate, 8): break
		p._ferir(b[0], p.eu, 999, false)
		await ticks(20)
	confere(m.pontos[0] == 3 and p.estado["fase"] == "fim" and p.estado["vencedor"] == 0, "3 abates: Vermelhos venceram")
	confere(p.eu.dinheiro == 1000 + 900 and b[0].dinheiro <= 1000 + 600, "dinheiro por abate e por morte")
	await foto("2_fim")
	confere(await ate(na_sala, 8), "voltou para a sala")
	await ticks(60)

	Rede.mudar_regra("modo", "todos")
	Rede.comecar()
	confere(await ate(func() -> bool: return na_partida("todos") and p._prontos.size() == 2, 25), "todos: carregou de novo")
	m = p.modo
	b = p.pessoas().filter(func(j: Jogador) -> bool: return j != p.eu)
	await ticks(200)
	confere(m.pode_ferir(b[0], b[1]) and m.pode_ferir(b[0], p.eu), "todos contra todos")
	# O cliente a derruba o host com tiros de verdade
	var a: Jogador = b[0] if b[0].nome == "Ana" else b[1]
	confere(await ate(func() -> bool:
		if p.tick % 40 == 0 and p.eu.vivo(): _duelo(a, p.eu)
		return a.abates > 0, 25), "tiros do cliente derrubam o host")
	m._ate = p.tick + 30
	await ticks(50)
	confere(p.estado["fase"] == "fim" and p.estado["vencedor"] == a.id, "o tempo acabou e quem estava na frente venceu")
	confere(await ate(na_sala, 8), "voltou para a sala")
	await ticks(60)

	Rede.mudar_regra("modo", "bots")
	Rede.mudar_regra("meta", 15)
	Rede.comecar()
	confere(await ate(func() -> bool: return na_partida("bots") and p._prontos.size() == 2, 25), "bots: carregou")
	var mb: ModoBots = p.modo
	confere(mb.vidas == 12 and mb.juntos() == 9, "12 vidas e ate 9 bots para 3 jogadores")
	for j in p.pessoas():
		j.vida_base = 100000
		j.vida = 100000
	var chefe := [false]
	confere(await ate(func() -> bool:
		if p.tick % 90 == 0:
			for j: Jogador in p.jogadores.values():
				if j.id < 0 and j.vivo():
					chefe[0] = chefe[0] or j.tipo_bot == 6
					p._ferir(j, p.eu, 9999, false)
					break
		return p.estado["fase"] == "fim", 45), "bots derrubados: %d" % mb.derrubados)
	confere(chefe[0] and p.estado["venceu"], "com chefe, e a equipe venceu")
	await ate(na_sala, 8)
	await ticks(60)

	Rede.comecar()
	confere(await ate(func() -> bool: return na_partida("bots") and p._prontos.size() == 2, 25), "bots de novo")
	mb = p.modo
	mb.vidas = 1
	await ticks(200)
	for j in p.pessoas():
		p._ferir(j, null, 9999, false)
	await ticks(60)
	confere(p.estado["fase"] == "jogo" and mb.vidas == 0, "a ultima vida ainda conta")
	confere(await ate(func() -> bool: return p.pessoas().any(func(j: Jogador) -> bool: return j.vivo()), 6), "um voltou")
	for j in p.pessoas():
		p._ferir(j, null, 9999, false)
	await ticks(60)
	confere(p.estado["fase"] == "fim" and not p.estado["venceu"], "sem vidas, a equipe perde")
	await ate(func() -> bool: return Rede.perfis.size() == 1, 15)
	fim()


func _cliente(a: bool) -> void:
	if a:
		raiz.menu.pagina(true)
		confere(await ate(func() -> bool: return not Rede.busca.salas.is_empty(), 12), "busca achou a sala")
		await foto("0_amigos")
		if Rede.busca.salas.is_empty():
			return fim()
		var s := Rede.busca.salas[0]
		confere(s["nome"] == "Dona" and s["porta"] == int(Ajustes.arg("porta")), "sala de %s na porta %d" % [s["nome"], s["porta"]])
		raiz.menu.entrar.emit(s["ip"], s["porta"])
	confere(await ate(na_sala, 15), "entrou na sala")
	confere(await ate(func() -> bool: return Rede.sala["jogadores"].size() == 3, 20), "ve os tres jogadores")
	Rede.escolher_equipe(1)
	await foto("1_sala")
	confere(await ate(func() -> bool: return na_partida("equipes"), 30), "partida de equipes abriu")
	await foto("2_jogo")
	confere(p.loja_aberta(p.eu), "loja aberta ao nascer")
	p.comprar(Catalogo.Item.ARMA, 2)
	confere(await ate(func() -> bool: return p.eu.armas[2] == 2, 3), "comprou pela rede")
	confere(await ate(func() -> bool: return p.estado["fase"] == "fim" and raiz._fim != null, 40), "viu o fim: %s" % [p.estado["pontos"]])
	await foto("3_fim")
	confere(await ate(na_sala, 10), "voltou para a sala com o host")
	confere(await ate(func() -> bool: return na_partida("todos"), 30), "todos contra todos abriu")
	if a:
		await ticks(200)
		await ate(func() -> bool:
			if not is_instance_valid(p): return true
			var h: Jogador = p.jogadores.get(1)
			if h and h.vivo() and p.eu.vivo():
				mirar(p._bonecos[1].position + Vector3(0, 0.9, 0))
				dedo(3, raiz._toque._dados("atirar")[0], p.tick % 16 < 5)
			if p.eu.pente == 0: Input.action_press("recarregar")
			else: Input.action_release("recarregar")
			return p.estado["fase"] == "fim", 40)
		await foto("4_todos")
	confere(await ate(na_sala, 40), "voltou para a sala")
	confere(await ate(func() -> bool: return na_partida("bots"), 30), "Player vs Bots abriu")
	confere(await ate(func() -> bool: return is_instance_valid(p) and p.jogadores.values().any(func(j: Jogador) -> bool: return j.id < 0), 12), "ve os bots")
	await foto("5_bots")
	confere(await ate(na_sala, 70), "voltou para a sala")
	confere(await ate(func() -> bool: return na_partida("bots") and p.estado["fase"] == "fim", 45), "viu a derrota")
	await foto("6_derrota")
	raiz._voltar()
	await ticks(30)
	confere(raiz.menu.visible, "saiu para o menu")
	fim()
