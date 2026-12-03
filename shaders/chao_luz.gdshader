// Chão com luz de verdade: laje pintada + relevo (normal map) projetados de cima, tingidos pela
// cor do tipo de área (vertex color), e a grade de combate por cima. Iluminado pelas luzes do Godot.
shader_type spatial;
render_mode cull_back;
#include "res://shaders/nevoa.gdshaderinc"
uniform sampler2D cor_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float escala = 3.0;           // metros por repetição da textura
uniform float cel = 1.5;              // tamanho da célula da grade
uniform float grade_forca = 0.12;     // 0.12 exploração · 0.6 combate
uniform float tinge = 0.55;           // quanto a cor do tipo de área tinge a laje
uniform vec4 buracos[8];              // fossos: retângulos (x0, z0, x1, z1) sem chão em cima
uniform int n_buracos = 0;
uniform vec3 tom = vec3(0.92, 0.95, 1.0);   // multiplica a cor da pedra (padrão: tira um pouco do laranja)
uniform bool girar = false;           // cada ladrilho com giro/espelho sorteado (8 variações): esconde a repetição
varying vec3 w;
varying vec3 n_mundo;
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; n_mundo = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0); BINORMAL = vec3(0.0, 0.0, 1.0);   // malha gerada sem tangentes
}
void fragment() {
	if (w.y > -0.3) {
		for (int i = 0; i < n_buracos; i++) {
			vec4 b = buracos[i];
			if (w.x > b.x && w.x < b.z && w.z > b.y && w.z < b.w) { discard; }
		}
	}
	vec2 uv = w.xz / escala;
	mat2 M = mat2(1.0);
	if (girar) {   // giro de 90° × k e espelho, sorteados por ladrilho; derivadas giradas evitam costura no mipmap
		vec2 id = floor(uv);
		float r = fract(sin(dot(id, vec2(127.1, 311.7))) * 43758.5453);
		int k = int(r * 8.0);
		float a = float(k % 4) * 1.5707963;
		M = mat2(vec2(round(cos(a)), round(sin(a))), vec2(-round(sin(a)), round(cos(a))));
		if (k >= 4) { M = M * mat2(vec2(-1.0, 0.0), vec2(0.0, 1.0)); }
	}
	vec2 uv_t = M * (fract(uv) - 0.5) + 0.5;
	vec2 dx_t = M * dFdx(uv), dy_t = M * dFdy(uv);
	if (!girar) { uv_t = uv; }
	vec3 c = textureGrad(cor_tex, uv_t, dx_t, dy_t).rgb;
	vec3 tinta = COLOR.rgb / max(max(COLOR.r, COLOR.g), max(COLOR.b, 0.001));   // matiz do tipo de área
	c *= mix(vec3(1.0), tinta, tinge);
	c *= tom;
	vec2 g = abs(fract(w.xz / cel + 0.5) - 0.5) * cel;
	float largura = 0.015 + grade_forca * 0.04;
	c = mix(c, vec3(0.05, 0.04, 0.03), (1.0 - smoothstep(0.0, largura, min(g.x, g.y))) * min(grade_forca * 1.4, 0.95));
	float v = nevoa(w, normalize(n_mundo));
	ALBEDO = lembranca(c, v);
	SPECULAR = 0.5 * smoothstep(0.08, 0.43, v);
	vec3 nt = textureGrad(normal_tex, uv_t, dx_t, dy_t).rgb * 2.0 - 1.0;
	vec2 n_uv = transpose(M) * vec2(nt.x, -nt.y);   // do espaço da textura de volta ao do chão (verde = -v)
	NORMAL_MAP = vec3(n_uv.x, -n_uv.y, nt.z) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.3;
	ROUGHNESS = 0.88;
}
