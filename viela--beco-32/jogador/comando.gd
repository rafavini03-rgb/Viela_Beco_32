class_name Comando
extends RefCounted
## O que o jogador apertou em um tick. So isto viaja do cliente para o host.

enum { PULAR = 1, AGACHAR = 2, CORRER = 4, ATIRAR = 8, MIRAR = 16, RECARREGAR = 32, USAR = 64, ORDEM = 128 }
const TAMANHO := 16

var tick := 0
var mover := Vector2.ZERO  ## x direita, y frente
var giro := 0.0
var inclinacao := 0.0
var botoes := 0
var lugar := 0  ## 1 a 3 pede a arma daquele espaco; 0 nao muda
var vista := 0.0  ## tick do host que o jogador estava vendo, para compensar o atraso


func tem(b: int) -> bool:
	return botoes & b != 0


func escrever(b: PackedByteArray, em: int) -> void:
	b.encode_u32(em, tick)
	b.encode_s8(em + 4, roundi(clampf(mover.x, -1, 1) * 127))
	b.encode_s8(em + 5, roundi(clampf(mover.y, -1, 1) * 127))
	b.encode_u16(em + 6, roundi(fposmod(giro, TAU) / TAU * 65536.0) & 0xFFFF)
	b.encode_s16(em + 8, roundi(clampf(inclinacao, -1.55, 1.55) / 1.55 * 32767))
	b.encode_u8(em + 10, botoes)
	b.encode_float(em + 11, vista)
	b.encode_u8(em + 15, lugar)


static func ler(b: PackedByteArray, em: int) -> Comando:
	var c := Comando.new()
	c.tick = b.decode_u32(em)
	c.mover = Vector2(b.decode_s8(em + 4), b.decode_s8(em + 5)) / 127.0
	c.giro = b.decode_u16(em + 6) / 65536.0 * TAU
	c.inclinacao = b.decode_s16(em + 8) / 32767.0 * 1.55
	c.botoes = b.decode_u8(em + 10)
	c.vista = b.decode_float(em + 11)
	c.lugar = b.decode_u8(em + 15)
	if not is_finite(c.vista):
		c.vista = 0.0
	return c


## Passa pelos bytes, para o cliente simular exatamente o mesmo valor que o host recebe.
func arredondado() -> Comando:
	var b := PackedByteArray()
	b.resize(TAMANHO)
	escrever(b, 0)
	return ler(b, 0)
