class_name TransporteENet
extends Transporte
## Conexao direta por IP e porta (UDP): Wi-Fi local ou Radmin VPN.

func criar_host(porta: int, max_clientes: int) -> MultiplayerPeer:
	var p := ENetMultiplayerPeer.new()
	return p if p.create_server(porta, max_clientes) == OK else null


func conectar(endereco: String, porta: int) -> MultiplayerPeer:
	var p := ENetMultiplayerPeer.new()
	return p if p.create_client(endereco, porta) == OK else null


func ajustar_prazo(peer: MultiplayerPeer, id: int) -> void:
	var p := (peer as ENetMultiplayerPeer).get_peer(id)
	if p:
		p.set_timeout(0, 4000, 8000)
