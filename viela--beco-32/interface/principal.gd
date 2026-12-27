extends Control
## Raiz do jogo: troca entre menu, carregamento e partida.
##
## Argumentos depois de "--": --treino, --host, --entrar=IP, --porta=N, --nome=X, --toque,
## --sem-ajustes. Em builds de teste, --roteiro=res://testes/x.gd dirige o jogo sozinho.

var menu := Menu.new()
var partida: Partida
var _camada := CanvasLayer.new()
var _carregar := Estilo.texto("", 24)
var _pausa: Control
var _opcoes: Opcoes
var _toque: Toque
var _editor: Control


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
	menu.treinar.connect(func() -> void:
		Rede.jogar_sozinho()
		_abrir())
	menu.hospedar.connect(_hospedar)
	menu.entrar.connect(_entrar)
	menu.opcoes.connect(_abrir_opcoes)
	Rede.conectado.connect(_abrir)
	Rede.encerrado.connect(_voltar)
	var porta := int(Ajustes.arg("porta", str(Ajustes.ler("porta"))))
	if Ajustes.tem_arg("treino"):
		menu.treinar.emit()
	elif Ajustes.tem_arg("host"):
		_hospedar(porta)
	elif Ajustes.tem_arg("entrar"):
		_entrar(Ajustes.arg("entrar"), porta)
	if OS.is_debug_build() and Ajustes.tem_arg("roteiro"):
		var r: Node = load(Ajustes.arg("roteiro")).new()
		r.name = "Roteiro"
		add_child(r)


func _hospedar(porta: int) -> void:
	var erro := Rede.hospedar(porta)
	if erro:
		menu.avisar(erro)
	else:
		_abrir()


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
	if partida:
		partida.hud.queue_free()
		partida.controle.ativo = false
		remove_child(partida)
		partida.queue_free()
		partida = null
	for n: Node in [_toque, _pausa, _opcoes, _editor]:
		if is_instance_valid(n):
			n.queue_free()
	_toque = null
	_pausa = null
	_opcoes = null
	_editor = null
	_carregar.hide()
	menu.show()
	menu.ocupado(false)
	menu.avisar(motivo)


func _notification(o: int) -> void:
	if o == NOTIFICATION_WM_GO_BACK_REQUEST:
		_esc()


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE:
		_esc()


func _esc() -> void:
	if _editor:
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
	var c := CenterContainer.new()
	c.theme = Estilo.tema()
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var p := PanelContainer.new()
	p.custom_minimum_size.x = 420
	c.add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	v.add_child(Estilo.texto("Pausa", 34, Estilo.LARANJA))
	if Rede.ativo:
		v.add_child(Estilo.texto("A partida continua enquanto você está aqui.", 16, Estilo.FRACO))
		if Rede.sou_host():
			v.add_child(Estilo.texto("Seu IP: " + ", ".join(Rede.meus_ips()), 16, Estilo.FRACO))
	v.add_child(Estilo.botao("Continuar", _continuar))
	v.add_child(Estilo.botao("Opções", _abrir_opcoes))
	v.add_child(Estilo.botao("Fechar a sala" if Rede.ativo and Rede.sou_host() else "Sair da partida", _voltar))
	_pausa = c
	_camada.add_child(c)


func _continuar() -> void:
	_pausa.queue_free()
	_pausa = null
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
