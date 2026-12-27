class_name Partida
extends Node
## Uma partida em andamento. O host simula todos e decide tiros, dano e lampadas. O cliente
## preve o proprio corpo, corrige quando o host discorda e ve os outros 100 ms no passado.

signal pronta
## Mudou a onda, a fase ou o fim de jogo.
signal estado_mudou
## Resposta do host a uma compra.
signal comprou(certo: bool)
signal carregando(fracao: float)

const TICKS_POR_FOTO := 2   # 30 fotos por segundo
const ATRASO_VISTA := 6.0   # em ticks: 100 ms
const VOLTA_MAXIMA := 24.0  # ate 400 ms de compensacao de atraso
const REENVIO := 4          # comandos repetidos por pacote, contra perda
const CREDITO_MAX := 15.0
const PISOS := ["concreto", "terra", "metal", "madeira"]
const EM_CORPO := 10
const EM_LAMPADA := 11
const EM_NADA := 12
const EM_PORTA := 13

var mapa: Mapa
var modo: Modo
## Classe do modo que o host vai criar.
var tipo_modo: GDScript = ModoLivre
## O que o modo conta para a tela, igual em todos os aparelhos.
var estado := {}
var pausada := false
var cena_mapa: PackedScene = preload("res://mapas/beco/beco.tscn")
var jogadores := {}   # id -> Jogador
var eu: Jogador
var controle := Controle.new()
var hud: Hud
var tick := 0         # host: tick da partida; cliente: numero do comando
var correcoes := 0    # quantas vezes a previsao foi refeita, para diagnostico

var _tela := TelaPS1.new()
var _mundo := Node3D.new()
var _efeitos := Efeitos.new()
var _visao := Visao.new()
var _ceu := MeshInstance3D.new()
var _bonecos := {}
var _cerebros := {}   # host: id -> Cerebro
var _proximo_bot := -10
var _arma_na_mao: DadosArma
var _extras := {}     # id -> dados visuais: posicao anterior, passos, luz, amostras
var _prontos: Array[int] = []
var _carregada := false
var _guardados: Array = []   # cliente: [Comando, estado]
var _vista := 0.0
var _ultima_foto := 0
var _desvio := Vector3.ZERO
var _sem_foto := 0.0
var _relogio := 0.0


func _ready() -> void:
	add_child(_tela)
	_tela.quadro.add_child(_mundo)
	var amb := WorldEnvironment.new()
	amb.environment = Environment.new()
	amb.environment.background_mode = Environment.BG_COLOR
	amb.environment.background_color = Color(0.05, 0.04, 0.09)
	_mundo.add_child(amb)
	_mundo.add_child(_efeitos)
	_visao.position = Vector3(0, 11, 15)
	_mundo.add_child(_visao)
	_visao.current = true
	var esfera := SphereMesh.new()
	esfera.radius = 300
	esfera.height = 600
	esfera.radial_segments = 16
	esfera.rings = 8
	_ceu.mesh = esfera
	var mc := ShaderMaterial.new()
	mc.shader = preload("res://visual/ceu.gdshader")
	_ceu.material_override = mc
	_mundo.add_child(_ceu)
	add_child(controle)
	Rede.jogador_saiu.connect(_saiu)
	mapa = cena_mapa.instantiate()
	_mundo.add_child(mapa)
	await mapa.acender(func(f: float) -> void: carregando.emit(f))
	_carregada = true
	if Rede.sou_host():
		modo = tipo_modo.new()
		modo.partida = self
		add_child(modo)
		modo.entrou(criar_jogador(1, Rede.perfis[1]["nome"], modo.equipe_para(1)))
		modo.iniciar()
		_comecar(1)
	else:
		_estou_pronto.rpc_id(1)


func sou_host() -> bool:
	return Rede.sou_host()


## Tick do host agora, para contagens iguais em todos os aparelhos.
func agora() -> int:
	return tick if sou_host() else int(_vista + ATRASO_VISTA)


# --- entrada e saida de jogadores

func criar_jogador(id: int, nome: String, equipe: int, tipo := -1, onde := Vector3.INF) -> Jogador:
	var j := Jogador.new()
	j.id = id
	j.nome = nome
	j.equipe = equipe
	j.name = "J%d" % id
	_mundo.add_child(j)
	j.equipar_inicio()
	j.tipo_bot = tipo
	if tipo >= 0:
		j.escala = TiposBot.LISTA[tipo].escala
	jogadores[id] = j
	_extras[id] = {"antes": Vector3.ZERO, "passo": 0.0, "luz": Color.WHITE, "prox_luz": 0.0, "amostras": [], "vel": Vector3.ZERO, "chao": true}
	if id != multiplayer.get_unique_id():
		var b := Boneco.new()
		_mundo.add_child(b)
		b.montar(nome if tipo < 0 or j.escala > 1.1 or TiposBot.LISTA[tipo].refem else "", TiposBot.LISTA[tipo].cor if tipo >= 0 else Boneco.CORES[equipe % 3], j.arma, j.escala)
		_bonecos[id] = b
	if sou_host():
		if onde == Vector3.INF:
			_nascer(j)
		else:
			j.position = onde
			j.force_update_transform()
			_extras[id]["antes"] = onde
		for p in _prontos:
			_entrou.rpc_id(p, id, nome, equipe, tipo)
	return j


