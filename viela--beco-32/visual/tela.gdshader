shader_type canvas_item;
// Reduz as cores e aplica dithering na imagem 3D, na resolucao interna. A interface fica fora.
uniform float niveis = 31.0; // 31 = 15 bits, como no PS1. 0 desliga
uniform float dither = 1.0;

const float BAYER[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	if (niveis > 0.0) {
		ivec2 p = ivec2(UV / TEXTURE_PIXEL_SIZE) % ivec2(4);
		float b = (BAYER[p.y * 4 + p.x] + 0.5) / 16.0;
		c = floor(c * niveis + mix(0.5, b, dither)) / niveis;
	}
	COLOR = vec4(c, 1.0);
}
