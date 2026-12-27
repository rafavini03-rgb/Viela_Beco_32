class_name TelaPS1
extends TextureRect
## Desenha o mundo 3D em baixa resolucao e amplia sem suavizar.

var quadro := SubViewport.new()


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = MOUSE_FILTER_IGNORE
	quadro.name = "Quadro"
	quadro.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	quadro.audio_listener_enable_3d = true
	quadro.handle_input_locally = false
	quadro.gui_disable_input = true
	quadro.positional_shadow_atlas_size = 0
	add_child(quadro)
	var m := ShaderMaterial.new()
	m.shader = preload("res://visual/tela.gdshader")
	material = m


func _ready() -> void:
	texture = quadro.get_texture()
	get_window().size_changed.connect(_atualizar)
	Ajustes.mudou.connect(func(_c: String) -> void: _atualizar())
	_atualizar()


func _atualizar() -> void:
	var janela := Vector2(get_window().size)
	if janela.y < 1:
		return
	var linhas: int = Ajustes.ler("ps1_linhas")
	var passo := 1.0 if linhas == 0 else maxf(1.0, roundf(janela.y / linhas))
	var tam := Vector2i((janela / passo).ceil())
	if quadro.size != tam:
		quadro.size = tam
	# O tremor segue uma grade de no maximo 240 linhas, mesmo em resolucao alta
	var alt := minf(tam.y, 240.0)
	RenderingServer.global_shader_parameter_set("ps1_grade", Vector2(alt * janela.x / janela.y, alt) * 0.5)
	RenderingServer.global_shader_parameter_set("ps1_tremor", Ajustes.ler("ps1_tremor"))
	RenderingServer.global_shader_parameter_set("ps1_afim", Ajustes.ler("ps1_afim"))
	var nev: float = Ajustes.ler("ps1_neblina")
	RenderingServer.global_shader_parameter_set("ps1_neblina", Vector2(12, 58) / nev if nev > 0.01 else Vector2(9000, 9999))
	var m := material as ShaderMaterial
	m.set_shader_parameter("niveis", float(Ajustes.ler("ps1_cores")))
	m.set_shader_parameter("dither", Ajustes.ler("ps1_dither"))
