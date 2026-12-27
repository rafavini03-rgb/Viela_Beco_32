shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
global uniform vec3 ps1_neblina_cor;
varying vec3 dir;

void vertex() { dir = VERTEX; }

void fragment() {
	vec3 d = normalize(dir);
	vec3 c = mix(ps1_neblina_cor * mix(0.9, 1.5, smoothstep(-0.05, 0.08, d.y)), vec3(0.02, 0.025, 0.07), smoothstep(0.0, 0.55, d.y));
	vec2 g = vec2(atan(d.x, d.z) * 40.0, d.y * 60.0);
	vec2 q = floor(g);
	float r = fract(sin(dot(q, vec2(12.9898, 78.233))) * 43758.5453);
	c += step(0.985, r) * step(length(fract(g) - 0.5), 0.16) * 0.55 * smoothstep(0.15, 0.4, d.y);
	float lua = dot(d, normalize(vec3(-0.45, 0.62, -0.75)));
	c = mix(c, vec3(0.86, 0.86, 0.74), step(0.9988, lua));
	ALBEDO = c;
}
