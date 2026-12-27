extends "res://testes/base.gd"
## Roteiro de um jogador: movimento, rotas do mapa, pistola, lampadas e boneco.


func _ready() -> void:
	await comecar()
	confere(p.mapa.zonas.size() == 4 and p.mapa.portoes.all(func(g: Portao) -> bool: return g.aberto), "treino com todos os portoes abertos")
	print("MOVIMENTO")
	var eu := p.eu
	confere(eu.no_chao and absf(eu.position.y) < 0.05, "nasce no chao: %v" % eu.position)
	por(eu, lugar(0, 0.02, 19)); p.controle.giro = 0
	await ticks(5)
	for m: Array in [["andar", "", 4.0], ["correr", "correr", 6.0], ["agachar", "agachar", 2.0]]:
		if m[1]: Input.action_press(m[1])
		Input.action_press("frente")
		await ticks(30)
		var z := eu.position.z
		await ticks(30)
		confere(absf((z - eu.position.z) * 2 - m[2]) < 0.15, "%s: %.2f m/s" % [m[0], (z - eu.position.z) * 2])
		Input.action_release("frente")
		if m[1]: Input.action_release(m[1])
		await ticks(30)
		por(eu, lugar(0, 0.02, 19))
	var topo := 0.0
	Input.action_press("pular")
	for i in 60:
		await get_tree().physics_frame
		topo = maxf(topo, eu.position.y)
	Input.action_release("pular")
	confere(topo > 1.02 and topo < 1.3 and eu.no_chao, "pulo de %.2f m, uma vez so" % topo)

	print("ROTAS")
	var rotas := {
		"beco e escadaria": rota([Vector3(0, 0, 9), Vector3(0, 0, -1.8), Vector3(0, 3, -8.5), Vector3(0.6, 3, -17), Vector3(2.5, 3, -19)]),
		"cruza e lado leste": rota([Vector3(0, 0, 9), Vector3(0, 0, 2), Vector3(7.6, 0, 1.8), Vector3(7.8, 3, -5.5), Vector3(7.8, 3, -11), Vector3(0.3, 3, -11)]),
		"casa por dentro": rota([Vector3(-4, 0, 9), Vector3(-4, 0, 6.5), Vector3(-2.8, 0, 3.5), Vector3(-2.6, 0, 2.55), Vector3(0, 0, 2.55)]),
		"lajes do oeste": rota([Vector3(-8.6, 0, 9), Vector3(-8.6, 3, 1.2), Vector3(-5, 3, 1.6), Vector3(-4.5, 3, 0.6), Vector3(-4.5, 3, -1.8), Vector3(-3.9, 3, -8), Vector3(0, 3, -8.6)]),
		"caixotes ate a laje leste": rota([Vector3(3.1, 0, 9.8), Vector3(3.1, 1, 8.55), Vector3(4.15, 2, 8.55), Vector3(4.15, 3, 7.0)]),
	}
	for nome: String in rotas:
		var r: Array = rotas[nome]
		por(eu, (r[0] as Vector3) + Vector3.UP * 0.05)
		await ticks(5)
		var t := await trilha(r)
		confere(t == -1, nome)

	print("PISTOLA")
	por(eu, lugar(0, 0.02, 15))
	var z: Jogador = p.jogadores[ModoLivre.TREINO]
	await ticks(30)
	var tiros := 0
	while z.vivo() and tiros < 8:
		mirar(z.position + Vector3(0, 0.9, 0))
		await ticks(2)
		await toque_em("atirar")
		tiros += 1
		await ticks(16)
	confere(not z.vivo() and tiros <= 5, "boneco caiu com %d tiros no corpo" % tiros)
	confere(eu.pente == 12 - tiros, "pente em %d" % eu.pente)
	await toque_em("recarregar")
	await ticks(85)
	confere(eu.pente == 12 and eu.reserva == 60 - tiros, "recarga: %d / %d" % [eu.pente, eu.reserva])
	await ticks(100)
	confere(z.vivo(), "boneco voltou")
	mirar(z.position + Vector3(0, 1.59, 0))
	await ticks(1)
	await toque_em("atirar")
	confere(z.vida < 55, "tiro na cabeca: vida em %.0f" % z.vida)
	Input.action_press("atirar")
	await ticks(60)
	Input.action_release("atirar")
	confere(eu.pente == 10, "segurar o botao da um tiro so (semiautomatica)")

	print("LAMPADAS")
	por(eu, lugar(0, 0.02, 7))
	await ticks(5)
	var l: Lampada = null
	for o in p.mapa.lampadas:
		if o.tipo == "poste" and o.position.distance_to(lugar(0.65, 2.6, 4)) < 0.5: l = o
	var antes := p.mapa.luz_em(lugar(0, 1, 4)).get_luminance()
	mirar(l.global_position)
	await ticks(3)
	await toque_em("atirar")
	var depois := p.mapa.luz_em(lugar(0, 1, 4)).get_luminance()
	confere(not l.acesa and depois < antes * 0.6, "poste quebrado: luz de %.2f para %.2f" % [antes, depois])

	print("QUEDA")
	por(eu, Vector3(100, -10, 0))
	await ticks(60)
	confere(not eu.vivo(), "cair do mapa mata")
	await ticks(200)
	confere(eu.vivo() and eu.no_chao, "e renasce")
	fim()
