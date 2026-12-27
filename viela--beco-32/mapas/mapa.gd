class_name Mapa
extends Node3D
## Interface de qualquer mapa. Le os nomes do modelo (veja ferramentas/gerar_mapa.py) e
## entrega nascimentos, lampadas, pisos e luz. Nao conhece modos nem jogadores locais.

@export var nome := "Mapa"
@export var modelo: PackedScene
@export var navegacao: NavigationMesh
## Nome de cada zona, na ordem dos numeros usados no modelo.
@export var zonas: PackedStringArray = PackedStringArray()
## Nome de cada setor da rede eletrica.
## O valor inicial nao pode ser []: com ele, o Godot 4.7.2 perde a lista ao exportar a cena.
@export var setores: PackedStringArray = PackedStringArray()
@export_group("Luz")
@export var luz_ambiente := Color(0.15, 0.15, 0.25)
@export var luz_da_lua := Color(0.12, 0.15, 0.26)
@export_group("Som")
@export var som_ambiente: AudioStream
@export_group("Limites")
## Quem cair abaixo disto morre.
@export var fundo := -15.0

var lampadas: Array[Lampada] = []
var portoes: Array[Portao] = []
var portas: Array[Porta] = []
var lojas: Array[Vector3] = []
var caixas: Array[CaixaEnergia] = []  # na ordem dos setores
var refens: Array = []   # [zona, Vector3]
var rondas := {}         # rota -> Array[Vector3]
var extracao := Vector3.ZERO
var _anel: MeshInstance3D
var _bots := {}  # zona -> Array[Vector3]
var _nascimentos := {}
var _luz: LuzVertices


func _ready() -> void:
	var m := modelo.instantiate()
	add_child(m)
	var pedacos: Array[MeshInstance3D] = []
	for no in m.get_children():
		var n := String(no.name)
		if n.begins_with("Pedaco_") or n.begins_with("Fundo"):
			var mi := no as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for i in mi.mesh.get_surface_count():
				mi.set_surface_override_material(i, Materiais.do_mapa(Materiais.nome_da(mi.mesh, i), n.begins_with("Fundo")))
			if n.begins_with("Pedaco_"):
				pedacos.append(mi)
		elif n.begins_with("Lampada_"):
			var l := Lampada.new()
			l.tipo = n.get_slice("_", 1)
			l.setor = int(n.get_slice("_", 2))
			l.indice = lampadas.size()
			l.transform = (no as Node3D).transform
			lampadas.append(l)
			add_child(l)
		elif n.begins_with("Portao_"):
			var g := Portao.new()
			g.zona = int(n.get_slice("_", 1))
			g.preco = int(n.get_slice("_", 2))
			g.largura = int(n.get_slice("_", 3)) / 10.0
			g.indice = portoes.size()
			g.transform = (no as Node3D).transform
			portoes.append(g)
			add_child(g)
		elif n.begins_with("Porta_"):
			var pt := Porta.new()
			pt.largura = int(n.get_slice("_", 1)) / 10.0
			pt.indice = portas.size()
			pt.transform = (no as Node3D).transform
			portas.append(pt)
			add_child(pt)
		elif n.begins_with("Caixa_"):
			var cx := CaixaEnergia.new()
			cx.setor = int(n.get_slice("_", 1))
			cx.transform = (no as Node3D).transform
			caixas.append(cx)
			add_child(cx)
		elif n.begins_with("Refem_"):
			refens.append([int(n.get_slice("_", 1)), (no as Node3D).position])
		elif n.begins_with("Ronda_"):
			var rota := int(n.get_slice("_", 1))
			if not rondas.has(rota):
				rondas[rota] = []
			rondas[rota].append((no as Node3D).position)
		elif n.begins_with("Extracao_"):
			extracao = (no as Node3D).position
		elif n.begins_with("Loja_"):
			lojas.append((no as Node3D).position)
		elif n.begins_with("Bot_"):
			var zn := int(n.get_slice("_", 1))
			if not _bots.has(zn):
				_bots[zn] = []
			_bots[zn].append((no as Node3D).position)
		elif n.begins_with("Nasce_"):
			var e := n.get_slice("_", 1)
			if not _nascimentos.has(e):
				_nascimentos[e] = []
			_nascimentos[e].append((no as Node3D).transform)
	caixas.sort_custom(func(a: CaixaEnergia, b: CaixaEnergia) -> bool: return a.setor < b.setor)
	if navegacao:
		var r := NavigationRegion3D.new()
		r.navigation_mesh = navegacao
		add_child(r)
	_luz = LuzVertices.new(self, pedacos)
	if som_ambiente:
		var s := AudioStreamPlayer.new()
		(som_ambiente as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		(som_ambiente as AudioStreamWAV).loop_end = roundi(som_ambiente.get_length() * (som_ambiente as AudioStreamWAV).mix_rate)
		s.stream = som_ambiente
		s.bus = &"Ambiente"
		s.volume_db = -4
		add_child(s)
		s.play()


## Calcula a luz de todos os vertices. Usa await para nao travar a tela.
func acender(progresso: Callable) -> void:
	await _luz.calcular(progresso)
	_luz_das_portas()


func quebrar(i: int) -> void:
	if i >= 0 and i < lampadas.size() and lampadas[i].inteira:
		var antes := lampadas[i].acesa
		lampadas[i].quebrar()
		if antes:
			_luz.mudou([i])
			_luz_das_portas()


## Liga ou desliga todas as lampadas de um setor.
func mudar_energia(setor: int, ligada: bool) -> void:
	if setor < 0 or setor >= caixas.size() or caixas[setor].ligada == ligada:
		return
	caixas[setor].mudar(ligada)
	var quais: Array[int] = []
	for l in lampadas:
		if l.setor == setor:
			l.energizar(ligada)
			if l.inteira:
				quais.append(l.indice)
	_luz.mudou(quais)
	_luz_das_portas()


## A porta recebe a luz dos dois lados dela, para nao ficar preta nem brilhar no escuro.
func _luz_das_portas() -> void:
	for pt in portas:
		var a := luz_em(pt.position + Vector3.UP * 1.3 + pt.basis.z * 0.5)
		var b := luz_em(pt.position + Vector3.UP * 1.3 - pt.basis.z * 0.5)
		pt.iluminar(a.lerp(b, 0.5))


## Marca no chao de onde levar os refens.
func mostrar_extracao(sim: bool) -> void:
	if sim and _anel == null:
		_anel = MeshInstance3D.new()
		var m := TorusMesh.new()
		m.inner_radius = 3.3
		m.outer_radius = 3.5
		m.rings = 24
		m.ring_segments = 4
		_anel.mesh = m
		_anel.position = extracao + Vector3.UP * 0.05
		_anel.scale.y = 0.3
		var mat := Materiais._novo("liso")
		mat.set_shader_parameter("luz", Vector3(0.3, 1.5, 0.6))
		_anel.material_override = mat
		add_child(_anel)
	if _anel:
		_anel.visible = sim


## Ponto de chao mais perto por onde da para andar.
func chao_perto(p: Vector3) -> Vector3:
	return NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, p)