## Host: poe um inimigo no mapa. vida e dano multiplicam os numeros do tipo.
func criar_bot(d: DadosBot, onde: Vector3, equipe: int, vida := 1.0, dano := 1.0) -> Jogador:
	var id := _proximo_bot
	_proximo_bot -= 1
	var j := criar_jogador(id, d.nome, equipe, TiposBot.LISTA.find(d), onde)
	j.receber_arma(d.arma)
	j.vida_base = roundf(d.vida * vida)
	j.vida = j.vida_base
	j.mult_velocidade = d.velocidade
	j.mult_dano = d.dano * dano
	if d.colete >= 0:
		j.colete = d.colete
		j.colete_vida = Catalogo.COLETES[d.colete].resistencia
	j.giro = randf() * TAU
	_cerebros[id] = Cerebro.new(self, j, d)
	return j


func cerebros() -> Array:
	return _cerebros.values()


func cerebro_de(j: Jogador) -> Cerebro:
	return _cerebros.get(j.id)


func trocar_cerebro(j: Jogador, c: Cerebro) -> void:
	_cerebros[j.id] = c


## Host: liga ou desliga a energia de um setor para todos.
func mudar_energia(setor: int, ligada: bool) -> void:
	_todos(_energia, [setor, ligada])


@rpc("authority", "reliable")
func _energia(setor: int, ligada: bool) -> void:
	mapa.mudar_energia(setor, ligada)


func avisar(texto: String) -> void:
	_todos(_aviso, [texto])


## Refem que da para soltar ou mandar, ao alcance da mao.
func refem_perto(j: Jogador) -> Jogador:
	var melhor: Jogador = null
	var perto := 2.0
	for o: Jogador in jogadores.values():
		if o.refem() and o.vivo() and o.humor != Jogador.Humor.SALVO and o.position.distance_to(j.position) < perto:
			perto = o.position.distance_to(j.position)
			melhor = o
	return melhor


## Caixa de energia ao alcance da mao, ligada ou nao.
func caixa_perto(j: Jogador) -> CaixaEnergia:
	for c in mapa.caixas:
		if c.alcanca(j.position):
			return c
	return null


## Porta ao alcance da mao.
func porta_perto(j: Jogador) -> Porta:
	var melhor: Porta = null
	for pt in mapa.portas:
		if pt.alcanca(j.position) and (melhor == null or pt.position.distance_to(j.position) < melhor.position.distance_to(j.position)):
			melhor = pt
	return melhor


## Quem anda na direcao de uma porta fechada a abre. O cliente abre a sua na hora, sem esperar o host.
func _empurrar_portas(j: Jogador) -> void:
	if not j.vivo():
		return
	var v := Vector3(j.velocity.x, 0, j.velocity.z)
	for pt in mapa.portas:
		if pt.aberta or tick < int(pt.get_meta("espera", 0)):
			continue
		var lado := pt.empurrao(j.position, v)
		if lado == 0:
			continue
		var forte := v.length() > Jogador.V_ANDAR * 1.15
		if sou_host():
			_todos(_porta, [pt.indice, true, lado, forte])
			if j.id > 0:
				modo.barulho(pt.position, Modo.Ruido.PORTA if forte else Modo.Ruido.ANDAR)
		else:
			_porta(pt.indice, true, lado, forte)


@rpc("authority", "reliable")
func _porta(i: int, abre: bool, lado: int, forte: bool) -> void:
	if not abre:
		mapa.portas[i].set_meta("espera", tick + 20)
	mapa.portas[i].mudar(abre, lado, forte)


func tirar_jogador(id: int) -> void:
	if jogadores.has(id):
		_todos(_partiu, [id])


func pessoas() -> Array[Jogador]:
	var r: Array[Jogador] = []
	for j: Jogador in jogadores.values():
		if j.id > 0:
			r.append(j)
	return r


## Claridade em cima do jogador, usada pela visao dos bots.
func luz_do(j: Jogador) -> float:
	return (_extras[j.id]["luz"] as Color).get_luminance()


## Host: guarda o estado do modo e conta para todos.
func contar(d: Dictionary) -> void:
	_todos(_estado, [d])


@rpc("authority", "reliable")
func _estado(d: Dictionary) -> void:
	estado = d
	mapa.mostrar_extracao(d.get("modo") == "capture")
	estado_mudou.emit()


func falar(j: Jogador, som: String) -> void:
	_todos(_voz, [j.id, som])


@rpc("authority", "reliable")
func _voz(id: int, som: String) -> void:
	var j: Jogador = jogadores.get(id)
	if j and som.begins_with("voz_"):
		Som.em(Som.pegar(som), j.position + Vector3.UP * 1.5, 2, 32)


## Som para todos, sem lugar no mapa.
@rpc("authority", "reliable")
func _sinal(som: String) -> void:
	Som.aqui(Som.pegar(som), -4)


func sinal(som: String) -> void:
	_todos(_sinal, [som])


@rpc("any_peer", "reliable")
func _estou_pronto() -> void:
	var id := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or id in _prontos or not Rede.perfis.has(id):
		return
	if not _carregada or modo == null:
		# O host ainda monta o mapa: atende assim que terminar
		await get_tree().create_timer(0.3).timeout
		if Rede.perfis.has(id):
			_atender(id)
		return
	_atender(id)


