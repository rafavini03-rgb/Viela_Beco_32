class_name Loja
extends PanelContainer
## Tela de compra. Só mostra e pede: quem cobra e entrega é o host.

signal fechar

var partida: Partida
var _saldo := Estilo.texto("", 26, Estilo.LARANJA)
var _botoes := []  # [Button, item, indice, Label do preco]
var _lista := {}


func _ready() -> void:
	theme = Estilo.tema()
	add_theme_stylebox_override("panel", Estilo.caixa(Color(Estilo.FUNDO, 0.97), 20))
	set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 40)
	var v := VBoxContainer.new()
	add_child(v)
	var topo := HBoxContainer.new()
	v.add_child(topo)
	var t := Estilo.texto("Vendinha da Neide", 28)
	t.size_flags_horizontal = SIZE_EXPAND_FILL
	topo.add_child(t)
	topo.add_child(_saldo)
	var sair := Estilo.botao("Fechar", func() -> void: fechar.emit())
	sair.custom_minimum_size.x = 140
	topo.add_child(sair)
	var rola := ScrollContainer.new()
	rola.size_flags_vertical = SIZE_EXPAND_FILL
	rola.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(rola)
	var colunas := HBoxContainer.new()
	colunas.size_flags_horizontal = SIZE_EXPAND_FILL
	colunas.add_theme_constant_override("separation", 22)
	rola.add_child(colunas)
	for nome: String in ["Armas", "Munição e cura", "Coletes", "Melhorias"]:
		var c := VBoxContainer.new()
		c.size_flags_horizontal = SIZE_EXPAND_FILL
		c.size_flags_stretch_ratio = 1.0
		c.custom_minimum_size.x = 250
		c.add_child(Estilo.texto(nome, 18, Estilo.FRACO))
		colunas.add_child(c)
		_lista[nome] = c
	for i in range(2, Catalogo.ARMAS.size()):
		_item("Armas", Catalogo.ARMAS[i].nome, Catalogo.ARMAS[i].descricao, Catalogo.Item.ARMA, i)
	_item("Munição e cura", "Munição de pistola", "Enche a reserva", Catalogo.Item.MUNICAO, 1)
	_item("Munição e cura", "Munição da principal", "Enche a reserva", Catalogo.Item.MUNICAO, 2)
	_item("Munição e cura", "Curativo", "+%d de vida" % int(Catalogo.CURA), Catalogo.Item.CURATIVO, 0)
	for i in Catalogo.COLETES.size():
		var c := Catalogo.COLETES[i]
		_item("Coletes", c.nome, "%s Segura %d%% e tira %d%% da velocidade." % [c.descricao, roundi(c.absorcao * 100), roundi((1 - c.velocidade) * 100)], Catalogo.Item.COLETE, i)
	for i in Catalogo.MELHORIAS.size():
		_item("Melhorias", Catalogo.MELHORIAS[i].nome, Catalogo.MELHORIAS[i].descricao, Catalogo.Item.MELHORIA, i)
	_atualizar()


func _item(onde: String, nome: String, texto: String, item: int, i: int) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 122)
	b.pressed.connect(func() -> void: partida.comprar(item, i))
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 0)
	b.add_child(v)
	var d := Estilo.texto(texto, 16, Estilo.FRACO)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.size_flags_vertical = SIZE_EXPAND_FILL
	var p := Estilo.texto("", 19, Estilo.LARANJA)
	for l: Label in [Estilo.texto(nome, 20), d, p]:
		l.mouse_filter = MOUSE_FILTER_IGNORE
		v.add_child(l)
	_lista[onde].add_child(b)
	_botoes.append([b, item, i, p])


func _process(_dt: float) -> void:
	_atualizar()


func _atualizar() -> void:
	var eu := partida.eu
	if not partida.loja_aberta(eu):
		fechar.emit()
		return
	_saldo.text = "R$ %d" % eu.dinheiro
	for b: Array in _botoes:
		var p := Catalogo.preco(eu, b[1], b[2])
		(b[0] as Button).disabled = p < 0 or p > eu.dinheiro
		(b[0] as Button).modulate.a = 0.55 if b[0].disabled else 1.0
		var nivel := "  ·  nível %d de %d" % [eu.melhorias[b[2]], Catalogo.MELHORIAS[b[2]].niveis] if b[1] == Catalogo.Item.MELHORIA else ""
		(b[3] as Label).text = ("R$ %d" % p if p >= 0 else _motivo(eu, b[1], b[2])) + nivel


func _motivo(eu: Jogador, item: int, i: int) -> String:
	match item:
		Catalogo.Item.ARMA, Catalogo.Item.COLETE:
			return "Você já tem"
		Catalogo.Item.MUNICAO:
			return "Sem arma" if eu.armas[i] == Catalogo.NADA else "Cheia"
		Catalogo.Item.CURATIVO:
			return "Vida cheia"
	return "Completa"
