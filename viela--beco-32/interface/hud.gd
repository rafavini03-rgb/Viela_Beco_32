class_name Hud
extends Control
## Informacoes durante o jogo, desenhadas em resolucao cheia.

const SEGUNDOS_AVISO := 5.0

var _vida := Estilo.texto("100", 44)
var _balas := Estilo.texto("12", 44)
var _reserva := Estilo.texto("/ 60", 22, Estilo.FRACO)
var _arma := Estilo.texto("", 16, Estilo.FRACO)
var _colete := Estilo.texto("", 18, Color(0.5, 0.75, 1))
var _dinheiro := Estilo.texto("", 26, Estilo.LARANJA)
var _onda := Estilo.texto("", 26)
var _dica := Estilo.texto("", 20)
var _luneta := false
var _alerta := Estilo.texto("", 22)
var _luz := Estilo.texto("", 16)
var _placar := Placar.new()
## O dedo esta no botao de placar.
var segurou_placar := false
var _marcas: Array = []  # [posicao na tela, texto, cor]
var _avisos := VBoxContainer.new()
var _centro := Estilo.texto("", 26)
var _fps := Estilo.texto("", 15, Estilo.FRACO)
var _abre := 0.0
var _marca := 0.0
var _marca_cor := Color.WHITE
var _dano := 0.0
var _de := Vector3.ZERO
var _eu: Jogador
var _ruim := false


func _ready() -> void:
	theme = Estilo.tema()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var toque := Ajustes.usa_toque()
	var esq := VBoxContainer.new()
	esq.add_theme_constant_override("separation", -6)
	esq.add_child(Estilo.texto("VIDA", 16, Estilo.FRACO))
	esq.add_child(_vida)
	esq.add_child(_colete)
	esq.add_child(_dinheiro)
	esq.add_child(_luz)
	_por(esq, PRESET_TOP_LEFT if toque else PRESET_BOTTOM_LEFT)
	var dir := VBoxContainer.new()
	dir.add_theme_constant_override("separation", -6)
	dir.add_child(_arma)
	var h := HBoxContainer.new()
	h.add_child(_balas)
	_reserva.size_flags_vertical = SIZE_SHRINK_END
	h.add_child(_reserva)
	dir.add_child(h)
	_por(dir, PRESET_CENTER_TOP if toque else PRESET_BOTTOM_RIGHT)
	_por(_avisos, PRESET_TOP_LEFT if not toque else PRESET_CENTER_LEFT)
	_centro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_centro)
	_centro.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	_centro.grow_horizontal = GROW_DIRECTION_BOTH
	_centro.position.y = 170
	for l: Label in [_onda, _dica, _alerta]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(l)
		l.set_anchors_and_offsets_preset(PRESET_CENTER if l == _dica else PRESET_CENTER_TOP)
		l.grow_horizontal = GROW_DIRECTION_BOTH
	_onda.position.y = 96 if toque else 16
	_dica.position.y += 90
	_alerta.position.y = _onda.position.y + 36
	_placar.hide()
	add_child(_placar)
	_placar.set_anchors_and_offsets_preset(PRESET_CENTER)
	_placar.grow_horizontal = GROW_DIRECTION_BOTH
	_placar.grow_vertical = GROW_DIRECTION_BOTH
	add_child(_fps)
	_fps.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, 14)
	_fps.grow_horizontal = GROW_DIRECTION_BEGIN
	for l: Label in find_children("*", "Label", true, false):
		l.add_theme_constant_override("outline_size", 6)
		l.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.06))


func _por(c: Control, onde: int) -> void:
	add_child(c)
	c.set_anchors_and_offsets_preset(onde, PRESET_MODE_MINSIZE, 22)
	c.grow_horizontal = GROW_DIRECTION_BEGIN if onde == PRESET_BOTTOM_RIGHT else GROW_DIRECTION_BOTH if onde == PRESET_CENTER_TOP else GROW_DIRECTION_END
	c.grow_vertical = GROW_DIRECTION_BEGIN if onde in [PRESET_BOTTOM_LEFT, PRESET_BOTTOM_RIGHT] else GROW_DIRECTION_END


