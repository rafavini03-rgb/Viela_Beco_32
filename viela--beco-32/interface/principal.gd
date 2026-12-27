extends Control
## Raiz do jogo: troca entre menu, carregamento e partida.
##
## Argumentos depois de "--": --treino, --host (abre a sala; com --modo=X ja comeca), --entrar=IP, --multi, --porta=N, --nome=X, --toque,
## --sem-ajustes. Em builds de teste, --roteiro=res://testes/x.gd dirige o jogo sozinho.

var menu := Menu.new()
var partida: Partida
var _camada := CanvasLayer.new()
var _carregar := Estilo.texto("", 24)
var _pausa: Control
var _opcoes: Opcoes
var _toque: Toque
var _editor: Control
var _loja: Loja
var _fim: Control
var _modo: GDScript = ModoLivre
var _sala: Sala
var _tabela: Placar  # a do fim, que ainda recebe os ultimos numeros
var _modos := {"equipes": ModoPvp, "todos": ModoPvp, "bots": ModoBots, "livre": ModoLivre}


func _ready() -> void:
	name = "Principal"
	theme = Estilo.tema()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	get_tree().set_auto_accept_quit(true)
	get_tree().quit_on_go_back = false
	add_child(_camada)
	_camada.add_child(menu)
	_carregar.set_anchors_and_offsets_preset(PRESET_CENTER)
	_carregar.grow_horizontal = GROW_DIRECTION_BOTH
	_carregar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_camada.add_child(_carregar)
	menu.waves.connect(_jogar_waves)
	menu.capture.connect(func() -> void:
		ModoCapture.carreira = {}
		_jogar_capture())
	menu.treinar.connect(func() -> void:
		_modo = ModoLivre
		Rede.jogar_sozinho()
		_abrir())
	menu.hospedar.connect(_hospedar)
	menu.entrar.connect(_entrar)
	menu.opcoes.connect(_abrir_opcoes)
	Rede.sala_mudou.connect(_sala_mudou)
	Rede.encerrado.connect(_voltar)
	var porta := int(Ajustes.arg("porta", str(Ajustes.ler("porta"))))
	if Ajustes.tem_arg("waves"):
		_jogar_waves()
	elif Ajustes.tem_arg("capture"):
		menu.capture.emit()
	elif Ajustes.tem_arg("treino"):
		menu.treinar.emit()
	elif Ajustes.tem_arg("host"):
		if Ajustes.tem_arg("modo"):
			Rede.regras["modo"] = Ajustes.arg("modo")
		_hospedar(porta)
		if Ajustes.tem_arg("modo"):
			Rede.comecar()
	elif Ajustes.tem_arg("entrar"):
		_entrar(Ajustes.arg("entrar"), porta)
	if OS.is_debug_build() and Ajustes.tem_arg("roteiro"):
		var r: Node = load(Ajustes.arg("roteiro")).new()
		r.name = "Roteiro"
		add_child(r)


func _jogar_waves() -> void:
	_modo = ModoWaves
	Rede.jogar_sozinho()
	_abrir()


func _jogar_capture() -> void:
	_modo = ModoCapture
	Rede.jogar_sozinho()
	_abrir()


func _hospedar(porta: int) -> void:
	var erro := Rede.hospedar(porta)
	if erro:
		menu.procurar()
		menu.avisar(erro)


## A sala mandou novidades: abre a partida, volta para a espera ou so atualiza a lista.
func _sala_mudou() -> void:
	if Rede.sala["em_jogo"]:
		if partida == null:
			if _sala:
				_sala.queue_free()
				_sala = null
			_modo = _modos.get(Rede.sala["regras"]["modo"], ModoLivre)
			_abrir()
	elif partida:
		# O host espera os outros sairem antes de desmontar a partida
		var velha := partida
		if Rede.sou_host():
			velha.pausada = true
			await get_tree().create_timer(0.5).timeout
		if partida == velha:
			_limpar()
			_mostrar_sala()
	elif _sala == null:
		_mostrar_sala()