func _atender(id: int) -> void:
	if modo == null:
		await get_tree().create_timer(0.3).timeout
		if Rede.perfis.has(id):
			_atender(id)
		return
	if id in _prontos:
		return
	var j := criar_jogador(id, Rede.perfis[id]["nome"], modo.equipe_para(id))
	modo.entrou(j)
	var lista := []
	for o: Jogador in jogadores.values():
		lista.append([o.id, o.nome, o.equipe, o.tipo_bot])
	var quebradas := PackedInt32Array()
	for l in mapa.lampadas:
		if not l.inteira:
			quebradas.append(l.indice)
	var abertos := PackedInt32Array()
	for g in mapa.portoes:
		if g.aberto:
			abertos.append(g.indice)
	var apagados := PackedInt32Array()
	for c in mapa.caixas:
		if not c.ligada:
			apagados.append(c.setor)
	var portas := PackedInt32Array()
	for pt in mapa.portas:
		if pt.aberta:
			portas.append(pt.indice)
	_prontos.append(id)
	_situacao.rpc_id(id, lista, quebradas, abertos, apagados, portas, estado, tick)
	_nasceu.rpc_id(id, j.position, j.giro, modo.segundos_loja())
	_todos(_aviso, ["%s entrou" % j.nome])


@rpc("authority", "reliable")
func _situacao(lista: Array, quebradas: PackedInt32Array, abertos: PackedInt32Array, apagados: PackedInt32Array, portas: PackedInt32Array, est: Dictionary, tick_host: int) -> void:
	for d: Array in lista:
		criar_jogador(d[0], d[1], d[2], d[3])
	for i in abertos:
		mapa.portoes[i].abrir(false)
	for i in portas:
		mapa.portas[i].mudar(true, 1, false, false)
	for i in apagados:
		mapa.mudar_energia(i, false)
	_estado(est)
	for i in quebradas:
		mapa.quebrar(i)
	_vista = tick_host - ATRASO_VISTA
	_comecar(multiplayer.get_unique_id())


func _comecar(id: int) -> void:
	eu = jogadores[id]
	controle.giro = eu.giro
	controle.rodar.connect(_rodar_arma)
	pronta.emit()


@rpc("authority", "reliable")
func _entrou(id: int, nome: String, equipe: int, tipo: int) -> void:
	if not jogadores.has(id):
		criar_jogador(id, nome, equipe, tipo)


func _saiu(id: int) -> void:
	_prontos.erase(id)
	if not sou_host() or not jogadores.has(id):
		return
	var nome: String = jogadores[id].nome
	modo.saiu(jogadores[id])
	_todos(_partiu, [id])
	_todos(_aviso, ["%s saiu" % nome])


@rpc("authority", "reliable")
func _partiu(id: int) -> void:
	if jogadores.has(id):
		_remover(id)


func _remover(id: int) -> void:
	jogadores[id].queue_free()
	jogadores.erase(id)
	_extras.erase(id)
	_cerebros.erase(id)
	if _bonecos.has(id):
		_bonecos[id].queue_free()
		_bonecos.erase(id)


## Host: executa aqui e em cada cliente que ja terminou de carregar.
func _todos(metodo: Callable, args: Array) -> void:
	metodo.callv(args)
	for p in _prontos:
		callv("rpc_id", [p, metodo.get_method()] + args)


func _para(id: int, metodo: Callable, args: Array) -> void:
	if id == 1:
		metodo.callv(args)
	elif id in _prontos:
		callv("rpc_id", [id, metodo.get_method()] + args)


# --- simulacao

func _physics_process(_dt: float) -> void:
	if eu == null or pausada or (sou_host() and modo == null):
		return  # sem modo: o cliente acabou de sair da sala
	tick += 1
	for id: int in jogadores:
		_extras[id]["antes"] = (jogadores[id] as Jogador).position
	if sou_host():
		_tick_host()
	else:
		_tick_cliente()
	for id: int in jogadores:
		_passos(jogadores[id], _extras[id])


func _meu_comando() -> Comando:
	var c := controle.coletar()
	c.tick = tick
	c.vista = float(tick) if sou_host() else _vista
	return c.arredondado()


func _tick_host() -> void:
	modo.tick()
	for j: Jogador in jogadores.values():
		if j.renasce_em > 0 and tick >= j.renasce_em:
			_nascer(j)
		if j == eu:
			var c := _meu_comando()
			_simular(j, c)
			_sentir(c)
		elif _cerebros.has(j.id):
			_simular(j, (_cerebros[j.id] as Cerebro).comando(tick))
		elif j.id < 0:
			_simular(j, _comando_treino())
		else:
			# O credito cresce 1 por tick: adiantar o relogio nao deixa ninguem mais rapido
			j.credito = minf(j.credito + 1.0, CREDITO_MAX)
			var n := 1 if j.fila.size() < 5 else 2
			while n > 0 and not j.fila.is_empty() and j.credito >= 1.0:
				n -= 1
				j.credito -= 1.0
				_simular(j, j.fila.pop_front())
		_empurrar_portas(j)
		if j.vivo() and j.position.y < mapa.fundo:
			_ferir(j, null, 999, false)
	for j: Jogador in jogadores.values():
		j.historico.append([tick, j.position, j.altura])
		if j.historico.size() > 40:
			j.historico.pop_front()
	if tick % TICKS_POR_FOTO == 0 and not _prontos.is_empty():
		var b := PackedByteArray()
		b.resize(5 + jogadores.size() * Jogador.TAM_ESTADO)
		b.encode_u32(0, tick)
		b.encode_u8(4, jogadores.size())
		var em := 5
		for j: Jogador in jogadores.values():
			j.gravar_estado(b, em)
			em += Jogador.TAM_ESTADO
		for p in _prontos:
			_foto.rpc_id(p, b)


