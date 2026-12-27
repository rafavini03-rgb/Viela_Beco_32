class_name Cerebro
extends RefCounted
## Decide os comandos de um bot. Roda só no host e devolve um Comando por tick, como se fosse
## uma pessoa: o corpo, as armas e a rede são os mesmos dos jogadores.

const MEMORIA := 45  # ticks em que ainda lembra do alvo que saiu da vista
const PENSAR := 6  # ticks entre decisoes; cada bot pensa em um tick diferente

var j: Jogador
var d: DadosBot
var partida: Partida
var alvo: Jogador
var vendo := false

var _caminho := PackedVector3Array()
var _ponto := 0
var _refaz := 0
var _viu_ha := 0        # ticks vendo o alvo
var _sem_ver := 999     # ticks desde que viu o alvo
var _sai_quina := 0     # ticks em que segue o caminho mesmo vendo
var _rajada := 0
var _espera := 0
var _lado := 1.0
var _giro := 0.0
var _incl := 0.0
var _erro := Vector2.ZERO
var _preso := 0
var _antes := Vector3.ZERO
var _pula := 0
var _falou := 0
var _ultima := Vector3.ZERO  # onde viu o alvo


func _init(p: Partida, corpo: Jogador, dados: DadosBot) -> void:
	partida = p
	j = corpo
	d = dados
	_giro = corpo.giro
	_lado = 1.0 if randf() < 0.5 else -1.0
	_antes = corpo.position


func comando(tick: int) -> Comando:
	var c := Comando.new()
	c.tick = tick
	c.vista = tick
	if not j.vivo():
		return c
	if (tick + j.id) % PENSAR == 0:
		_pensar(tick)
	if alvo == null:
		c.giro = _giro
		return c
	var faca := j.arma.tipo == DadosArma.Tipo.FACA
	var para := alvo.position - j.position
	var dist := para.length()
	# Na quina, a visao pisca. Quem perde o alvo por um instante nao precisa reagir de novo, e
	# avanca um pouco antes de andar de lado, senao volta para tras da parede
	if vendo:
		if _sem_ver > 0 and _sem_ver < MEMORIA:
			_sai_quina = 24
		_sem_ver = 0
		_viu_ha += 1
	else:
		_sem_ver += 1
		if _sem_ver >= MEMORIA:
			_viu_ha = 0
	_sai_quina = maxi(0, _sai_quina - 1)

	# Movimento
	var ir := Vector3.ZERO
	var perto := vendo and dist < d.distancia and _sai_quina == 0
	if perto and not faca:
		var frente := Vector3(para.x, 0, para.z).normalized()
		ir = frente.cross(Vector3.UP) * _lado * 0.7
		if dist < d.distancia * 0.45:
			ir -= frente * 0.8
	elif not (faca and dist < 1.2):
		ir = _seguir()
	ir += _afastar()
	# Mira: olha o alvo quando ve, ou o caminho quando anda
	var quer_giro := _giro
	var quer_incl := 0.0
	if vendo:
		var m := alvo.position + Vector3(0, alvo.altura * (0.55 if not faca else 0.7), 0) - j.olhos()
		quer_giro = atan2(-m.x, -m.z) + _erro.x
		quer_incl = atan2(m.y, Vector2(m.x, m.z).length()) + _erro.y
	elif ir.length() > 0.1:
		quer_giro = atan2(-ir.x, -ir.z)
	var vel := 0.16 if vendo else 0.12
	_giro += clampf(angle_difference(_giro, quer_giro), -vel, vel)
	_incl = move_toward(_incl, quer_incl, 0.08)
	c.giro = fposmod(_giro, TAU)
	c.inclinacao = _incl
	var local := ir.limit_length(1.0).rotated(Vector3.UP, -_giro)
	c.mover = Vector2(local.x, -local.z)
	if not perto and c.mover.y > 0.5:
		c.botoes |= Comando.CORRER
	if _pula > 0:
		_pula -= 1
		c.botoes |= Comando.PULAR

	if vendo and j.arma.luneta:
		c.botoes |= Comando.MIRAR

	# Fogo
	if _espera > 0:
		_espera -= 1
	elif vendo and _viu_ha > d.reacao * 60 and absf(angle_difference(_giro, quer_giro)) < 0.1 and dist < j.arma.alcance:
		if not faca or dist < 1.75:
			if j.arma.automatica or tick % 8 < 4:
				c.botoes |= Comando.ATIRAR
			c.botoes &= ~Comando.CORRER
			if j.disparou:
				_rajada += 1
				if _rajada >= d.rajada:
					_rajada = 0
					_espera = roundi(d.pausa * randf_range(0.7, 1.3) * 60)
	if not faca:
		if j.id < 0 and j.reserva < j.arma.pente:
			j.reserva = j.arma.reserva
		if j.pente == 0:
			c.botoes |= Comando.RECARREGAR
	return c