## Luz que chega em um ponto. Serve para pintar personagens e, depois, para a visao dos bots.
func luz_em(p: Vector3) -> Color:
	return _luz.em(p)


func caminho(de: Vector3, ate: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(get_world_3d().navigation_map, de, ate, true)


## Nada do cenario entre os dois pontos. Porta fechada conta.
func livre(de: Vector3, ate: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(de, ate, 1 | Porta.CAMADA)).is_empty()


func zona_aberta(z: int) -> bool:
	return z == 0 or portoes.any(func(g: Portao) -> bool: return g.zona == z and g.aberto)


## Lugar para um bot chegar: zona aberta, longe e fora da vista dos jogadores.
func nascimentos(equipe: String) -> Array:
	return _nascimentos[equipe]


## Todos os lugares, para quem joga sem equipe. Os dos bots ficam virados para o meio do mapa.
func todos_nascimentos() -> Array:
	var r: Array = _nascimentos["A"] + _nascimentos["B"]
	for lista: Array in _bots.values():
		for p: Vector3 in lista:
			r.append(Transform3D(Basis(Vector3.UP, atan2(p.x, p.z + 22.0)), p))
	return r


func nascimento_bot(pessoas: Array[Jogador]) -> Vector3:
	var bons: Array = []
	var reserva := Vector3.ZERO
	var nota := -1.0
	for z: int in _bots:
		if not zona_aberta(z):
			continue
		for p: Vector3 in _bots[z]:
			var perto := INF
			var visto := false
			for j in pessoas:
				perto = minf(perto, p.distance_to(j.position))
				visto = visto or livre(p + Vector3.UP * 1.4, j.olhos())
			if perto > nota:
				nota = perto
				reserva = p
			if perto > 9.0 and perto < 45.0 and not visto:
				bons.append(p)
	return reserva if bons.is_empty() else bons.pick_random()


## Escolhe o nascimento da equipe que esta mais longe dos outros jogadores.
func nascimento(equipe: String, outros: Array) -> Transform3D:
	var lista: Array = _nascimentos.get(equipe, _nascimentos.values()[0])
	var melhor: Transform3D = lista[0]
	var nota := -1.0
	for t: Transform3D in lista:
		var d := 30.0
		for j: Node3D in outros:
			d = minf(d, j.position.distance_to(t.origin))
		d += randf()
		if d > nota:
			nota = d
			melhor = t
	return melhor


## O piso vem do nome do colisor: concreto, terra, metal ou madeira.
static func piso_de(colisor: Object) -> String:
	var p := String((colisor as Node).name).get_slice("_", 0) if colisor is Node else ""
	return p if p in ["concreto", "terra", "metal", "madeira"] else "concreto"
