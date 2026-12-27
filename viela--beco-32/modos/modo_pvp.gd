class_name ModoPvp
extends ModoDisputa
## Player vs Player, em equipes ou todos contra todos. Ganha quem chega na meta de abates
## ou esta na frente quando o tempo acaba.

var pontos: Array[int] = [0, 0]
var vencedor := -1   # equipe ou id do jogador; -1 e empate

var _ate := 0
var _cadeira := 0


func iniciar() -> void:
	super()
	_ate = partida.tick + int(regras["tempo"]) * 3600


func em_equipes() -> bool:
	return Rede.regras["modo"] == "equipes"


func equipe_para(id: int) -> int:
	if not em_equipes():
		# Cada um e a propria equipe
		_cadeira += 1
		return 9 + _cadeira
	var quer: int = Rede.perfis.get(id, {}).get("equipe", -1)
	if quer in [0, 1]:
		return quer
	var a := 0
	for j in partida.pessoas():
		a += 1 if j.equipe == 0 else -1
	return 1 if a > 0 else 0


func nascimento(j: Jogador) -> Transform3D:
	var m := partida.mapa
	return longe_dos_outros(m.nascimentos("A" if j.equipe == 0 else "B") if em_equipes() else m.todos_nascimentos(), j)


func _jogar() -> void:
	if partida.tick >= _ate:
		_decidir()


func ao_morrer(alvo: Jogador, autor: Jogador, _cabeca: bool) -> float:
	_mudou = true
	alvo.dinheiro += DADOS.por_morte
	if autor and autor != alvo:
		autor.dinheiro += DADOS.por_abate
		if em_equipes():
			pontos[autor.equipe] += 1
			if pontos[autor.equipe] >= regras["meta"]:
				_decidir()
		elif autor.abates >= regras["meta"]:
			_decidir()
	return DADOS.renascer


func _decidir() -> void:
	vencedor = -1
	if em_equipes():
		if pontos[0] != pontos[1]:
			vencedor = 0 if pontos[0] > pontos[1] else 1
	else:
		var melhor := 0
		for j in partida.pessoas():
			if j.abates > melhor:
				melhor = j.abates
				vencedor = j.id
			elif j.abates == melhor:
				vencedor = -1
	acabar()


func _contar() -> Dictionary:
	return {"pontos": pontos, "ate": _ate, "vencedor": vencedor}
