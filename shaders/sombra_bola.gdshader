// Sombra redonda e suave da bola, sempre embaixo dela (percepção de profundidade).
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;

uniform float opacidade = 0.55;

void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	ALBEDO = vec3(0.03, 0.04, 0.10);
	ALPHA = opacidade * (1.0 - smoothstep(0.55, 1.0, d));
}