func atualizar(p: Partida) -> void:
	var eu := p.eu
	_eu = eu
	_luneta = p._visao.na_luneta() and eu.vivo()
	_colete.visible = eu.colete != Catalogo.NADA
	if _colete.visible:
		_colete.text = "%s  %d" % [Catalogo.COLETES[eu.colete].nome, ceili(eu.colete_vida)]
	_dinheiro.text = "R$ %d" % eu.dinheiro
	_modo(p)
	_dica.text = _texto_dica(p)
	_capture(p)
	_disputa(p)
	_vida.text = str(ceili(eu.vida))
	_vida.modulate = Color(1, 0.4, 0.35) if eu.vida <= 30 else Color.WHITE
	_arma.text = eu.arma.nome
	_balas.text = str(eu.pente)
	_balas.modulate = Color(1, 0.4, 0.35) if eu.pente <= eu.arma.pente / 4.0 else Color.WHITE
	_reserva.text = "/ %d" % eu.reserva
	_balas.visible = eu.arma.tipo == DadosArma.Tipo.FOGO
	_reserva.visible = _balas.visible
	if _ruim:
		_centro.text = "Conexão instável…"
	elif p.estado.get("fase") == "fim":
		_centro.text = ""
	elif not eu.vivo():
		_centro.text = "Você caiu. Voltando em %d…" % maxi(1, ceili((eu.renasce_em - p.agora()) / 60.0)) if eu.renasce_em > 0 else "Você caiu. As vidas acabaram." if p.estado.get("vidas", 1) <= 0 else "Você caiu. Voltando…"
	elif eu.recarga > 0:
		_centro.text = "Recarregando"
	else:
		_centro.text = ""
	_fps.visible = Ajustes.ler("mostrar_fps")
	if _fps.visible:
		_fps.text = "%d FPS" % Engine.get_frames_per_second()


func _modo(p: Partida) -> void:
	var e := p.estado
	_onda.visible = e.get("modo") in ["waves", "capture"]
	if not _onda.visible or e["modo"] == "capture":
		return
	if e["fase"] == "intervalo":
		var s := maxi(0, ceili((e["ate"] - p.tick) / 60.0))
		_onda.text = "Onda %d em %d s" % [e["onda"] + 1, s]
	else:
		_onda.text = "Onda %d  ·  faltam %d" % [e["onda"], e["faltam"]]
		if e["tem_chefe"]:
			_onda.text += "  ·  chefe"


func _disputa(p: Partida) -> void:
	var e := p.estado
	if not e.has("meta"):
		return
	_onda.visible = true
	if e["modo"] == "bots":
		_onda.text = "Derrubados %d de %d  ·  vidas da equipe: %d" % [e["derrubados"], e["meta"], e["vidas"]]
	else:
		var s := clampi(ceili((e["ate"] - p.agora()) / 60.0), 0, 5999)
		if e["modo"] == "equipes":
			_onda.text = "Vermelhos %d  x  %d Azuis" % e["pontos"]
			_onda.modulate = Placar.cor(p.eu.equipe)
		else:
			var melhor := 0
			for j in p.pessoas():
				melhor = maxi(melhor, j.abates)
			_onda.text = "Você %d  ·  líder %d" % [p.eu.abates, melhor]
		_onda.text += "  ·  meta %d  ·  %d:%02d" % [e["meta"], s / 60, s % 60]
	_placar.visible = e["fase"] != "fim" and (Input.is_action_pressed("placar") or segurou_placar or not p.eu.vivo())
	if _placar.visible:
		_placar.atualizar(p)


