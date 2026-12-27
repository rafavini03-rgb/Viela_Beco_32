class_name Mapa
extends Node3D
## Interface de qualquer mapa. Le os nomes do modelo (veja ferramentas/gerar_mapa.py) e
## entrega nascimentos, lampadas, pisos e luz. Nao conhece modos nem jogadores locais.

@export var nome := "Mapa"
@export var modelo: PackedScene
@export_group("Luz")
@export var luz_ambiente := Color(0.15, 0.15, 0.25)
@export var luz_da_lua := Color(0.12, 0.15, 0.26)
@export_group("Som")
@export var som_ambiente: AudioStream
@export_group("Limites")
## Quem cair abaixo disto morre.
@export var fundo := -15.0

var lampadas: Array[Lampada] = []
var _nascimentos := {}
var _luz: LuzVertices


func _ready() -> void:
	var m := modelo.instantiate()
	add_child(m)
	var pedacos: Array[MeshInstance3D] = []
	for no in m.get_children():
		var n := String(no.name)
		if n.begins_with("Pedaco_") or n == "Fundo":
			var mi := no as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for i in mi.mesh.get_surface_count():
				mi.set_surface_override_material(i, Materiais.do_mapa(Materiais.nome_da(mi.mesh, i), n == "Fundo"))
			if n != "Fundo":
				pedacos.append(mi)
		elif n.begins_with("Lampada_"):
			var l := Lampada.new()
			l.tipo = n.get_slice("_", 1)
			l.indice = lampadas.size()
			l.transform = (no as Node3D).transform
			lampadas.append(l)
			add_child(l)
		elif n.begins_with("Nasce_"):
			var e := n.get_slice("_", 1)
			if not _nascimentos.has(e):
				_nascimentos[e] = []
			_nascimentos[e].append((no as Node3D).transform)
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


func quebrar(i: int) -> void:
	if i >= 0 and i < lampadas.size() and lampadas[i].acesa:
		lampadas[i].quebrar()
		_luz.apagou(i)


## Luz que chega em um ponto. Serve para pintar personagens e, depois, para a visao dos bots.
func luz_em(p: Vector3) -> Color:
	return _luz.em(p)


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
