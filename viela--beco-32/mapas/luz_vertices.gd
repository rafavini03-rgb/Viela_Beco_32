class_name LuzVertices
extends RefCounted
## Luz do mapa gravada na cor dos vertices, como nos jogos de PS1. Cada lampada guarda o seu
## peso por vertice, com sombra por raio. Quebrar uma lampada so refaz a soma dos pedacos que
## ela tocava, sem luz em tempo real e quase sem custo para o celular.

const LIMITE_MS := 45  # por quadro, so durante o carregamento

class Superficie:
	var malha: ArrayMesh
	var arrays: Array
	var material: Material
	var tinta: PackedColorArray
	var pesos := {}  # indice da lampada -> PackedFloat32Array

var _mapa: Mapa
var _nos: Array[MeshInstance3D]
var _sup: Array = []  # por no: Array[Superficie]
var _raio := PhysicsRayQueryParameters3D.new()


func _init(mapa: Mapa, nos: Array[MeshInstance3D]) -> void:
	_mapa = mapa
	_nos = nos
	_raio.collision_mask = 1


func calcular(progresso: Callable) -> void:
	var arvore := _mapa.get_tree()
	await arvore.physics_frame
	await arvore.physics_frame
	var inicio := Time.get_ticks_msec()
	for n in _nos.size():
		var lista: Array[Superficie] = []
		var no := _nos[n]
		var nova := ArrayMesh.new()
		for i in no.mesh.get_surface_count():
			var s := Superficie.new()
			s.arrays = no.mesh.surface_get_arrays(i)
			s.material = no.get_surface_override_material(i)
			s.malha = nova
			s.tinta = s.arrays[Mesh.ARRAY_COLOR]
			_pesar(s, no.transform)
			lista.append(s)
			if Time.get_ticks_msec() - inicio > LIMITE_MS:
				progresso.call(float(n) / _nos.size())
				await arvore.physics_frame
				inicio = Time.get_ticks_msec()
		_sup.append(lista)
		no.mesh = nova
		_somar(n)


func _pesar(s: Superficie, t: Transform3D) -> void:
	var v: PackedVector3Array = s.arrays[Mesh.ARRAY_VERTEX]
	var nor: PackedVector3Array = s.arrays[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = s.arrays[Mesh.ARRAY_INDEX]
	var espaco := _mapa.get_world_3d().direct_space_state
	# Origem do raio puxada para dentro da face, para um canto nao nascer dentro da parede vizinha
	var dentro := v.duplicate()
	for k in range(0, idx.size(), 3):
		var meio := (v[idx[k]] + v[idx[k + 1]] + v[idx[k + 2]]) / 3.0
		for q in 3:
			dentro[idx[k + q]] = v[idx[k + q]].lerp(meio, 0.15)
	var caixa := AABB(t * v[0], Vector3.ZERO)
	for p in v:
		caixa = caixa.expand(t * p)
	for l in _mapa.lampadas:
		if not caixa.grow(l.alcance).has_point(l.position):
			continue
		var w := PackedFloat32Array()
		w.resize(v.size())
		var algum := false
		_raio.to = l.position
		for i in v.size():
			var para := l.position - t * v[i]
			var d2 := para.length_squared()
			var f := l.forca(d2)
			if f <= 0.004:
				continue
			var frente := nor[i].dot(para) / sqrt(d2)
			if frente <= -0.1:
				continue
			_raio.from = t * (dentro[i] + nor[i] * 0.05)
			if espaco.intersect_ray(_raio).is_empty():
				w[i] = f * clampf(frente * 0.85 + 0.2, 0, 1)
				algum = true
		if algum:
			_suavizar(w, v, nor)
			s.pesos[l.indice] = w


## Vertices no mesmo lugar e com a mesma normal ficam com a media, para nao marcar a emenda.
func _suavizar(w: PackedFloat32Array, v: PackedVector3Array, nor: PackedVector3Array) -> void:
	var soma := {}
	var chaves := PackedInt64Array()
	chaves.resize(v.size())
	for i in v.size():
		var h := hash([(v[i] * 50).round(), (nor[i] * 4).round()])
		chaves[i] = h
		var a: Vector2 = soma.get(h, Vector2.ZERO)
		soma[h] = a + Vector2(w[i], 1)
	for i in v.size():
		var a: Vector2 = soma[chaves[i]]
		w[i] = a.x / a.y


func _somar(n: int) -> void:
	var malha: ArrayMesh = _nos[n].mesh
	malha.clear_surfaces()
	for s: Superficie in _sup[n]:
		var nor: PackedVector3Array = s.arrays[Mesh.ARRAY_NORMAL]
		var cores := s.tinta.duplicate()
		var luz := PackedColorArray()
		luz.resize(cores.size())
		for i in cores.size():
			luz[i] = _mapa.luz_ambiente + _mapa.luz_da_lua * (nor[i].y * 0.5 + 0.5)
		for k: int in s.pesos:
			var l := _mapa.lampadas[k]
			if l.acesa:
				var w: PackedFloat32Array = s.pesos[k]
				for i in w.size():
					if w[i] > 0.0:
						luz[i] += l.cor * w[i]
		for i in cores.size():
			var c := cores[i] * luz[i] * 0.5
			c.a = 1.0
			cores[i] = c
		s.arrays[Mesh.ARRAY_COLOR] = cores
		malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s.arrays)
		var u := malha.get_surface_count() - 1
		_nos[n].set_surface_override_material(u, s.material)


func mudou(indices: Array[int]) -> void:
	for n in _sup.size():
		for s: Superficie in _sup[n]:
			if indices.any(func(i: int) -> bool: return s.pesos.has(i)):
				_somar(n)
				break


func em(p: Vector3) -> Color:
	var c := _mapa.luz_ambiente + _mapa.luz_da_lua * 0.6
	var espaco := _mapa.get_world_3d().direct_space_state
	for l in _mapa.lampadas:
		if not l.acesa:
			continue
		var f := l.forca(l.position.distance_squared_to(p))
		if f > 0.01:
			_raio.from = p
			_raio.to = l.position
			if espaco.intersect_ray(_raio).is_empty():
				c += l.cor * f * 0.75
	return c