func _capture(p: Partida) -> void:
	_marcas.clear()
	var e := p.estado
	var sim: bool = e.get("modo") == "capture" and e["fase"] != "fim" and p.eu.vivo()
	_alerta.visible = sim
	_luz.visible = sim
	if e.get("modo") != "capture":
		return
	if e["fase"] == "preparo":
		_onda.text = "Resgate %d  ·  refém em: %s" % [e["nivel"], ", ".join(e["lugares"])]
	else:
		var s := int(((e["acabou"] if e["fase"] == "fim" else p.tick) - e["inicio"]) / 60.0)
		_onda.text = "Reféns %d de %d  ·  %d:%02d  ·  %s" % [e["salvos"], e["total"], s / 60, s % 60, ", ".join(e["lugares"])]
	if not sim:
		return
	var pior := 0
	var soltos := false
	for j: Jogador in p.jogadores.values():
		if j.id > 0 or not j.vivo():
			continue
		if j.refem():
			if j.humor in [Jogador.Humor.SEGUINDO, Jogador.Humor.ESPERANDO]:
				soltos = true
				_marcar(p, j.position + Vector3.UP * 2.2, "refém", Color(0.6, 0.9, 1))
		else:
			pior = maxi(pior, j.humor)
	if soltos:
		_marcar(p, p.mapa.extracao + Vector3.UP * 1.5, "extração", Color(0.4, 1, 0.6))
	_alerta.text = ["", "Desconfiaram de algo", "Estão procurando", "Descoberto!"][pior]
	_alerta.modulate = [Color.WHITE, Color(1, 0.9, 0.3), Color(1, 0.6, 0.2), Color(1, 0.35, 0.3)][pior]
	var escuro := p.luz_do(p.eu) < 0.42
	_luz.text = "No escuro" if escuro else "Na luz"
	_luz.modulate = Color(0.55, 0.65, 1) if escuro else Color(1, 0.85, 0.4)


func _marcar(p: Partida, onde: Vector3, texto: String, cor: Color) -> void:
	var c := p._visao
	var t := c.unproject_position(onde) * size / Vector2(c.get_viewport().get_visible_rect().size)
	if c.is_position_behind(onde):
		t = Vector2(size.x - t.x, size.y)
	t = t.clamp(Vector2(70, 150), size - Vector2(70, 130))
	_marcas.append([t, "%s %d m" % [texto, roundi(onde.distance_to(c.global_position))], cor])


func _texto_dica(p: Partida) -> String:
	if not p.eu.vivo():
		return ""
	var toque := Ajustes.usa_toque()
	var perto := _dica_de_usar(p, "USA" if toque else Ajustes.nome_tecla("usar"))
	if p.estado.get("modo") == "waves":
		var g := p.portao_perto(p.eu)
		if g:
			return "%s: abrir %s por R$ %d" % ["USA" if toque else Ajustes.nome_tecla("usar"), p.mapa.zonas[g.zona], g.preco]
	if p.estado.get("modo") == "capture" and p.estado["fase"] != "fim":
		var t := "USA" if toque else Ajustes.nome_tecla("usar")
		var r := p.refem_perto(p.eu)
		if r:
			return "%s: %s" % [t, {Jogador.Humor.PRESO: "soltar o refém", Jogador.Humor.SEGUINDO: "mandar esperar"}.get(r.humor, "chamar o refém")]
	if perto != "":
		return perto
	if not toque and p.estado.get("modo") == "capture" and p.estado["fase"] != "fim" and p.loja_aberta(p.eu):
		return "%s: loja" % Ajustes.nome_tecla("loja")
	if not toque and p.estado.has("meta") and p.loja_aberta(p.eu):
		return "%s: loja  (%d s)" % [Ajustes.nome_tecla("loja"), ceili((p.eu.loja_ate - p.tick) / 60.0)]
	if not toque and p.loja_aberta(p.eu) and p.estado.get("modo") == "waves":
		return "%s: loja" % Ajustes.nome_tecla("loja") + ("" if p.estado["fase"] != "intervalo" else "   ·   Enter: chamar a onda")
	return ""


