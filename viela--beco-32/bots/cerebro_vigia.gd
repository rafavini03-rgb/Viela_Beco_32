class_name CerebroVigia
extends Cerebro
## Inimigo que nao sabe onde o jogador esta. Ve em um cone, escuta barulhos e passa por quatro
## estados: patrulha, suspeita, busca e combate. No combate, luta como o Cerebro comum.

enum Estado { PATRULHA, SUSPEITA, BUSCA, COMBATE }

const CONE := 0.55          # cosseno de meio angulo de visao: cerca de 57 graus para cada lado
const ESQUECE := 240        # ticks sem ver o alvo ate sair do combate
const AVISO := 20.0         # metros em que um colega ouve o alerta

var estado := Estado.PATRULHA
var alerta := 0.0           # 0 a 1; em 1, certeza
var ronda: Array = []

var _passo := 0
var _parado_ate := 0        # tick
var _foco := Vector3.ZERO
var _lugares: Array[Vector3] = []
var _base := 0.0            # para onde olha quando parado
var _perdeu := 0
var _caixa := -1            # setor que vai religar
var _agora := 0


func _init(p: Partida, corpo: Jogador, dados: DadosBot, rota: Array) -> void:
	super(p, corpo, dados)
	ronda = rota
	_passo = randi() % maxi(1, rota.size())
	_base = corpo.giro


func desprevenido() -> bool:
	return estado in [Estado.PATRULHA, Estado.SUSPEITA] and not vendo


func levou(autor: Jogador) -> void:
	if autor and autor.id > 0:
		alvo = autor
		_ultima = autor.position
		_combater()


## Barulho em p, que chega ate raio metros. Parede no caminho abafa.
func ouvir(p: Vector3, raio: float) -> void:
	if estado == Estado.COMBATE or not j.vivo():
		return
	var dist := j.position.distance_to(p)
	if dist > raio or (dist > raio * 0.6 and not partida.mapa.livre(j.olhos(), p + Vector3.UP)):
		return
	if raio > 20.0:
		_buscar(p)
	else:
		_suspeitar(p)


## Um colega viu alguem em p.
func avisado(p: Vector3) -> void:
	if estado != Estado.COMBATE and j.vivo():
		_buscar(p)


## A luz do setor caiu: vai ver a caixa.
func religar(setor: int) -> void:
	_suspeitar(partida.mapa.caixas[setor].frente())
	_caixa = setor


func livre_para_religar() -> bool:
	return j.vivo() and estado in [Estado.PATRULHA, Estado.SUSPEITA] and _caixa < 0


func _suspeitar(p: Vector3) -> void:
	if estado == Estado.BUSCA:
		_lugares.push_front(p)
		_refaz = 0
		return
	if estado != Estado.SUSPEITA:
		partida.falar(j, "voz_alerta_%d" % (absi(j.id) % 3))
		_parado_ate = _agora + 50
	estado = Estado.SUSPEITA
	_foco = partida.mapa.chao_perto(p)
	_caixa = -1
	_refaz = 0
	_chegou = false


func _buscar(p: Vector3) -> void:
	estado = Estado.BUSCA
	_caixa = -1
	_refaz = 0
	_chegou = false
	_parado_ate = _agora + 15
	_lugares = [partida.mapa.chao_perto(p)]
	for i in 3:
		var a := randf() * TAU
		_lugares.append(partida.mapa.chao_perto(p + Vector3(cos(a), 0, sin(a)) * randf_range(4, 9)))


func _combater() -> void:
	if estado != Estado.COMBATE:
		partida.falar(j, "voz_alerta_%d" % (absi(j.id) % 3))
		partida.modo.alarme()
		for c: Cerebro in partida.cerebros():
			if c != self and c is CerebroVigia and c.j.position.distance_to(j.position) < AVISO:
				(c as CerebroVigia).avisado(_ultima)
	estado = Estado.COMBATE
	alerta = 1.0
	_caixa = -1
	_perdeu = 0
	_refaz = 0


var _chegou := false


func comando(tick: int) -> Comando:
	_agora = tick
	j.humor = estado as int as Jogador.Humor
	if not j.vivo() or estado == Estado.COMBATE:
		return super(tick)
	var c := Comando.new()
	c.tick = tick
	c.vista = tick
	if (tick + j.id) % PENSAR == 0:
		_pensar(tick)
	var ir := Vector3.ZERO
	var olhar := _base + sin(tick / 45.0) * 0.8
	var ritmo := 0.5
	if tick >= _parado_ate and not (estado == Estado.PATRULHA and ronda.is_empty()):
		if _perto(_destino()):
			_cheguei()
		else:
			ir = _seguir()
			ritmo = {Estado.PATRULHA: 0.5, Estado.SUSPEITA: 0.7}.get(estado, 1.0)
	if vendo and alvo:
		olhar = atan2(j.position.x - alvo.position.x, j.position.z - alvo.position.z)
	elif estado == Estado.SUSPEITA and not _chegou and tick < _parado_ate:
		olhar = atan2(j.position.x - _foco.x, j.position.z - _foco.z)
	elif ir.length() > 0.1:
		olhar = atan2(-ir.x, -ir.z)
		_base = olhar
	ir = ir * ritmo + _afastar()
	_giro += clampf(angle_difference(_giro, olhar), -0.09, 0.09)
	_incl = move_toward(_incl, 0.0, 0.05)
	c.giro = fposmod(_giro, TAU)
	c.inclinacao = _incl
	var local := ir.limit_length(1.0).rotated(Vector3.UP, -_giro)
	c.mover = Vector2(local.x, -local.z)
	if estado == Estado.BUSCA and c.mover.y > 0.8:
		c.botoes |= Comando.CORRER
	if _pula > 0:
		_pula -= 1
		c.botoes |= Comando.PULAR
	if j.arma.tipo == DadosArma.Tipo.FOGO and j.pente < j.arma.pente:
		j.reserva = j.arma.reserva
		c.botoes |= Comando.RECARREGAR
	return c