func _pensar(tick: int) -> void:
	alvo = null
	var melhor := INF
	for o: Jogador in partida.jogadores.values():
		if o.equipe != j.equipe and o.vivo():
			var q := o.position.distance_squared_to(j.position)
			if q < melhor:
				melhor = q
				alvo = o
	if alvo == null:
		vendo = false
		return
	var antes := vendo
	vendo = _ve(alvo)
	if vendo:
		_ultima = alvo.position
		if not antes and tick - _falou > 420:
			_falou = tick
			partida.falar(j, "voz_alerta_%d" % (absi(j.id) % 3))
	# O erro da mira muda aos poucos. Alvo correndo e mais dificil
	var e := deg_to_rad(d.erro) * (1.0 + Vector2(alvo.velocity.x, alvo.velocity.z).length() * 0.12)
	_erro = _erro.lerp(Vector2(randfn(0, e), randfn(0, e * 0.6)), 0.5)
	if randf() < 0.05:
		_lado = -_lado
	_rota_para(alvo.position)
	_destravar(_sai_quina > 0 or not (vendo and sqrt(melhor) < d.distancia))


## Levou um golpe ou tiro de alguem.
func levou(_autor: Jogador) -> void:
	pass


## Ainda nao sabe que ha alguem ali.
func desprevenido() -> bool:
	return false


func _rota_para(destino: Vector3) -> void:
	_refaz -= PENSAR
	if _refaz <= 0 or _ponto >= _caminho.size():
		_refaz = 30 + randi() % 20
		_caminho = partida.mapa.caminho(j.position, destino)
		_ponto = 1


## Preso em alguma quina: pula e troca de lado.
func _destravar(andando: bool) -> void:
	if andando and j.position.distance_to(_antes) < 0.12:
		_preso += 1
		if _preso > 5:
			_preso = 0
			_pula = 4
			_lado = -_lado
			_refaz = 0
	else:
		_preso = 0
	_antes = j.position


## Enxerga menos quando o alvo esta no escuro, e bem menos se ele estiver agachado.
func _ve(o: Jogador) -> bool:
	var de := j.olhos()
	var para := o.position + Vector3(0, o.altura * 0.75, 0)
	var dist := de.distance_to(para)
	var luz := clampf(partida.luz_do(o) * 1.6 - 0.35, 0, 1)
	var limite := lerpf(d.visao_escuro, d.visao_luz, luz)
	if o.altura < Jogador.ALTURA - 0.2:
		limite *= 0.7
	if partida.tick - o.ultimo_tiro < 60:
		limite = maxf(limite, d.visao_luz)  # o clarao entrega a posicao
	return dist < limite and partida.mapa.livre(de, para)


func _seguir() -> Vector3:
	while _ponto < _caminho.size():
		var p := _caminho[_ponto] - j.position
		if Vector2(p.x, p.z).length() > 0.45 or absf(p.y) > 1.3:
			p.y = 0
			return p.normalized()
		_ponto += 1
	return Vector3.ZERO


## Empurra de leve para longe dos colegas, porque os corpos nao se chocam.
func _afastar() -> Vector3:
	var v := Vector3.ZERO
	for o: Jogador in partida.jogadores.values():
		if o != j and o.equipe == j.equipe and o.vivo():
			var p := j.position - o.position
			p.y = 0
			var q := p.length()
			if q < 1.1 and q > 0.01:
				v += p / q * (1.1 - q) * 0.9
	return v
