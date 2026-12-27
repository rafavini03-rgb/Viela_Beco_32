class_name Jogador
extends CharacterBody3D
## Corpo simulado em ticks fixos de 60 Hz. O mesmo simular() roda no host e na previsao do
## cliente, sem ler teclado nem tocar som: quem reage aos eventos e a Partida.

const ALTURA := 1.75
const ALTURA_AGACHADO := 1.15
const RAIO := 0.32
const V_ANDAR := 4.0
const V_CORRER := 6.0
const V_AGACHADO := 2.0
const V_PULO := 5.8  # sobe 1,1 m: passa de um caixote
const GRAVIDADE := 15.0
const TAM_ESTADO := 43

var id := 0
var nome := ""
var equipe := 0
var arma: DadosArma
var vida := 100.0
var abates := 0
var mortes := 0

# Estado simulado
var no_chao := false
var altura := ALTURA
var pente := 0
var reserva := 0
var esfria := 0
var recarga := 0
var gatilho_solto := true
var pulo_solto := true
var giro := 0.0
var inclinacao := 0.0
var mirando := false

# Eventos do ultimo tick
var disparou := false
var clicou_seco := false
var comecou_recarga := false
var pulou := false

# Host
var fila: Array[Comando] = []
var ultimo_cmd := 0
var credito := 10.0
var historico: Array = []  ## [tick, posicao, altura]
var renasce_em := 0

var _forma := CapsuleShape3D.new()
var _colisor := CollisionShape3D.new()
var _teto := PhysicsRayQueryParameters3D.new()


func _init() -> void:
	collision_layer = 2
	collision_mask = 1  # jogadores nao se empurram: evita erro de previsao
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50)
	safe_margin = 0.01
	_forma.radius = RAIO
	_forma.height = ALTURA
	_colisor.shape = _forma
	_colisor.position.y = ALTURA / 2
	add_child(_colisor)
	_teto.collision_mask = 1


func equipar(d: DadosArma) -> void:
	arma = d
	pente = d.pente
	reserva = d.reserva
	esfria = 0
	recarga = 0


func vivo() -> bool:
	return vida > 0.0


func olhos() -> Vector3:
	return position + Vector3(0, altura - 0.13, 0)


func simular(c: Comando) -> void:
	disparou = false
	clicou_seco = false
	comecou_recarga = false
	pulou = false
	if not vivo():
		return
	var dt := 1.0 / Engine.physics_ticks_per_second
	giro = c.giro
	inclinacao = c.inclinacao

	var alvo := ALTURA_AGACHADO if c.tem(Comando.AGACHAR) else ALTURA
	if alvo > altura and _tem_teto():
		alvo = altura
	altura = move_toward(altura, alvo, 4.5 * dt)
	_ajustar_forma()

	mirando = c.tem(Comando.MIRAR) and recarga == 0
	var mov := c.mover.limit_length(1.0)
	var vel := V_ANDAR
	if altura < ALTURA - 0.15:
		vel = V_AGACHADO
	elif correndo(c):
		vel = V_CORRER
	elif mirando:
		vel = V_ANDAR * 0.6
	var dir := Vector3(mov.x, 0, -mov.y).rotated(Vector3.UP, giro) * vel
	var acel := (45.0 if mov != Vector2.ZERO else 38.0) if no_chao else 11.0
	var plano := Vector3(velocity.x, 0, velocity.z).move_toward(dir, acel * dt)
	velocity.x = plano.x
	velocity.z = plano.z
	velocity.y = maxf(velocity.y - GRAVIDADE * dt, -30.0)
	if c.tem(Comando.PULAR):
		if no_chao and pulo_solto and altura > ALTURA - 0.3:
			velocity.y = V_PULO
			no_chao = false
			pulou = true
		pulo_solto = false
	else:
		pulo_solto = true
	move_and_slide()
	no_chao = is_on_floor()
	_simular_arma(c)


func correndo(c: Comando) -> bool:
	return c.tem(Comando.CORRER) and c.mover.y > 0.5 and not c.tem(Comando.MIRAR) and not c.tem(Comando.ATIRAR)


func _simular_arma(c: Comando) -> void:
	if arma == null:
		return
	if esfria > 0:
		esfria -= 1
	if recarga > 0:
		recarga -= 1
		if recarga == 0:
			var n := mini(arma.pente - pente, reserva)
			pente += n
			reserva -= n
	var quer := c.tem(Comando.ATIRAR)
	if quer and (gatilho_solto or arma.automatica) and esfria == 0 and recarga == 0:
		esfria = arma.intervalo_ticks()
		if pente > 0:
			pente -= 1
			disparou = true
		else:
			clicou_seco = true
		gatilho_solto = false
	elif not quer:
		gatilho_solto = true
	if recarga == 0 and reserva > 0 and pente < arma.pente and (c.tem(Comando.RECARREGAR) or clicou_seco):
		recarga = arma.recarga_ticks()
		comecou_recarga = true


func _tem_teto() -> bool:
	_teto.from = global_position + Vector3(0, altura - 0.1, 0)
	_teto.to = global_position + Vector3(0, minf(altura + 0.15, ALTURA + 0.05), 0)
	return not get_world_3d().direct_space_state.intersect_ray(_teto).is_empty()


