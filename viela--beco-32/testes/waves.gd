extends "res://testes/base.gd"
## Roteiro do modo Waves: loja, coletes, faca, portoes, caminhos, bots, chefe e fim de jogo.
## Rode com --fixed-fps 60 para passar mais rapido que o relogio.


func bots() -> Array[Jogador]:
	var r: Array[Jogador] = []
	for j: Jogador in p.jogadores.values():
		if j.id < 0:
			r.append(j)
	return r


func limpar() -> void:
	for b in bots():
		p.tirar_jogador(b.id)


func trocar(l: int) -> void:
	p.controle.pedir_arma(l)
	await ticks(Jogador.TROCA + 4)


func _ready() -> void:
	await comecar()
	var eu := p.eu
	var m: ModoWaves = p.modo
	print("LOJA E ARMAS")
	confere(eu.dinheiro == ModoWaves.DADOS.dinheiro_inicial, "comeca com R$ %d" % eu.dinheiro)
	m._ate = 1 << 30  # segura o intervalo
	p.comprar(Catalogo.Item.ARMA, 4)
	confere(eu.armas[2] == Catalogo.NADA and eu.dinheiro == ModoWaves.DADOS.dinheiro_inicial, "sem dinheiro, sem fuzil")
	eu.dinheiro = 100000
	por(eu, Vector3(0, 0.02, 19))
	mirar(Vector3(0, 1.6, 10))
	for i in range(2, 6):
		var antes := eu.dinheiro
		p.comprar(Catalogo.Item.ARMA, i)
		await ticks(Jogador.TROCA + 4)
		var a := eu.arma
		confere(a == Catalogo.ARMAS[i] and antes - eu.dinheiro == a.preco and eu.pente == a.pente, "comprou %s" % a.nome)
		var b := p.criar_bot(TiposBot.LISTA[1], eu.position + Vector3(0, 0, -5), 1)
		p._cerebros.erase(b.id)
		b.vida_base = 1000; b.vida = 1000
		await ticks(3)
		mirar(b.position + Vector3(0, 0.9, 0))
		await toque_em("atirar", 1)
		await ticks(3)
		confere(b.vida < 1000 and eu.pente < a.pente, "%s tira %.0f a 5 m" % [a.nome, 1000 - b.vida])
		limpar()
	eu.pente = 0
	await toque_em("recarregar")
	await ticks(eu.arma.recarga_ticks() + 5)
	confere(eu.pente == eu.arma.pente, "recarga do rifle")
	var res := eu.reserva
	p.comprar(Catalogo.Item.MUNICAO, 2)
	confere(eu.reserva == eu.arma.reserva and res < eu.reserva, "municao comprada")
	Input.action_press("mirar")
	await ticks(30)
	confere(p._visao.na_luneta(), "luneta do rifle")
	Input.action_release("mirar")
	await ticks(20)

	print("FACA")
	await trocar(1)
	for costas: bool in [false, true]:
		var b := p.criar_bot(TiposBot.LISTA[1], eu.position + Vector3(0, 0, -1.3), 1)
		p._cerebros.erase(b.id)
		b.vida_base = 1000; b.vida = 1000
		b.giro = 0.0 if costas else PI
		p.controle.giro = 0
		var ja := b
		await ticks(1)
		b.giro = 0.0 if costas else PI
		p._resolver_faca(eu, p._meu_comando())
		confere(ja.vida < 1000, "faca %s tira %.0f" % ["pelas costas" if costas else "de frente", 1000 - ja.vida])
		limpar()

	print("COLETE E MELHORIAS")
	for i in 3:
		p.comprar(Catalogo.Item.COLETE, i)
		var c := Catalogo.COLETES[i]
		eu.vida = 100
		var f := Jogador.new()
		p._ferir(eu, f, 40, false)
		f.free()
		confere(absf(eu.vida - (100 - 40 * (1 - c.absorcao))) < 0.1 and eu.colete_vida < c.resistencia, "%s: 40 de dano tira %.0f" % [c.nome, 100 - eu.vida])
	Input.action_press("frente")
	await ticks(30)
	var z := eu.position.z
	await ticks(30)
	Input.action_release("frente")
	confere(absf((z - eu.position.z) * 2 - 4 * 0.82) < 0.15, "colete pesado: %.2f m/s" % ((z - eu.position.z) * 2))
	p.comprar(Catalogo.Item.MELHORIA, 0)
	confere(eu.vida_max() == 125, "vida maxima %.0f" % eu.vida_max())
	eu.vida = 20
	p.comprar(Catalogo.Item.CURATIVO, 0)
	confere(eu.vida == 80, "curativo")

	print("PORTOES E CAMINHOS")
	var largo := Vector3(0, 0, 9)
	for zona in range(0, 4):
		if zona > 0:
			var g: Portao = null
			for o in p.mapa.portoes:
				if o.zona == zona and g == null: g = o
			confere(not p.mapa.zona_aberta(zona) and chega(largo, p.mapa._bots[zona][0]) > 2.0, "%s fechado" % p.mapa.zonas[zona])
			por(eu, g.position + Vector3(0, 0.05, 1.2))
			await ticks(3)
			var antes := eu.dinheiro
			await toque_em("usar")
			confere(antes - eu.dinheiro == g.preco and p.mapa.zona_aberta(zona), "abriu %s por R$ %d" % [p.mapa.zonas[zona], g.preco])
			# A navegacao atualiza em outra linha de execucao: no jogo leva uns 35 ms, mas aqui os
			# ticks passam mais rapido que o relogio. Espera por tempo de verdade
			var ate := Time.get_ticks_msec() + 2000
			while chega(p.mapa._bots[zona][0], largo) > 0.8 and Time.get_ticks_msec() < ate:
				await get_tree().physics_frame
		for b: Vector3 in p.mapa._bots[zona]:
			var falta := chega(b, largo)
			if falta > 0.8:
				confere(false, "caminho de %v ate o largo para a %.1f m" % [b, falta])
		confere(true, "%d chegadas conferidas em %s" % [p.mapa._bots[zona].size(), p.mapa.zonas[zona]])

	print("BOTS ANDAM ATE O JOGADOR")
	eu.vida_base = 60000
	eu.vida = 60000
	eu.colete = Catalogo.NADA
	for zona in range(0, 4):
		por(eu, Vector3(0, 0.02, 15))
		for k in 2:
			var de: Vector3 = p.mapa._bots[zona][k * (p.mapa._bots[zona].size() - 1)]
			var b := p.criar_bot(TiposBot.LISTA[0], de, 1)
			var n := 0
			while b.position.distance_to(eu.position) > 2.0 and n < 2400:
				n += 1
				await get_tree().physics_frame
			confere(n < 2400, "de %v chega em %.0f s%s" % [de, n / 60.0, "" if n < 2400 else ", parou em %v" % b.position])
			if zona == 0 and k == 0:
				var v := eu.vida
				await ticks(180)
				confere(eu.vida < v, "e golpeia: %.0f de dano em 3 s" % (v - eu.vida))
			limpar()
	print("BOTS ATIRAM")
	for i in range(1, 7):
		por(eu, Vector3(0, 0.02, 12))
		var b := p.criar_bot(TiposBot.LISTA[i], Vector3(1, 0.02, 19), 1)
		var v := eu.vida
		await ticks(600)
		confere(eu.vida < v, "%s: %.0f de dano por segundo" % [b.nome, (v - eu.vida) / 10])
		limpar()

	print("ONDAS")
	m._ate = p.tick
	var chefes := 0
	for onda in range(1, 7):
		var vistos := {}
		var maximo := 0
		var lim := 60 * 200
		while (m.onda < onda or m.fase == "onda") and lim > 0:
			lim -= 1
			await get_tree().physics_frame
			maximo = maxi(maximo, m.vivos())
			for b in bots():
				if b.vivo() and not vistos.has(b.id):
					vistos[b.id] = true
					chefes += int(b.tipo_bot == 6)
				if b.vivo() and p.tick % 90 == 0:
					p._ferir(b, eu, 99999, false)
		confere(lim > 0 and vistos.size() == ModoWaves.DADOS.quantos(onda) + int(onda % 5 == 0) and maximo <= 8, "onda %d: %d inimigos, ate %d juntos" % [onda, vistos.size(), maximo])
		m.adiantar()
	confere(chefes == 1, "chefe na onda 5")
	eu.vida = 1
	p._ferir(eu, null, 999, false)
	await ticks(5)
	confere(p.estado["fase"] == "fim" and get_parent()._fim != null, "cair acaba a partida na onda %d" % p.estado["onda"])
	fim()


## Distancia entre o fim do caminho e o destino.
func chega(de: Vector3, ate: Vector3) -> float:
	var c := p.mapa.caminho(de, ate)
	return INF if c.is_empty() else c[-1].distance_to(ate)