func _destino() -> Vector3:
	match estado:
		Estado.SUSPEITA:
			return _foco
		Estado.BUSCA:
			return _lugares[0] if not _lugares.is_empty() else j.position
	return ronda[_passo] if not ronda.is_empty() else j.position


func _perto(p: Vector3) -> bool:
	return Vector2(p.x - j.position.x, p.z - j.position.z).length() < 0.8 and absf(p.y - j.position.y) < 1.4


## No destino: olha em volta um tempo e segue para o proximo.
func _cheguei() -> void:
	if not _chegou:
		_chegou = true
		_parado_ate = _agora + (200 if estado == Estado.SUSPEITA else 80 if estado == Estado.BUSCA else 90 + randi() % 150)
		if ronda.size() < 2 and estado == Estado.PATRULHA:
			_base = randf() * TAU
		if _caixa >= 0:
			partida.mudar_energia(_caixa, true)
			_caixa = -1
		return
	_chegou = false
	_refaz = 0
	match estado:
		Estado.PATRULHA:
			_passo = (_passo + 1) % ronda.size()
		Estado.SUSPEITA:
			estado = Estado.PATRULHA
		Estado.BUSCA:
			_lugares.pop_front()
			if _lugares.is_empty():
				estado = Estado.PATRULHA


func _pensar(tick: int) -> void:
	var nota := 0.0
	var quem: Jogador = null
	for o in partida.pessoas():
		if o.vivo():
			var n := _notar(o)
			if n > nota:
				nota = n
				quem = o
	vendo = quem != null
	if vendo:
		alvo = quem
		_ultima = quem.position
		_perdeu = 0
		alerta = minf(1.0, alerta + nota * PENSAR / 60.0)
		if alerta >= 1.0:
			_combater()
		elif alerta > 0.35 and estado == Estado.PATRULHA:
			_suspeitar(_ultima)
	else:
		alerta = maxf(0.0, alerta - 0.015)
		_perdeu += PENSAR
		if estado == Estado.COMBATE and (_perdeu > ESQUECE or alvo == null or not alvo.vivo()):
			_buscar(_ultima)
			alerta = 0.5
	if estado == Estado.COMBATE:
		var e := deg_to_rad(d.erro)
		_erro = _erro.lerp(Vector2(randfn(0, e), randfn(0, e * 0.6)), 0.5)
		if randf() < 0.05:
			_lado = -_lado
		_rota_para(_ultima)
		_destravar(not vendo and not _perto(_ultima))
		return
	_achar_corpo()
	if tick >= _parado_ate:
		_rota_para(_destino())
		_destravar(not _perto(_destino()))


## Quanto nota por segundo. Zero se nao ve.
func _notar(o: Jogador) -> float:
	var para := o.position - j.position
	var dist := para.length()
	var plano := Vector3(para.x, 0, para.z).normalized()
	if estado != Estado.COMBATE and Vector3.FORWARD.rotated(Vector3.UP, j.giro).dot(plano) < CONE:
		return 0.0
	if not _ve(o):
		return 0.0
	var n := lerpf(3.2, 0.5, clampf(dist / 25.0, 0, 1))
	if o.altura < Jogador.ALTURA - 0.2:
		n *= 0.6
	if estado != Estado.PATRULHA:
		n *= 1.7
	return n


## Achar um colega caido poe o vigia em busca.
func _achar_corpo() -> void:
	for o: Jogador in partida.jogadores.values():
		if o.vivo() or o.id > 0 or o == j or o.has_meta("achado"):
			continue
		var para := o.position - j.position
		if para.length() < 11.0 and Vector3.FORWARD.rotated(Vector3.UP, j.giro).dot(para.normalized()) > 0.4 \
				and (para.length() < 5.0 or partida.luz_do(o) > 0.45) and partida.mapa.livre(j.olhos(), o.position + Vector3.UP * 0.4):
			o.set_meta("achado", true)
			partida.falar(j, "voz_alerta_%d" % (absi(j.id) % 3))
			_buscar(o.position)
			return