func _mostrar_sala() -> void:
	menu.hide()
	menu.ocupado(false)
	menu.avisar("")
	_sala = Sala.new()
	_sala.sair.connect(_voltar)
	_camada.add_child(_sala)


func _entrar(ip: String, porta: int) -> void:
	menu.ocupado(true)
	menu.avisar("Conectando a %s…" % ip)
	var erro := Rede.entrar(ip, porta)
	if erro:
		_voltar(erro)


func _abrir() -> void:
	menu.hide()
	menu.ocupado(false)
	menu.avisar("")
	_carregar.text = "Acendendo os postes…"
	_carregar.show()
	partida = Partida.new()
	partida.name = "Partida"
	partida.tipo_modo = _modo
	partida.estado_mudou.connect(_estado)
	partida.carregando.connect(func(f: float) -> void: _carregar.text = "Acendendo os postes… %d%%" % roundi(f * 100))
	partida.pronta.connect(_comecou)
	add_child(partida)
	partida.hud = Hud.new()
	partida.hud.hide()
	_camada.add_child(partida.hud)
	if Ajustes.usa_toque():
		_toque = Toque.new()
		_toque.hide()
		_toque.pausar.connect(_pausar)
		_toque.loja.connect(_abrir_loja)
		_toque.trocar.connect(func() -> void: partida.controle.rodar.emit(1))
		_camada.add_child(_toque)


func _comecou() -> void:
	_carregar.hide()
	partida.hud.show()
	if _toque:
		_toque.show()
		partida.controle.toque = _toque
	partida.controle.ativo = true
	if Rede.ativo and Rede.sou_host():
		var ips := Rede.meus_ips()
		partida.hud.avisar("Sala aberta na porta %s" % str(Ajustes.arg("porta", str(Ajustes.ler("porta")))))
		partida.hud.avisar("Seu IP: " + (", ".join(ips) if ips else "não encontrado"))


func _voltar(motivo := "") -> void:
	Rede.sair()
	_limpar()
	menu.show()
	menu.ocupado(false)
	menu.procurar()
	menu.avisar(motivo)


func _limpar() -> void:
	if partida:
		partida.hud.queue_free()
		partida.controle.ativo = false
		remove_child(partida)
		partida.queue_free()
		partida = null
	for n: Node in [_toque, _pausa, _opcoes, _editor, _loja, _fim, _sala]:
		if is_instance_valid(n):
			n.queue_free()
	_toque = null
	_pausa = null
	_opcoes = null
	_editor = null
	_loja = null
	_fim = null
	_sala = null
	_carregar.hide()


func _process(_dt: float) -> void:
	if _fim and partida and is_instance_valid(_tabela):
		_tabela.atualizar(partida)
	if _toque and partida and partida.eu:
		var ocultos: Array[String] = []
		var eu := partida.eu
		var portao: bool = partida.estado.get("modo") == "waves" and partida.portao_perto(eu) != null
		if not portao and partida.refem_perto(eu) == null and partida.caixa_perto(eu) == null and partida.porta_perto(eu) == null:
			ocultos.append("usar")
		if not partida.jogadores.values().any(func(j: Jogador) -> bool: return j.vivo() and j.humor in [Jogador.Humor.SEGUINDO, Jogador.Humor.ESPERANDO]):
			ocultos.append("ordem")
		if not partida.loja_aberta(partida.eu):
			ocultos.append("loja")
		if not partida.estado.has("meta"):
			ocultos.append("placar")
		partida.hud.segurou_placar = _toque.segurando("placar")
		_toque.esconder(ocultos)


func _abrir_loja() -> void:
	if _loja or _pausa or _fim or partida == null or partida.eu == null or not partida.loja_aberta(partida.eu):
		return
	partida.controle.ativo = false
	if _toque:
		_toque.soltar()
		_toque.hide()
	_loja = Loja.new()
	_loja.partida = partida
	_loja.fechar.connect(_fechar_loja)
	_camada.add_child(_loja)


func _fechar_loja() -> void:
	if _loja == null:
		return
	_loja.queue_free()
	_loja = null
	if _fim == null and _pausa == null:
		partida.controle.ativo = true
		if _toque:
			_toque.show()


