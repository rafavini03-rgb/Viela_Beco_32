extends "res://testes/base.gd"
## Roteiro com janela: fotografa as telas e joga por eventos de toque. Precisa de --toque e --saida.


func foto(nome: String) -> void:
	await get_tree().create_timer(0.15).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [Ajustes.arg("saida"), nome])


func dedo(i: int, pos: Vector2, desce: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = get_viewport().get_screen_transform() * pos
	e.pressed = desce
	Input.parse_input_event(e)


func arrasta(i: int, de: Vector2, ate: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = get_viewport().get_screen_transform() * ate
	e.relative = ate - de
	Input.parse_input_event(e)


func _ready() -> void:
	var raiz := get_parent()
	await foto("1_menu")
	raiz._abrir_opcoes()
	await foto("2_opcoes")
	var abas: TabContainer = raiz._opcoes.find_children("*", "TabContainer", true, false)[0]
	abas.current_tab = 2
	await foto("3_teclas")
	abas.current_tab = 3
	await foto("4_opcoes_toque")
	raiz._editar_toque()
	await foto("5_editor")
	var ed: Toque = raiz._editor.get_child(1)
	var a := ed.posicao("pular") * ed.size
	dedo(0, a, true)
	arrasta(0, a, a + Vector2(-60, -40))
	dedo(0, a, false)
	await ticks(3)
	confere(ed.posicao("pular").distance_to((a + Vector2(-60, -40)) / ed.size) < 0.01, "arrastar muda o botao de lugar")
	Ajustes.gravar("toque_botoes", {})
	raiz._editor.queue_free()
	raiz._editor = null
	raiz._fechar_opcoes()
	raiz.menu.treinar.emit()
	await comecar()
	por(p.eu, Vector3(0, 0.02, 15))
	p.controle.giro = 0
	p.controle.inclinacao = 0
	await ticks(5)
	var t: Toque = raiz._toque
	var centro: Vector2 = t._dados("alavanca")[0]
	var z := p.eu.position.z
	dedo(1, centro, true)
	arrasta(1, centro, centro + Vector2(0, -60))
	await ticks(30)
	confere(z - p.eu.position.z > 1.2, "alavanca anda para frente: %.2f m" % (z - p.eu.position.z))
	var g := p.controle.giro
	var meio := t.size * Vector2(0.6, 0.4)
	dedo(2, meio, true)
	arrasta(2, meio, meio + Vector2(40, 0))
	await ticks(3)
	var girou := absf(angle_difference(g, p.controle.giro))
	confere(girou > 0.05, "segundo dedo mira enquanto anda: %.2f rad" % girou)
	dedo(2, meio, false)
	dedo(1, centro, false)
	await ticks(30)
	confere(p.eu.velocity.length() < 0.1, "soltar para")
	var pente := p.eu.pente
	mirar(p.jogadores[-1].position + Vector3(0, 0.9, 0))
	var fogo: Vector2 = t._dados("atirar")[0]
	dedo(3, fogo, true)
	await ticks(2)
	await foto("6_tiro")
	dedo(3, fogo, false)
	confere(p.eu.pente == pente - 1, "botao de fogo atira uma vez")
	var m: Vector2 = t._dados("mirar")[0]
	dedo(4, m, true)
	dedo(4, m, false)
	await ticks(20)
	confere(p.eu.mirando, "mira fica ligada com um toque")
	await foto("7_mirando")
	var pausa: Vector2 = t._dados("pausa")[0]
	dedo(5, pausa, true)
	dedo(5, pausa, false)
	await foto("8_pausa")
	confere(raiz._pausa != null, "botao de pausa")
	fim()
