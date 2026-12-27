extends "res://testes/base.gd"
## Roteiro do modo Capture: caminhos, sentidos dos inimigos, energia, faca, refens e fim.
## Rode com --fixed-fps 60.

var m: ModoCapture


func vigia(onde: Vector3, giro: float, rota: Array = [], tipo := 1) -> CerebroVigia:
	var d := TiposBot.LISTA[tipo]
	var b := p.criar_bot(d, onde, 1)
	b.giro = giro
	var s: DadosBot = d.duplicate()
	s.visao_luz = ModoCapture.DADOS.visao_luz
	s.visao_escuro = s.visao_luz * ModoCapture.DADOS.visao_escuro
	var c := CerebroVigia.new(p, b, s, rota)
	c._passo = 0
	p.trocar_cerebro(b, c)
	return c


func limpar() -> void:
	for j: Jogador in p.jogadores.values():
		if j.id < 0 and not j.refem():
			p.tirar_jogador(j.id)


func _ready() -> void:
	await comecar()
	m = p.modo
	var eu := p.eu
	var e := CerebroVigia.Estado
	print("MISSAO")
	confere(m.refens.size() == 1 and m.vigias().size() == ModoCapture.DADOS.inimigos(1), "resgate 1: %d refem, %d inimigos, em %s" % [m.refens.size(), m.vigias().size(), m._lugares])
	confere(p.estado["loja"] and p.loja_aberta(eu), "loja aberta no preparo")
	confere(p.mapa.caixas.size() == 6 and p.mapa.rondas.size() == 8, "6 caixas e 8 rondas no mapa")
	for r: Array in p.mapa.refens:
		var c := p.mapa.caminho(r[1], p.mapa.extracao)
		confere(not c.is_empty() and c[-1].distance_to(p.mapa.extracao) < 0.8, "de %v ate a extracao: %d pontos" % [r[1], c.size()])
	for rota: Array in p.mapa.rondas.values():
		for i in rota.size():
			var c := p.mapa.caminho(rota[i], rota[(i + 1) % rota.size()])
			if c.is_empty() or c[-1].distance_to(rota[(i + 1) % rota.size()]) > 0.8:
				confere(false, "ronda quebrada em %v" % rota[i])
	for c in p.mapa.caixas:
		confere(p.mapa.chao_perto(c.frente()).distance_to(c.frente()) < 0.6, "caixa de %s alcancavel" % p.mapa.setores[c.setor])
	limpar()

	print("VISAO E ENERGIA")
	eu.vida_base = 60000; eu.vida = 60000
	var alvo := lugar(0, 3.05, -13)
	var posto := lugar(0, 3.05, -21)
	por(eu, alvo)
	await ticks(20)
	var luz := p.luz_do(eu)
	var v := vigia(posto, PI)
	v._base = PI
	var n := 0
	while v.estado != e.COMBATE and n < 600:
		n += 1
		await ticks(1)
	confere(n < 600, "na luz (%.2f), descoberto a 8 m em %.1f s" % [luz, n / 60.0])
	limpar()
	p.mudar_energia(3, false)
	await ticks(20)
	confere(p.luz_do(eu) < luz * 0.7, "sem energia a luz cai de %.2f para %.2f" % [luz, p.luz_do(eu)])
	v = vigia(posto, PI)
	await ticks(300)
	confere(v.estado == e.PATRULHA, "no escuro, 5 s sem ser visto no mesmo lugar")
	v.j.giro = 0; v._giro = 0; v._base = 0
	limpar()
	v = vigia(posto, 0.0)
	v._base = 0
	p.mudar_energia(3, true)
	por(eu, posto + Vector3(0, 0, 5))
	Input.action_press("agachar")
	await ticks(180)
	confere(v.estado == e.PATRULHA, "agachado pelas costas, nao e visto")
	Input.action_release("agachar")

	print("AUDICAO")
	for caso: Array in [["correr", 7.0, true], ["correr", 13.0, false], ["", 7.0, false]]:
		limpar()
		por(eu, lugar(-5, 6.05, -40))
		await ticks(20)
		v = vigia(lugar(-5, 6.05, -40 - caso[1]), 0.0)
		v._base = 0
		if caso[0]: Input.action_press(caso[0])
		p.controle.giro = -PI / 2
		Input.action_press("frente")
		await ticks(35)
		confere((v.estado != e.PATRULHA) == caso[2], "%s a %d m: %s" % [caso[0] if caso[0] else "andar", caso[1], "ouviu" if v.estado != e.PATRULHA else "nao ouviu"])
		Input.action_release("frente")
		if caso[0]: Input.action_release(caso[0])
	limpar()
	# Do Campinho ao Mirante ha linha livre; parede no caminho abafaria o tiro
	por(eu, lugar(0, 6.05, -31.5))
	v = vigia(lugar(0, 9.05, -51), 0.0)
	v._base = 0
	mirar(lugar(0, 30, 10))
	await toque_em("atirar")
	await ticks(10)
	confere(v.estado == e.BUSCA, "tiro de pistola a 20 m poe em busca")
	por(eu, lugar(0, 0.02, 15))
	n = 0
	while v.estado != e.PATRULHA and n < 60 * 60:
		n += 1
		await ticks(1)
	confere(n < 3600, "volta a patrulhar em %.0f s" % (n / 60.0))

	print("CAIXA DE ENERGIA E FACA")
	limpar()
	var cx := p.mapa.caixas[3]
	por(eu, cx.frente() + Vector3.UP * 0.1)
	v = vigia(lugar(6, 3.05, -20.5), 0.0, [lugar(6, 3, -20.5)])
	await ticks(5)
	await toque_em("usar")
	confere(not cx.ligada and p.mapa.lampadas.all(func(l: Lampada) -> bool: return l.acesa == (l.setor != 3)), "USAR apaga so a %s" % p.mapa.setores[3])
	confere(v.estado == e.SUSPEITA and v._caixa == 3, "um vigia vai religar")
	por(eu, lugar(0, 0.02, 15))
	n = 0
	while not cx.ligada and n < 1800:
		n += 1
		await ticks(1)
	confere(cx.ligada, "religou em %.0f s" % (n / 60.0))
	limpar()
	por(eu, lugar(0, 6.05, -39))
	v = vigia(lugar(0, 6.05, -40.4), 0.0)
	v._base = 0
	var outro := vigia(lugar(8, 6.05, -40), -PI / 2)
	outro._base = -PI / 2
	p.controle.giro = 0
	p.controle.pedir_arma(1)
	Input.action_press("agachar")
	await ticks(24)
	await toque_em("atirar")
	confere(not v.j.vivo() and outro.estado == e.PATRULHA, "faca elimina em silencio")
	Input.action_release("agachar")
	por(eu, lugar(0, 0.02, 15))
	outro.ronda = [lugar(1.5, 6, -40)]
	await ticks(600)
	confere(v.j.has_meta("achado"), "o colega acha o corpo")
	limpar()
	v = vigia(lugar(0, 0.05, 9), PI)
	var vida := eu.vida
	await ticks(400)
	confere(eu.vida < vida and v.estado == e.COMBATE, "em combate atira: %.0f de dano" % (vida - eu.vida))
	limpar()

	print("REFEM")
	var r := m.refens[0]
	por(eu, r.position + Vector3(0, 0, 1.3))
	await ticks(5)
	await toque_em("usar")
	confere(r.humor == Jogador.Humor.SEGUINDO, "solto e seguindo")
	por(eu, r.position + Vector3(0, 0, 1.3))
	await toque_em("ordem")
	confere(r.humor == Jogador.Humor.ESPERANDO, "ordem de esperar")
	await toque_em("ordem")
	# Leva pelo caminho inteiro, andando de verdade
	var pontos: Array = Array(p.mapa.caminho(eu.position, p.mapa.extracao))
	pontos.pop_front()
	var longe := 0.0
	Input.action_press("frente")
	n = 0
	while not pontos.is_empty() and n < 60 * 90 and m.fase != "fim":
		n += 1
		var d: Vector3 = pontos[0] - eu.position
		if Vector2(d.x, d.z).length() < 0.4:
			pontos.pop_front()
			continue
		p.controle.giro = fposmod(atan2(-d.x, -d.z), TAU)
		await ticks(1)
		longe = maxf(longe, r.position.distance_to(eu.position))
	Input.action_release("frente")
	await ticks(240)
	confere(longe < 7.0, "refem acompanhou de perto: no maximo %.1f m" % longe)
	confere(m.fase == "fim" and p.estado["venceu"] and get_parent()._fim != null, "entregue em %.0f s: R$ %d %s" % [n / 60.0, m._ganho, m._resumo])

	print("CARREIRA")
	var ganho := eu.dinheiro
	get_parent()._voltar()
	get_parent()._jogar_capture()
	await ticks(5)
	await comecar()
	m = p.modo
	confere(m.nivel == 2 and p.eu.dinheiro == ganho, "resgate 2 com R$ %d guardados" % p.eu.dinheiro)
	p._ferir(m.refens[0], p.eu, 9999, false)
	await ticks(5)
	confere(p.estado["fase"] == "fim" and not p.estado["venceu"], "perder o refem falha o resgate")
	ModoCapture.carreira["nivel"] = 5
	get_parent()._voltar()
	get_parent()._jogar_capture()
	await ticks(5)
	await comecar()
	m = p.modo
	confere(m.refens.size() == 3 and m.vigias().any(func(c: CerebroVigia) -> bool: return c.j.tipo_bot == 6), "resgate 5: 3 refens, %d inimigos e o chefe" % m.vigias().size())
	p.eu.vida_base = 60000; p.eu.vida = 60000
	var antes := {}
	for c in m.vigias(): antes[c] = c.j.position
	await ticks(1200)
	var andaram := antes.keys().filter(func(c: CerebroVigia) -> bool: return c.j.position.distance_to(antes[c]) > 2.0).size()
	confere(andaram >= m.vigias().size() - 5, "%d de %d fizeram ronda" % [andaram, antes.size()])
	fim()
