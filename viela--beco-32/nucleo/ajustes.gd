extends Node
## Preferencias do jogador, gravadas em user://ajustes.cfg.

signal mudou(chave: String)

const ARQUIVO := "user://ajustes.cfg"
const PADRAO := {
	"nome": "", "ultimo_ip": "", "porta": 24532, "multiplataforma": false,
	"sensibilidade": 1.0, "sens_toque": 1.0, "inverter_y": false, "campo_visao": 75.0, "assistencia": true,
	"vol_geral": 0.9, "vol_musica": 0.7, "vol_efeitos": 1.0, "vol_ambiente": 0.7,
	"ps1_linhas": 240, "ps1_tremor": 1.0, "ps1_afim": 0.6, "ps1_cores": 31, "ps1_dither": 1.0, "ps1_neblina": 1.0,
	"toque_opacidade": 0.55, "toque_botoes": {}, "teclas": {}, "mostrar_fps": false, "recorde_waves": 0, "recorde_capture": 0,
}
## Acao -> [nome na tela, tecla ou botao do mouse (negativo)]
const ACOES := {
	"frente": ["Andar para frente", KEY_W], "tras": ["Andar para trás", KEY_S],
	"esquerda": ["Andar para a esquerda", KEY_A], "direita": ["Andar para a direita", KEY_D],
	"pular": ["Pular", KEY_SPACE], "agachar": ["Agachar", KEY_CTRL], "correr": ["Correr", KEY_SHIFT],
	"atirar": ["Atirar", -MOUSE_BUTTON_LEFT], "mirar": ["Mirar", -MOUSE_BUTTON_RIGHT], "recarregar": ["Recarregar", KEY_R],
	"usar": ["Usar", KEY_E], "ordem": ["Refém: seguir ou esperar", KEY_F], "loja": ["Abrir a loja", KEY_B], "placar": ["Ver o placar", KEY_TAB], "arma1": ["Faca", KEY_1], "arma2": ["Pistola", KEY_2], "arma3": ["Arma principal", KEY_3],
}

var _dados := PADRAO.duplicate(true)
var _args := {}


func _enter_tree() -> void:
	for a in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=", true, 1)
		_args[p[0]] = p[1] if p.size() > 1 else ""
	var cfg := ConfigFile.new()
	if not tem_arg("sem-ajustes") and cfg.load(ARQUIVO) == OK:
		for c: String in PADRAO:
			var v: Variant = cfg.get_value("jogo", c, PADRAO[c])
			if typeof(v) == typeof(PADRAO[c]):
				_dados[c] = v
	if tem_arg("multi"):
		_dados["multiplataforma"] = true
	if _dados["nome"] == "":
		_dados["nome"] = "Cria%03d" % randi_range(1, 999)
	for a: String in ACOES:
		InputMap.add_action(a)
		_ligar_tecla(a, tecla(a))


func tem_arg(nome: String) -> bool:
	return _args.has(nome)


func arg(nome: String, padrao := "") -> String:
	return _args.get(nome, padrao)


func ler(chave: String) -> Variant:
	return _dados[chave]


func gravar(chave: String, valor: Variant) -> void:
	_dados[chave] = valor
	mudou.emit(chave)
	salvar()


func salvar() -> void:
	if tem_arg("sem-ajustes"):
		return
	var cfg := ConfigFile.new()
	for c: String in _dados:
		cfg.set_value("jogo", c, _dados[c])
	cfg.save(ARQUIVO)


func tecla(acao: String) -> int:
	return _dados["teclas"].get(acao, ACOES[acao][1])


func trocar_tecla(acao: String, codigo: int) -> void:
	# Se a tecla ja era de outra acao, as duas trocam entre si
	for outra: String in ACOES:
		if outra != acao and tecla(outra) == codigo:
			_dados["teclas"][outra] = tecla(acao)
			_ligar_tecla(outra, tecla(acao))
	_dados["teclas"][acao] = codigo
	_ligar_tecla(acao, codigo)
	gravar("teclas", _dados["teclas"])


func _ligar_tecla(acao: String, codigo: int) -> void:
	InputMap.action_erase_events(acao)
	if codigo < 0:
		var b := InputEventMouseButton.new()
		b.button_index = -codigo as MouseButton
		InputMap.action_add_event(acao, b)
	else:
		var k := InputEventKey.new()
		k.physical_keycode = codigo as Key
		InputMap.action_add_event(acao, k)


func nome_tecla(acao: String) -> String:
	var c := tecla(acao)
	if c < 0:
		return {1: "Mouse esquerdo", 2: "Mouse direito", 3: "Mouse do meio"}.get(-c, "Mouse %d" % -c)
	if DisplayServer.get_name() == "headless":
		return OS.get_keycode_string(c as Key)
	return OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(c as Key))


func usa_toque() -> bool:
	return OS.has_feature("mobile") or tem_arg("toque")