func _simular(j: Jogador, c: Comando) -> void:
	j.ultimo_cmd = c.tick
	j.simular(c)
	if j.disparou:
		j.protegido_ate = 0
		if j.arma.tipo == DadosArma.Tipo.FACA:
			_resolver_faca(j, c)
		else:
			j.ultimo_tiro = tick
			if j.id > 0:
				modo.barulho(j.position, Modo.Ruido.TIRO, j.arma.barulho)
			_resolver_tiro(j, c)
	var usa := c.tem(Comando.USAR)
	if usa and not j.usava and j.vivo():
		_usar(j)
	j.usava = usa
	var manda := c.tem(Comando.ORDEM)
	if manda and not j.mandava and j.vivo():
		modo.ordem(j)
	j.mandava = manda
	if j.comecou_recarga:
		for p in _prontos:
			if p != j.id:
				_recarregou.rpc_id(p, j.id)
		if j != eu:
			_recarregou(j.id)


## Boneco de treino: anda de um lado para o outro.
func _comando_treino() -> Comando:
	var c := Comando.new()
	c.tick = tick
	c.giro = PI
	c.mover.x = 0.45 * signf(sin(tick / 90.0))
	return c


func _tick_cliente() -> void:
	var c := _meu_comando()
	eu.simular(c)
	eu.ultimo_cmd = c.tick
	_empurrar_portas(eu)
	_sentir(c)
	var gravado := PackedByteArray()
	gravado.resize(Jogador.TAM_ESTADO)
	eu.gravar_estado(gravado, 0)
	_guardados.append([c, gravado])
	if _guardados.size() > 180:
		_guardados.pop_front()
	var n := mini(REENVIO, _guardados.size())
	var b := PackedByteArray()
	b.resize(n * Comando.TAMANHO)
	for i in n:
		(_guardados[_guardados.size() - n + i][0] as Comando).escrever(b, i * Comando.TAMANHO)
	_comandos.rpc_id(1, b)


@rpc("any_peer", "unreliable")
func _comandos(b: PackedByteArray) -> void:
	var j: Jogador = jogadores.get(multiplayer.get_remote_sender_id())
	if not multiplayer.is_server() or j == null or b.size() > Comando.TAMANHO * 8 or b.size() % Comando.TAMANHO != 0:
		return
	var ultimo := j.ultimo_cmd if j.fila.is_empty() else j.fila[-1].tick
	for em in range(0, b.size(), Comando.TAMANHO):
		var c := Comando.ler(b, em)
		if c.tick > ultimo and j.fila.size() < 20:
			j.fila.append(c)
			ultimo = c.tick


@rpc("authority", "unreliable_ordered")
func _foto(b: PackedByteArray) -> void:
	if eu == null:
		return
	var t := b.decode_u32(0)
	if t <= _ultima_foto:
		return
	_ultima_foto = t
	_sem_foto = 0.0
	var erro := (t - ATRASO_VISTA) - _vista
	_vista += erro if absf(erro) > 20.0 else erro * 0.05
	for i in b.decode_u8(4):
		var em := 5 + i * Jogador.TAM_ESTADO
		var j: Jogador = jogadores.get(b.decode_s32(em))
		if j == null:
			continue
		j.ler_placar(b, em)
		if j == eu:
			_conferir(b.slice(em, em + Jogador.TAM_ESTADO))
		else:
			var a: Array = _extras[j.id]["amostras"]
			a.append([t, b.slice(em, em + Jogador.TAM_ESTADO)])
			if a.size() > 30:
				a.pop_front()


## Volta ao estado do host e refaz os comandos que ele ainda nao viu.
func _conferir(foto: PackedByteArray) -> void:
	var visto := foto.decode_u32(4)
	while not _guardados.is_empty() and (_guardados[0][0] as Comando).tick < visto:
		_guardados.pop_front()
	if _guardados.is_empty() or (_guardados[0][0] as Comando).tick != visto:
		return
	if not Jogador.diverge(_guardados[0][1], 0, foto, 0):
		return
	correcoes += 1
	var antes := eu.position
	eu.ler_estado(foto, 0)
	_guardados[0][1] = foto
	for i in range(1, _guardados.size()):
		eu.simular(_guardados[i][0])
		eu.ultimo_cmd = _guardados[i][0].tick
		eu.gravar_estado(_guardados[i][1], 0)
	var d := antes - eu.position
	_desvio = _desvio + d if d.length() < 2.0 else Vector3.ZERO
	_extras[eu.id]["antes"] = eu.position


# --- tiros e dano (host)

