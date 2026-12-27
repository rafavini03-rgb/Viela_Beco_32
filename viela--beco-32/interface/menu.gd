class_name Menu
extends Control
## Menu inicial, com uma pagina para jogar sozinho e outra para achar ou abrir salas.

signal waves
signal capture
signal treinar
signal hospedar(porta: int)
signal entrar(ip: String, porta: int)
signal opcoes

var _aviso := Estilo.texto("", 18, Estilo.LARANJA)
var _botoes: Array[Button] = []
var _inicio := VBoxContainer.new()
var _amigos := VBoxContainer.new()
var _salas := VBoxContainer.new()


func _ready() -> void:
	theme = Estilo.tema()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var fundo := ColorRect.new()
	fundo.color = Color(0.05, 0.04, 0.09)
	fundo.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(fundo)
	var muro := TextureRect.new()
	muro.texture = preload("res://texturas/fachada.png")
	muro.texture_filter = TEXTURE_FILTER_NEAREST
	muro.stretch_mode = TextureRect.STRETCH_TILE
	muro.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	muro.scale = Vector2(4, 4)
	muro.modulate = Color(1, 1, 1, 0.28)
	add_child(muro)
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(centro)
	var p := PanelContainer.new()
	p.custom_minimum_size.x = 560
	centro.add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	v.add_theme_constant_override("separation", 7)
	v.add_child(Estilo.texto("VIELA", 44, Estilo.LARANJA))
	v.add_child(Estilo.texto("Beco 32  ·  versão %s" % Rede.versao(), 18, Estilo.FRACO))
	var nome := _campo(Ajustes.ler("nome"), 16)
	nome.text_changed.connect(func(t: String) -> void: Ajustes.gravar("nome", t))
	v.add_child(_linha("Seu nome", nome))
	v.add_child(_inicio)
	v.add_child(_amigos)
	_montar_inicio(_inicio)
	_montar_amigos(_amigos)
	_amigos.hide()
	_aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_aviso.custom_minimum_size.y = 30
	v.add_child(_aviso)


func _montar_inicio(v: VBoxContainer) -> void:
	v.add_theme_constant_override("separation", 7)
	v.add_child(Estilo.texto("Sozinho", 16, Estilo.FRACO))
	_dupla(v, "Waves", func() -> void: waves.emit(), "Capture", func() -> void: capture.emit())
	var r: Array = []
	if Ajustes.ler("recorde_waves") > 0:
		r.append("Waves: onda %d" % Ajustes.ler("recorde_waves"))
	if Ajustes.ler("recorde_capture") > 0:
		r.append("Capture: resgate %d" % Ajustes.ler("recorde_capture"))
	v.add_child(Estilo.texto("Recordes  ·  " + "  ·  ".join(r) if r else "Waves: aguente as ondas.  Capture: resgate os reféns.", 16, Estilo.FRACO))
	_por(v, "Treinar no mapa aberto", func() -> void: treinar.emit())
	v.add_child(HSeparator.new())
	_por(v, "Jogar com amigos", func() -> void: pagina(true))
	_dupla(v, "Opções", func() -> void: opcoes.emit(), "Sair", func() -> void: get_tree().quit())


func _montar_amigos(v: VBoxContainer) -> void:
	v.add_theme_constant_override("separation", 7)
	v.add_child(Estilo.chave("Multiplataforma (Windows com Android)", "multiplataforma"))
	v.add_child(Estilo.texto("Salas na rede local", 16, Estilo.FRACO))
	var rola := ScrollContainer.new()
	rola.custom_minimum_size.y = 118
	rola.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_salas.size_flags_horizontal = SIZE_EXPAND_FILL
	rola.add_child(_salas)
	v.add_child(rola)
	var ip := _campo(Ajustes.ler("ultimo_ip"), 64)
	ip.placeholder_text = "IP do host, como 192.168.0.10"
	var porta := _campo(str(Ajustes.ler("porta")), 5)
	porta.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	v.add_child(_linha("IP", ip))
	v.add_child(_linha("Porta", porta))
	var ler_porta := func() -> int:
		var n := int(porta.text)
		if n < 1024 or n > 65535:
			avisar("A porta precisa ser um número entre 1024 e 65535.")
			return 0
		Ajustes.gravar("porta", n)
		return n
	_dupla(v, "Abrir sala", func() -> void:
		var n: int = ler_porta.call()
		if n: hospedar.emit(n), "Entrar pelo IP", func() -> void:
		var n: int = ler_porta.call()
		var alvo := ip.text.strip_edges()
		if alvo == "":
			avisar("Digite o IP que aparece na tela do host.")
		elif n:
			Ajustes.gravar("ultimo_ip", alvo)
			entrar.emit(alvo, n))
	_por(v, "Voltar", func() -> void: pagina(false))
	Rede.busca.mudou.connect(_listar)


## Mostra a pagina inicial ou a de jogar com amigos, que procura salas enquanto esta aberta.
func pagina(amigos: bool) -> void:
	_inicio.visible = not amigos
	_amigos.visible = amigos
	avisar("")
	procurar()


func procurar() -> void:
	if _amigos.visible and not Rede.ativo:
		Rede.busca.procurar()
	elif not Rede.ativo:
		Rede.busca.parar()
	_listar()


func _listar() -> void:
	for f in _salas.get_children():
		_salas.remove_child(f)
		f.queue_free()
	if Rede.busca.salas.is_empty():
		_salas.add_child(Estilo.texto("Procurando… Pelo Radmin VPN a busca pode não achar: use o IP.", 16, Estilo.FRACO))
	for s in Rede.busca.salas:
		var b := Estilo.botao("%s  ·  %s  ·  %d/%d  ·  %s%s" % [s["nome"], Rede.nome_modo(s["modo"]), s["n"], s["max"], s["sistema"], "  ·  jogando" if s["em_jogo"] else ""],
			func() -> void: entrar.emit(s["ip"], s["porta"]))
		b.add_theme_font_size_override("font_size", 16)
		b.clip_text = true
		_salas.add_child(b)


func _dupla(pai: Control, a: String, fa: Callable, b: String, fb: Callable) -> void:
	var h := HBoxContainer.new()
	pai.add_child(h)
	for x in [_por(h, a, fa), _por(h, b, fb)]:
		x.size_flags_horizontal = SIZE_EXPAND_FILL


func _campo(t: String, maximo: int) -> LineEdit:
	var e := LineEdit.new()
	e.text = t
	e.max_length = maximo
	return e


func _linha(nome: String, c: Control) -> HBoxContainer:
	var h := Estilo.linha(nome, c)
	(h.get_child(0) as Label).custom_minimum_size.x = 120
	return h


func _por(pai: Control, t: String, acao: Callable) -> Button:
	var b := Estilo.botao(t, acao)
	pai.add_child(b)
	_botoes.append(b)
	return b


func avisar(t: String) -> void:
	_aviso.text = t


func ocupado(sim: bool) -> void:
	for b in _botoes:
		b.disabled = sim
