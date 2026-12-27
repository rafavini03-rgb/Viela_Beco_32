class_name Transporte
extends RefCounted
## Como os aparelhos se ligam. O jogo so conhece esta classe: o online entre amigos
## podera entrar como outra subclasse, sem mexer nos modos.

func criar_host(_porta: int, _max_clientes: int) -> MultiplayerPeer:
	return null


func conectar(_endereco: String, _porta: int) -> MultiplayerPeer:
	return null


## Prazo curto para perceber queda, chamado quando a ligacao abre.
func ajustar_prazo(_peer: MultiplayerPeer, _id: int) -> void:
	pass