func _resolver_tiro(j: Jogador, c: Comando) -> void:
	var de := j.olhos()
	var quando := clampf(c.vista, tick - VOLTA_MAXIMA, tick)
	var alvos := []
	for o: Jogador in jogadores.values():
		if o != j and o.vivo() and modo.pode_ferir(j, o):
			var p := o.no_passado(quando)
			alvos.append([o, p[0], p[1] * o.escala])
	var danos := {}  # alvo -> [dano, cabeca]
	var pontos := PackedVector3Array()
	var normais := PackedVector3Array()
	var tipos := PackedByteArray()
	for k in j.arma.chumbos:
		var dir := j.direcao_tiro(c, k)
		var r := _raio_mundo(de, dir, j.arma.alcance)
		var dist: float = r["dist"]
		var alvo: Jogador = null
		var cabeca := false
		for o: Array in alvos:
			var a := Jogador.acertar(de, dir, o[1], o[2])
			if a[0] >= 0.0 and a[0] < dist:
				dist = a[0]
				alvo = o[0]
				cabeca = a[1]
		pontos.append(de + dir * dist)
		normais.append(-dir if alvo else r["normal"])
		tipos.append(EM_CORPO if alvo else int(r["tipo"]))
		if alvo:
			var d: Array = danos.get(alvo, [0.0, false])
			danos[alvo] = [d[0] + j.arma.dano_a(dist) * (j.arma.multiplicador_cabeca if cabeca else 1.0), d[1] or cabeca]
		elif r["tipo"] == EM_LAMPADA:
			_todos(_quebrou, [r["lampada"]])
			modo.barulho(de + dir * dist, Modo.Ruido.LAMPADA)
	for p in _prontos:
		if p != j.id:
			_tiro.rpc_id(p, j.id, pontos, normais, tipos)
	if j != eu:
		_tiro(j.id, pontos, normais, tipos)
	for o: Jogador in danos:
		_ferir(o, j, danos[o][0] * j.mult_dano, danos[o][1])


## Golpe de faca: o alvo mais perto na frente. Pelas costas, vale muito mais.
func _resolver_faca(j: Jogador, c: Comando) -> void:
	var frente := Vector3.FORWARD.rotated(Vector3.UP, c.giro)
	var melhor: Jogador = null
	var perto := j.arma.alcance
	for o: Jogador in jogadores.values():
		if o == j or not o.vivo() or not modo.pode_ferir(j, o):
			continue
		var para := (o.no_passado(clampf(c.vista, tick - VOLTA_MAXIMA, tick))[0] as Vector3) - j.position
		if absf(para.y) < 1.4 and para.length() < perto and frente.dot(Vector3(para.x, 0, para.z).normalized()) > 0.7 \
				and mapa.livre(j.olhos(), o.position + Vector3.UP):
			perto = para.length()
			melhor = o
	for p in _prontos:
		if p != j.id:
			_golpe.rpc_id(p, j.id, melhor != null)
	if j != eu:
		_golpe(j.id, melhor != null)
	if melhor:
		# O golpe pelas costas e so das pessoas: levar um de um bot que nao se ouviu seria injusto
		var costas := j.id > 0 and Vector3.FORWARD.rotated(Vector3.UP, melhor.giro).dot(frente) > 0.4
		var dano := j.arma.dano * j.mult_dano * (j.arma.multiplicador_costas if costas else 1.0)
		if j.id > 0 and _cerebros.has(melhor.id) and (_cerebros[melhor.id] as Cerebro).desprevenido():
			dano = maxf(dano, 400.0)  # eliminacao silenciosa; so o chefe aguenta
		_ferir(melhor, j, dano, false)
		if j == eu:
			Som.em(Som.pegar("impacto_corpo"), melhor.position + Vector3.UP, 2, 20)


@rpc("authority", "unreliable")
func _golpe(id: int, acertou: bool) -> void:
	var j: Jogador = jogadores.get(id)
	if j and _bonecos.has(id):
		_bonecos[id].atirou()
		Som.em(Som.pegar("impacto_corpo" if acertou else "faca_golpe"), j.position + Vector3.UP, 0, 14)


# --- portoes e loja

## Portao fechado ao alcance da mao, ou null.
func portao_perto(j: Jogador) -> Portao:
	for g in mapa.portoes:
		if not g.aberto and absf(g.position.y - j.position.y) < 2.0 and Vector2(g.position.x - j.position.x, g.position.z - j.position.z).length() < 2.3:
			return g
	return null


func _usar(j: Jogador) -> void:
	if modo.usar(j):
		return
	var g := portao_perto(j)
	if g == null or not modo.usa_portoes():
		var c := caixa_perto(j)
		var pt := porta_perto(j)
		if c:
			mudar_energia(c.setor, not c.ligada)
			modo.barulho(c.global_position, Modo.Ruido.CAIXA)
			_todos(_aviso, ["%s %s a luz: %s" % [j.nome, "ligou" if c.ligada else "desligou", mapa.setores[c.setor]]])
		elif pt:
			var lado := 1 if (pt.global_transform.affine_inverse() * j.position).z > 0 else -1
			_todos(_porta, [pt.indice, not pt.aberta, lado, false])
		return
	if j.dinheiro < g.preco:
		_para(j.id, _compra, [false])
		return
	j.dinheiro -= g.preco
	_para(j.id, _compra, [true])
	abrir_zona(g.zona)
	_todos(_aviso, ["%s abriu: %s" % [j.nome, mapa.zonas[g.zona]]])


## Host: abre todos os portoes de uma zona, para ela ter mais de uma entrada.
func abrir_zona(z: int) -> void:
	for g in mapa.portoes:
		if g.zona == z and not g.aberto:
			_todos(_abriu, [g.indice])


@rpc("authority", "reliable")
func _abriu(i: int) -> void:
	mapa.portoes[i].abrir()


