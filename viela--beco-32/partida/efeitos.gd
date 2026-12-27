class_name Efeitos
extends Node3D
## Faiscas, marcas de bala, risco do tiro e clarao. So aparencia.

const MAX_MARCAS := 40

var _marcas: Array[MeshInstance3D] = []
var _clarao := 0.0


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("clarao_cor", Vector3.ZERO)


func _process(dt: float) -> void:
	if _clarao > 0.0:
		_clarao = maxf(_clarao - dt * 14.0, 0.0)
		RenderingServer.global_shader_parameter_set("clarao_cor", Vector3(1.5, 1.05, 0.5) * _clarao)


func clarao(p: Vector3) -> void:
	_clarao = 1.0
	RenderingServer.global_shader_parameter_set("clarao_pos", Vector4(p.x, p.y, p.z, 7.0))
	RenderingServer.global_shader_parameter_set("clarao_cor", Vector3(1.5, 1.05, 0.5))


func risco(de: Vector3, ate: Vector3) -> void:
	var d := de.distance_to(ate)
	if d < 2.0:
		return
	var m := _caixa(Vector3(0.018, 0.018, d * 0.6), Color(1.6, 1.3, 0.7))
	add_child(m)
	m.look_at_from_position(de.lerp(ate, 0.35), ate, Vector3.RIGHT if absf((ate - de).normalized().y) > 0.98 else Vector3.UP)
	var t := m.create_tween()
	t.tween_property(m, "position", de.lerp(ate, 0.7), 0.05)
	t.tween_callback(m.queue_free)


func impacto(p: Vector3, normal: Vector3, cor: Color, marca: bool) -> void:
	var f := CPUParticles3D.new()
	f.one_shot = true
	f.explosiveness = 1.0
	f.amount = 7
	f.lifetime = 0.45
	f.direction = normal
	f.spread = 45
	f.initial_velocity_min = 1.0
	f.initial_velocity_max = 3.2
	f.gravity = Vector3(0, -9, 0)
	f.mesh = _caixa(Vector3.ONE * 0.045, cor).mesh
	f.finished.connect(f.queue_free)
	add_child(f)
	f.position = p
	f.emitting = true
	if marca:
		var m := _caixa(Vector3(0.07, 0.07, 0.008), Color(0.06, 0.05, 0.06))
		add_child(m)
		m.look_at_from_position(p + normal * 0.004, p + normal, Vector3.RIGHT if absf(normal.y) > 0.9 else Vector3.UP)
		_marcas.append(m)
		if _marcas.size() > MAX_MARCAS:
			_marcas.pop_front().queue_free()


func _caixa(tam: Vector3, cor: Color) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = tam
	var mat := Materiais._novo("liso")
	mat.set_shader_parameter("luz", Vector3(cor.r, cor.g, cor.b))
	b.material = mat
	var m := MeshInstance3D.new()
	m.mesh = b
	return m