## Caixa de energia ou porta ao alcance da mao.
func _dica_de_usar(p: Partida, t: String) -> String:
	var cx := p.caixa_perto(p.eu)
	if cx:
		return "%s: %s a luz (%s)" % [t, "desligar" if cx.ligada else "ligar", p.mapa.setores[cx.setor]]
	var pt := p.porta_perto(p.eu)
	if pt and pt.aberta:
		return "%s: fechar a porta" % t
	return ""


func conexao_ruim(v: bool) -> void:
	_ruim = v


func avisar(t: String) -> void:
	var l := Estilo.texto(t, 17)
	l.add_theme_constant_override("outline_size", 5)
	l.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.06))
	_avisos.add_child(l)
	if _avisos.get_child_count() > 5:
		_avisos.get_child(0).queue_free()
	var some := l.create_tween()
	some.tween_interval(SEGUNDOS_AVISO)
	some.tween_callback(l.queue_free)


func atirou() -> void:
	_abre = 1.0


func acertou(cabeca: bool, matou: bool) -> void:
	_marca = 1.0
	_marca_cor = Color(1, 0.3, 0.25) if matou else Estilo.LARANJA if cabeca else Color.WHITE


func levou_dano(de: Vector3) -> void:
	_dano = 1.0
	_de = de


func _process(dt: float) -> void:
	_abre = move_toward(_abre, 0, dt * 6)
	_marca = move_toward(_marca, 0, dt * 4)
	_dano = move_toward(_dano, 0, dt * 1.6)
	queue_redraw()


func _draw() -> void:
	var c := size / 2
	if _dano > 0:
		var v := Color(0.8, 0.05, 0.08, _dano * 0.4)
		var t := Color(v, 0)
		var b := 130.0
		for r: Array in [[Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, b), Vector2(0, b)], [Vector2(size.x, size.y), Vector2(0, size.y), Vector2(0, size.y - b), Vector2(size.x, size.y - b)],
				[Vector2(0, size.y), Vector2.ZERO, Vector2(b, 0), Vector2(b, size.y)], [Vector2(size.x, 0), size, Vector2(size.x - b, size.y), Vector2(size.x - b, 0)]]:
			draw_polygon(PackedVector2Array(r), [v, v, t, t])
		if _eu:
			var d := _de - _eu.position
			if d.length() > 0.5:
				var a := -atan2(-d.x, -d.z) + _eu.giro - PI / 2
				draw_arc(c, 90, a - 0.35, a + 0.35, 12, Color(1, 0.25, 0.2, _dano), 7)
	if _eu == null or not _eu.vivo():
		return
	for m: Array in _marcas:
		draw_circle(m[0], 5, Color(0, 0, 0, 0.6))
		draw_circle(m[0], 3.5, m[2])
		draw_string_outline(get_theme_default_font(), m[0] + Vector2(-70, 22), m[1], HORIZONTAL_ALIGNMENT_CENTER, 140, 15, 5, Color(0.03, 0.02, 0.06))
		draw_string(get_theme_default_font(), m[0] + Vector2(-70, 22), m[1], HORIZONTAL_ALIGNMENT_CENTER, 140, 15, m[2])
	if _luneta:
		var r := size.y * 0.42
		draw_arc(c, r + size.x * 0.5, 0, TAU, 96, Color.BLACK, size.x)
		draw_arc(c, r, 0, TAU, 96, Color(0.1, 0.1, 0.12), 5)
		draw_line(c - Vector2(r, 0), c + Vector2(r, 0), Color(0, 0, 0, 0.8), 2)
		draw_line(c - Vector2(0, r), c + Vector2(0, r), Color(0, 0, 0, 0.8), 2)
	elif not _eu.mirando:
		var g := 7 + _abre * 9 + Vector2(_eu.velocity.x, _eu.velocity.z).length() * 1.6 + _eu.arma.dispersao * 3.0
		for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(c + d * (g - 1), c + d * (g + 10), Color(0, 0, 0, 0.6), 4)
			draw_line(c + d * g, c + d * (g + 9), Color(1, 1, 1, 0.9), 2)
	if _marca > 0:
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(c + d * 7, c + d * 15, Color(_marca_cor, _marca), 3)
