extends "res://testes/base.gd"
## Procura inimigos que prendem em quinas ou quase nao atiram. Rode com --waves e --fixed-fps 60.
## --semente=N muda o sorteio. Cada caso: um bot, um jogador parado em lugar aberto, 10 segundos.

const ALVOS := [Vector3(0, 0.02, 12), Vector3(0, 0.02, 2), Vector3(0, 3.05, -14), Vector3(0, 6.05, -40)]


func _ready() -> void:
	seed(int(Ajustes.arg("semente", "1")))
	await comecar()
	var eu := p.eu
	eu.vida_base = 60000
	p.modo._ate = 1 << 30
	for z in range(1, 4):
		p.abrir_zona(z)
	var casos := 0
	var ruins := 0
	for volta in int(Ajustes.arg("voltas", "2")):
		for i in range(1, 7):
			for alvo: Vector3 in ALVOS:
				eu.vida = 60000
				por(eu, alvo)
				var de := Vector3(1, 0.02, 19)
				if volta > 0 or alvo != ALVOS[0]:
					var a := randf() * TAU
					de = p.mapa.chao_perto(alvo + Vector3(cos(a), 0, sin(a)) * randf_range(4, 9))
				var b := p.criar_bot(TiposBot.LISTA[i], de, 1)
				var c := p.cerebro_de(b)
				var via := 0
				var trocas := 0
				var antes := false
				for n in 600:
					await get_tree().physics_frame
					via += int(c.vendo)
					trocas += int(c.vendo != antes)
					antes = c.vendo
				casos += 1
				var dano := (60000 - eu.vida) / 10
				# O disparo pode errar; o que nao pode e passar 10 s sem gastar bala
				if dano <= 0.5:
					ruins += 1
					print("  RUIM %s de %v alvo %v: dano %.1f, via %d de 600, trocas %d, parou em %v a %.1f m, caminho %d/%d, pente %d" % [b.nome, de, alvo, dano, via, trocas, b.position,
						b.position.distance_to(alvo), c._ponto, c._caminho.size(), b.pente])
				p.tirar_jogador(b.id)
				await ticks(2)
	confere(ruins == 0, "%d de %d casos quase sem dano" % [ruins, casos])
	fim()
