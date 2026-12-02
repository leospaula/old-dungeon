shader_type spatial;
// Poça rasa: água escura que reflete as tochas, borda irregular que some no chão.
render_mode blend_mix, depth_draw_opaque, cull_back;

float ruido(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	float a = fract(sin(dot(i, vec2(12.9898, 78.233))) * 43758.5453);
	float b = fract(sin(dot(i + vec2(1.0, 0.0), vec2(12.9898, 78.233))) * 43758.5453);
	float c = fract(sin(dot(i + vec2(0.0, 1.0), vec2(12.9898, 78.233))) * 43758.5453);
	float d = fract(sin(dot(i + vec2(1.0, 1.0), vec2(12.9898, 78.233))) * 43758.5453);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q) + (ruido(UV * 5.0) - 0.5) * 0.45;
	float borda = 1.0 - smoothstep(0.55, 0.95, r);
	// anéis da gota caindo no centro
	float t = fract(TIME * 0.7);
	float anel = smoothstep(0.03, 0.0, abs(length(q) - t * 0.6)) * (1.0 - t) * 0.4;
	ALBEDO = vec3(0.16, 0.17, 0.18);
	ROUGHNESS = 0.02;
	METALLIC = 0.0;
	SPECULAR = 1.0;
	RIM = 0.4;
	NORMAL_MAP = vec3(0.5 + anel * 0.5, 0.5, 1.0);
	ALPHA = borda * 0.38;
}
