extends Node
## Roteiro: tira fotos do mapa em pontos fixos. Uso:
##   --treino --sem-ajustes --roteiro=res://testes/fotos.gd --saida=C:/pasta

const Torto := preload("res://testes/torto.gd")
const PONTOS := [["largo", Vector3(0, 1.6, 19), 0.0, 0.0], ["vendinha", Vector3(-3, 1.6, 10.5), 60.0, 0.0], ["beco", Vector3(0, 1.6, 7.5), 0.0, 0.1],
	["escada", Vector3(0.4, 1.6, -1), 0.0, 0.25], ["laje", Vector3(-7, 4.6, 7), -40.0, -0.15], ["alto", Vector3(-6, 4.6, -22), 215.0, 0.0],
	["leste", Vector3(8, 1.6, 7), 0.0, 0.1], ["casa", Vector3(-2, 1.6, 7), 60.0, 0.0], ["descida", Vector3(0, 4.6, -9), 180.0, -0.3], ["portao", Vector3(0.6, 4.6, -5), 0.0, 0.05], ["campinho", Vector3(0, 7.6, -31), 0.0, -0.05], ["campo_lado", Vector3(11, 7.6, -40), 90.0, -0.1],
	["mirante", Vector3(0, 10.6, -65), 180.0, -0.2], ["subida", Vector3(0, 4.6, -21), 0.0, 0.2], ["morro", Vector3(3, 4.6, 6), 0.0, 0.2],
	["topo_norte", Vector3(5, 10.6, -65.3), 0.0, -0.1], ["topo_sul", Vector3(0, 10.6, -56.5), 180.0, -0.1], ["topo_leste", Vector3(-8, 10.6, -65.3), -60.0, 0.05], ["topo_sul2", Vector3(-4.5, 10.6, -51), 200.0, -0.05],
	["escada_direita", Vector3(4.4, 1.6, 13), -40.0, 0.0], ["escada_dentro", Vector3(6.4, 2.6, 10.0), 180.0, -0.3], ["laje_leste", Vector3(6, 4.6, 7.5), -60.0, 0.0], ["laje_oeste", Vector3(-7, 4.6, 7), 200.0, 0.05],
	["campo_sul", Vector3(0, 7.6, -48), 180.0, 0.1], ["rua_cima", Vector3(-8, 4.6, -20), -80.0, 0.1]]


func _ready() -> void:
	var p: Partida = get_parent().partida
	await p.pronta
	var saida := Ajustes.arg("saida")
	await get_tree().create_timer(0.3).timeout
	var i := 0
	while i < PONTOS.size():
		var f: Array = PONTOS[i]
		p.set_physics_process(false)
		p.eu.position = Torto.em(f[1]) - Vector3(0, 1.62, 0)
		p._extras[1]["antes"] = p.eu.position
		p.controle.giro = deg_to_rad(f[2])
		p.controle.inclinacao = f[3]
		await get_tree().create_timer(0.25).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [saida, f[0]])
		i += 1
	print("FOTOS OK fps=", Engine.get_frames_per_second(), " draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	get_tree().quit()
