class_name Estilo
## Visual e pecas comuns da interface, montadas por codigo.

const FUNDO := Color(0.07, 0.055, 0.12, 0.94)
const LARANJA := Color(1.0, 0.66, 0.26)
const TEXTO := Color(0.95, 0.92, 0.86)
const FRACO := Color(0.68, 0.64, 0.74)

static var _tema: Theme


static func tema() -> Theme:
	if _tema:
		return _tema
	var t := Theme.new()
	t.default_font_size = 20
	for e: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var c := {"normal": Color(0.17, 0.13, 0.26), "hover": Color(0.26, 0.19, 0.38), "pressed": LARANJA.darkened(0.25),
			"disabled": Color(0.12, 0.1, 0.17), "focus": Color.TRANSPARENT}[e] as Color
		var s := caixa(c, 10)
		if e == "focus":
			s.set_border_width_all(2)
			s.border_color = LARANJA
			s.draw_center = false
		for tipo: String in ["Button", "OptionButton"]:
			t.set_stylebox(e, tipo, s)
	for tipo: String in ["Button", "OptionButton", "Label", "CheckButton", "LineEdit"]:
		t.set_color("font_color", tipo, TEXTO)
	for e: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(e, "CheckButton", caixa(Color.TRANSPARENT, 6))
	t.set_stylebox("panel", "PanelContainer", caixa(FUNDO, 24))
	t.set_stylebox("normal", "LineEdit", caixa(Color(0.03, 0.025, 0.06), 10))
	t.set_stylebox("panel", "TabContainer", caixa(Color(0, 0, 0, 0.25), 14))
	t.set_constant("separation", "VBoxContainer", 10)
	t.set_constant("separation", "HBoxContainer", 12)
	_tema = t
	return t


static func caixa(c: Color, margem: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_content_margin_all(margem)
	return s


static func texto(t: String, tam := 20, cor := TEXTO) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	return l


static func botao(t: String, acao: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(0, 50)
	if acao.is_valid():
		b.pressed.connect(acao)
	return b


static func linha(nome: String, peca: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	var l := texto(nome, 18)
	l.custom_minimum_size.x = 290
	h.add_child(l)
	peca.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(peca)
	return h


static func deslizar(nome: String, chave: String, de: float, ate: float, passo: float, mostra: Callable) -> HBoxContainer:
	var s := HSlider.new()
	s.min_value = de
	s.max_value = ate
	s.step = passo
	s.value = Ajustes.ler(chave)
	s.custom_minimum_size = Vector2(240, 34)
	var h := linha(nome, s)
	var v := texto(mostra.call(s.value), 18, LARANJA)
	v.custom_minimum_size.x = 110
	h.add_child(v)
	s.value_changed.connect(func(x: float) -> void:
		v.text = mostra.call(x)
		Ajustes.gravar(chave, int(x) if typeof(Ajustes.PADRAO[chave]) == TYPE_INT else x))
	return h


static func chave(nome: String, qual: String) -> HBoxContainer:
	var c := CheckButton.new()
	c.button_pressed = Ajustes.ler(qual)
	var dizer := func(v: bool) -> void: c.text = "Ligado" if v else "Desligado"
	dizer.call(c.button_pressed)
	c.toggled.connect(func(v: bool) -> void:
		dizer.call(v)
		Ajustes.gravar(qual, v))
	return linha(nome, c)


static func escolha(nome: String, qual: String, itens: Dictionary) -> HBoxContainer:
	var o := OptionButton.new()
	for t: String in itens:
		o.add_item(t)
		if itens[t] == Ajustes.ler(qual):
			o.select(o.item_count - 1)
	o.item_selected.connect(func(i: int) -> void: Ajustes.gravar(qual, itens.values()[i]))
	return linha(nome, o)


static func porcento(v: float) -> String:
	return "desligado" if v < 0.005 else "%d%%" % roundi(v * 100)
