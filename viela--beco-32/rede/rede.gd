extends Node
## Sessao: abre ou entra em uma sala, confere a versao e avisa quedas.
## A conferencia usa a autenticacao do SceneMultiplayer, que troca bytes simples e por isso
## funciona mesmo entre versoes do jogo com RPCs diferentes.

signal conectado
signal encerrado(motivo: String)
signal jogador_saiu(id: int)

const PROTOCOLO := 1
const MAX_JOGADORES := 8

var transporte: Transporte = TransporteENet.new()
var ativo := false
## Host: id -> dados enviados por quem entrou.
var perfis := {}

var _api: SceneMultiplayer
var _tentativa := 0


func _ready() -> void:
	_api = multiplayer as SceneMultiplayer
	_api.server_relay = false
	_api.auth_timeout = 6.0
	_api.peer_authenticating.connect(_autenticando)
	_api.connected_to_server.connect(func() -> void: conectado.emit())
	_api.connection_failed.connect(func() -> void: _cair("Não foi possível conectar. Confira o IP, a porta e se o host abriu a sala."))
	_api.server_disconnected.connect(func() -> void: _cair("O host encerrou a sala ou a conexão caiu."))
	_api.peer_disconnected.connect(_saiu)
	_api.peer_authentication_failed.connect(func(id: int) -> void:
		perfis.erase(id)
		if id == 1:
			_cair("O host não respondeu à entrada."))


func versao() -> String:
	return ProjectSettings.get_setting("application/config/version")


func perfil() -> Dictionary:
	return {"protocolo": PROTOCOLO, "versao": Ajustes.arg("versao-falsa", versao()), "sistema": OS.get_name(),
		"nome": limpar_nome(Ajustes.arg("nome", Ajustes.ler("nome")))}


static func limpar_nome(n: String) -> String:
	n = n.strip_edges().strip_escapes().left(16)
	return n if n else "Cria"


func sou_host() -> bool:
	return not ativo or multiplayer.is_server()


## Partida sozinho: mesmo codigo do host, sem abrir porta.
func jogar_sozinho() -> void:
	sair()
	perfis[1] = perfil()


## Devolve texto vazio se deu certo, ou o motivo.
func hospedar(porta: int) -> String:
	sair()
	_api.auth_callback = _receber_auth
	var p := transporte.criar_host(porta, MAX_JOGADORES - 1)
	if p == null:
		return "Não consegui abrir a porta %d. Ela pode estar em uso por outra sala." % porta
	_api.multiplayer_peer = p
	ativo = true
	perfis[1] = perfil()
	return ""


func entrar(endereco: String, porta: int) -> String:
	sair()
	_api.auth_callback = _receber_auth
	var p := transporte.conectar(endereco, porta)
	if p == null:
		return "O endereço não é válido."
	_api.multiplayer_peer = p
	ativo = true
	_tentativa += 1
	var esta := _tentativa
	get_tree().create_timer(9.0).timeout.connect(func() -> void:
		if esta == _tentativa and ativo and not multiplayer.is_server() and not 1 in multiplayer.get_peers():
			_cair("O host não respondeu. Confira o IP, a porta e o firewall do Windows no PC do host."))
	return ""


func sair() -> void:
	ativo = false
	_tentativa += 1
	perfis.clear()
	if _api.multiplayer_peer and not _api.multiplayer_peer is OfflineMultiplayerPeer:
		_api.multiplayer_peer.close()
	_api.multiplayer_peer = OfflineMultiplayerPeer.new()
	_api.auth_callback = Callable()


func _cair(motivo: String) -> void:
	if not ativo:
		return
	sair()
	encerrado.emit(motivo)


func _saiu(id: int) -> void:
	perfis.erase(id)
	jogador_saiu.emit(id)


func _autenticando(id: int) -> void:
	transporte.ajustar_prazo(_api.multiplayer_peer, id)
	if not multiplayer.is_server():
		_api.send_auth(id, var_to_bytes(perfil()))


func _receber_auth(id: int, bytes: PackedByteArray) -> void:
	var d: Variant = bytes_to_var(bytes) if bytes.size() < 2048 else null
	if not multiplayer.is_server():
		if d is Dictionary and d.get("ok", false):
			_api.complete_auth(id)
		else:
			var m: Variant = d.get("motivo") if d is Dictionary else null
			_cair.call_deferred(m if m is String else "O host recusou a entrada.")
		return
	var motivo := _motivo_recusa(d)
	_api.send_auth(id, var_to_bytes({"ok": motivo == "", "motivo": motivo}))
	if motivo == "":
		perfis[id] = {"nome": limpar_nome(str(d.get("nome", ""))), "sistema": str(d.get("sistema", "")).left(16)}
		_api.complete_auth(id)


func _motivo_recusa(d: Variant) -> String:
	if not d is Dictionary:
		return "Pedido de entrada inválido."
	if d.get("versao") != versao() or d.get("protocolo") != PROTOCOLO:
		return "Versões diferentes: o host usa a %s e você usa a %s. Atualizem para a mesma versão." % [versao(), str(d.get("versao")).left(12)]
	if perfis.size() >= MAX_JOGADORES:
		return "A sala está cheia."
	return ""


## IPs deste aparelho, para o host passar aos amigos. A faixa 26.x e do Radmin VPN.
func meus_ips() -> PackedStringArray:
	var r: PackedStringArray = []
	for ip in IP.get_local_addresses():
		if ip.begins_with("26."):
			r.append(ip + " (Radmin)")
		elif ip.begins_with("192.168.") or ip.begins_with("10.") or (ip.begins_with("172.") and int(ip.get_slice(".", 1)) in range(16, 32)):
			r.append(ip)
	return r
