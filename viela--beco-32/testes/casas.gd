extends "res://testes/base.gd"
## Casas abertas, portas e caixas de energia. Rode com --treino e --fixed-fps 60.


func porta_em(x: float, y: float, z: float) -> Porta:
	for pt in p.mapa.portas:
		if pt.position.distance_to(lugar(x, y, z)) < 0.4:
			return pt
	return null


func _ready() -> void:
	await comecar()
	var eu := p.eu
	print("PORTAS")
	confere(p.mapa.portas.size() == 10, "%d portas no mapa" % p.mapa.portas.size())
	confere(p.mapa.portas.all(func(q: Porta) -> bool: return not q.aberta), "todas comecam fechadas")
	# A navegacao carrega em outra linha de execucao; aqui os ticks passam mais rapido que o relogio
	var ate := Time.get_ticks_msec() + 3000
	while p.mapa.caminho(lugar(0, 0, 9), lugar(0, 0, 2)).size() < 2 and Time.get_ticks_msec() < ate:
		await get_tree().physics_frame
	for q in p.mapa.portas:
		var frente := q.global_transform * Vector3(0, 0.05, 0.9)
		var tras := q.global_transform * Vector3(0, 0.05, -0.9)
		var r := p.mapa.caminho(frente, tras)
		var total := 0.0
		for i in range(1, r.size()):
			total += r[i].distance_to(r[i - 1])
		if r.is_empty() or r[-1].distance_to(tras) > 0.6 or total > 2.3:
			confere(false, "caminho pela porta %d em %v: de %v a %v, %s" % [q.indice, q.position, frente, tras, r])
	for caso: Array in [["correr", true], ["", false], ["agachar", false]]:
		var q := porta_em(4.5, 0, 0.9)
		q.mudar(false, 1, false, false)
		confere(not p.mapa.livre(lugar(4.5, 1.4, 2), lugar(4.5, 1.4, -1)), "fechada, tapa a visao")
		por(eu, lugar(4.5, 0.03, 2.8))
		var d := lugar(4.5, 0, -1.4) - eu.position
		p.controle.giro = fposmod(atan2(-d.x, -d.z), TAU)
		await ticks(3)
		if caso[0]: Input.action_press(caso[0])
		Input.action_press("frente")
		var menor := 99.0
		var n := 0
		while eu.position.distance_to(lugar(4.5, 0, -1.2)) > 0.5 and n < 200:
			n += 1
			await ticks(1)
			if n > 15: menor = minf(menor, Vector2(eu.velocity.x, eu.velocity.z).length())
		Input.action_release("frente")
		if caso[0]: Input.action_release(caso[0])
		var v: float = {"correr": 6.0, "": 4.0, "agachar": 2.0}[caso[0]]
		confere(q.aberta and n < 200 and menor > v * 0.9, "%s: abriu sem frear (menor velocidade %.1f)" % [caso[0] if caso[0] else "andar", menor])
	await ticks(20)
	var q := porta_em(4.5, 0, 0.9)
	por(eu, lugar(4.5, 0.03, -0.1))
	await ticks(20)
	await toque_em("usar")
	confere(not q.aberta and not p.mapa.livre(lugar(4.5, 1.4, 2), lugar(4.5, 1.4, -1)), "USAR fecha a porta")
	await ticks(60)
	confere(not q.aberta, "parado ao lado, ela continua fechada")
	await toque_em("usar")
	confere(q.aberta, "USAR abre de novo")

	for par: Array in [[lugar(4.4, 3, -8.8), lugar(4.5, 0, -1.4)], [lugar(-5, 3, -7.6), lugar(-4.5, 0, -2)]]:
		var r := p.mapa.caminho(par[0], par[1])
		var total := 0.0
		for i in range(1, r.size()):
			total += r[i].distance_to(r[i - 1])
		confere(not r.is_empty() and r[-1].distance_to(par[1]) < 0.6 and total < 18.0, "inimigos usam a escada de dentro: %.0f m" % total)

	print("CASAS")
	var rotas := {
		"casa de tijolo ate a laje": rota([Vector3(-0.4, 0, -0.5), Vector3(-4.5, 0, -0.5), Vector3(-4.5, 0, -2.0), Vector3(-7.1, 0, -1.7), Vector3(-7.1, 3, -7.2), Vector3(-5, 3, -7.4)]),
		"casa amarela, do beco a passagem": rota([Vector3(0, 0, 6.6), Vector3(3, 0, 6.4), Vector3(3, 0, 2)]),
		"casa verde, de baixo ate a rua de cima": rota([Vector3(4.5, 0, 2), Vector3(4.5, 0, -1.4), Vector3(6.1, 0, -1.5), Vector3(6.1, 3, -7.6), Vector3(3, 3, -8.6), Vector3(3, 3, -11)]),
		"casa azul": rota([Vector3(0, 3, -11), Vector3(-3.2, 3, -11), Vector3(-3, 3, -14), Vector3(-3, 3, -17)]),
		"vestiario": rota([Vector3(-9.8, 6, -46), Vector3(-9.8, 6, -48.4)]),
	}
	for nome: String in rotas:
		por(eu, (rotas[nome][0] as Vector3) + Vector3.UP * 0.05)
		await ticks(5)
		confere(await trilha(rotas[nome], true) < 0, nome)

	print("ENERGIA")
	for c in p.mapa.caixas:
		por(eu, c.frente() + Vector3.UP * 0.1)
		await ticks(5)
		var do_setor := p.mapa.lampadas.filter(func(l: Lampada) -> bool: return l.setor == c.setor)
		await toque_em("usar")
		var apagou := do_setor.all(func(l: Lampada) -> bool: return not l.acesa)
		await toque_em("usar")
		confere(do_setor.size() > 0 and apagou and do_setor.all(func(l: Lampada) -> bool: return l.acesa), "%s: apaga e acende %d lampadas" % [p.mapa.setores[c.setor], do_setor.size()])
	fim()