func _ajustar_forma() -> void:
	if not is_equal_approx(_forma.height, altura):
		_forma.height = altura
		_colisor.position.y = altura / 2


## Direcao do tiro. A semente (jogador + tick) da o mesmo desvio no host e no cliente.
func direcao_tiro(c: Comando) -> Vector3:
	var d := arma.dispersao
	if Vector2(velocity.x, velocity.z).length() > 1.0 or not no_chao:
		d = arma.dispersao_movendo
	if mirando:
		d *= arma.dispersao_mirando
	var r := rand_from_seed(hash(Vector2i(id, c.tick)))
	var r2 := rand_from_seed(r[1])
	var ang := (r[0] % 3600) / 3600.0 * TAU
	var raio := deg_to_rad(d) * sqrt((r2[0] % 1000) / 1000.0)
	var b := Basis.from_euler(Vector3(c.inclinacao, c.giro, 0))
	return (b * Vector3(cos(ang) * tan(raio), sin(ang) * tan(raio), -1)).normalized()


# --- estado em bytes, para a rede e para refazer a previsao

func gravar_estado(b: PackedByteArray, em: int) -> void:
	b.encode_s32(em, id)
	b.encode_u32(em + 4, ultimo_cmd)
	for i in 3:
		b.encode_float(em + 8 + i * 4, position[i])
		b.encode_half(em + 20 + i * 2, velocity[i])
	b.encode_u16(em + 26, roundi(fposmod(giro, TAU) / TAU * 65536.0) & 0xFFFF)
	b.encode_s16(em + 28, roundi(inclinacao / 1.55 * 32767))
	b.encode_u8(em + 30, int(no_chao) | int(gatilho_solto) << 1 | int(pulo_solto) << 2 | int(mirando) << 3)
	b.encode_u16(em + 31, roundi(altura * 10000))
	b.encode_u8(em + 33, ceili(clampf(vida, 0, 255)))
	b.encode_u16(em + 34, pente)
	b.encode_u16(em + 36, reserva)
	b.encode_u16(em + 38, esfria)
	b.encode_u16(em + 40, recarga)
	b.encode_u8(em + 42, equipe)


## Copia de volta a parte simulada. Vida fica por conta da Partida.
func ler_estado(b: PackedByteArray, em: int) -> void:
	position = ler_pos(b, em)
	velocity = Vector3(b.decode_half(em + 20), b.decode_half(em + 22), b.decode_half(em + 24))
	giro = b.decode_u16(em + 26) / 65536.0 * TAU
	inclinacao = b.decode_s16(em + 28) / 32767.0 * 1.55
	var f := b.decode_u8(em + 30)
	no_chao = f & 1 != 0
	gatilho_solto = f & 2 != 0
	pulo_solto = f & 4 != 0
	mirando = f & 8 != 0
	altura = b.decode_u16(em + 31) / 10000.0
	pente = b.decode_u16(em + 34)
	reserva = b.decode_u16(em + 36)
	esfria = b.decode_u16(em + 38)
	recarga = b.decode_u16(em + 40)
	_ajustar_forma()
	force_update_transform()


static func ler_pos(b: PackedByteArray, em: int) -> Vector3:
	return Vector3(b.decode_float(em + 8), b.decode_float(em + 12), b.decode_float(em + 16))


## Compara a previsao com a resposta do host para o mesmo comando.
static func diverge(a: PackedByteArray, em_a: int, b: PackedByteArray, em_b: int) -> bool:
	return ler_pos(a, em_a).distance_squared_to(ler_pos(b, em_b)) > 0.0004 or a.slice(em_a + 34, em_a + 42) != b.slice(em_b + 34, em_b + 42)


## Onde o corpo estava em um tick passado: [posicao, altura]. Host apenas.
func no_passado(tick: float) -> Array:
	for i in range(historico.size() - 1, 0, -1):
		var a: Array = historico[i - 1]
		var b: Array = historico[i]
		if tick >= a[0]:
			var t := clampf((tick - a[0]) / maxf(b[0] - a[0], 1), 0, 1)
			return [(a[1] as Vector3).lerp(b[1], t), lerpf(a[2], b[2], t)]
	return [position, altura] if historico.is_empty() else [historico[0][1], historico[0][2]]


## Distancia do raio ate o corpo, ou -1. Devolve [distancia, cabeca].
static func acertar(de: Vector3, dir: Vector3, pos: Vector3, alt: float) -> Array:
	var cabeca := Geometry3D.segment_intersects_sphere(de, de + dir * 200.0, pos + Vector3(0, alt - 0.16, 0), 0.17)
	if not cabeca.is_empty():
		return [de.distance_to(cabeca[0]), true]
	var h := alt - 0.32
	# O cilindro do Geometry3D fica no eixo z e centrado na origem
	var base := Basis(Vector3.RIGHT, -PI / 2)
	var inv := Transform3D(base, pos + Vector3(0, h / 2, 0)).affine_inverse()
	var corpo := Geometry3D.segment_intersects_cylinder(inv * de, inv * (de + dir * 200.0), h, 0.29)
	if corpo.is_empty():
		return [-1.0, false]
	return [(inv * de).distance_to(corpo[0]), false]