## Perto de uma loja do mapa, ou em um momento em que o modo libera a compra.
func loja_aberta(j: Jogador) -> bool:
	if not j.vivo():
		return false
	if estado.get("loja", false) or tick < j.loja_ate:
		return estado.get("fase") != "fim"
	return estado.has("loja") and mapa.lojas.any(func(p: Vector3) -> bool: return p.distance_to(j.position) < 3.5)


func comprar(item: int, i: int) -> void:
	if sou_host():
		_comprar_para(eu, item, i)
	else:
		_pedir_compra.rpc_id(1, item, i)


@rpc("any_peer", "reliable")
func _pedir_compra(item: int, i: int) -> void:
	var j: Jogador = jogadores.get(multiplayer.get_remote_sender_id())
	if multiplayer.is_server() and j:
		_comprar_para(j, item, i)


func _comprar_para(j: Jogador, item: int, i: int) -> void:
	var p := Catalogo.preco(j, item, i) if loja_aberta(j) else -1
	var certo := p >= 0 and j.dinheiro >= p
	if certo:
		j.dinheiro -= p
		Catalogo.entregar(j, item, i)
	_para(j.id, _compra, [certo])


@rpc("authority", "reliable")
func _compra(certo: bool) -> void:
	Som.aqui(Som.pegar("compra" if certo else "negado"), -4)
	comprou.emit(certo)


func _raio_mundo(de: Vector3, dir: Vector3, alcance: float) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(de, de + dir * alcance, 1 | 4 | Porta.CAMADA)
	var r := mapa.get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty():
		return {"dist": alcance, "tipo": EM_NADA, "normal": -dir}
	var s := {"dist": de.distance_to(r["position"]), "normal": r["normal"], "tipo": 0}
	if r["collider"] is Lampada:
		s["tipo"] = EM_LAMPADA
		s["lampada"] = r["collider"].indice
	elif r["collider"] is Porta:
		s["tipo"] = EM_PORTA
	else:
		s["tipo"] = PISOS.find(Mapa.piso_de(r["collider"]))
	return s


func _ferir(alvo: Jogador, autor: Jogador, dano: float, cabeca: bool) -> void:
	if not alvo.vivo():
		return
	if alvo.colete != Catalogo.NADA and not cabeca and autor:
		var segura := minf(dano * Catalogo.COLETES[alvo.colete].absorcao, alvo.colete_vida)
		alvo.colete_vida -= segura
		dano -= segura
		if alvo.colete_vida <= 0.0:
			alvo.colete = Catalogo.NADA
	alvo.vida = maxf(alvo.vida - dano, 0)
	if alvo.vivo() and _cerebros.has(alvo.id):
		(_cerebros[alvo.id] as Cerebro).levou(autor)
	var morreu := not alvo.vivo()
	_para(alvo.id, _levei, [autor.position if autor else alvo.position])
	if autor:
		_para(autor.id, _acertei, [cabeca, morreu])
	if morreu:
		alvo.mortes += 1
		if autor:
			autor.abates += 1
		var s := modo.ao_morrer(alvo, autor, cabeca)
		alvo.renasce_em = tick + roundi(s * 60) if s >= 0 else 0
		_todos(_morreu, [alvo.id, autor.id if autor else 0, cabeca])


func _nascer(j: Jogador) -> void:
	var t := modo.nascimento(j)
	j.position = t.origin
	j.velocity = Vector3.ZERO
	j.giro = t.basis.get_euler().y
	j.altura = Jogador.ALTURA
	j.equipar_inicio()
	j.vida = j.vida_max()
	j.renasce_em = 0
	j.historico.clear()
	j.force_update_transform()
	if _extras.has(j.id):
		_extras[j.id]["antes"] = j.position
	var s := modo.segundos_loja()
	j.loja_ate = tick + roundi(s * 60)
	modo.nasceu(j)
	_para(j.id, _nasceu, [j.position, j.giro, s])


# --- eventos para quem ve

@rpc("authority", "reliable")
func _nasceu(_pos: Vector3, giro: float, loja: float) -> void:
	if eu:
		eu.loja_ate = tick + roundi(loja * 60)
	controle.giro = fposmod(giro, TAU)
	controle.inclinacao = 0


@rpc("authority", "reliable")
func _aviso(texto: String) -> void:
	if hud:
		hud.avisar(texto)


@rpc("authority", "reliable")
func _quebrou(i: int) -> void:
	mapa.quebrar(i)


@rpc("authority", "reliable")
func _morreu(alvo: int, autor: int, cabeca: bool) -> void:
	var a: Jogador = jogadores.get(alvo)
	var b: Jogador = jogadores.get(autor)
	if a:
		Som.em(Som.pegar("voz_morte_%d" % (absi(alvo) % 3)), a.position + Vector3.UP, 2, 28)
	if a and (a.id > 0 or a.escala > 1.1 or a.tipo_bot < 0):
		_aviso("%s  »%s  %s" % [b.nome, " cabeça »" if cabeca else "", a.nome] if b else "%s caiu" % a.nome)


@rpc("authority", "reliable")
func _levei(de: Vector3) -> void:
	Som.aqui(Som.pegar("dano"), -4)
	_visao.tremer(1.0)
	if hud:
		hud.levou_dano(de)


@rpc("authority", "reliable")
func _acertei(cabeca: bool, matou: bool) -> void:
	Som.aqui(Som.pegar("acerto"), 0.0 if cabeca or matou else -6.0)
	if hud:
		hud.acertou(cabeca, matou)


