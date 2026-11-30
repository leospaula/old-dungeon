// Pedras grandes soltas (arco e batentes das portas): cada pedra tem a cor do vértice (tom próprio), a
// superfície da rocha (textura da caverna, projetada pelos três eixos, sem tom próprio) e o mesmo
// envelhecimento das paredes (manchas, limo nas fendas). Névoa de guerra como o resto da masmorra.
shader_type spatial;
render_mode cull_back;
#include "res://shaders/nevoa.gdshaderinc"
uniform sampler2D rocha_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rocha_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float escala = 0.9;
uniform float velhice = 0.5;
uniform vec3 cor_limo : source_color = vec3(0.2, 0.27, 0.12);
varying vec3 w;
varying vec3 n_mundo;
float _h3(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float _r3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(_h3(i), _h3(i + vec3(1,0,0)), f.x), mix(_h3(i + vec3(0,1,0)), _h3(i + vec3(1,1,0)), f.x), f.y),
	           mix(mix(_h3(i + vec3(0,0,1)), _h3(i + vec3(1,0,1)), f.x), mix(_h3(i + vec3(0,1,1)), _h3(i + vec3(1,1,1)), f.x), f.y), f.z);
}
float _fbm(vec3 p) { return _r3(p) * 0.5 + _r3(p * 2.03) * 0.25 + _r3(p * 4.1) * 0.15 + _r3(p * 8.3) * 0.1; }
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; n_mundo = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}
void fragment() {
	vec3 n = normalize(n_mundo);
	vec3 pesos = pow(abs(n), vec3(4.0)); pesos /= (pesos.x + pesos.y + pesos.z);
	vec3 tx = texture(rocha_tex, w.zy / escala).rgb, ty = texture(rocha_tex, w.xz / escala).rgb, tz = texture(rocha_tex, w.xy / escala).rgb;
	vec3 t = tx * pesos.x + ty * pesos.y + tz * pesos.z;
	float l = dot(t, vec3(0.3, 0.59, 0.11));
	// Tom puxado para o das paredes (arenito marrom), para o arco parecer da mesma masmorra (30/11).
	vec3 c = COLOR.rgb * vec3(0.54, 0.4, 0.29) * clamp(1.0 + (l - 0.027) * 16.0, 0.35, 1.8);   // l: luminância linear (mediana 0.027)
	c *= vec3(0.9, 0.93, 1.0);
	// Mesmo envelhecimento das paredes (pedra_luz): manchas grandes, escorridos, limo úmido perto do chão.
	float relevo = 0.0;
	if (velhice > 0.0) {
		// As pedras do arco não têm as manchas da textura das paredes: envelhecem um pouco mais forte.
		float vel = min(velhice * 1.5, 1.0);
		c *= mix(1.0, mix(0.3, 1.1, smoothstep(0.3, 0.7, _fbm(w * 0.45))), vel);
		c *= mix(1.0, mix(0.45, 1.05, smoothstep(0.25, 0.6, _fbm(w * 3.1 + 11.0))), vel);   // fuligem em manchas menores
		float escorre = _fbm(vec3(w.x * 5.0, w.y * 0.35, w.z * 5.0));
		float faixa = smoothstep(0.55, 0.8, escorre) * smoothstep(3.0, 1.6, w.y) * smoothstep(0.0, 0.6, w.y);
		c *= 1.0 - 0.55 * faixa * vel;
		float umido = smoothstep(1.4, 0.1, w.y) + smoothstep(0.58, 0.72, _fbm(w * 0.9 + 7.0)) * 0.7;
		float fenda = 1.0 - smoothstep(0.004, 0.015, l);                    // fendas escuras pegam mais limo
		float limo = clamp(umido * (0.6 + fenda) * smoothstep(0.35, 0.6, _fbm(w * 2.2 + 3.0)) * 1.6, 0.0, 1.0);
		c = mix(c, cor_limo * (0.8 + 0.7 * _r3(w * 11.0)), limo * 0.9 * vel);
		relevo = (_fbm(w * 1.7) - 0.5) * vel;
	}
	c *= mix(0.6, 1.0, smoothstep(0.0, 1.0, w.y));                    // sombra de contato na base
	float v = nevoa(w, n);
	ALBEDO = lembranca(c, v);
	NORMAL_MAP = texture(rocha_normal, abs(n.x) > 0.5 ? w.zy / escala : (abs(n.z) > 0.5 ? w.xy / escala : w.xz / escala)).rgb;
	NORMAL_MAP_DEPTH = 1.2 * (1.0 + abs(relevo) * 1.6);
	ROUGHNESS = 0.92 - 0.25 * velhice * smoothstep(1.2, 0.0, w.y);
	SPECULAR = 0.45 * smoothstep(0.08, 0.43, v);
}