func _estado() -> void:
	if partida.estado.get("fase") != "fim" or _fim:
		return
	_fechar_loja()
	partida.controle.ativo = false
	if _toque:
		_toque.hide()
	if partida.estado.has("meta"):
		_fim_disputa(partida.estado)
		return
	if partida.estado["modo"] == "capture":
		_fim_capture(partida.estado)
		return
	var onda: int = partida.estado["onda"]
	var recorde: bool = onda > 1 and onda > Ajustes.ler("recorde_waves")
	if recorde:
		Ajustes.gravar("recorde_waves", onda)
	var v := _caixa("Você caiu na onda %d" % onda)
	_fim = v.get_parent().get_parent()
	v.add_child(Estilo.texto("Novo recorde!" if recorde else "Recorde: onda %d" % Ajustes.ler("recorde_waves"), 20, Estilo.LARANJA if recorde else Estilo.FRACO))
	v.add_child(Estilo.texto("Derrubados: %d" % partida.eu.abates, 20))
	v.add_child(Estilo.botao("Jogar de novo", func() -> void:
		_voltar()
		_jogar_waves()))
	v.add_child(Estilo.botao("Menu", _voltar))


func _fim_disputa(e: Dictionary) -> void:
	if _pausa:
		_pausa.queue_free()
		_pausa = null
	var eu := partida.eu
	var titulo := "Empate"
	if e["modo"] == "bots":
		titulo = "Missão cumprida" if e["venceu"] else "A equipe caiu"
	elif e["vencedor"] != -1:
		if e["modo"] == "equipes":
			titulo = "%s venceram" % Placar.EQUIPES[e["vencedor"]]
		else:
			titulo = "Você venceu" if e["vencedor"] == eu.id else "%s venceu" % (partida.jogadores[e["vencedor"]].nome if partida.jogadores.has(e["vencedor"]) else "Quem saiu")
	var v := _caixa(titulo)
	_fim = v.get_parent().get_parent()
	if e["modo"] == "bots":
		v.add_child(Estilo.texto("Derrubados: %d de %d" % [e["derrubados"], e["meta"]], 20))
	_tabela = Placar.new()
	v.add_child(_tabela)
	_tabela.atualizar(partida)
	if Rede.sou_host():
		v.add_child(Estilo.botao("Voltar para a sala", Rede.terminar))
	else:
		v.add_child(Estilo.texto("Voltando para a sala…", 18, Estilo.FRACO))
	v.add_child(Estilo.botao("Fechar a sala" if Rede.sou_host() else "Sair da sala", _voltar))


func _fim_capture(e: Dictionary) -> void:
	var venceu: bool = e["venceu"]
	var v := _caixa(("Resgate %d concluído" if venceu else "Resgate %d falhou") % e["nivel"])
	_fim = v.get_parent().get_parent()
	if venceu:
		if e["nivel"] > Ajustes.ler("recorde_capture"):
			Ajustes.gravar("recorde_capture", e["nivel"])
		var s := int((e["acabou"] - e["inicio"]) / 60)
		v.add_child(Estilo.texto("Reféns: %d de %d   ·   Tempo: %d:%02d" % [e["salvos"], e["total"], s / 60, s % 60], 20))
		for r: Array in e["resumo"]:
			v.add_child(Estilo.texto("%s   +R$ %d" % r, 18, Estilo.FRACO))
		v.add_child(Estilo.texto("Total: R$ %d" % e["ganho"], 22, Estilo.LARANJA))
	else:
		v.add_child(Estilo.texto("Nenhum refém se salvou." if partida.eu.vivo() else "Você caiu.", 20))
	v.add_child(Estilo.botao("Próximo resgate" if venceu else "Tentar de novo", func() -> void:
		_voltar()
		_jogar_capture()))
	v.add_child(Estilo.botao("Menu", _voltar))


## Caixa no meio da tela. Devolve a coluna onde entram os botoes.
func _caixa(titulo: String) -> VBoxContainer:
	var c := CenterContainer.new()
	c.theme = Estilo.tema()
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var p := PanelContainer.new()
	p.custom_minimum_size.x = 420
	c.add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	v.add_child(Estilo.texto(titulo, 34, Estilo.LARANJA))
	_camada.add_child(c)
	return v