@rpc("authority", "unreliable")
func _recarregou(id: int) -> void:
	var j: Jogador = jogadores.get(id)
	if j:
		Som.em(j.arma.som_recarga, j.position + Vector3.UP, -4, 18)


@rpc("authority", "unreliable")
func _tiro(id: int, pontos: PackedVector3Array, normais: PackedVector3Array, tipos: PackedByteArray) -> void:
	var j: Jogador = jogadores.get(id)
	var b: Boneco = _bonecos.get(id)
	if j == null or b == null:
		return
	b.atirou()
	for i in pontos.size():
		_mostrar_tiro(b.boca(), pontos[i], normais[i], tipos[i], i == 0)
	Som.em(j.arma.som_tiro, b.boca(), 4, j.arma.barulho)


func _mostrar_tiro(de: Vector3, ate: Vector3, normal: Vector3, tipo: int, com_som := true) -> void:
	if com_som:
		_efeitos.clarao(de)
	_efeitos.risco(de, ate)
	if tipo == EM_CORPO:
		_efeitos.impacto(ate, normal, Color(0.7, 0.08, 0.1), false)
		if com_som:
			Som.em(Som.pegar("impacto_corpo"), ate, 0, 25)
	elif tipo == EM_PORTA:  # sem marca: ela ficaria no ar quando a porta abrisse
		_efeitos.impacto(ate, normal, Color(0.5, 0.38, 0.25), false)
		if com_som:
			Som.em(Som.pegar("impacto_parede"), ate, -3, 25)
	elif tipo < PISOS.size():
		_efeitos.impacto(ate, normal, Color(1.2, 0.9, 0.4) if tipo == 2 else Color(0.6, 0.55, 0.5), true)
		if com_som:
			Som.em(Som.pegar("impacto_metal" if tipo == 2 else "impacto_parede"), ate, -3, 25)


## Resposta imediata do proprio jogador, sem esperar o host.
func _sentir(c: Comando) -> void:
	if eu.disparou:
		_visao.atirou()
		Som.aqui(eu.arma.som_tiro, -3)
		if eu.arma.tipo == DadosArma.Tipo.FOGO:
			var m := 0.6 if eu.mirando else 1.0
			controle.coice(eu.arma.coice_vertical * m, eu.arma.coice_lateral * m)
			for k in eu.arma.chumbos:
				var dir := eu.direcao_tiro(c, k)
				var r := _raio_mundo(eu.olhos(), dir, eu.arma.alcance)
				_mostrar_tiro(_visao.boca(), eu.olhos() + dir * float(r["dist"]), r["normal"], r["tipo"], k == 0)
			if hud:
				hud.atirou()
	if eu.clicou_seco:
		Som.aqui(eu.arma.som_seco, -6)
	if eu.comecou_recarga:
		Som.aqui(eu.arma.som_recarga, -6)
	if eu.trocou:
		Som.aqui(Som.pegar("troca"), -6)


func _rodar_arma(para: int) -> void:
	for k in range(1, 3):
		var l := posmod(eu.lugar + para * k, 3)
		if eu.armas[l] != Catalogo.NADA:
			controle.pedir_arma(l + 1)
			return


func _passos(j: Jogador, x: Dictionary) -> void:
	var d := j.position - (x["antes"] as Vector3)
	var plano := Vector2(d.x, d.z).length()
	if not j.vivo() or plano > 0.5:
		return
	var chao := j.no_chao
	var pousou: bool = chao and not x["chao"] and j.velocity.y > -0.5
	x["chao"] = chao
	if not chao:
		return
	x["passo"] += plano
	var v := plano * 60.0
	if x["passo"] < (1.5 if v < 4.5 else 2.0) and not pousou:
		return
	x["passo"] = 0.0
	if j.id > 0 and sou_host():
		modo.barulho(j.position, Modo.Ruido.AGACHADO if j.altura < Jogador.ALTURA - 0.2 else Modo.Ruido.ANDAR if v < 4.5 else Modo.Ruido.CORRER)
	var q := PhysicsRayQueryParameters3D.create(j.position + Vector3.UP * 0.4, j.position + Vector3.DOWN * 0.6, 1)
	var r := mapa.get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty():
		return
	var som := Som.pegar("passo_%s_%d" % [Mapa.piso_de(r["collider"]), randi() % 3])
	var baixo := j.altura < Jogador.ALTURA - 0.2
	if j == eu:
		Som.aqui(som, -22.0 if baixo else -13.0 if v < 4.5 else -8.0)
	else:
		Som.em(som, j.position, -12.0 if baixo else 0.0 if v < 4.5 else 4.0, 6.0 if baixo else 16.0 if v < 4.5 else 26.0)


# --- quadro a quadro

