class_name Sala
extends Control
## Sala de espera. O host escolhe as regras e comeca; os outros veem e escolhem a equipe.

signal sair

const METAS := {"Curta (15)": 15, "Média (30)": 30, "Longa (50)": 50}
const TEMPOS := {"5 minutos": 5, "10 minutos": 10, "15 minutos": 15}
const DIFICULDADES := {"Fácil": 0, "Normal": 1, "Difícil": 2}

var _gente := VBoxContainer.new()
var _regras := VBoxContainer.new()
var _equipes := HBoxContainer.new()
var _explica := Estilo.texto("", 17, Estilo.FRACO)
var _titulo := Estilo.texto("", 30, Estilo.LARANJA)
var _linhas := {}
var comecar: Button


func _ready() -> void:
	theme = Estilo.tema()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var fundo := ColorRect.new()
	fundo.color = Color(0.05, 0.04, 0.09)
	fundo.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(fundo)
	var p := PanelContainer.new()
	add_child(p)
	p.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 40)
	var v := VBoxContainer.new()
	p.add_child(v)
	v.add_child(_titulo)
	var h := HBoxContainer.new()
	h.size_flags_vertical = SIZE_EXPAND_FILL
	h.add_theme_constant_override("separation", 40)
	v.add_child(h)
	for c: VBoxContainer in [_gente, _regras]:
		c.size_flags_horizontal = SIZE_EXPAND_FILL
		h.add_child(c)
	var host := Rede.sou_host()
	_regras.add_child(Estilo.texto("Partida", 18, Estilo.FRACO))
	var modos := {}
	for m: String in ["equipes", "todos", "bots", "livre"]:
		modos[Rede.nome_modo(m)] = m
	for r: Array in [["modo", "Modo", modos], ["meta", "Meta de abates", METAS], ["tempo", "Tempo", TEMPOS], ["dificuldade", "Dificuldade", DIFICULDADES]]:
		var peca: Control = _escolha(r[0], r[2]) if host else Estilo.texto("", 20)
		var l := Estilo.linha(r[1], peca)
		(l.get_child(0) as Label).custom_minimum_size.x = 170
		_regras.add_child(l)
		_linhas[r[0]] = [l, peca, r[2]]
	_explica.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_regras.add_child(_explica)
	_regras.add_child(_equipes)
	for e: Array in [["Vermelhos", 0], ["Azuis", 1], ["Tanto faz", -1]]:
		var b := Estilo.botao(e[0], func() -> void: Rede.escolher_equipe(e[1]))
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		_equipes.add_child(b)
	if host:
		var ips := Rede.meus_ips()
		var t := Estilo.texto("Seu IP: %s   ·   porta %s   ·   Multiplataforma %s" % [", ".join(ips) if ips else "não encontrado", Ajustes.arg("porta", str(Ajustes.ler("porta"))),
			"ligada" if Ajustes.ler("multiplataforma") else "desligada"], 16, Estilo.FRACO)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(t)
	var pe := HBoxContainer.new()
	v.add_child(pe)
	pe.add_child(Estilo.botao("Fechar a sala" if host else "Sair da sala", func() -> void: sair.emit()))
	if host:
		comecar = Estilo.botao("Começar", Rede.comecar)
	else:
		comecar = Estilo.botao("Esperando o host começar", Callable())
		comecar.disabled = true
	pe.add_child(comecar)
	for b: Button in pe.get_children():
		b.size_flags_horizontal = SIZE_EXPAND_FILL
	Rede.sala_mudou.connect(atualizar)
	atualizar()


func _escolha(regra: String, itens: Dictionary) -> OptionButton:
	var o := OptionButton.new()
	for t: String in itens:
		o.add_item(t)
		if itens[t] == Rede.regras[regra]:
			o.select(o.item_count - 1)
	o.item_selected.connect(func(i: int) -> void: Rede.mudar_regra(regra, itens.values()[i]))
	return o


func atualizar() -> void:
	if Rede.sala.is_empty():
		return
	var r: Dictionary = Rede.sala["regras"]
	var lista: Array = Rede.sala["jogadores"]
	_titulo.text = "Sala de %s" % lista[0][1]
	for f in _gente.get_children():
		_gente.remove_child(f)
		f.queue_free()
	_gente.add_child(Estilo.texto("Jogadores  %d de %d" % [lista.size(), Rede.MAX_JOGADORES], 18, Estilo.FRACO))
	for j: Array in lista:
		var equipe: String = "" if r["modo"] != "equipes" else "   ·   " + (Placar.EQUIPES[j[3]] if j[3] in [0, 1] else "tanto faz")
		var cor: Color = Placar.cor(j[3]) if r["modo"] == "equipes" and j[3] in [0, 1] else Estilo.TEXTO
		_gente.add_child(Estilo.texto("%s%s   ·   %s%s" % ["» " if j[0] == multiplayer.get_unique_id() else "", j[1], j[2], equipe], 20, cor))
	for c: String in _linhas:
		var l: Array = _linhas[c]
		if l[1] is Label:
			var i: int = l[2].values().find(r[c])
			(l[1] as Label).text = l[2].keys()[i] if i >= 0 else str(r[c])
	_linhas["meta"][0].visible = r["modo"] != "livre"
	_linhas["tempo"][0].visible = r["modo"] in ["equipes", "todos"]
	_linhas["dificuldade"][0].visible = r["modo"] == "bots"
	_equipes.visible = r["modo"] == "equipes"
	_explica.text = {
		"equipes": "Ganha a equipe que chegar primeiro na meta, ou a que estiver na frente quando o tempo acabar. A loja abre para todos ao nascer.",
		"todos": "Cada um por si. A loja abre para todos ao nascer.",
		"bots": "Todos juntos contra os bots. As vidas são da equipe, e um chefe aparece na metade.",
		"livre": "Sem placar: dinheiro de sobra e loja aberta, para treinar com os amigos."}.get(r["modo"], "")
