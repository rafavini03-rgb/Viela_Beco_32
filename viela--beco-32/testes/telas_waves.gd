extends "res://testes/telas.gd"
## Fotografa o modo Waves com toque: armas na mao, loja, portao, inimigos, chefe e fim de jogo.


func tocar(t: Toque, nome: String) -> void:
	var a: Vector2 = t._dados(nome)[0]
	dedo(6, a, true)
	await ticks(3)
	dedo(6, a, false)
	await ticks(3)


func _ready() -> void:
	var raiz := get_parent()
	await foto("a_menu")
	raiz.menu.waves.emit()
	await comecar()
	var m: ModoWaves = p.modo
	m._ate = 1 << 30
	p.eu.dinheiro = 9000
	var t: Toque = raiz._toque
	await ticks(5)
	await tocar(t, "loja")
	confere(raiz._loja != null, "botao abre a loja")
	await foto("b_loja")
	p.comprar(Catalogo.Item.COLETE, 1)
	raiz._fechar_loja()
	por(p.eu, Vector3(0, 0.02, 15))
	mirar(Vector3(0, 1.5, 0))
	for i in range(2, 6):
		p.eu.dinheiro = 9000
		p.comprar(Catalogo.Item.ARMA, i)
		await ticks(40)
		await foto("c_arma%d" % i)
		await tocar(t, "mirar")
		await ticks(25)
		await foto("d_mira%d" % i)
		await tocar(t, "mirar")
		await ticks(20)
	await tocar(t, "trocar")
	await ticks(30)
	confere(p.eu.lugar == 0, "botao troca para a faca")
	Input.action_press("atirar")
	await ticks(4)
	await foto("e_faca")
	Input.action_release("atirar")
	var g := p.mapa.portoes[0]
	por(p.eu, g.position + Vector3(0, 0.05, 1.9))
	mirar(g.position + Vector3.UP * 1.4)
	p.controle.pedir_arma(2)
	await ticks(30)
	await foto("f_portao")
	await tocar(t, "usar")
	confere(g.aberto, "botao USA abre o portao")
	await ticks(100)
	await foto("g_aberto")
	por(p.eu, Vector3(0, 0.02, 19))
	p.controle.giro = 0
	p.controle.inclinacao = 0
	for i in 7:
		var b := p.criar_bot(TiposBot.LISTA[i], Vector3(-4.2 + i * 1.4, 0.05, 13), 1)
		b.giro = PI
		p._cerebros.erase(b.id)
	await ticks(20)
	for b: Jogador in p.jogadores.values():
		if b.id < 0: b.giro = PI
	p.set_physics_process(false)
	await foto("h_inimigos")
	p.set_physics_process(true)
	for b: Jogador in p.jogadores.values():
		if b.id < 0: p._ferir(b, p.eu, 9999, true)
	m._ate = p.tick
	await ticks(400)
	await foto("i_onda")
	p._ferir(p.eu, null, 9999, false)
	await ticks(40)
	await foto("j_fim")
	confere(raiz._fim != null, "tela de fim")
	fim()
