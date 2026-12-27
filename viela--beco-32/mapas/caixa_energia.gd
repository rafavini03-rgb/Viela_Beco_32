class_name CaixaEnergia
extends Node3D
## Caixa de luz de um setor. Desligar apaga so as lampadas daquele setor.

var setor := 0
var ligada := true

var _luz: MeshInstance3D


func _ready() -> void:
	name = "CaixaEnergia%d" % setor
	_caixa(Vector3(0.5, 0.65, 0.16), Vector3(0, 0, 0.08), Vector3(0.62, 0.64, 0.68))
	_caixa(Vector3(0.38, 0.5, 0.03), Vector3(0, 0, 0.17), Vector3(0.45, 0.47, 0.5))
	_caixa(Vector3(0.05, 1.6, 0.05), Vector3(0.1, 1.1, 0.03), Vector3(0.3, 0.3, 0.32))
	_luz = _caixa(Vector3(0.09, 0.09, 0.04), Vector3(0.1, 0.15, 0.19), Vector3.ONE)
	_pintar()


func _caixa(tam: Vector3, onde: Vector3, cor: Vector3) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = tam
	n.mesh = b
	n.position = onde
	var m := Materiais._novo("liso")
	m.set_shader_parameter("luz", cor)
	n.material_override = m
	add_child(n)
	return n


func _pintar() -> void:
	(_luz.material_override as ShaderMaterial).set_shader_parameter("luz", Vector3(0.2, 1.6, 0.4) if ligada else Vector3(1.6, 0.15, 0.1))


func mudar(sim: bool) -> void:
	ligada = sim
	_pintar()
	Som.em(Som.pegar("energia_volta" if sim else "energia_cai"), global_position, 3, 30)


## Alguem na frente dela, e nao do outro lado da parede, alcanca a chave.
func alcanca(p: Vector3) -> bool:
	return (global_transform.affine_inverse() * p).z > 0.15 and frente().distance_to(p) < 1.5


## Onde ficar para mexer nela.
func frente() -> Vector3:
	return global_position + global_basis.z * 0.7 + Vector3.DOWN * 1.3
