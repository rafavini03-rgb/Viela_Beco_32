class_name CerebroRefem
extends Cerebro
## Refem: fica preso ate alguem soltar. Depois segue essa pessoa, ou espera onde mandarem.

var dono: Jogador


func mandar(quem: Jogador, seguir: bool) -> void:
	dono = quem
	j.humor = Jogador.Humor.SEGUINDO if seguir else Jogador.Humor.ESPERANDO
	_refaz = 0


func comando(tick: int) -> Comando:
	var c := Comando.new()
	c.tick = tick
	c.vista = tick
	c.giro = fposmod(_giro, TAU)
	if not j.vivo():
		return c
	if j.humor != Jogador.Humor.SEGUINDO or dono == null or not is_instance_valid(dono) or not dono.vivo():
		if j.humor != Jogador.Humor.SALVO:
			c.botoes |= Comando.AGACHAR
		return c
	var para := dono.position - j.position
	var dist := para.length()
	var baixo := dono.altura < Jogador.ALTURA - 0.2
	var andando := dist > 1.9 or absf(para.y) > 1.2
	if (tick + j.id) % PENSAR == 0:
		_rota_para(dono.position)
		_destravar(andando)
	var ir := _seguir() if andando else Vector3.ZERO
	var olhar := atan2(-ir.x, -ir.z) if ir.length() > 0.1 else atan2(-para.x, -para.z)
	_giro += clampf(angle_difference(_giro, olhar), -0.16, 0.16)
	c.giro = fposmod(_giro, TAU)
	var local := ir.rotated(Vector3.UP, -_giro)
	c.mover = Vector2(local.x, -local.z)
	if baixo and dist < 7.0:
		c.botoes |= Comando.AGACHAR
	elif dist > 4.0 and c.mover.y > 0.5:
		c.botoes |= Comando.CORRER
	if _pula > 0:
		_pula -= 1
		c.botoes |= Comando.PULAR
	return c
