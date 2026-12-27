class_name Porta
extends StaticBody3D
## Porta de casa. Abre quando alguem anda na direcao dela: devagar faz pouco barulho, correndo ela
## bate. Fechada, barra tiros e a visao, mas nao os corpos: quem encosta sempre a abre, entao o
## host e o cliente nunca discordam sobre o caminho.

const CAMADA := 8
const PASSO_VOLTA := 1.9  # radianos: quanto a folha gira

var indice := 0
var largura := 1.1
var aberta := false

var _folha := Node3D.new()
var _tela := MeshInstance3D.new()
var _anda: Tween


func _ready() -> void:
	name = "madeira_porta_%d" % indice
	collision_layer = CAMADA
	collision_mask = 0
	var forma := BoxShape3D.new()
	forma.size = Vector3(largura, 2.1, 0.08)
	var c := CollisionShape3D.new()
	c.shape = forma
	c.position.y = 1.05
	add_child(c)
	_folha.position.x = -largura / 2
	add_child(_folha)
	_tela.mesh = _malha()
	_tela.material_override = Materiais._novo("porta")
	_tela.position.x = largura / 2
	_tela.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tela.visibility_range_end = 45.0
	_folha.add_child(_tela)


## Duas faces com a imagem inteira e as beiradas.
func _malha() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x := largura / 2 - 0.01
	for z: float in [0.03, -0.03]:
		var l := signf(z)
		_face(s, [Vector3(-x * l, 0.01, z), Vector3(x * l, 0.01, z), Vector3(x * l, 2.09, z), Vector3(-x * l, 2.09, z)], Vector3(0, 0, l), 1.0)
	for l: float in [1.0, -1.0]:
		_face(s, [Vector3(x * l, 0.01, 0.03 * l), Vector3(x * l, 0.01, -0.03 * l), Vector3(x * l, 2.09, -0.03 * l), Vector3(x * l, 2.09, 0.03 * l)], Vector3(l, 0, 0), 0.05)
	return s.commit()


func _face(s: SurfaceTool, p: Array, n: Vector3, u: float) -> void:
	var uv := [Vector2(0, 1), Vector2(u, 1), Vector2(u, 0), Vector2(0, 0)]
	for i: int in [0, 2, 1, 0, 3, 2]:
		s.set_normal(n)
		s.set_color(Color.WHITE)
		s.set_uv(uv[i])
		s.add_vertex(p[i])


func iluminar(luz: Color) -> void:
	(_tela.material_override as ShaderMaterial).set_shader_parameter("luz", Vector3(luz.r, luz.g, luz.b))


## De que lado alguem empurra a porta: 1, -1, ou 0 se nao esta indo para ela.
func empurrao(p: Vector3, v: Vector3) -> int:
	var l := global_transform.affine_inverse() * p
	if absf(l.y) > 1.2 or absf(l.x) > largura / 2 + 0.15 or absf(l.z) > 0.95:
		return 0
	var a := (global_basis.inverse() * v).z
	var lado := 1 if l.z > 0 else -1
	if absf(l.z) < 0.3 and absf(a) > 0.2:
		return 1 if a < 0 else -1
	return lado if a * lado < -0.6 else 0


## Perto o bastante para fechar ou abrir com a mao.
func alcanca(p: Vector3) -> bool:
	return absf(p.y - global_position.y) < 1.2 and Vector2(p.x - global_position.x, p.z - global_position.z).length() < 1.6


## lado: de onde vem quem abriu. A folha gira para o outro lado.
func mudar(abre: bool, lado := 1, forte := false, com_som := true) -> void:
	if aberta == abre:
		return
	aberta = abre
	collision_layer = 0 if abre else CAMADA
	if _anda:
		_anda.kill()
	var ate := PASSO_VOLTA * lado if abre else 0.0
	if not com_som:
		_folha.rotation.y = ate
		return
	_anda = create_tween()
	_anda.tween_property(_folha, "rotation:y", ate, 0.14 if forte else 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	Som.em(Som.pegar("porta_bate" if forte else "porta_abre"), global_position + Vector3.UP, 3 if forte else -8, 30 if forte else 9)
