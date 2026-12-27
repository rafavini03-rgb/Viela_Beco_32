extends Node
## Ajuda dos roteiros automaticos: anda, mira, aperta e confere.

var p: Partida
var falhas := 0


func comecar() -> void:
	while get_parent().partida == null:
		await get_tree().process_frame
	p = get_parent().partida
	if p.eu == null:
		await p.pronta
	await ticks(20)


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func confere(ok: bool, texto: String) -> void:
	if not ok:
		falhas += 1
	print("  %s %s" % ["ok   " if ok else "FALHA", texto])


func fim() -> void:
	print("RESULTADO: %s" % ("tudo certo" if falhas == 0 else "%d falha(s)" % falhas))
	get_tree().quit(1 if falhas else 0)


func por(j: Jogador, pos: Vector3) -> void:
	j.position = pos
	j.velocity = Vector3.ZERO
	j.force_update_transform()


func mirar(alvo: Vector3) -> void:
	var d := alvo - p.eu.olhos()
	p.controle.giro = fposmod(atan2(-d.x, -d.z), TAU)
	p.controle.inclinacao = atan2(d.y, Vector2(d.x, d.z).length())


func toque_em(acao: String, n := 3) -> void:
	Input.action_press(acao)
	await ticks(n)
	Input.action_release(acao)
	await ticks(2)


## Anda ate cada ponto, em linha reta. Pula se ficar preso. Devolve o indice onde travou, ou -1.
func trilha(pontos: Array, correr := false) -> int:
	Input.action_press("frente")
	if correr:
		Input.action_press("correr")
	var travou := -1
	for i in pontos.size():
		var alvo: Vector3 = pontos[i]
		var limite := 420
		var antes := p.eu.position
		while limite > 0:
			var d := alvo - p.eu.position
			d.y = 0
			if d.length() < 0.35:
				break
			p.controle.giro = fposmod(atan2(-d.x, -d.z), TAU)
			if limite % 20 == 0 and limite < 420:
				if p.eu.position.distance_to(antes) < 0.15:
					Input.action_press("pular")
				antes = p.eu.position
			else:
				Input.action_release("pular")
			limite -= 1
			await get_tree().physics_frame
		if limite == 0 or absf(p.eu.position.y - alvo.y) > 0.5:
			travou = i
			print("    parou em ", p.eu.position, " indo para ", alvo)
			break
	for a in ["frente", "correr", "pular"]:
		Input.action_release(a)
	await ticks(15)
	return travou
