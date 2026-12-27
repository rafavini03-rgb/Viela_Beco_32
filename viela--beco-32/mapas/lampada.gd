class_name Lampada
extends StaticBody3D
## Lampada quebravel. A luz em si e calculada nos vertices por LuzVertices.

const TIPOS := {
	"poste": {"cor": Color(1.5, 0.92, 0.42), "alcance": 13.0, "raio": 0.2, "malha": Vector3(0.26, 0.12, 0.26)},
	"tubo": {"cor": Color(0.8, 1.0, 1.05), "alcance": 9.0, "raio": 0.22, "malha": Vector3(0.9, 0.07, 0.07)},
	"bulbo": {"cor": Color(1.15, 0.85, 0.5), "alcance": 7.5, "raio": 0.15, "malha": Vector3(0.1, 0.14, 0.1)},
}

var tipo := "poste"
var indice := 0
## Setor da rede: apaga junto com a caixa de energia dele.
var setor := 0
var inteira := true
var energia := true
var acesa: bool:
	get:
		return inteira and energia
var cor := Color.WHITE
var alcance := 10.0

var _malha := MeshInstance3D.new()
var _halo := MeshInstance3D.new()
var _zumbido := AudioStreamPlayer3D.new()


func _ready() -> void:
	var d: Dictionary = TIPOS.get(tipo, TIPOS["bulbo"])
	cor = d["cor"]
	alcance = d["alcance"]
	collision_layer = 4
	collision_mask = 0
	var c := CollisionShape3D.new()
	var tam: Vector3 = d["malha"]
	var f := BoxShape3D.new()
	f.size = tam.max(Vector3.ONE * d["raio"] * 1.6)
	c.shape = f
	add_child(c)
	var b := BoxMesh.new()
	b.size = tam
	_malha.mesh = b
	_pintar(Vector3(1.0, 0.96, 0.8))
	add_child(_malha)
	var q := QuadMesh.new()
	q.size = Vector2.ONE * (1.3 if tipo == "poste" else 0.8)
	_halo.mesh = q
	_halo.material_override = Materiais.brilho(cor * 0.35)
	add_child(_halo)
	if tipo != "bulbo":
		var s: AudioStreamWAV = Som.pegar("zumbido")
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = s.mix_rate
		_zumbido.stream = s
		_zumbido.volume_db = -20
		_zumbido.unit_size = 1.5
		_zumbido.max_distance = 9
		_zumbido.bus = &"Ambiente"
		add_child(_zumbido)
		_zumbido.play(randf())


func _pintar(c: Vector3) -> void:
	var m := Materiais._novo("liso")
	m.set_shader_parameter("luz", c * 1.2)
	_malha.material_override = m


func energizar(sim: bool) -> void:
	energia = sim
	_mostrar()


func _mostrar() -> void:
	_halo.visible = acesa
	_zumbido.stream_paused = not acesa
	_pintar(Vector3(1.0, 0.96, 0.8) if acesa else Vector3(0.12, 0.12, 0.13))


func quebrar() -> void:
	inteira = false
	_mostrar()
	_malha.scale = Vector3(0.7, 0.5, 0.7)
	Som.em(Som.pegar("lampada_quebra"), global_position, 0, 35)


## Queda da luz com a distancia: 1 junto da lampada, 0 no alcance.
func forca(d2: float) -> float:
	var t := maxf(1.0 - d2 / (alcance * alcance), 0.0)
	return t * t / (1.0 + d2 * 0.035)
