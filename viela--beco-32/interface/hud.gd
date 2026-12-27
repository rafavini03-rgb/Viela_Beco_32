class_name Hud
extends Control
## Informacoes durante o jogo, desenhadas em resolucao cheia.

const SEGUNDOS_AVISO := 5.0

var _vida := Estilo.texto("100", 44)
var _balas := Estilo.texto("12", 44)
var _reserva := Estilo.texto("/ 60", 22, Estilo.FRACO)
var _arma := Estilo.texto("", 16, Estilo.FRACO)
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


func atualizar(eu: Jogador, tick: int) -> void:
	_eu = eu
	_vida.text = str(ceili(eu.vida))
	_vida.modulate = Color(1, 0.4, 0.35) if eu.vida <= 30 else Color.WHITE
	_arma.text = eu.arma.nome
	_balas.text = str(eu.pente)
	_balas.modulate = Color(1, 0.4, 0.35) if eu.pente <= 3 else Color.WHITE
	_reserva.text = "/ %d" % eu.reserva
	if _ruim:
		_centro.text = "Conexão instável…"
	elif not eu.vivo():
		_centro.text = "Você caiu. Voltando em %d…" % maxi(1, ceili((eu.renasce_em - tick) / 60.0)) if eu.renasce_em > 0 else "Você caiu. Voltando…"
	elif eu.recarga > 0:
		_centro.text = "Recarregando"
	else:
		_centro.text = ""
	_fps.visible = Ajustes.ler("mostrar_fps")
	if _fps.visible:
		_fps.text = "%d FPS" % Engine.get_frames_per_second()


func conexao_ruim(v: bool) -> void:
	_ruim = v


func avisar(t: String) -> void:
	var l := Estilo.texto(t, 17)
	l.add_theme_constant_override("outline_size", 5)
	l.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.06))
	_avisos.add_child(l)
	if _avisos.get_child_count() > 5:
		_avisos.get_child(0).queue_free()
	get_tree().create_timer(SEGUNDOS_AVISO).timeout.connect(func() -> void: if is_instance_valid(l): l.queue_free())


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
	if not _eu.mirando:
		var g := 7 + _abre * 9 + Vector2(_eu.velocity.x, _eu.velocity.z).length() * 1.6
		for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(c + d * (g - 1), c + d * (g + 10), Color(0, 0, 0, 0.6), 4)
			draw_line(c + d * g, c + d * (g + 9), Color(1, 1, 1, 0.9), 2)
	if _marca > 0:
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(c + d * 7, c + d * 15, Color(_marca_cor, _marca), 3)
