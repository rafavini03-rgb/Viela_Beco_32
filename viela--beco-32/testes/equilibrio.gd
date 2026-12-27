extends "res://testes/base.gd"
## Um jogador automatico, de habilidade mediana, joga Waves ate cair. Serve para acertar a
## dificuldade. Rode com --fixed-fps 60 e --semente=N.

const ORDEM := [[0, 2], [2, 0], [0, 4], [2, 1], [3, 0], [3, 1], [2, 2], [3, 0], [3, 2], [3, 0], [3, 1], [3, 0]]


func _ready() -> void:
	await comecar()
	seed(int(Ajustes.arg("semente")))
	var d := DadosBot.new()
	d.erro = 2.0
	d.reacao = 0.3
	d.rajada = 8
	d.pausa = 0.35
	d.distancia = 12.0
	d.visao_luz = 45.0
	d.visao_escuro = 22.0
	var c := Cerebro.new(p, p.eu, d)
	var m: ModoWaves = p.modo
	var feito := 0
	var antes := ""
	var vida := 0.0
	var ini := 0
	var tiros := {}
	var perdas: Array[String] = []
	var ultima := 0.0
	while m.fase != "fim" and m.onda < 25:
		await get_tree().process_frame
		if p.eu.pente == 0 and p.eu.reserva == 0:
			p.controle.pedir_arma(2 if p.eu.lugar == 2 else 1)
		for b: Jogador in p.jogadores.values():
			if b.disparou and b.id < 0:
				tiros[b.nome] = tiros.get(b.nome, 0) + 1
		var total := p.eu.vida + p.eu.colete_vida
		if total < ultima:
			perdas.append("%d(%s)" % [ultima - total, ",".join(p.jogadores.values().filter(func(b: Jogador) -> bool: return b.id < 0 and b.disparou).map(func(b: Jogador) -> String: return b.nome))])
		ultima = total
		var k := c.comando(p.tick)
		p.controle.giro = k.giro
		p.controle.inclinacao = clampf(k.inclinacao, -1.5, 1.5)
		var a := {"correr": Comando.CORRER, "atirar": Comando.ATIRAR, "recarregar": Comando.RECARREGAR, "pular": Comando.PULAR}
		for n: String in a:
			if k.tem(a[n]): Input.action_press(n)
			else: Input.action_release(n)
		for e: Array in [["frente", k.mover.y], ["tras", -k.mover.y], ["direita", k.mover.x], ["esquerda", -k.mover.x]]:
			if m.fase == "onda" and e[1] > 0.3: Input.action_press(e[0])
			else: Input.action_release(e[0])
		if m.fase != antes:
			if m.fase == "onda":
				vida = p.eu.vida + p.eu.colete_vida
				ini = p.tick
				tiros.clear()
				perdas.clear()
			elif antes == "onda":
				print("  onda %d: %d s, vida %d, R$ %d, %s" % [m.onda, (p.tick - ini) / 60, p.eu.vida, p.eu.dinheiro, p.eu.arma.nome])
				if m.fase == "fim":
					print("    tiros ", tiros, " perdas ", perdas)
				p.comprar(Catalogo.Item.CURATIVO, 0)
				p.comprar(Catalogo.Item.MUNICAO, 2)
				p.comprar(Catalogo.Item.MUNICAO, 1)
				while feito < ORDEM.size():
					var o: Array = ORDEM[feito]
					var preco := Catalogo.preco(p.eu, o[0], o[1])
					if preco > p.eu.dinheiro:
						break
					p.comprar(o[0], o[1])
					feito += 1
				if p.eu.armas[2] != 255:
					p.controle.pedir_arma(3)
				if p.eu.colete == 255 and feito > 1:
					p.comprar(Catalogo.Item.COLETE, 1)
			antes = m.fase
	print("CAIU na onda %d com %d derrubados" % [m.onda, p.eu.abates])
	get_tree().quit()
