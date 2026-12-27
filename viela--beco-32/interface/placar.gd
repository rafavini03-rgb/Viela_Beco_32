class_name Placar
extends PanelContainer
## Tabela de abates e mortes, separada por equipe quando ha equipes.

const EQUIPES := ["Vermelhos", "Azuis"]

var _grade := GridContainer.new()
var _antes := []


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size.x = 520
	add_theme_stylebox_override("panel", Estilo.caixa(Color(Estilo.FUNDO, 0.85), 16))
	_grade.columns = 3
	_grade.add_theme_constant_override("h_separation", 26)
	_grade.add_theme_constant_override("v_separation", 2)
	add_child(_grade)


static func cor(equipe: int) -> Color:
	return Boneco.CORES[equipe % 3].lightened(0.25)


func atualizar(p: Partida) -> void:
	var equipes: bool = p.estado.get("modo") == "equipes"
	var gente := p.pessoas()
	gente.sort_custom(func(a: Jogador, b: Jogador) -> bool:
		if equipes and a.equipe != b.equipe:
			return a.equipe < b.equipe
		return a.abates > b.abates if a.abates != b.abates else a.mortes < b.mortes)
	var linhas := [["Jogador", "Abates", "Mortes", Estilo.FRACO]]
	var ultima := -1
	for j in gente:
		if equipes and j.equipe != ultima:
			ultima = j.equipe
			linhas.append(["%s  %d" % [EQUIPES[ultima], p.estado["pontos"][ultima]], "", "", cor(ultima)])
		linhas.append([("» " if j == p.eu else "") + j.nome, str(j.abates), str(j.mortes), Estilo.LARANJA if j == p.eu else Estilo.TEXTO])
	if linhas == _antes:
		return
	_antes = linhas
	for f in _grade.get_children():
		_grade.remove_child(f)
		f.queue_free()
	for l: Array in linhas:
		for i in 3:
			var t := Estilo.texto(l[i], 18, l[3])
			t.size_flags_horizontal = SIZE_EXPAND_FILL if i == 0 else SIZE_SHRINK_END
			t.clip_text = i == 0
			_grade.add_child(t)
