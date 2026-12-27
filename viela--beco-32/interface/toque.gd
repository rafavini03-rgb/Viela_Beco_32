class_name Toque
extends Control
## Controles de toque. Posicao em fracao da tela e tamanho por botao, gravados nos Ajustes.
## Com editando ligado, arrastar move o botao em vez de jogar.

signal pausar
signal trocar
signal loja
signal escolhido(nome: String)

## nome -> [posicao, raio em pontos, rotulo, botao do Comando]
const BOTOES := {
	"alavanca": [Vector2(0.13, 0.7), 95.0, "", 0],
	"atirar": [Vector2(0.9, 0.6), 64.0, "FOGO", Comando.ATIRAR],
	"mirar": [Vector2(0.79, 0.76), 46.0, "MIRA", Comando.MIRAR],
	"pular": [Vector2(0.93, 0.85), 48.0, "PULA", Comando.PULAR],
	"agachar": [Vector2(0.68, 0.88), 44.0, "AGACHA", Comando.AGACHAR],
	"recarregar": [Vector2(0.79, 0.5), 40.0, "RECARGA", Comando.RECARREGAR],
	"trocar": [Vector2(0.67, 0.68), 38.0, "ARMA", 0],
	"usar": [Vector2(0.58, 0.72), 40.0, "USA", Comando.USAR],
	"ordem": [Vector2(0.55, 0.9), 40.0, "REFÉM", Comando.ORDEM],
	"loja": [Vector2(0.88, 0.1), 34.0, "LOJA", 0],
	"placar": [Vector2(0.81, 0.1), 34.0, "PLACAR", 0],
	"pausa": [Vector2(0.955, 0.08), 30.0, "II", 0],
}
const FIXAM := ["mirar", "agachar"]  # um toque liga, outro desliga

var editando := false
var selecionado := ""
## Botoes que nao servem agora e por isso somem.
var ocultos: Array[String] = []
var mover := Vector2.ZERO

var _dedos := {}     # indice -> nome do botao, "olhar" ou "alavanca"
var _arrasto := Vector2.ZERO
var _ligados := {}
var _correr := false
var _pino := Vector2.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	Ajustes.mudou.connect(func(c: String) -> void: if c.begins_with("toque"): queue_redraw())


func _dados(nome: String) -> Array:
	var g: Dictionary = Ajustes.ler("toque_botoes").get(nome, {})
	var p := Vector2(g.get("x", BOTOES[nome][0].x), g.get("y", BOTOES[nome][0].y))
	return [p * size, BOTOES[nome][1] * float(g.get("t", 1.0))]


func tamanho(nome: String) -> float:
	return Ajustes.ler("toque_botoes").get(nome, {}).get("t", 1.0)


func guardar(nome: String, pos: Vector2, t: float) -> void:
	var b: Dictionary = Ajustes.ler("toque_botoes")
	b[nome] = {"x": clampf(pos.x, 0.03, 0.97), "y": clampf(pos.y, 0.05, 0.95), "t": t}
	Ajustes.gravar("toque_botoes", b)


func posicao(nome: String) -> Vector2:
	return _dados(nome)[0] / size


func botoes() -> int:
	var r := Comando.CORRER if _correr else 0
	for n: String in _dedos.values():
		if BOTOES.has(n) and not n in FIXAM:
			r |= BOTOES[n][3]
	for n: String in _ligados:
		r |= BOTOES[n][3]
	return r


func esconder(quais: Array[String]) -> void:
	if quais != ocultos:
		ocultos = quais
		queue_redraw()


func segurando(nome: String) -> bool:
	return nome in _dedos.values()


func tirar_arrasto() -> Vector2:
	var a := _arrasto
	_arrasto = Vector2.ZERO
	return a


func soltar() -> void:
	_dedos.clear()
	mover = Vector2.ZERO
	_pino = Vector2.ZERO
	_correr = false
	queue_redraw()


func _em(p: Vector2) -> String:
	var melhor := ""
	var perto := 1.15
	for n: String in BOTOES:
		if n in ocultos and not editando:
			continue
		var d := _dados(n)
		var r: float = p.distance_to(d[0]) / d[1]
		if r < perto:
			perto = r
			melhor = n
	return melhor


func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or not (e is InputEventScreenTouch or e is InputEventScreenDrag):
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			_apertou(e.index, e.position)
		else:
			_soltou(e.index)
	elif _dedos.has(e.index):
		_arrastou(_dedos[e.index], e.position, e.relative)
	queue_redraw()


func _apertou(i: int, p: Vector2) -> void:
	var n := _em(p)
	if editando:
		if n:
			selecionado = n
			_dedos[i] = n
			escolhido.emit(n)
		return
	if n in ["pausa", "trocar", "loja"]:
		{"pausa": pausar, "trocar": trocar, "loja": loja}[n].emit()
		return
	if n == "" and p.x < size.x * 0.4:
		n = "alavanca" if p.y > size.y * 0.35 else ""
	if n in FIXAM:
		if _ligados.has(n):
			_ligados.erase(n)
		else:
			_ligados[n] = true
	_dedos[i] = n if n else "olhar"
	if n == "alavanca":
		_alavanca(p)


func _soltou(i: int) -> void:
	if _dedos.get(i) == "alavanca" and not editando:
		mover = Vector2.ZERO
		_pino = Vector2.ZERO
		_correr = false
	_dedos.erase(i)


func _arrastou(n: String, p: Vector2, rel: Vector2) -> void:
	if editando:
		guardar(n, posicao(n) + rel / size, tamanho(n))
	elif n == "alavanca":
		_alavanca(p)
	else:
		_arrasto += rel  # tambem mira com o dedo no botao de fogo


func _alavanca(p: Vector2) -> void:
	var d := _dados("alavanca")
	var v: Vector2 = (p - d[0]) / (d[1] * 0.75)
	_correr = v.length() > 1.25 and v.y < -0.7
	_pino = v.limit_length(1.0)
	var m := _pino if _pino.length() > 0.15 else Vector2.ZERO
	mover = Vector2(m.x, -m.y)


func _draw() -> void:
	var a: float = 1.0 if editando else float(Ajustes.ler("toque_opacidade"))
	if editando:
		a = maxf(0.35, Ajustes.ler("toque_opacidade"))
	var fonte := get_theme_default_font()
	for n: String in BOTOES:
		if n in ocultos and not editando:
			continue
		var d := _dados(n)
		var r: float = d[1]
		var ligado: bool = _ligados.has(n) or n in _dedos.values() or (n == "alavanca" and _correr)
		var c := Estilo.LARANJA if ligado or (editando and n == selecionado) else Color.WHITE
		draw_circle(d[0], r, Color(0.05, 0.04, 0.1, 0.5 * a))
		draw_arc(d[0], r, 0, TAU, 32, Color(c, a), 3.0, true)
		if n == "alavanca":
			draw_circle(d[0] + _pino * r * 0.75, r * 0.42, Color(c, 0.55 * a))
		else:
			var t := int(r * (0.36 if BOTOES[n][2].length() > 5 else 0.44))
			draw_string(fonte, d[0] + Vector2(-r, t * 0.36), BOTOES[n][2], HORIZONTAL_ALIGNMENT_CENTER, r * 2, t, Color(c, minf(1, a * 1.3)))
