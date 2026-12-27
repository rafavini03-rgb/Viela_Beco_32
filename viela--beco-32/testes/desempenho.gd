extends "res://testes/base.gd"
## Mede o custo do quadro sem limite de FPS, olhando para o trecho mais cheio do mapa.


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var ini := Time.get_ticks_msec()
	await comecar()
	print("  luz do mapa e carregamento: %d ms" % (Time.get_ticks_msec() - ini))
	por(p.eu, Vector3(0, 0.02, 19))
	if p.modo is ModoCapture:
		p.modo.nivel = 9
		p.modo._por_vigias()  # mais 14 inimigos, alem dos do primeiro resgate
	if p.modo is ModoWaves:
		p.modo._ate = 1 << 30
		p.eu.vida_base = 60000
		p.eu.vida = 60000
		for i in 8:
			p.criar_bot(TiposBot.LISTA[i % 6], Vector3(-4 + i, 0.05, 10), 1).vida = 60000
	for giro: float in [0.0, 0.6, -0.6]:
		p.controle.giro = giro
		await ticks(30)
		var n := Engine.get_frames_drawn()
		var t := Time.get_ticks_usec()
		await ticks(180)
		print("  giro %.1f: %.0f FPS, %d chamadas de desenho, %d mil vertices" % [giro, (Engine.get_frames_drawn() - n) * 1e6 / (Time.get_ticks_usec() - t),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
	fim()
