class_name Materiais
## Materiais PS1 feitos por codigo, a partir do nome da textura em res://texturas.

const SUPERFICIE := preload("res://visual/superficie.gdshader")
const FOLHA := preload("res://visual/folha.gdshader")
const FOLHAS := ["folhas", "alambrado"]
const BRILHO := preload("res://visual/brilho.gdshader")
const ACESAS := ["janela_acesa"]

static var _mapa := {}


## Material do mapa, compartilhado: a luz vem da cor dos vertices.
static func do_mapa(nome: String, fundo := false) -> ShaderMaterial:
	var chave := nome + ("*" if fundo else "")
	if not _mapa.has(chave):
		var m := _novo(nome)
		if fundo:
			m.set_shader_parameter("luz", Vector3.ONE)
			m.set_shader_parameter("forca_neblina", 0.5)
		_mapa[chave] = m
	return _mapa[chave]


static func _novo(nome: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FOLHA if nome in FOLHAS else SUPERFICIE
	m.set_shader_parameter("textura", load("res://texturas/%s.png" % nome))
	if nome in ACESAS:
		m.set_shader_parameter("emissao", 1.0)
	return m


## Troca os materiais de um modelo importado. Devolve a lista, para mudar a luz do objeto depois.
static func vestir(raiz: Node, cor_camisa := Color.WHITE) -> Array[ShaderMaterial]:
	var feitos := {}
	for no: MeshInstance3D in raiz.find_children("*", "MeshInstance3D", true, false):
		no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in no.mesh.get_surface_count():
			var nome := nome_da(no.mesh, i)
			if not feitos.has(nome):
				feitos[nome] = _novo(nome)
				feitos[nome].set_meta("tinta", cor_camisa if nome == "camisa" else Color.WHITE)
			no.set_surface_override_material(i, feitos[nome])
	var lista: Array[ShaderMaterial] = []
	lista.assign(feitos.values())
	iluminar(lista, Color.WHITE)
	return lista


static func iluminar(lista: Array[ShaderMaterial], luz: Color) -> void:
	for m in lista:
		var c: Color = luz * (m.get_meta("tinta") as Color)
		m.set_shader_parameter("luz", Vector3(c.r, c.g, c.b))


static func nome_da(malha: Mesh, i: int) -> String:
	var mat := malha.surface_get_material(i)
	return mat.resource_name if mat and mat.resource_name else "liso"


static func brilho(cor: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = BRILHO
	m.set_shader_parameter("textura", preload("res://texturas/brilho.png"))
	m.set_shader_parameter("cor", Vector3(cor.r, cor.g, cor.b))
	return m
