class_name Controle
extends Node
## Junta teclado, mouse e toque em um Comando por tick.

## Roda do mouse ou botao de toque: proxima arma.
signal rodar(para: int)

var ativo := false:
	set(v):
		ativo = v
		_mouse()
var giro := 0.0
var inclinacao := 0.0
var toque: Toque
## Preenchido pela Partida: reduz a sensibilidade perto de um alvo (so no toque).
var freio_mira := 1.0
## Movimento da mira desde o ultimo quadro, para o balanco da arma.
var arrasto := Vector2.ZERO
var zoom := 1.0

var _coice := Vector2.ZERO
var _lugar := 0


func _ready() -> void:
	_mouse()


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _mouse() -> void:
	if is_inside_tree() and not Ajustes.usa_toque() and not Ajustes.tem_arg("roteiro"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if ativo else Input.MOUSE_MODE_VISIBLE


func _unhandled_input(e: InputEvent) -> void:
	if not ativo:
		return
	for i in 3:
		if e.is_action_pressed("arma%d" % (i + 1)):
			_lugar = i + 1
	if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		rodar.emit(1 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
	if ativo and e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		olhar(e.screen_relative * 0.0022 * float(Ajustes.ler("sensibilidade")))


func olhar(d: Vector2) -> void:
	d *= zoom
	if Ajustes.ler("inverter_y"):
		d.y = -d.y
	giro = fposmod(giro - d.x, TAU)
	inclinacao = clampf(inclinacao - d.y, -1.5, 1.5)
	arrasto += d


func coice(v: float, h: float) -> void:
	_coice += Vector2(deg_to_rad(h) * randf_range(-1, 1), deg_to_rad(v))


func _process(dt: float) -> void:
	# O coice entra aos poucos na mira e por isso ja viaja dentro do comando
	var p := _coice * minf(1, dt * 18)
	_coice -= p
	giro = fposmod(giro + p.x, TAU)
	inclinacao = clampf(inclinacao + p.y, -1.5, 1.5)
	if toque and ativo:
		olhar(toque.tirar_arrasto() * 0.0045 * float(Ajustes.ler("sens_toque")) * freio_mira)


func pedir_arma(l: int) -> void:
	_lugar = l


func coletar() -> Comando:
	var c := Comando.new()
	c.giro = giro
	c.inclinacao = inclinacao
	c.lugar = _lugar
	_lugar = 0
	if not ativo:
		return c
	c.mover = Vector2(Input.get_axis("esquerda", "direita"), Input.get_axis("tras", "frente"))
	# No toque, o mouse emulado nao pode atirar
	var teclas := {"pular": Comando.PULAR, "agachar": Comando.AGACHAR, "correr": Comando.CORRER, "recarregar": Comando.RECARREGAR,
		"atirar": Comando.ATIRAR, "mirar": Comando.MIRAR, "usar": Comando.USAR, "ordem": Comando.ORDEM}
	for a: String in teclas:
		if Input.is_action_pressed(a) and not (toque and Ajustes.tecla(a) < 0):
			c.botoes |= teclas[a]
	if toque:
		if toque.mover != Vector2.ZERO:
			c.mover = toque.mover
		c.botoes |= toque.botoes()
	return c
