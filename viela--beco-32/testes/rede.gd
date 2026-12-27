extends "res://testes/base.gd"
## Roteiro de dois processos. Um com --host e outro com --entrar=IP, ambos com este roteiro.


func _ready() -> void:
	if Ajustes.tem_arg("recusa"):
		var m: String = await Rede.encerrado
		confere(m.contains(Ajustes.arg("recusa")), "recusado: " + m)
		await ticks(5)
		confere(get_parent().menu.visible, "menu na tela")
		fim()
		return
	await comecar()
	if p.sou_host():
		await _host()
	else:
		await _cliente()


func _host() -> void:
	while p.jogadores.size() < 2:
		await ticks(5)
	var o: Jogador = p.jogadores.values()[1]
	print("HOST: entrou ", o.nome)
	por(p.eu, lugar(0, 0.02, 17))
	por(o, lugar(0, 0.02, 9))
	var i := 0
	while p.jogadores.size() > 1 and i < 60 * 44:
		# Anda de lado: o cliente tem de acertar um alvo em movimento
		Input.action_press("direita" if int(i / 50.0) % 2 == 0 else "esquerda")
		Input.action_release("esquerda" if int(i / 50.0) % 2 == 0 else "direita")
		i += 1
		await get_tree().physics_frame
		if p.eu.mortes > 0 and i % 60 == 0 and p.eu.vivo() and p.eu.position.z < 15:
			por(p.eu, lugar(0, 0.02, 17))
		if i == 60 * int(Ajustes.arg("cai-em", "999")):
			print("HOST: fechando de proposito")
			OS.kill(OS.get_process_id())
	print("HOST: abates do cliente = ", o.abates if is_instance_valid(o) else -1, ", lampadas quebradas = ", p.mapa.lampadas.filter(func(l: Lampada) -> bool: return not l.inteira).size())
	get_tree().quit()


func _cliente() -> void:
	var host: Jogador = p.jogadores[1]
	await ticks(60)
	confere(p.eu.position.distance_to(lugar(0, 0, 9)) < 1.0, "host me colocou em %v" % p.eu.position)
	if Ajustes.tem_arg("espera-queda"):
		var ini := Time.get_ticks_msec()
		var m: String = await Rede.encerrado
		confere(true, "queda percebida em %.1f s: %s" % [(Time.get_ticks_msec() - ini) / 1000.0, m])
		await ticks(5)
		confere(get_parent().menu.visible and get_parent().partida == null, "voltou ao menu sem travar")
		fim()
		return
	var c0 := p.correcoes
	var t := await trilha(rota([Vector3(0, 0, 2), Vector3(0, 0, -1.8), Vector3(0, 3, -8.6), Vector3(0, 0, -1.5), Vector3(0, 0, 9)]), true)
	confere(t == -1, "subiu e desceu a escadaria prevendo o movimento")
	for k in 3:
		await toque_em("pular", 5)
		await ticks(50)
	confere(p.correcoes - c0 <= 6, "correcoes de previsao: %d" % (p.correcoes - c0))
	var acertos := 0
	for k in 10:
		var vida := host.vida
		mirar(p._bonecos[1].position + Vector3(0, 1.2, 0))  # acima do caixote do Largo
		await toque_em("atirar")
		await ticks(26)
		if host.vida < vida: acertos += 1
		if not host.vivo(): break
	confere(acertos >= 3, "tiros certos em alvo andando: %d" % acertos)
	confere(not host.vivo(), "host caiu")
	var l: Lampada = p.mapa.lampadas[0]
	for o in p.mapa.lampadas:
		if o.position.distance_to(lugar(0.65, 2.6, 4)) < 0.5: l = o
	mirar(l.global_position)
	await ticks(4)
	await toque_em("atirar")
	await ticks(40)
	confere(not l.acesa, "lampada quebrou pelo host")
	await toque_em("recarregar")
	await ticks(130)
	confere(p.eu.pente == 12, "recarga confirmada: %d / %d" % [p.eu.pente, p.eu.reserva])
	var c1 := p.correcoes
	p.comprar(Catalogo.Item.ARMA, 3)
	p.comprar(Catalogo.Item.COLETE, 2)
	await ticks(60)
	confere(p.eu.arma == Catalogo.ARMAS[3] and p.eu.colete == 2, "compra pela rede: %s e colete %d" % [p.eu.arma.nome, p.eu.colete])
	await toque_em("atirar")
	p.controle.pedir_arma(1)
	await ticks(60)
	confere(p.eu.pentes[2] == 5 and p.eu.lugar == 0, "tiro de escopeta e troca para a faca")
	confere(p.correcoes - c1 <= 4, "correcoes com compra e troca: %d" % (p.correcoes - c1))
	var c2 := p.correcoes
	var porta: Porta = null
	for q in p.mapa.portas:
		if q.position.distance_to(lugar(4.5, 0, 0.9)) < 0.4: porta = q
	confere(await trilha(rota([Vector3(0, 0, 9), Vector3(0, 0, 0.4), Vector3(0.45, 0, 0.35)]), true) < 0, "chegou na caixa do beco")
	var do_beco := p.mapa.lampadas.filter(func(o: Lampada) -> bool: return o.setor == 2 and o.inteira)
	await toque_em("usar")
	await ticks(40)
	confere(not p.mapa.caixas[2].ligada and do_beco.all(func(o: Lampada) -> bool: return not o.acesa), "cliente apagou a luz do beco")
	await toque_em("usar")
	await ticks(40)
	confere(p.mapa.caixas[2].ligada, "e acendeu de novo")
	confere(not porta.aberta and await trilha(rota([Vector3(0, 0, 2), Vector3(4.5, 0, 2), Vector3(4.5, 0, -1.4)]), true) < 0 and porta.aberta, "cliente passou pela porta correndo")
	confere(p.correcoes - c2 <= 4, "correcoes com porta e caixa: %d" % (p.correcoes - c2))
	print("  total de correcoes: ", p.correcoes)
	Rede.sair()
	await ticks(30)
	fim()
