class_name ModoLivre
extends Modo
## Etapa 1: andar, atirar e testar a conexao. Quem entra alterna entre os dois lados do beco.

const TREINO := -1


func iniciar() -> void:
	for z in range(1, partida.mapa.zonas.size()):
		partida.abrir_zona(z)
	partida.contar({"modo": "livre", "loja": true})
	if not Rede.ativo:
		partida.criar_jogador(TREINO, "Zé Treino", 2)


func equipe_para(_id: int) -> int:
	var a := 0
	for j: Jogador in partida.jogadores.values():
		a += 1 if j.equipe == 0 else -1
	return 1 if a > 0 else 0


## Dinheiro de sobra, para experimentar tudo.
func tick() -> void:
	if partida.tick % 60 == 1:
		for j in partida.pessoas():
			j.dinheiro = maxi(j.dinheiro, 9999)


func nascimento(j: Jogador) -> Transform3D:
	return partida.mapa.nascimento("T" if j.id == TREINO else "A" if j.equipe == 0 else "B", partida.jogadores.values())
