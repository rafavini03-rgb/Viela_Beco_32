extends "res://testes/telas_waves.gd"
## Fotografa o modo Capture com toque.


func _ready() -> void:
	var raiz := get_parent()
	await foto("a_menu")
	raiz.menu.capture.emit()
	await comecar()
	var m: ModoCapture = p.modo
	var t: Toque = raiz._toque
	p.eu.vida_base = 5000
	p.eu.vida = 5000
	await foto("b_preparo")
	p.controle.giro = 0.0
	var cx := p.mapa.caixas[3]
	por(p.eu, cx.frente() + Vector3(0.4, 0.1, 0.9))
	mirar(cx.global_position)
	await ticks(20)
	await foto("c_caixa")
	por(p.eu, cx.frente() + Vector3(0, 0.1, 0))
	await ticks(5)
	await tocar(t, "usar")
	confere(not cx.ligada, "botao USA desliga a caixa")
	por(p.eu, Vector3(0, 3.05, -10.5))
	p.controle.giro = 0
	p.controle.inclinacao = 0
	await ticks(20)
	await foto("d_apagado")
	p.mudar_energia(3, true)
	await ticks(20)
	await foto("e_aceso")
	for r in m.refens:
		por(p.eu, r.position + Vector3(1.2 if r.position.x < 0 else -1.2, 0, 1.2))
		mirar(r.position + Vector3.UP * 0.8)
		await ticks(20)
		await foto("f_refem")
		await tocar(t, "usar")
		confere(r.humor == Jogador.Humor.SEGUINDO, "botao USA solta o refem")
		await ticks(20)
		await tocar(t, "ordem")
		confere(r.humor == Jogador.Humor.ESPERANDO, "botao REFEM manda esperar")
		await foto("g_espera")
		await tocar(t, "ordem")
		por(r, p.mapa.extracao + Vector3(0, 0, -5))
		por(p.eu, p.mapa.extracao + Vector3(1.5, 0, 2))
	mirar(p.mapa.extracao + Vector3(0, 1, -3))
	await ticks(12)
	await foto("h_extracao")
	await ticks(150)
	await foto("i_fim")
	confere(raiz._fim != null, "tela de fim")
	fim()