func _process(dt: float) -> void:
	if eu == null or pausada:
		return
	var f := Engine.get_physics_interpolation_fraction()
	if not sou_host():
		_vista += dt * 60.0
		_sem_foto += dt
		if hud:
			hud.conexao_ruim(_sem_foto > 1.5)
	_relogio += dt
	var agora := _relogio
	for id: int in _bonecos:
		var j: Jogador = jogadores[id]
		var x: Dictionary = _extras[id]
		var b: Boneco = _bonecos[id]
		if sou_host():
			b.position = (x["antes"] as Vector3).lerp(j.position, f)
			x["vel"] = j.velocity
		else:
			_interpolar(j, x)
			b.position = j.position
		b.rotation.y = j.giro
		b.segurar(j.arma)
		b.mostrar_nome = j.equipe == eu.equipe or not estado.has("pontos")
		b.sentir(j.humor, j.vivo())
		b.animar(dt, x["vel"], j.altura, j.inclinacao, j.vivo(), j.recarga > 0)
		if agora > x["prox_luz"]:
			x["prox_luz"] = agora + 0.12
			x["luz"] = mapa.luz_em(b.position + Vector3.UP * 1.1)
			b.visible = _a_vista(b.position, j)
		b.iluminar(x["luz"])
	# Camera: mira do quadro atual, corpo entre os dois ultimos ticks
	_desvio = _desvio.lerp(Vector3.ZERO, minf(1, dt * 14))
	var x: Dictionary = _extras[eu.id]
	var olho := (x["antes"] as Vector3).lerp(eu.position, f) + Vector3(0, eu.altura - 0.13, 0) + _desvio
	if eu.vivo():
		_visao.position = olho
		_visao.rotation = Vector3(controle.inclinacao, controle.giro, 0)
	else:
		_visao.position = _visao.position.lerp(eu.position + Vector3(0, 0.35, 0), minf(1, dt * 6))
		_visao.rotation.z = lerpf(_visao.rotation.z, 0.9, minf(1, dt * 5))
	_ceu.position = _visao.position  # o ceu anda junto, senao a borda dele aparece
	_visao.mostrar_arma(eu.vivo())
	if _arma_na_mao != eu.arma:
		_arma_na_mao = eu.arma
		_visao.equipar(eu.arma)
	var v := Vector2(eu.velocity.x, eu.velocity.z).length() if eu.no_chao else 0.0
	var rec := 1.0 - (eu.recarga - f) / float(eu.ticks_recarga()) if eu.recarga > 0 else 0.0
	_visao.animar(dt, v, eu.mirando, clampf(rec, 0, 1), controle.arrasto, eu.no_chao)
	controle.arrasto = Vector2.ZERO
	controle.zoom = _visao.fov / float(Ajustes.ler("campo_visao"))
	if agora > x["prox_luz"]:
		x["prox_luz"] = agora + 0.1
		x["luz"] = mapa.luz_em(_visao.position)
	_visao.iluminar((x["luz"] as Color) * 0.75 + Color(0.08, 0.08, 0.1))
	controle.freio_mira = _freio() if controle.toque and Ajustes.ler("assistencia") else 1.0
	if hud:
		hud.atualizar(self)


## Corpos longe e atras de paredes nao sao desenhados: alivia o celular. Olha tambem um pouco
## a frente de quem anda, para ninguem surgir do nada na esquina.
func _a_vista(onde: Vector3, j: Jogador) -> bool:
	var de := _visao.position
	if onde.distance_to(de) < 10.0:
		return true
	var cabeca := onde + Vector3.UP * j.altura * 0.9
	var lado := (onde - de).cross(Vector3.UP).normalized() * 0.6
	return mapa.livre(de, cabeca) or mapa.livre(de + eu.velocity * 0.3, cabeca) or mapa.livre(de, onde + j.velocity * 0.3 + Vector3.UP) \
			or mapa.livre(de, cabeca + lado) or mapa.livre(de, cabeca - lado)


## Cliente: poe o corpo de outro jogador onde ele estava 100 ms atras.
func _interpolar(j: Jogador, x: Dictionary) -> void:
	var a: Array = x["amostras"]
	while a.size() > 2 and a[1][0] <= _vista:
		a.pop_front()
	if a.is_empty():
		return
	var p: PackedByteArray = a[0][1]
	j.ler_estado(p, 0)
	x["vel"] = j.velocity
	if a.size() > 1:
		var q: PackedByteArray = a[1][1]
		var t := clampf((_vista - a[0][0]) / float(a[1][0] - a[0][0]), 0, 1)
		var fim := Jogador.ler_pos(q, 0)
		if j.position.distance_to(fim) < 2.0:
			j.position = j.position.lerp(fim, t)
		j.giro = lerp_angle(j.giro, q.decode_u16(26) / 65536.0 * TAU, t)
		j.inclinacao = lerpf(j.inclinacao, q.decode_s16(28) / 32767.0 * 1.55, t)
		j.altura = lerpf(j.altura, q.decode_u16(31) / 10000.0, t)


## Assistencia de mira: so deixa a camera mais lenta quando ha um alvo visivel perto do centro.
func _freio() -> float:
	var de := _visao.position
	var dir := -_visao.basis.z
	for id: int in _bonecos:
		var j: Jogador = jogadores[id]
		if not j.vivo() or j.equipe == eu.equipe:
			continue
		var para: Vector3 = _bonecos[id].position + Vector3.UP * 1.1 - de
		if para.length() < 30.0 and dir.angle_to(para) < 0.035 + 0.35 / maxf(para.length(), 1.0) \
				and float(_raio_visao(de, para)) >= para.length() - 0.4:
			return 0.5
	return 1.0


func _raio_visao(de: Vector3, para: Vector3) -> float:
	var r := mapa.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(de, de + para, 1 | Porta.CAMADA))
	return para.length() if r.is_empty() else de.distance_to(r["position"])