func _notification(o: int) -> void:
	if o == NOTIFICATION_WM_GO_BACK_REQUEST:
		_esc()


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE:
		_esc()
	elif partida and partida.controle.ativo and e.is_action_pressed("loja"):
		_abrir_loja()
	elif partida and partida.controle.ativo and e is InputEventKey and e.pressed and e.physical_keycode == KEY_ENTER and partida.modo is ModoWaves:
		(partida.modo as ModoWaves).adiantar()


func _esc() -> void:
	if _editor or _fim:
		return
	if _loja:
		_fechar_loja()
		return
	if _opcoes:
		_fechar_opcoes()
	elif _pausa:
		_continuar()
	elif partida:
		_pausar()


func _pausar() -> void:
	if partida == null or partida.eu == null or _pausa:
		return
	partida.controle.ativo = false
	if _toque:
		_toque.soltar()
		_toque.hide()
	partida.pausada = not Rede.ativo
	var v := _caixa("Pausa")
	_pausa = v.get_parent().get_parent()
	if Rede.ativo:
		v.add_child(Estilo.texto("A partida continua enquanto você está aqui.", 16, Estilo.FRACO))
		if Rede.sou_host():
			v.add_child(Estilo.texto("Seu IP: " + ", ".join(Rede.meus_ips()), 16, Estilo.FRACO))
	v.add_child(Estilo.botao("Continuar", _continuar))
	v.add_child(Estilo.botao("Opções", _abrir_opcoes))
	if Rede.ativo and Rede.sou_host():
		v.add_child(Estilo.botao("Acabar e voltar para a sala", Rede.terminar))
	v.add_child(Estilo.botao("Fechar a sala" if Rede.ativo and Rede.sou_host() else "Sair da partida", _voltar))


func _continuar() -> void:
	_pausa.queue_free()
	_pausa = null
	partida.pausada = false
	if _toque:
		_toque.show()
	partida.controle.ativo = true


func _abrir_opcoes() -> void:
	if _opcoes:
		return
	_opcoes = Opcoes.new()
	_opcoes.fechar.connect(_fechar_opcoes)
	_opcoes.editar_toque.connect(_editar_toque)
	_camada.add_child(_opcoes)


func _fechar_opcoes() -> void:
	_opcoes.queue_free()
	_opcoes = null


func _editar_toque() -> void:
	_opcoes.hide()
	_editor = Control.new()
	_editor.theme = Estilo.tema()
	_editor.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var f := ColorRect.new()
	f.color = Color(0.05, 0.04, 0.09, 0.85)
	f.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_editor.add_child(f)
	var t := Toque.new()
	t.editando = true
	_editor.add_child(t)
	var v := VBoxContainer.new()
	_editor.add_child(v)
	var dica := Estilo.texto("Arraste um botão para mover. Toque nele para mudar o tamanho.", 18)
	v.add_child(dica)
	var s := HSlider.new()
	s.min_value = 0.6
	s.max_value = 1.8
	s.step = 0.05
	s.value = 1
	s.editable = false
	s.custom_minimum_size = Vector2(300, 36)
	v.add_child(Estilo.linha("Tamanho", s))
	t.escolhido.connect(func(n: String) -> void:
		s.editable = true
		s.set_value_no_signal(t.tamanho(n)))
	s.value_changed.connect(func(x: float) -> void:
		if t.selecionado:
			t.guardar(t.selecionado, t.posicao(t.selecionado), x))
	var h := HBoxContainer.new()
	v.add_child(h)
	h.add_child(Estilo.botao("Restaurar padrão", func() -> void: Ajustes.gravar("toque_botoes", {})))
	h.add_child(Estilo.botao("Pronto", func() -> void:
		_editor.queue_free()
		_editor = null
		_opcoes.show()))
	_camada.add_child(_editor)
	v.set_anchors_and_offsets_preset(PRESET_CENTER_TOP, PRESET_MODE_MINSIZE, 30)
