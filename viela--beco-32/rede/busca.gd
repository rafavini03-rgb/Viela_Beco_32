class_name Busca
extends Node
## Acha salas na rede local. Quem procura grita uma pergunta para a rede; cada host responde
## so para quem perguntou. Pode nao atravessar a VPN: por isso existe a entrada por IP.

signal mudou

const PORTA := 24533
const PERGUNTA := "VIELA32?"
const INTERVALO := 1.5
const SOME_EM := 6.0

## Salas vistas ha pouco: {ip, porta, nome, modo, n, max, versao, sistema, multi, em_jogo}
var salas: Array[Dictionary] = []

var _udp: PacketPeerUDP
var _host := false
var _porta := 0
var _chave := 0
var _falta := 0.0
var _respostas := 0


func anunciar(porta: int) -> void:
	parar()
	_udp = PacketPeerUDP.new()
	if _udp.bind(PORTA) != OK:
		_udp = null  # outra sala neste aparelho: ainda da para entrar por IP
		return
	_udp.set_broadcast_enabled(true)  # no Android, tambem liga a recepcao de broadcast
	_host = true
	_porta = porta
	_chave = randi()


func procurar() -> void:
	parar()
	_udp = PacketPeerUDP.new()
	if _udp.bind(0) != OK:
		_udp = null
		return
	_udp.set_broadcast_enabled(true)
	_falta = 0.0


func parar() -> void:
	if _udp:
		_udp.close()
	_udp = null
	_host = false
	salas.clear()


func _process(dt: float) -> void:
	if _udp == null:
		return
	_falta -= dt
	if _host:
		_responder()
	else:
		_ouvir(dt)


func _responder() -> void:
	if _falta <= 0.0:
		_falta = 1.0
		_respostas = 0
	while _udp.get_available_packet_count() > 0:
		var b := _udp.get_packet()
		if b.size() != PERGUNTA.length() or b.get_string_from_ascii() != PERGUNTA or _respostas >= 40:
			continue
		_respostas += 1
		var eu: Dictionary = Rede.perfis.get(1, {})
		_udp.set_dest_address(_udp.get_packet_ip(), _udp.get_packet_port())
		_udp.put_packet(var_to_bytes({"viela": _chave, "porta": _porta, "nome": eu.get("nome", ""), "modo": Rede.regras["modo"], "n": Rede.perfis.size(),
			"max": Rede.MAX_JOGADORES, "versao": Rede.versao(), "sistema": eu.get("sistema", ""), "multi": eu.get("multi", false), "em_jogo": Rede.em_jogo}))


func _ouvir(dt: float) -> void:
	if _falta <= 0.0:
		_falta = INTERVALO
		for ip in _destinos():
			_udp.set_dest_address(ip, PORTA)
			_udp.put_packet(PERGUNTA.to_ascii_buffer())
	var novo := false
	while _udp.get_available_packet_count() > 0:
		var b := _udp.get_packet()
		var d: Variant = bytes_to_var(b) if b.size() < 1024 else null
		if d is Dictionary and _valida(d):
			d["ip"] = _udp.get_packet_ip()
			d["nome"] = Rede.limpar_nome(d["nome"])
			d["idade"] = 0.0
			novo = _guardar(d) or novo
	for s in salas:
		s["idade"] += dt
	var antes := salas.size()
	salas = salas.filter(func(s: Dictionary) -> bool: return s["idade"] < SOME_EM)
	if novo or salas.size() != antes:
		mudou.emit()


## O mesmo host pode responder por mais de um endereco: fica o primeiro.
func _guardar(d: Dictionary) -> bool:
	for i in salas.size():
		if salas[i]["viela"] == d["viela"]:
			var velha := salas[i]
			d["ip"] = velha["ip"]
			salas[i] = d
			return velha["n"] != d["n"] or velha["modo"] != d["modo"] or velha["em_jogo"] != d["em_jogo"]
	if salas.size() < 20:
		salas.append(d)
	return true


func _valida(d: Dictionary) -> bool:
	for c: String in ["viela", "porta", "n", "max"]:
		if not d.get(c) is int:
			return false
	for c: String in ["nome", "modo", "versao", "sistema"]:
		if not d.get(c) is String or d[c].length() > 32:
			return false
	return d.get("multi") is bool and d.get("em_jogo") is bool and d["porta"] > 1023 and d["porta"] < 65536


func _destinos() -> PackedStringArray:
	var r: PackedStringArray = ["127.0.0.1", "255.255.255.255"]
	for ip in IP.get_local_addresses():
		if ip.count(".") == 3 and not ip.begins_with("127.") and not ip.begins_with("169.254."):
			var final := "26.255.255.255" if ip.begins_with("26.") else ip.get_slice(".", 0) + "." + ip.get_slice(".", 1) + "." + ip.get_slice(".", 2) + ".255"
			if not final in r:
				r.append(final)
	return r
