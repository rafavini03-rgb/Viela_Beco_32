class_name Opcoes
extends PanelContainer
## Opcoes, usadas no menu e na pausa.

signal fechar
signal editar_toque

var _esperando := ""
var _botao: Button


func _ready() -> void:
	theme = Estilo.tema()
	add_theme_stylebox_override("panel", Estilo.caixa(Color(Estilo.FUNDO, 1.0), 20))
	set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 50)
	var v := VBoxContainer.new()
	add_child(v)
	var abas := TabContainer.new()
	abas.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(abas)
	var pc := Estilo.porcento
	var vezes := func(x: float) -> String: return "%.2fx" % x
	_aba(abas, "Imagem", [
		Estilo.escolha("Resolução interna", "ps1_linhas", {"PS1 (240 linhas)": 240, "Média (360 linhas)": 360, "Alta (540 linhas)": 540, "Nativa": 0}),
		Estilo.deslizar("Tremor de vértices", "ps1_tremor", 0, 2, 0.1, pc),
		Estilo.deslizar("Distorção de textura", "ps1_afim", 0, 1, 0.05, pc),
		Estilo.escolha("Cores", "ps1_cores", {"15 bits (PS1)": 31, "12 bits": 15, "9 bits": 7, "Todas": 0}),
		Estilo.deslizar("Dithering", "ps1_dither", 0, 1, 0.05, pc),
		Estilo.deslizar("Neblina", "ps1_neblina", 0, 2, 0.1, pc),
		Estilo.deslizar("Campo de visão", "campo_visao", 60, 100, 1, func(x: float) -> String: return "%d°" % x),
		Estilo.chave("Mostrar FPS", "mostrar_fps")])
	_aba(abas, "Som", [
		Estilo.deslizar("Geral", "vol_geral", 0, 1, 0.05, pc), Estilo.deslizar("Música", "vol_musica", 0, 1, 0.05, pc),
		Estilo.deslizar("Efeitos", "vol_efeitos", 0, 1, 0.05, pc), Estilo.deslizar("Ambiente", "vol_ambiente", 0, 1, 0.05, pc)])
	var teclas: Array[Control] = [Estilo.deslizar("Sensibilidade do mouse", "sensibilidade", 0.1, 4, 0.05, vezes), Estilo.chave("Inverter eixo vertical", "inverter_y")]
	for a: String in Ajustes.ACOES:
		var b := Estilo.botao(Ajustes.nome_tecla(a), Callable())
		b.pressed.connect(_pedir.bind(a, b))
		b.set_meta("acao", a)
		teclas.append(Estilo.linha(Ajustes.ACOES[a][0], b))
	_aba(abas, "Teclado e mouse", teclas)
	_aba(abas, "Toque", [
		Estilo.deslizar("Sensibilidade", "sens_toque", 0.2, 4, 0.05, vezes),
		Estilo.deslizar("Opacidade dos botões", "toque_opacidade", 0.1, 1, 0.05, pc),
		Estilo.chave("Assistência de mira", "assistencia"),
		Estilo.botao("Mudar posição e tamanho dos botões", func() -> void: editar_toque.emit())])
	v.add_child(Estilo.botao("Voltar", func() -> void: fechar.emit()))


func _aba(abas: TabContainer, nome: String, linhas: Array) -> void:
	var s := ScrollContainer.new()
	s.name = nome
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := VBoxContainer.new()
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	s.add_child(v)
	for l: Control in linhas:
		v.add_child(l)
	abas.add_child(s)


func _pedir(acao: String, b: Button) -> void:
	_esperando = acao
	_botao = b
	b.text = "Aperte uma tecla… (Esc cancela)"


func _input(e: InputEvent) -> void:
	if _esperando == "":
		return
	var codigo := 0
	if e is InputEventKey and e.pressed:
		codigo = e.physical_keycode
	elif e is InputEventMouseButton and e.pressed:
		codigo = -e.button_index
	else:
		return
	get_viewport().set_input_as_handled()
	if codigo != KEY_ESCAPE:
		Ajustes.trocar_tecla(_esperando, codigo)
	_esperando = ""
	for b: Button in find_children("*", "Button", true, false):
		if b.has_meta("acao"):
			b.text = Ajustes.nome_tecla(b.get_meta("acao"))
