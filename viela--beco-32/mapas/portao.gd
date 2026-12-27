class_name Portao
extends StaticBody3D
## Portao que fecha uma area do mapa ate alguem pagar para abrir.

var indice := 0
var zona := 1
var preco := 500
var largura := 2.5
var aberto := false

var _grade: MeshInstance3D
var _passagem := NavigationLink3D.new()


func _ready() -> void:
	name = "metal_portao_%d" % indice
	collision_layer = 1
	var forma := BoxShape3D.new()
	forma.size = Vector3(largura, 6.0, 0.16)
	var c := CollisionShape3D.new()
	c.shape = forma
	c.position.y = 3.0
	add_child(c)
	var b := BoxMesh.new()
	b.size = Vector3(largura, 2.6, 0.1)
	b.subdivide_width = 3
	b.subdivide_height = 3
	_grade = MeshInstance3D.new()
	_grade.mesh = b
	_grade.position.y = 1.3
	_grade.material_override = Materiais._novo("telha")
	_grade.material_override.set_shader_parameter("luz", Vector3(0.5, 0.34, 0.26))
	add_child(_grade)
	# Liga os dois lados da malha de navegacao, que foi feita com o portao fechado
	_passagem.start_position = Vector3(0, 0.05, 0.75)
	_passagem.end_position = Vector3(0, 0.05, -0.75)
	_passagem.enabled = false
	add_child(_passagem)


func abrir(com_som := true) -> void:
	aberto = true
	collision_layer = 0
	_passagem.enabled = true
	if com_som:
		Som.em(Som.pegar("portao"), global_position + Vector3.UP, 4, 45)
		var t := create_tween()
		t.tween_property(_grade, "position:y", -1.5, 1.1).set_trans(Tween.TRANS_QUAD)
		t.tween_callback(_grade.hide)
	else:
		_grade.hide()
