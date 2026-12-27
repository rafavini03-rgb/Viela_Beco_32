extends "res://testes/base.gd"
## Sobe e desce cada escada varias vezes, correndo e andando, reta e em diagonal, e procura
## trancos: um trecho em que o corpo quase nao anda sem ter uma parede na frente.
## Rode com --treino e --fixed-fps 60.

# nome, x0, x1, z de baixo, z de cima, y de baixo, y de cima (planta reta)
const ESCADAS := [["beco", -1.25, 1.25, -2.0, -8.0, 0.0, 3.0], ["leste", 7.0, 9.0, 1.0, -5.0, 0.0, 3.0], ["oeste", -9.2, -8.0, 8.0, 2.0, 0.0, 3.0],
	["direita do Largo", 5.7, 6.8, 11.6, 8.0, 0.0, 3.0], ["campinho", -1.5, 1.5, -24.0, -30.0, 3.0, 6.0], ["campinho leste", 7.0, 9.0, -24.0, -30.0, 3.0, 6.0],
	["mirante oeste", -7.0, -5.0, -50.0, -56.0, 6.0, 9.0], ["mirante leste", 5.0, 7.0, -50.0, -56.0, 6.0, 9.0],
	["casa verde", 5.45, 6.8, -2.0, -7.0, 0.0, 3.0], ["casa de tijolo", -7.8, -6.45, -2.2, -6.7, 0.0, 3.0]]


func _ready() -> void:
	await comecar()
	for e: Array in ESCADAS:
		var ruins := 0
		var casos := 0
		var pior := ""
		for correr: bool in [true, false]:
			for sobe: bool in [true, false]:
				for f: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
					for desvio: float in [-0.4, -0.2, 0.0, 0.2, 0.4]:
						casos += 1
						var r := await _passar(e, correr, sobe, f, desvio)
						if r != "":
							if Ajustes.arg("mostrar") != "":
								print("    %s %s f=%.2f desvio=%.1f: %s" % ["correndo" if correr else "andando", "sobe" if sobe else "desce", f, desvio, r])
							ruins += 1
							if pior == "":
								pior = "%s %s f=%.2f desvio=%.1f: %s" % ["correndo" if correr else "andando", "sobe" if sobe else "desce", f, desvio, r]
		confere(ruins == 0, "escada %s: %d de %d com tranco. %s" % [e[0], ruins, casos, pior])
	fim()


func _passar(e: Array, correr: bool, sobe: bool, f: float, desvio: float) -> String:
	var x := lerpf(e[1] + 0.36, e[2] - 0.36, f)
	# Reto, comeca no plano, antes da escada. Na diagonal, comeca ja nela
	var fora := 1.0 if desvio == 0.0 else -0.4
	var za: float = e[3] + fora if sobe else e[4] - fora * 0.6
	var zb: float = e[4] - 0.6 if sobe else e[3] + 1.0
	por(p.eu, lugar(x, _altura(e, za) + 0.05, za))
	p.eu.no_chao = true
	var alvo := lugar(x, 0, zb)
	var d := alvo - p.eu.position
	p.controle.giro = fposmod(atan2(-d.x, -d.z) + desvio, TAU)
	await ticks(3)
	Input.action_press("frente")
	if correr:
		Input.action_press("correr")
	var r := ""
	var antes := p.eu.position
	var lentos := 0
	var z0 := lugar(x, 0, e[3]).z
	var z1 := lugar(x, 0, e[4]).z
	for i in 240:
		if desvio == 0.0:  # segue a curva da escada, como quem olha para onde vai
			var falta := (p.eu.position.z - alvo.z) * (1.0 if sobe else -1.0)
			var perto := lugar(x, 0, za + (zb - za) * clampf(1.0 - (falta - 0.8) / absf(za - zb), 0, 1))
			p.controle.giro = fposmod(atan2(p.eu.position.x - perto.x, p.eu.position.z - perto.z), TAU)
		await get_tree().physics_frame
		var agora := p.eu.position
		var passo := Vector2(agora.x - antes.x, agora.z - antes.z).length() * 60.0
		antes = agora
		if (agora.z < alvo.z + 0.4) if sobe else (agora.z > alvo.z - 0.4):
			break
		var plano := lerpf(e[5], e[6], clampf((agora.z - z0) / (z1 - z0), 0, 1))
		if absf(agora.y - plano) > 0.45:
			break  # caiu pelo lado aberto
		var zp: float = lerpf(e[3], e[4], clampf((agora.z - z0) / (z1 - z0), 0, 1))
		if agora.x < lugar(e[1], 0, zp).x + 0.3 or agora.x > lugar(e[2], 0, zp).x - 0.3:
			if e[0] == "direita do Largo":
				break  # ja esta com o pe para fora
		if desvio != 0.0 and (agora.z > z0 - 0.35 or agora.z < z1 + 0.35):
			if i > 20:
				break
			continue
		lentos = lentos + 1 if i > 16 and passo < (6.0 if correr else 4.0) * 0.45 else 0
		if lentos > 3:
			r = "parou em %v (vel %.1f)" % [agora, passo]
			for k in p.eu.get_slide_collision_count():
				var b := p.eu.get_slide_collision(k)
				r += " | %s n=%v" % [(b.get_collider() as Node).name, b.get_normal()]
			break
	Input.action_release("frente")
	Input.action_release("correr")
	await ticks(2)
	return r


func _altura(e: Array, z: float) -> float:
	return lerpf(e[5], e[6], clampf((z - e[3]) / (e[4] - e[3]), 0, 1))
