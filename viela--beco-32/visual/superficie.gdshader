shader_type spatial;
// Superficie PS1: tudo e calculado em espaco gama, sem luz em tempo real.
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

global uniform vec2 ps1_grade;
global uniform float ps1_tremor;
global uniform float ps1_afim;
global uniform vec3 ps1_neblina_cor;
global uniform vec2 ps1_neblina;
global uniform vec4 clarao_pos;
global uniform vec3 clarao_cor;

uniform sampler2D textura : filter_nearest, repeat_enable;
uniform vec3 luz = vec3(2.0); // mapa: 2.0, porque a cor do vertice guarda a luz dividida por 2
uniform float emissao = 0.0;
uniform float forca_neblina = 1.0;

varying vec3 uvw;
varying vec3 cor;
varying float nevoa;

void vertex() {
	vec4 vista = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 clip = PROJECTION_MATRIX * vista;
	if (ps1_tremor > 0.0 && clip.w > 0.0) {
		vec2 grade = ps1_grade / ps1_tremor;
		clip.xy = round(clip.xy / clip.w * grade) / grade * clip.w;
	}
	POSITION = clip;
	// UV*w dividido por w no fragmento desfaz a correcao de perspectiva
	float w = mix(1.0, clip.w, ps1_afim);
	uvw = vec3(UV * w, w);

	vec3 mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 para = clarao_pos.xyz - mundo;
	float d = length(para);
	float frente = 0.35 + 0.65 * max(dot(normalize(MODEL_NORMAL_MATRIX * NORMAL), para / max(d, 0.01)), 0.0);
	float queda = max(1.0 - d / clarao_pos.w, 0.0);
	cor = COLOR.rgb * luz + clarao_cor * frente * queda * queda;
	cor = mix(cor, vec3(1.0), emissao);
	nevoa = clamp((-vista.z - ps1_neblina.x) / (ps1_neblina.y - ps1_neblina.x), 0.0, 1.0) * forca_neblina;
}

void fragment() {
	vec3 c = texture(textura, uvw.xy / uvw.z).rgb * cor;
	c = clamp(mix(c, ps1_neblina_cor, nevoa), 0.0, 1.0);
	ALBEDO = c; // o Compatibility grava a cor como esta, sem converter de linear
}
